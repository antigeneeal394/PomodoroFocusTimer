import { common } from '@kit.AbilityKit';
import { fileIo } from '@kit.CoreFileKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  BackupArchive,
  CategoryMeta,
  cloneCategories,
  cloneSettings,
  CURRENT_DATA_SCHEMA_VERSION,
  FocusRecord,
  FocusTask,
  formatDateKey,
  formatTimeHMS,
  SNAPSHOT_TRIGGER_AUTO,
  SnapshotEntryMeta,
  TimerSettings
} from '../model/PomodoroModels';
import { buildCleanBackupArchive, pruneSnapshotMetas } from '../model/PomodoroAnalytics';
import { StorageService } from './StorageService';
import {
  ensureDirectorySafe,
  readFileUtf8Safe,
  unlinkFileSafe,
  writeFileAtomically
} from '../utils/SafeFileUtils';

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
    return dir.length > 0 && ensureDirectorySafe(dir) ? dir : '';
  }

  private unlinkSnapshotFile(fileName: string): void {
    this.memoryPayloads.delete(fileName);
    const dir = this.getHistoryDir();
    if (dir.length > 0) {
      unlinkFileSafe(`${dir}/${fileName}`);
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

    const appVer = storage.getCurrentAppVersion();
    const archive: BackupArchive = stripDemo
      ? buildCleanBackupArchive(settings, categories, tasks, records, appVer)
      : {
        version: 2,
        schemaVersion: CURRENT_DATA_SCHEMA_VERSION,
        appVersionCode: appVer.versionCode,
        appVersionName: appVer.versionName,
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
      writeFileAtomically(`${dir}/${fileName}`, jsonText);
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
      this.unlinkSnapshotFile(pruned.removed[i].fileName);
    }
    storage.saveSnapshotIndex(pruned.kept);
    return meta;
  }

  readSnapshotArchive(fileName: string): Partial<BackupArchive> | null {
    let rawText = '';
    const dir = this.getHistoryDir();
    if (dir.length > 0) {
      rawText = readFileUtf8Safe(`${dir}/${fileName}`);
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

  rebuildIndexIfMissing(storage: StorageService): number {
    const existing = storage.loadSnapshotIndex();
    if (existing.length > 0) {
      return 0;
    }
    const dir = this.getHistoryDir();
    if (!dir) {
      return 0;
    }
    try {
      if (!fileIo.accessSync(dir)) {
        return 0;
      }
      const entries: string[] = fileIo.listFileSync(dir);
      const jsonFiles = entries.filter((name: string) => name.endsWith('.json') && !name.endsWith('.tmp'));
      if (jsonFiles.length === 0) {
        return 0;
      }
      const rebuilt: SnapshotEntryMeta[] = [];
      for (let i = 0; i < jsonFiles.length; i++) {
        const fileName = jsonFiles[i];
        const rawText = readFileUtf8Safe(`${dir}/${fileName}`);
        if (!rawText) {
          continue;
        }
        try {
          const parsed = JSON.parse(rawText) as Partial<BackupArchive>;
          if (!parsed || !Array.isArray(parsed.tasks) || !Array.isArray(parsed.records)) {
            continue;
          }
          let createdAt = Date.now();
          if (typeof parsed.exportedAt === 'string' && parsed.exportedAt.length > 0) {
            const parsedTime = Date.parse(parsed.exportedAt);
            if (!isNaN(parsedTime) && parsedTime > 0) {
              createdAt = parsedTime;
            }
          }
          const d = new Date(createdAt);
          const id = fileName.endsWith('.json') ? fileName.substring(0, fileName.length - 5) : fileName;
          rebuilt.push({
            id: id,
            fileName: fileName,
            dateKey: formatDateKey(d),
            createdAt: createdAt,
            timeLabel: formatTimeHMS(createdAt),
            trigger: SNAPSHOT_TRIGGER_AUTO,
            categoryCount: Array.isArray(parsed.categories) ? parsed.categories.length : 5,
            taskCount: parsed.tasks.length,
            recordCount: parsed.records.length
          });
        } catch (parseErr) {
          // Skip malformed snapshot file
        }
      }
      if (rebuilt.length > 0) {
        rebuilt.sort((a: SnapshotEntryMeta, b: SnapshotEntryMeta) => b.createdAt - a.createdAt);
        storage.saveSnapshotIndex(rebuilt);
        hilog.info(DOMAIN, TAG, `Rebuilt snapshot index from disk: ${rebuilt.length} entries`);
      }
      return rebuilt.length;
    } catch (err) {
      hilog.debug(DOMAIN, TAG, `rebuildIndexIfMissing skipped: ${JSON.stringify(err)}`);
      return 0;
    }
  }

  deleteSnapshot(storage: StorageService, snapshotId: string): SnapshotEntryMeta[] {
    const current = this.listSnapshots(storage);
    const target = current.find((s: SnapshotEntryMeta) => s.id === snapshotId);
    if (target) {
      this.unlinkSnapshotFile(target.fileName);
    }
    const remaining = current.filter((s: SnapshotEntryMeta) => s.id !== snapshotId);
    storage.saveSnapshotIndex(remaining);
    return remaining;
  }
}
