import { formBindingData, FormExtensionAbility, formInfo, formProvider } from '@kit.FormKit';
import { Want } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { StorageService } from '../services/StorageService';
import { WidgetPayload } from '../model/PomodoroModels';

const DOMAIN = 0x0001;
const TAG = 'EntryFormAbility';

interface CardBindingModel {
  formId: string;
  dimension: number;
  phase: string;
  phaseLabel: string;
  timeText: string;
  progressPercent: number;
  isRunning: boolean;
  activeTagLabel: string;
  todayGrownCount: number;
  todayMinutes: number;
  accentHex: string;
  updatedAt: string;
}

export default class EntryFormAbility extends FormExtensionAbility {
  private buildCardModel(formId: string, dimension: number, storage: StorageService): CardBindingModel {
    const payload: WidgetPayload = storage.loadWidgetPayload();
    return {
      formId: formId,
      dimension: dimension,
      phase: payload.phase,
      phaseLabel: payload.phaseLabel,
      timeText: payload.timeText,
      progressPercent: payload.progressPercent,
      isRunning: payload.isRunning,
      activeTagLabel: payload.activeTagLabel,
      todayGrownCount: payload.todayGrownCount,
      todayMinutes: payload.todayMinutes,
      accentHex: payload.accentHex,
      updatedAt: payload.updatedAt
    };
  }

  onAddForm(want: Want): formBindingData.FormBindingData {
    let formId = '';
    let dimension = 2;
    if (want && want.parameters) {
      const idVal = want.parameters[formInfo.FormParam.IDENTITY_KEY];
      if (typeof idVal === 'string') {
        formId = idVal;
      }
      const dimVal = want.parameters[formInfo.FormParam.DIMENSION_KEY];
      if (typeof dimVal === 'number') {
        dimension = dimVal;
      }
    }

    const storage = new StorageService();
    storage.reloadFromDisk(this.context);
    if (formId.length > 0) {
      storage.addFormId(formId);
      storage.flushNow();
    }

    const model = this.buildCardModel(formId, dimension, storage);
    return formBindingData.createFormBindingData(model);
  }

  onUpdateForm(formId: string): void {
    if (!canIUse('SystemCapability.Ability.Form')) {
      return;
    }
    const storage = new StorageService();
    storage.reloadFromDisk(this.context);
    const payload = storage.loadWidgetPayload();
    const binding = formBindingData.createFormBindingData(payload);
    formProvider.updateForm(formId, binding).catch((err: BusinessError) => {
      hilog.warn(DOMAIN, TAG, `onUpdateForm failed: ${err.code} ${err.message}`);
      if (err.code === 16501001) {
        storage.removeFormId(formId);
        storage.flushNow();
      }
    });
  }

  onFormEvent(formId: string, _message: string): void {
    this.onUpdateForm(formId);
  }

  onRemoveForm(formId: string): void {
    const storage = new StorageService();
    storage.reloadFromDisk(this.context);
    storage.removeFormId(formId);
    storage.flushNow();
  }

  onAcquireFormState(_want: Want): formInfo.FormState {
    return formInfo.FormState.READY;
  }
}
