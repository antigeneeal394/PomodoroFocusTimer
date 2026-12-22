import { BackupExtensionAbility, BundleVersion, fileIo } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  BackupArchive,
  CURRENT_DATA_SCHEMA_VERSION,
  formatDateKey,
  formatTimeHM,
  SnapshotEntryMeta
} from '../model/PomodoroModels';
import {
  buildCleanBackupArchive,
  mergeRestoredBackupData,
  sanitizeRestoredBackupArchive,
  stripDemoRecords,
  stripDemoTasks
} from '../model/PomodoroAnalytics';
import { StorageService } from '../services/StorageService';

const DOMAIN = 0x0001;
const TAG = 'PomodoroBackupAbility';
const SNAPSHOT_DIR_NAME = 'backup_snapshot';
const SNAPSHOT_FILE_NAME = 'pomodoro_cloud_snapshot.json';

interface BackupResultItem {
  type: string;
  errorCode: string;
  errorInfo: string;
}

interface BackupResultPayload {
  resultInfo: BackupResultItem[];
}

interface BackupProgressItem {
  name: string;
  processed: number;
  total: number;
  isPercentage: boolean;
}

interface BackupProgressPayload {
  progressInfo: BackupProgressItem[];
}

export default class PomodoroBackupAbility extends BackupExtensionAbility {
  private progressPercent: number = 0;
  private stageName: string = 'PomodoroBackup';

  private buildResultJson(errorCode: string, errorInfo: string): string {
    const payload: BackupResultPayload = {
      resultInfo: [
        {
          type: 'ErrorInfo',
          errorCode: errorCode,
          errorInfo: errorInfo
        }
      ]
    };
    return JSON.stringify(payload);
  }

  private formatNowLabel(): string {
    const now = new Date();
    return `${formatDateKey(now)} ${formatTimeHM(now.getTime())}`;
  }

  private getPrimarySnapshotDir(): string {
    return `${this.context.filesDir}/${SNAPSHOT_DIR_NAME}`;
  }

  private getPrimarySnapshotPath(): string {
    return `${this.getPrimarySnapshotDir()}/${SNAPSHOT_FILE_NAME}`;
  }

  private ensureDirectory(dirPath: string): void {
    try {
      if (!fileIo.accessSync(dirPath)) {
        fileIo.mkdirSync(dirPath, true);
      }
    } catch (err) {
      try {
        fileIo.mkdirSync(dirPath, true);
      } catch (mkdirErr) {
        hilog.warn(DOMAIN, TAG, `mkdirSync skipped for ${dirPath}: ${JSON.stringify(mkdirErr)}`);
      }
    }
  }

  private writeSnapshotText(filePath: string, content: string): boolean {
    const tmpPath = `${filePath}.tmp`;
    let file: fileIo.File | null = null;
    try {
      file = fileIo.openSync(
        tmpPath,
        fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC
      );
      fileIo.writeSync(file.fd, content);
      try {
        fileIo.fsyncSync(file.fd);
      } catch (fsyncErr) {
        // Ignore
      }
      fileIo.closeSync(file.fd);
      file = null;
      fileIo.renameSync(tmpPath, filePath);
      return true;
    } catch (err) {
      hilog.warn(DOMAIN, TAG, `atomic cloud snapshot write fallback for ${filePath}: ${JSON.stringify(err)}`);
      if (file) {
        try {
          fileIo.closeSync(file.fd);
        } catch (closeErr) {
          // Ignore
        }
        file = null;
      }
      try {
        if (fileIo.accessSync(tmpPath)) {
          fileIo.unlinkSync(tmpPath);
        }
      } catch (unlinkErr) {
        // Ignore
      }
      let directFile: fileIo.File | null = null;
      try {
        directFile = fileIo.openSync(
          filePath,
          fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC
        );
        fileIo.writeSync(directFile.fd, content);
        return true;
      } catch (directErr) {
        hilog.error(DOMAIN, TAG, `writeSnapshotText failed for ${filePath}: ${JSON.stringify(directErr)}`);
        return false;
      } finally {
        if (directFile) {
          try {
            fileIo.closeSync(directFile.fd);
          } catch (closeErr2) {
            // Ignore close error
          }
        }
      }
    }
  }

