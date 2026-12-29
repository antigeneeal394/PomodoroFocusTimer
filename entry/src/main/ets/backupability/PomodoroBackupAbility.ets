import { BackupExtensionAbility, BundleVersion, fileIo } from '@kit.CoreFileKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  BackupArchive,
  CURRENT_DATA_SCHEMA_VERSION,
  formatDateKey,
  formatTimeHM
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
        // Next candidate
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
    const tags = storage.loadTags();
    const records = storage.loadRecords();
    this.progressPercent = 50;

    const archive = buildCleanBackupArchive(settings, tags, records, storage.getCurrentAppVersion());
    ensureDirectorySafe(this.getPrimarySnapshotDir());
    writeFileAtomically(this.getPrimarySnapshotPath(), JSON.stringify(archive));
    this.progressPercent = 85;

    storage.saveCloudBackupAt(this.formatNowLabel());
    hilog.info(DOMAIN, TAG, `Backup snapshot written: ${archive.tags.length} tags, ${archive.records.length} records`);
    return storage;
  }

  private async performBackup(): Promise<void> {
    const storage = this.performBackupSync();
    await storage.flushNow();
    this.progressPercent = 100;
  }

  private performRestoreSync(bundleVersion: BundleVersion): StorageService {
    this.stageName = 'PomodoroRestore';
    this.progressPercent = 10;
    hilog.info(DOMAIN, TAG, `onRestore from version ${bundleVersion.name} (${bundleVersion.code})`);

    const storage = new StorageService();
    storage.reloadFromDisk(this.context);

    const localSettings = storage.loadSettings();
    const localTags = storage.loadTags();
    const localRecords = storage.loadRecords();
    this.progressPercent = 40;

    const snapshotPath = this.resolveRestoredSnapshotPath();
    if (snapshotPath.length > 0) {
      const rawText = readFileUtf8Safe(snapshotPath);
      if (rawText.length > 0) {
        try {
          const parsed = JSON.parse(rawText) as Partial<BackupArchive>;
          const sanitized = sanitizeRestoredBackupArchive(parsed, localSettings, localTags);
          if (sanitized) {
            const merged = mergeRestoredBackupData(localTags, localRecords, sanitized);
            const normalizedSettings = storage.normalizeSettings(merged.settings);
            storage.saveSettings(normalizedSettings);
            storage.saveTags(merged.tags);
            storage.saveRecords(merged.records);
          }
        } catch (parseErr) {
          hilog.warn(DOMAIN, TAG, `Snapshot parse skipped: ${JSON.stringify(parseErr)}`);
        }
      }
    } else {
      storage.saveSettings(localSettings);
      storage.saveTags(localTags);
      storage.saveRecords(localRecords);
    }
    this.progressPercent = 80;

    const finalSettings = storage.loadSettings();
    const finalTags = storage.loadTags();
    const finalRecords = storage.loadRecords();
    const appVer = storage.getCurrentAppVersion();
    const nowLabel = this.formatNowLabel();
    storage.writePrimaryMirror(finalSettings, finalTags, finalRecords, true);
    storage.saveVersionTracking(CURRENT_DATA_SCHEMA_VERSION, appVer.versionCode, appVer.versionName);

    storage.clearFormIds();
    storage.clearTimerState();
    storage.saveCloudRestoreAt(nowLabel);
    return storage;
  }

  private async performRestore(bundleVersion: BundleVersion): Promise<void> {
    const storage = this.performRestoreSync(bundleVersion);
    await storage.flushNow();
    this.progressPercent = 100;
  }

  onBackup(): void {
    try {
      const storage = this.performBackupSync();
      this.progressPercent = 100;
      storage.flushNow().catch(() => {});
    } catch (err) {
      hilog.error(DOMAIN, TAG, `onBackup failed: ${JSON.stringify(err)}`);
    }
  }

  async onBackupEx(_backupInfo: string): Promise<string> {
    try {
      await this.performBackup();
      return this.buildResultJson('0', '');
    } catch (err) {
      return this.buildResultJson('13500099', err instanceof Error ? err.message : 'backup error');
    }
  }

  onRestore(bundleVersion: BundleVersion): void {
    try {
      const storage = this.performRestoreSync(bundleVersion);
      this.progressPercent = 100;
      storage.flushNow().catch(() => {});
    } catch (err) {
      hilog.error(DOMAIN, TAG, `onRestore failed: ${JSON.stringify(err)}`);
    }
  }

  async onRestoreEx(bundleVersion: BundleVersion, _restoreInfo: string): Promise<string> {
    try {
      await this.performRestore(bundleVersion);
      return this.buildResultJson('0', '');
    } catch (err) {
      return this.buildResultJson('13500099', err instanceof Error ? err.message : 'restore error');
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
