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
  activeTaskTitle: string;
  todayPomodoros: number;
  todayMinutes: number;
  accentHex: string;
  updatedAt: string;
}

export default class EntryFormAbility extends FormExtensionAbility {
  private buildCardModel(formId: string, dimension: number): CardBindingModel {
    const storage = new StorageService();
    storage.init(this.context);
    const payload: WidgetPayload = storage.loadWidgetPayload();
    return {
      formId: formId,
      dimension: dimension,
      phase: payload.phase,
      phaseLabel: payload.phaseLabel,
      timeText: payload.timeText,
      progressPercent: payload.progressPercent,
      isRunning: payload.isRunning,
      activeTaskTitle: payload.activeTaskTitle,
      todayPomodoros: payload.todayPomodoros,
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

    hilog.info(DOMAIN, TAG, `onAddForm formId=${formId}, dim=${dimension}`);
    if (formId.length > 0) {
      const storage = new StorageService();
      storage.init(this.context);
      storage.addFormId(formId);
    }

    const model = this.buildCardModel(formId, dimension);
    return formBindingData.createFormBindingData(model);
  }

  onUpdateForm(formId: string): void {
    hilog.info(DOMAIN, TAG, `onUpdateForm formId=${formId}`);
    const storage = new StorageService();
    storage.init(this.context);
    const payload = storage.loadWidgetPayload();
    const binding = formBindingData.createFormBindingData(payload);
    formProvider.updateForm(formId, binding).catch((err: BusinessError) => {
      hilog.warn(DOMAIN, TAG, `onUpdateForm failed: ${err.code} ${err.message}`);
    });
  }

  onFormEvent(formId: string, message: string): void {
    hilog.info(DOMAIN, TAG, `onFormEvent formId=${formId}, msg=${message}`);
    this.onUpdateForm(formId);
  }

  onRemoveForm(formId: string): void {
    hilog.info(DOMAIN, TAG, `onRemoveForm formId=${formId}`);
    const storage = new StorageService();
    storage.init(this.context);
    storage.removeFormId(formId);
  }

  onAcquireFormState(_want: Want): formInfo.FormState {
    return formInfo.FormState.READY;
  }
}
