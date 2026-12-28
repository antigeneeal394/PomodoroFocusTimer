import { BackupExtensionAbility, BundleVersion, fileIo } from '@kit.CoreFileKit';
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
  sanitizeRestoredBackupArchive
} from '../model/PomodoroAnalytics';
import { StorageService } from '../services/StorageService';
import {
  ensureDirectorySafe,
  readFileUtf8Safe,
  writeFileAtomically
} from '../utils/SafeFileUtils';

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

  private resolveRestoredSnapshotPath(): string {
    const mirrorFile = 'pomodoro_primary_mirror.json';
    const candidates: string[] = [
      this.getPrimarySnapshotPath(),
      `${this.getPrimarySnapshotDir()}/${mirrorFile}`
    ];
    const backupDir = this.context.backupDir;
    if (backupDir && backupDir.length > 0) {
      candidates.push(`${backupDir}/restore/data/storage/el2/base/haps/entry/files/${SNAPSHOT_DIR_NAME}/${SNAPSHOT_FILE_NAME}`);
      candidates.push(`${backupDir}/restore/data/storage/el2/base/haps/entry/files/${SNAPSHOT_DIR_NAME}/${mirrorFile}`);
      candidates.push(`${backupDir}/restore/${SNAPSHOT_DIR_NAME}/${SNAPSHOT_FILE_NAME}`);
      candidates.push(`${backupDir}/restore/${SNAPSHOT_DIR_NAME}/${mirrorFile}`);
      candidates.push(`${backupDir}/${SNAPSHOT_FILE_NAME}`);
      candidates.push(`${backupDir}/${mirrorFile}`);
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

  private performBackupSync(): StorageService {
    this.stageName = 'PomodoroBackup';
    this.progressPercent = 10;

    const storage = new StorageService();
    storage.reloadFromDisk(this.context);

    const settings = storage.loadSettings();
    const categories = storage.loadCategories();
    const tasks = storage.loadTasks();
    const records = storage.loadRecords();
    const thoughts = storage.loadThoughts();
    this.progressPercent = 45;

    // Build portable JSON snapshot for Phone Clone & Cloud Backup synchronously so even sync onBackup() completes before return
    const archive = buildCleanBackupArchive(settings, categories, tasks, records, storage.getCurrentAppVersion(), thoughts);
    const snapshotDir = this.getPrimarySnapshotDir();
    ensureDirectorySafe(snapshotDir);
    writeFileAtomically(this.getPrimarySnapshotPath(), JSON.stringify(archive));
    this.progressPercent = 85;

    storage.saveCloudBackupAt(this.formatNowLabel());
    hilog.info(
      DOMAIN,
      TAG,
      `Backup snapshot written: ${archive.categories ? archive.categories.length : 0} categories, ${archive.tasks.length} tasks, ${archive.records.length} records`
    );
    return storage;
  }

  private async performBackup(): Promise<void> {
    const storage = this.performBackupSync();
    await storage.flushNow();
    this.progressPercent = 100;
  }

  private syncRestoredHistorySnapshots(storage: StorageService): void {
    const targetHistoryDir = `${this.getPrimarySnapshotDir()}/history`;
    ensureDirectorySafe(targetHistoryDir);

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
                const raw = readFileUtf8Safe(`${srcDir}/${name}`);
                if (raw.length > 0) {
                  writeFileAtomically(destFile, raw);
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

  private performRestoreSync(bundleVersion: BundleVersion): StorageService {
    this.stageName = 'PomodoroRestore';
    this.progressPercent = 10;
    hilog.info(DOMAIN, TAG, `onRestore start from bundle version ${bundleVersion.name} (${bundleVersion.code})`);

    // Drop in-memory Preferences cache so OS-restored el2/preferences files are loaded fresh
    const storage = new StorageService();
    storage.reloadFromDisk(this.context);

    const localSettings = storage.loadSettings();
    const localCategories = storage.loadCategories();
    const localTasks = storage.loadTasks();
    const localRecords = storage.loadRecords();
    const localThoughts = storage.loadThoughts();
    this.progressPercent = 40;

    const snapshotPath = this.resolveRestoredSnapshotPath();
    if (snapshotPath.length > 0) {
      const rawText = readFileUtf8Safe(snapshotPath);
      if (rawText.length > 0) {
        try {
          const parsed = JSON.parse(rawText) as Partial<BackupArchive>;
          const sanitized = sanitizeRestoredBackupArchive(parsed, localSettings, localCategories);
          if (sanitized) {
            const merged = mergeRestoredBackupData(localCategories, localTasks, localRecords, sanitized, localThoughts);
            const normalizedSettings = storage.normalizeSettings(merged.settings);
            storage.saveSettings(normalizedSettings);
            storage.saveCategories(merged.categories);
            storage.saveTasks(merged.tasks);
            storage.saveRecords(merged.records);
            storage.saveThoughts(merged.thoughts);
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
      // Fallback: system restored Preferences directly — normalize and persist
      storage.saveSettings(localSettings);
      storage.saveCategories(localCategories);
      storage.saveTasks(localTasks);
      storage.saveRecords(localRecords);
      storage.saveThoughts(localThoughts);
    }
    this.progressPercent = 80;

    // Sync primary dual-write mirror & version tracking after OS restore
    const finalSettings = storage.loadSettings();
    const finalCategories = storage.loadCategories();
    const finalTasks = storage.loadTasks();
    const finalRecords = storage.loadRecords();
    const finalThoughts = storage.loadThoughts();
    const appVer = storage.getCurrentAppVersion();
    const nowLabel = this.formatNowLabel();
    storage.writePrimaryMirror(finalSettings, finalCategories, finalTasks, finalRecords, true, finalThoughts);
    storage.saveVersionTracking(CURRENT_DATA_SCHEMA_VERSION, appVer.versionCode, appVer.versionName, nowLabel);

    // Sync rolling local snapshot history files & prune missing index entries
    this.syncRestoredHistorySnapshots(storage);

    // Sanitize device-specific state: clear old phone's desktop widget formIds & active timer timestamps
    storage.clearFormIds();
    storage.clearTimerState();
    storage.saveCloudRestoreAt(nowLabel);
    return storage;
  }

  private async performRestore(bundleVersion: BundleVersion): Promise<void> {
    const storage = this.performRestoreSync(bundleVersion);
    await storage.flushNow();
    this.progressPercent = 100;
    hilog.info(DOMAIN, TAG, 'onRestore completed successfully');
  }

  onBackup(): void {
    try {
      const storage = this.performBackupSync();
      this.progressPercent = 100;
      storage.flushNow().catch((err: Error) => {
        hilog.warn(DOMAIN, TAG, `onBackup flush failed: ${err.message}`);
      });
    } catch (err) {
      const msg = err instanceof Error ? err.message : JSON.stringify(err);
      hilog.error(DOMAIN, TAG, `onBackup failed: ${msg}`);
    }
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
    try {
      const storage = this.performRestoreSync(bundleVersion);
      this.progressPercent = 100;
      storage.flushNow().catch((err: Error) => {
        hilog.warn(DOMAIN, TAG, `onRestore flush failed: ${err.message}`);
      });
    } catch (err) {
      const msg = err instanceof Error ? err.message : JSON.stringify(err);
      hilog.error(DOMAIN, TAG, `onRestore failed: ${msg}`);
    }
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
