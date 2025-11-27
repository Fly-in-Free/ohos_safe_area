import { AbilityConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { SafeAreaLogAdapter, SafeAreaLogger } from '@oh_safe_area/SafeArea';

class SafeAreaLogAdapterImpl implements SafeAreaLogAdapter {
  log(level: number, message: string): void {
    hilog.info(0x000A, 'SafeArea', '%{public}s', message)
  }
}

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    SafeAreaLogger.adapter = new SafeAreaLogAdapterImpl()
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.loadContent('pages/Index');
  }
}