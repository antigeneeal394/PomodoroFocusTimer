import { common } from '@kit.AbilityKit';
import { fileIo } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  BackupArchive,
  CategoryMeta,
  cloneCategories,
  cloneSettings,
  FocusRecord,
  FocusTask,
  formatDateKey,
  formatTimeHMS,
  SnapshotEntryMeta,
  TimerSettings
} from '../model/PomodoroModels';
import { buildCleanBackupArchive, pruneSnapshotMetas } from '../model/PomodoroAnalytics';
import { StorageService } from './StorageService';

const DOMAIN = 0x0001;
const TAG = 'SnapshotHistoryService';
const HISTORY_SUBDIR = 'backup_snapshot/history';

export class SnapshotHistoryService {
  private context: common.Context | null = null;
  private memoryPayloads: Map<string, string> = new Map();

  init(context: common.Context | null): void {
    this.context = context;
  }

  private getHistoryDir(): string {
    if (!this.context || !this.context.filesDir) {
      return '';
    }
    return `${this.context.filesDir}/${HISTORY_SUBDIR}`;
  }

  private ensureHistoryDir(): string {
    const dir = this.getHistoryDir();
    if (!dir) {
      return '';
    }
    try {
      if (!fileIo.accessSync(dir)) {
        fileIo.mkdirSync(dir, true);
      }
    } catch (err) {
      try {
        fileIo.mkdirSync(dir, true);
      } catch (mkdirErr) {
        hilog.debug(DOMAIN, TAG, `mkdirSync skipped: ${JSON.stringify(mkdirErr)}`);
        return '';
      }
    }
    return dir;
  }

  private writeFileSafe(filePath: string, content: string): boolean {
    let file: fileIo.File | null = null;
    try {
      file = fileIo.openSync(
        filePath,
        fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC
      );
      fileIo.writeSync(file.fd, content);
      return true;
    } catch (err) {
      hilog.warn(DOMAIN, TAG, `writeFileSafe failed for ${filePath}: ${JSON.stringify(err)}`);
      return false;
    } finally {
      if (file) {
        try {
          fileIo.closeSync(file.fd);
        } catch (closeErr) {
          // Ignore
        }
      }
    }
  }

  private readFileSafe(filePath: string): string {
    let file: fileIo.File | null = null;
    try {
      if (!fileIo.accessSync(filePath)) {
        return '';
      }
      file = fileIo.openSync(filePath, fileIo.OpenMode.READ_ONLY);
      const stat = fileIo.statSync(file.fd);
      if (stat.size <= 0) {
        return '';
      }
      const buf = new ArrayBuffer(stat.size);
      const bytesRead = fileIo.readSync(file.fd, buf);
      const decoder = util.TextDecoder.create('utf-8');
      return decoder.decodeToString(new Uint8Array(buf, 0, bytesRead));
    } catch (err) {
      hilog.debug(DOMAIN, TAG, `readFileSafe skipped for ${filePath}: ${JSON.stringify(err)}`);
      return '';
    } finally {
      if (file) {
        try {
          fileIo.closeSync(file.fd);
        } catch (closeErr) {
          // Ignore
        }
      }
    }
  }

  private unlinkFileSafe(fileName: string): void {
    this.memoryPayloads.delete(fileName);
    const dir = this.getHistoryDir();
    if (!dir) {
      return;
    }
    const target = `${dir}/${fileName}`;
    try {
      if (fileIo.accessSync(target)) {
        fileIo.unlinkSync(target);
      }
    } catch (err) {
      hilog.debug(DOMAIN, TAG, `unlink skipped for ${fileName}`);
    }
  }

  listSnapshots(storage: StorageService): SnapshotEntryMeta[] {
    const raw = storage.loadSnapshotIndex();
    return raw.slice().sort((a: SnapshotEntryMeta, b: SnapshotEntryMeta) => b.createdAt - a.createdAt);
  }

  createSnapshot(
    storage: StorageService,
    settings: TimerSettings,
    categories: CategoryMeta[],
    tasks: FocusTask[],
    records: FocusRecord[],
    trigger: string,
    maxKeep: number,
    stripDemo: boolean
  ): SnapshotEntryMeta {
    const now = new Date();
    const nowMs = now.getTime();
    const dateKey = formatDateKey(now);
    const timeLabel = formatTimeHMS(nowMs);
    const id = `snap_${nowMs}_${Math.floor(Math.random() * 1000)}`;
    const fileName = `${id}.json`;

    const archive: BackupArchive = stripDemo
      ? buildCleanBackupArchive(settings, categories, tasks, records)
      : {
        version: 2,
        exportedAt: now.toISOString(),
        settings: cloneSettings(settings),
        categories: cloneCategories(categories),
        tasks: tasks.slice(),
        records: records.slice()
      };

    const jsonText = JSON.stringify(archive);
    this.memoryPayloads.set(fileName, jsonText);
    const dir = this.ensureHistoryDir();
    if (dir.length > 0) {
      this.writeFileSafe(`${dir}/${fileName}`, jsonText);
    }

    const meta: SnapshotEntryMeta = {
      id: id,
      fileName: fileName,
      dateKey: dateKey,
      createdAt: nowMs,
      timeLabel: timeLabel,
      trigger: trigger,
      categoryCount: archive.categories ? archive.categories.length : categories.length,
      taskCount: archive.tasks.length,
      recordCount: archive.records.length
    };

    const current = this.listSnapshots(storage);
    const pruned = pruneSnapshotMetas([meta].concat(current), maxKeep);
    for (let i = 0; i < pruned.removed.length; i++) {
      this.unlinkFileSafe(pruned.removed[i].fileName);
    }
    storage.saveSnapshotIndex(pruned.kept);
    return meta;
  }

  readSnapshotArchive(fileName: string): Partial<BackupArchive> | null {
    let rawText = '';
    const dir = this.getHistoryDir();
    if (dir.length > 0) {
      rawText = this.readFileSafe(`${dir}/${fileName}`);
    }
    if (!rawText) {
      const mem = this.memoryPayloads.get(fileName);
      if (mem) {
        rawText = mem;
      }
    }
    if (!rawText) {
      return null;
    }
    try {
      return JSON.parse(rawText) as Partial<BackupArchive>;
    } catch (err) {
      hilog.warn(DOMAIN, TAG, `parse snapshot failed for ${fileName}: ${JSON.stringify(err)}`);
      return null;
    }
  }

  deleteSnapshot(storage: StorageService, snapshotId: string): SnapshotEntryMeta[] {
    const current = this.listSnapshots(storage);
    const target = current.find((s: SnapshotEntryMeta) => s.id === snapshotId);
    if (target) {
      this.unlinkFileSafe(target.fileName);
    }
    const remaining = current.filter((s: SnapshotEntryMeta) => s.id !== snapshotId);
    storage.saveSnapshotIndex(remaining);
    return remaining;
  }
}
