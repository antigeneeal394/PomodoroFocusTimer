import { common } from '@kit.AbilityKit';
import { fileIo, picker } from '@kit.CoreFileKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import BuildProfile from 'BuildProfile';
import {
  BackupArchive,
  CURRENT_DATA_SCHEMA_VERSION,
  FocusRecord,
  FocusTag,
  getTodayDateKey,
  LegacyBackupShape,
  TimerSettings
} from '../model/PomodoroModels';
import { readFdUtf8Safe } from '../utils/SafeFileUtils';

const DOMAIN = 0x0001;
const TAG = 'BackupService';

export interface BackupOpResult {
  success: boolean;
  message: string;
  archive?: LegacyBackupShape;
}

export class BackupService {
  async exportJsonBackup(
    context: common.UIAbilityContext | null,
    settings: TimerSettings,
    tags: FocusTag[],
    records: FocusRecord[]
  ): Promise<BackupOpResult> {
    if (!context) {
      return { success: false, message: '当前预览环境不支持文件选择器导出' };
    }
    if (!canIUse('SystemCapability.FileManagement.UserFileService')) {
      return { success: false, message: '当前设备不支持系统文件选择器' };
    }
    try {
      const docPicker = new picker.DocumentViewPicker(context);
      const saveOptions = new picker.DocumentSaveOptions();
      saveOptions.newFileNames = [`focus_garden_backup_${getTodayDateKey()}.json`];
      saveOptions.fileSuffixChoices = ['.json'];
      const uris: Array<string> = await docPicker.save(saveOptions);
      if (!uris || uris.length === 0) {
        return { success: false, message: '已取消导出' };
      }

      const payload: BackupArchive = {
        version: 3,
        schemaVersion: CURRENT_DATA_SCHEMA_VERSION,
        appVersionCode: BuildProfile.VERSION_CODE,
        appVersionName: BuildProfile.VERSION_NAME,
        exportedAt: new Date().toISOString(),
        settings: settings,
        tags: tags,
        records: records
      };
      let file: fileIo.File | null = null;
      try {
        file = fileIo.openSync(uris[0], fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC);
        fileIo.writeSync(file.fd, JSON.stringify(payload, null, 2));
      } finally {
        if (file) {
          try {
            fileIo.closeSync(file.fd);
          } catch (closeErr) {
            // Ignore
          }
        }
      }
      return { success: true, message: `已导出完整备份（${records.length} 条时光记录）` };
    } catch (err) {
      hilog.warn(DOMAIN, TAG, `exportJsonBackup failed: ${JSON.stringify(err)}`);
      return { success: false, message: '导出失败，请在真机环境下重试' };
    }
  }

  async importJsonBackup(context: common.UIAbilityContext | null): Promise<BackupOpResult> {
    if (!context) {
      return { success: false, message: '当前预览环境不支持文件选择器导入' };
    }
    if (!canIUse('SystemCapability.FileManagement.UserFileService')) {
      return { success: false, message: '当前设备不支持系统文件选择器' };
    }
    try {
      const docPicker = new picker.DocumentViewPicker(context);
      const selectOptions = new picker.DocumentSelectOptions();
      selectOptions.maxSelectNumber = 1;
      selectOptions.fileSuffixFilters = ['.json'];
      const uris: Array<string> = await docPicker.select(selectOptions);
      if (!uris || uris.length === 0) {
        return { success: false, message: '已取消导入' };
      }

      let file: fileIo.File | null = null;
      let decodedText = '';
      try {
        file = fileIo.openSync(uris[0], fileIo.OpenMode.READ_ONLY);
        decodedText = readFdUtf8Safe(file.fd);
      } finally {
        if (file) {
          try {
            fileIo.closeSync(file.fd);
          } catch (closeErr) {
            // Ignore
          }
        }
      }

      if (!decodedText || decodedText.trim().length === 0) {
        return { success: false, message: '所选备份文件为空或不可读' };
      }
      const parsed = JSON.parse(decodedText) as LegacyBackupShape;
      if (!Array.isArray(parsed.records) || !parsed.settings) {
        return { success: false, message: '所选文件不是有效的专注备份文件' };
      }
      const archive: LegacyBackupShape = {
        version: typeof parsed.version === 'number' ? parsed.version : 1,
        schemaVersion: parsed.schemaVersion,
        exportedAt: typeof parsed.exportedAt === 'string' ? parsed.exportedAt : '',
        settings: parsed.settings,
        tags: Array.isArray(parsed.tags) ? parsed.tags : undefined,
        categories: Array.isArray(parsed.categories) ? parsed.categories : undefined,
        records: parsed.records
      };
      return {
        success: true,
        message: `已恢复 ${parsed.records.length} 条专注记录`,
        archive: archive
      };
    } catch (err) {
      hilog.warn(DOMAIN, TAG, `importJsonBackup failed: ${JSON.stringify(err)}`);
      if (err instanceof Error && err.message.startsWith('FILE_TOO_LARGE:')) {
        return { success: false, message: '备份文件超过 16MB 安全上限' };
      }
      return { success: false, message: '导入失败，请确认备份文件格式正确' };
    }
  }
}
