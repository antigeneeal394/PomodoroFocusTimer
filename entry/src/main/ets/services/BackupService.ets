import { common } from '@kit.AbilityKit';
import { fileIo, picker } from '@kit.CoreFileKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  BackupArchive,
  CategoryMeta,
  CURRENT_DATA_SCHEMA_VERSION,
  FocusRecord,
  FocusTask,
  getTodayDateKey,
  TimerSettings
} from '../model/PomodoroModels';
import BuildProfile from 'BuildProfile';
import { buildRecordsCsv } from '../model/PomodoroAnalytics';

const DOMAIN = 0x0001;
const TAG = 'BackupService';

export interface BackupOpResult {
  success: boolean;
  message: string;
  archive?: BackupArchive;
}

export class BackupService {
  async exportJsonBackup(
    context: common.UIAbilityContext | null,
    settings: TimerSettings,
    categories: CategoryMeta[],
    tasks: FocusTask[],
    records: FocusRecord[]
  ): Promise<BackupOpResult> {
    if (!context) {
      return { success: false, message: '当前预览环境不支持文件选择器导出' };
    }
    try {
      const docPicker = new picker.DocumentViewPicker(context);
      const saveOptions = new picker.DocumentSaveOptions();
      saveOptions.newFileNames = [`pomodoro_backup_${getTodayDateKey()}.json`];
      const uris: Array<string> = await docPicker.save(saveOptions);
      if (!uris || uris.length === 0) {
        return { success: false, message: '已取消导出' };
      }

      const payload: BackupArchive = {
        version: 2,
        schemaVersion: CURRENT_DATA_SCHEMA_VERSION,
        appVersionCode: BuildProfile.VERSION_CODE,
        appVersionName: BuildProfile.VERSION_NAME,
        exportedAt: new Date().toISOString(),
        settings: settings,
        categories: categories,
        tasks: tasks,
        records: records
      };
      const file = fileIo.openSync(uris[0], fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC);
      fileIo.writeSync(file.fd, JSON.stringify(payload, null, 2));
      fileIo.closeSync(file.fd);
      return { success: true, message: `已导出完整备份（${tasks.length} 任务 · ${records.length} 条记录）` };
    } catch (err) {
      hilog.warn(DOMAIN, TAG, `exportJsonBackup failed: ${JSON.stringify(err)}`);
      return { success: false, message: '导出失败，请在真机文件管理器环境下重试' };
    }
  }

  async importJsonBackup(context: common.UIAbilityContext | null): Promise<BackupOpResult> {
    if (!context) {
      return { success: false, message: '当前预览环境不支持文件选择器导入' };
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

      const file = fileIo.openSync(uris[0], fileIo.OpenMode.READ_ONLY);
      const stat = fileIo.statSync(file.fd);
      const buf = new ArrayBuffer(Math.max(1, stat.size));
      const bytesRead = fileIo.readSync(file.fd, buf);
      fileIo.closeSync(file.fd);

      const bytes = new Uint8Array(buf, 0, bytesRead);
      let rawText = '';
      for (let i = 0; i < bytes.length; i++) {
        rawText += String.fromCharCode(bytes[i]);
      }
      // Decode UTF-8 safely via decodeURIComponent(escape) fallback-free chunking
      const decodedText = this.decodeUtf8(bytes);
      const parsed = JSON.parse(decodedText || rawText) as Partial<BackupArchive>;
      if (!Array.isArray(parsed.tasks) || !Array.isArray(parsed.records) || !parsed.settings) {
        return { success: false, message: '所选文件不是有效的番茄专注备份文件' };
      }
      const archive: BackupArchive = {
        version: typeof parsed.version === 'number' ? parsed.version : 1,
        exportedAt: typeof parsed.exportedAt === 'string' ? parsed.exportedAt : '',
        settings: parsed.settings,
        categories: Array.isArray(parsed.categories) ? parsed.categories : undefined,
        tasks: parsed.tasks,
        records: parsed.records
      };
      return {
        success: true,
        message: `已恢复 ${archive.tasks.length} 项任务与 ${archive.records.length} 条记录`,
        archive: archive
      };
    } catch (err) {
      hilog.warn(DOMAIN, TAG, `importJsonBackup failed: ${JSON.stringify(err)}`);
      return { success: false, message: '导入失败，请确认备份文件格式正确' };
    }
  }

  async exportCsvRecords(
    context: common.UIAbilityContext | null,
    records: FocusRecord[],
    categories: CategoryMeta[]
  ): Promise<BackupOpResult> {
    if (!context) {
      return { success: false, message: '当前预览环境不支持文件选择器导出' };
    }
    try {
      const docPicker = new picker.DocumentViewPicker(context);
      const saveOptions = new picker.DocumentSaveOptions();
      saveOptions.newFileNames = [`pomodoro_records_${getTodayDateKey()}.csv`];
      const uris: Array<string> = await docPicker.save(saveOptions);
      if (!uris || uris.length === 0) {
        return { success: false, message: '已取消导出' };
      }

      const csvText = buildRecordsCsv(records, categories);
      const file = fileIo.openSync(uris[0], fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC);
      fileIo.writeSync(file.fd, csvText);
      fileIo.closeSync(file.fd);
      return { success: true, message: `已导出 ${records.length} 条专注记录为 CSV 表格` };
    } catch (err) {
      hilog.warn(DOMAIN, TAG, `exportCsvRecords failed: ${JSON.stringify(err)}`);
      return { success: false, message: '导出 CSV 失败，请在真机环境下重试' };
    }
  }

  private decodeUtf8(bytes: Uint8Array): string {
    let out = '';
    let i = 0;
    while (i < bytes.length) {
      const c = bytes[i++];
      if (c < 0x80) {
        out += String.fromCharCode(c);
      } else if (c < 0xE0 && i < bytes.length) {
        const c2 = bytes[i++];
        out += String.fromCharCode(((c & 0x1F) << 6) | (c2 & 0x3F));
      } else if (c < 0xF0 && i + 1 < bytes.length) {
        const c2 = bytes[i++];
        const c3 = bytes[i++];
        out += String.fromCharCode(((c & 0x0F) << 12) | ((c2 & 0x3F) << 6) | (c3 & 0x3F));
      } else if (i + 2 < bytes.length) {
        const c2 = bytes[i++];
        const c3 = bytes[i++];
        const c4 = bytes[i++];
        const cp = (((c & 0x07) << 18) | ((c2 & 0x3F) << 12) | ((c3 & 0x3F) << 6) | (c4 & 0x3F)) - 0x10000;
        out += String.fromCharCode(0xD800 + (cp >> 10), 0xDC00 + (cp & 0x3FF));
      }
    }
    return out;
  }
}
