import { formBindingData, formProvider } from '@kit.FormKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { WidgetPayload } from '../model/PomodoroModels';
import { StorageService } from './StorageService';

const DOMAIN = 0x0001;
const TAG = 'FormSyncService';

export class FormSyncService {
  private storage: StorageService;

  constructor(storage: StorageService) {
    this.storage = storage;
  }

  async pushToAllWidgets(payload: WidgetPayload): Promise<number> {
    this.storage.saveWidgetPayload(payload);
    const formIds = this.storage.loadFormIds();
    if (formIds.length === 0) {
      return 0;
    }
    if (!canIUse('SystemCapability.Ability.Form')) {
      return 0;
    }

    const binding = formBindingData.createFormBindingData(payload);
    let updatedCount = 0;

    for (let i = 0; i < formIds.length; i++) {
      const formId = formIds[i];
      try {
        await formProvider.updateForm(formId, binding);
        updatedCount += 1;
      } catch (err) {
        const bizErr = err as BusinessError;
        hilog.warn(DOMAIN, TAG, `updateForm ${formId} failed: ${bizErr.code} ${bizErr.message}`);
        // Remove invalid/deleted form ID if system reports form does not exist (16501001)
        if (bizErr.code === 16501001) {
          this.storage.removeFormId(formId);
        }
      }
    }
    return updatedCount;
  }

  getActiveWidgetCount(): number {
    return this.storage.loadFormIds().length;
  }
}