  private readSnapshotText(filePath: string): string {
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
      const buffer = new ArrayBuffer(stat.size);
      const bytesRead = fileIo.readSync(file.fd, buffer);
      const bytes = new Uint8Array(buffer, 0, bytesRead);
      const decoder = util.TextDecoder.create('utf-8');
      return decoder.decodeToString(bytes);
    } catch (err) {
      hilog.debug(DOMAIN, TAG, `readSnapshotText skipped for ${filePath}: ${JSON.stringify(err)}`);
      return '';
    } finally {
      if (file) {
        try {
          fileIo.closeSync(file.fd);
        } catch (closeErr) {
          // Ignore close error
        }
      }
    }
  }

  private resolveRestoredSnapshotPath(): string {
    const candidates: string[] = [
      this.getPrimarySnapshotPath()
    ];
    const backupDir = this.context.backupDir;
    if (backupDir && backupDir.length > 0) {
      candidates.push(`${backupDir}/restore/data/storage/el2/base/haps/entry/files/${SNAPSHOT_DIR_NAME}/${SNAPSHOT_FILE_NAME}`);
      candidates.push(`${backupDir}/restore/${SNAPSHOT_DIR_NAME}/${SNAPSHOT_FILE_NAME}`);
      candidates.push(`${backupDir}/${SNAPSHOT_FILE_NAME}`);
    }
    for (let i = 0; i < candidates.length; i++) {
      try {
        if (fileIo.accessSync(candidates[i])) {
          return candidates[i];
        }
      } catch (err) {
        // Try next candidate path
      }
    }
    return '';
  }

  private async performBackup(): Promise<void> {
    this.stageName = 'PomodoroBackup';
    this.progressPercent = 10;

    const storage = new StorageService();
    storage.reloadFromDisk(this.context);

    const settings = storage.loadSettings();
    const categories = storage.loadCategories();
    const tasks = storage.loadTasks();
    const records = storage.loadRecords();
    this.progressPercent = 45;

    // Build clean, demo-free portable JSON snapshot for Phone Clone & Cloud Backup
    const archive = buildCleanBackupArchive(settings, categories, tasks, records, storage.getCurrentAppVersion());
    const snapshotDir = this.getPrimarySnapshotDir();
    this.ensureDirectory(snapshotDir);
    this.writeSnapshotText(this.getPrimarySnapshotPath(), JSON.stringify(archive));
    this.progressPercent = 80;

    // Record backup timestamp & flush Preferences so el2/preferences is fully up-to-date
    storage.saveCloudBackupAt(this.formatNowLabel());
    await storage.flushNow();
    this.progressPercent = 100;

    hilog.info(
      DOMAIN,
      TAG,
      `onBackup completed: ${archive.categories ? archive.categories.length : 0} categories, ${archive.tasks.length} tasks, ${archive.records.length} records`
    );
  }

  private syncRestoredHistorySnapshots(storage: StorageService): void {
    const targetHistoryDir = `${this.getPrimarySnapshotDir()}/history`;
    this.ensureDirectory(targetHistoryDir);

    const backupDir = this.context.backupDir;
    if (backupDir && backupDir.length > 0) {
      const candidateHistoryDirs: string[] = [
        `${backupDir}/restore/data/storage/el2/base/haps/entry/files/${SNAPSHOT_DIR_NAME}/history`,
        `${backupDir}/restore/${SNAPSHOT_DIR_NAME}/history`,
        `${backupDir}/history`
      ];
      for (let i = 0; i < candidateHistoryDirs.length; i++) {
        const srcDir = candidateHistoryDirs[i];
        try {
          if (fileIo.accessSync(srcDir)) {
            const entries: string[] = fileIo.listFileSync(srcDir);
            for (let j = 0; j < entries.length; j++) {
              const name = entries[j];
              if (!name.endsWith('.json')) {
                continue;
              }
              const destFile = `${targetHistoryDir}/${name}`;
              if (!fileIo.accessSync(destFile)) {
                const raw = this.readSnapshotText(`${srcDir}/${name}`);
                if (raw.length > 0) {
                  this.writeSnapshotText(destFile, raw);
                }
              }
            }
          }
        } catch (err) {
          hilog.debug(DOMAIN, TAG, `sync history dir skipped for ${srcDir}: ${JSON.stringify(err)}`);
        }
      }
    }

    // Prune any orphaned snapshot index entries whose JSON file is missing on disk
    const existingIndex: SnapshotEntryMeta[] = storage.loadSnapshotIndex();
    if (existingIndex.length > 0) {
      const validIndex: SnapshotEntryMeta[] = [];
      for (let i = 0; i < existingIndex.length; i++) {
        const meta = existingIndex[i];
        try {
          if (fileIo.accessSync(`${targetHistoryDir}/${meta.fileName}`)) {
            validIndex.push(meta);
          }
        } catch (err) {
          // Drop missing entry
        }
      }
      if (validIndex.length !== existingIndex.length) {
        storage.saveSnapshotIndex(validIndex);
      }
    }
  }

  private async performRestore(bundleVersion: BundleVersion): Promise<void> {
    this.stageName = 'PomodoroRestore';
    this.progressPercent = 10;
    hilog.info(DOMAIN, TAG, `onRestore start from bundle version ${bundleVersion.name} (${bundleVersion.code})`);

    // Drop in-memory Preferences cache so OS-restored el2/preferences files are loaded fresh
    const storage = new StorageService();
    storage.reloadFromDisk(this.context);

    const localSettings = storage.loadSettings();
    const localCategories = storage.loadCategories();
    const localTasks = stripDemoTasks(storage.loadTasks());
    const localRecords = stripDemoRecords(storage.loadRecords());
    this.progressPercent = 40;

    const snapshotPath = this.resolveRestoredSnapshotPath();
    if (snapshotPath.length > 0) {
      const rawText = this.readSnapshotText(snapshotPath);
      if (rawText.length > 0) {
        try {
          const parsed = JSON.parse(rawText) as Partial<BackupArchive>;
          const sanitized = sanitizeRestoredBackupArchive(parsed, localSettings, localCategories);
          if (sanitized) {
            const merged = mergeRestoredBackupData(localCategories, localTasks, localRecords, sanitized);
            const normalizedSettings = storage.normalizeSettings(merged.settings);
            storage.saveSettings(normalizedSettings);
            storage.saveCategories(merged.categories);
            storage.saveTasks(merged.tasks);
            storage.saveRecords(merged.records);
            hilog.info(
              DOMAIN,
              TAG,
              `Restored from snapshot: ${merged.categories.length} categories, ${merged.tasks.length} tasks, ${merged.records.length} records`
            );
          }
        } catch (parseErr) {
          hilog.warn(DOMAIN, TAG, `Snapshot parse skipped, falling back to restored preferences: ${JSON.stringify(parseErr)}`);
        }
      }
    } else {
      // Fallback: system restored Preferences directly — still normalize & strip demo data
      storage.saveSettings(localSettings);
      storage.saveCategories(localCategories);
      storage.saveTasks(localTasks);
      storage.saveRecords(localRecords);
    }
    this.progressPercent = 80;

    // Sync primary dual-write mirror & version tracking after OS restore
    const finalSettings = storage.loadSettings();
    const finalCategories = storage.loadCategories();
    const finalTasks = stripDemoTasks(storage.loadTasks());
    const finalRecords = stripDemoRecords(storage.loadRecords());
    const appVer = storage.getCurrentAppVersion();
    const nowLabel = this.formatNowLabel();
    storage.writePrimaryMirror(finalSettings, finalCategories, finalTasks, finalRecords, true);
    storage.saveVersionTracking(CURRENT_DATA_SCHEMA_VERSION, appVer.versionCode, appVer.versionName, nowLabel);

    // Sync rolling local snapshot history files & prune missing index entries
    this.syncRestoredHistorySnapshots(storage);

    // Sanitize device-specific state: clear old phone's desktop widget formIds & active timer timestamps
    storage.clearFormIds();
    storage.clearTimerState();
    storage.markDemoSeeded();
    storage.saveCloudRestoreAt(nowLabel);
    await storage.flushNow();
    this.progressPercent = 100;
    hilog.info(DOMAIN, TAG, 'onRestore completed successfully');
  }

  onBackup(): void {
    this.performBackup().catch((err: Error) => {
      hilog.error(DOMAIN, TAG, `onBackup failed: ${err.message}`);
    });
  }

  async onBackupEx(backupInfo: string): Promise<string> {
    hilog.info(DOMAIN, TAG, `onBackupEx invoked, info length=${backupInfo ? backupInfo.length : 0}`);
    try {
      await this.performBackup();
      return this.buildResultJson('0', '');
    } catch (err) {
      const msg = err instanceof Error ? err.message : JSON.stringify(err);
      hilog.error(DOMAIN, TAG, `onBackupEx failed: ${msg}`);
      return this.buildResultJson('13500099', msg);
    }
  }

  onRestore(bundleVersion: BundleVersion): void {
    this.performRestore(bundleVersion).catch((err: Error) => {
      hilog.error(DOMAIN, TAG, `onRestore failed: ${err.message}`);
    });
  }

  async onRestoreEx(bundleVersion: BundleVersion, restoreInfo: string): Promise<string> {
    hilog.info(DOMAIN, TAG, `onRestoreEx invoked, info length=${restoreInfo ? restoreInfo.length : 0}`);
    try {
      await this.performRestore(bundleVersion);
      return this.buildResultJson('0', '');
    } catch (err) {
      const msg = err instanceof Error ? err.message : JSON.stringify(err);
      hilog.error(DOMAIN, TAG, `onRestoreEx failed: ${msg}`);
      return this.buildResultJson('13500099', msg);
    }
  }

  onProcess(): string {
    const payload: BackupProgressPayload = {
      progressInfo: [
        {
          name: this.stageName,
          processed: this.progressPercent,
          total: 100,
          isPercentage: true
        }
      ]
    };
    return JSON.stringify(payload);
  }
}
