import { window } from '@kit.ArkUI'
import { BusinessError } from '@kit.BasicServicesKit'
import { SafeAreaLogger } from '../adapter/SafeAreaLogAdapter'

export class SafeAreaImmersionUtil {
  public static getWindowFromUIContext(uiContext: UIContext): window.Window | undefined {
    try {
      const windowName = uiContext.getWindowName()
      if (windowName) {
        return window.findWindow(windowName)
      }
    } catch (e) {
      SafeAreaLogger.businessError(`unable to find window`, e as BusinessError)
    }
    return undefined
  }

  public static enterImmersion(uiContext: UIContext): void {
    const win = SafeAreaImmersionUtil.getWindowFromUIContext(uiContext)
    if (win) {
      win.setWindowLayoutFullScreen(true)
      if (canIUse('SystemCapability.Window.SessionManager')) {
        win.setWindowDecorVisible(false)
      }
    }
  }
}