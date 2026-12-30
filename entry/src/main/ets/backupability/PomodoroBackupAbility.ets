import { BackupExtensionAbility, BundleVersion, fileIo } from '@kit.CoreFileKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  CURRENT_DATA_SCHEMA_VERSION,
  formatDateKey,
  formatTimeHM,
  LegacyBackupShape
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
  unlinkFileSafe,
  writeFileAtomically
} from '../utils/SafeFileUtils';

const DOMAIN = 0x0001;
const TAG = 'PomodoroBackupAbility';
const SNAPSHOT_DIR_NAME = 'backup_snapshot';
const SNAPSHOT_FILE_NAME = 'pomodoro_cloud_snapshot.json';
const MIRROR_FILE_NAME = 'pomodoro_primary_mirror.json';

interface BackupErrorInfo {
  type: string;
  errorCode: number;
  errorInfo: string;
}

export default class PomodoroBackupAbility extends BackupExtensionAbility {
  private buildResultJson(errorCode: number, errorInfo: string): string {
    const payload: BackupErrorInfo = {
      type: 'ErrorInfo',
      errorCode: errorCode,
      errorInfo: errorInfo
    };
    return JSON.stringify(payload);
  }

  private resolveErrorCode(bizErr: BusinessError): number {
    if (bizErr && typeof bizErr.code === 'number' && bizErr.code !== 0) {
      return bizErr.code;
    }
    return 13500099;
  }

  private resolveErrorMessage(bizErr: BusinessError, fallback: string): string {
    if (bizErr && typeof bizErr.message === 'string' && bizErr.message.length > 0) {
      return bizErr.message;
    }
    return fallback;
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

  private cleanupTempFiles(): void {
    unlinkFileSafe(`${this.getPrimarySnapshotPath()}.tmp`);
    unlinkFileSafe(`${this.getPrimarySnapshotDir()}/${MIRROR_FILE_NAME}.tmp`);
  }

  private resolveRestoredSnapshotPath(): string {
    const candidates: string[] = [
      this.getPrimarySnapshotPath(),
      `${this.getPrimarySnapshotDir()}/${MIRROR_FILE_NAME}`
    ];
    const backupDir = this.context.backupDir;
    if (backupDir && backupDir.length > 0) {
      candidates.push(`${backupDir}/restore/data/storage/el2/base/haps/entry/files/${SNAPSHOT_DIR_NAME}/${SNAPSHOT_FILE_NAME}`);
      candidates.push(`${backupDir}/restore/data/storage/el2/base/haps/entry/files/${SNAPSHOT_DIR_NAME}/${MIRROR_FILE_NAME}`);
      candidates.push(`${backupDir}/restore/${SNAPSHOT_DIR_NAME}/${SNAPSHOT_FILE_NAME}`);
      candidates.push(`${backupDir}/restore/${SNAPSHOT_DIR_NAME}/${MIRROR_FILE_NAME}`);
      candidates.push(`${backupDir}/${SNAPSHOT_FILE_NAME}`);
      candidates.push(`${backupDir}/${MIRROR_FILE_NAME}`);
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
    const storage = new StorageService();
    storage.reloadFromDisk(this.context);

    const settings = storage.loadSettings();
    const tags = storage.loadTags();
    const records = storage.loadRecords();

    const archive = buildCleanBackupArchive(settings, tags, records, storage.getCurrentAppVersion());
    ensureDirectorySafe(this.getPrimarySnapshotDir());
    writeFileAtomically(this.getPrimarySnapshotPath(), JSON.stringify(archive));

    storage.saveCloudBackupAt(this.formatNowLabel());
    hilog.info(DOMAIN, TAG, `Backup snapshot written: ${archive.tags.length} tags, ${archive.records.length} records`);
    return storage;
  }

  private async performBackup(): Promise<void> {
    try {
      const storage = this.performBackupSync();
      await storage.flushNow();
    } finally {
      this.cleanupTempFiles();
    }
  }

  private performRestoreSync(bundleVersion: BundleVersion): StorageService {
    hilog.info(DOMAIN, TAG, `onRestore from version ${bundleVersion.name} (${bundleVersion.code})`);

    const storage = new StorageService();
    storage.reloadFromDisk(this.context);

    const localSettings = storage.loadSettings();
    const localTags = storage.loadTags();
    const localRecords = storage.loadRecords();

    const snapshotPath = this.resolveRestoredSnapshotPath();
    if (snapshotPath.length > 0) {
      const rawText = readFileUtf8Safe(snapshotPath);
      if (rawText.length > 0) {
        try {
          const parsed = JSON.parse(rawText) as LegacyBackupShape;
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
    try {
      const storage = this.performRestoreSync(bundleVersion);
      await storage.flushNow();
    } finally {
      this.cleanupTempFiles();
    }
  }

  onBackup(): void {
    try {
      const storage = this.performBackupSync();
      storage.flushNow().catch(() => {});
    } catch (err) {
      hilog.error(DOMAIN, TAG, `onBackup failed: ${JSON.stringify(err)}`);
    } finally {
      this.cleanupTempFiles();
    }
  }

  async onBackupEx(_backupInfo: string): Promise<string> {
    try {
      await this.performBackup();
      return this.buildResultJson(0, '');
    } catch (err) {
      const bizErr = err as BusinessError;
      const code = this.resolveErrorCode(bizErr);
      const message = this.resolveErrorMessage(bizErr, 'backup error');
      hilog.error(DOMAIN, TAG, `onBackupEx failed: ${code} ${message}`);
      return this.buildResultJson(code, message);
    }
  }

  onRestore(bundleVersion: BundleVersion): void {
    try {
      const storage = this.performRestoreSync(bundleVersion);
      storage.flushNow().catch(() => {});
    } catch (err) {
      hilog.error(DOMAIN, TAG, `onRestore failed: ${JSON.stringify(err)}`);
    } finally {
      this.cleanupTempFiles();
    }
  }

  async onRestoreEx(bundleVersion: BundleVersion, _restoreInfo: string): Promise<string> {
    try {
      await this.performRestore(bundleVersion);
      return this.buildResultJson(0, '');
    } catch (err) {
      const bizErr = err as BusinessError;
      const code = this.resolveErrorCode(bizErr);
      const message = this.resolveErrorMessage(bizErr, 'restore error');
      hilog.error(DOMAIN, TAG, `onRestoreEx failed: ${code} ${message}`);
      return this.buildResultJson(code, message);
    }
  }
}
