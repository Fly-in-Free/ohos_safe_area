import { display, window } from '@kit.ArkUI'
import { BusinessError, deviceInfo } from '@kit.BasicServicesKit'
import { SafeAreaLogger } from '../adapter/SafeAreaLogAdapter'
import { SafeAreaImmersionUtil } from '../util/SafeAreaImmersionUtil'

@Component
export struct SafeArea {
  @BuilderParam contentBuilder: () => void = this.doNothingBuilder
  @State private contentPadding: Padding | undefined = undefined
  private display: display.Display | undefined = undefined
  private window: window.Window | undefined = undefined

  // 通过 @BuilderParam 接受外部传递尾随闭包来构造 UI
  @Builder
  doNothingBuilder() {
  }

  aboutToAppear(): void {
    try {
      // 初始化获取 window 和 display
      const uiContext = this.getUIContext()
      this.window = SafeAreaImmersionUtil.getWindowFromUIContext(uiContext)
      const windowProps = this.window?.getWindowProperties()
      if (!windowProps) {
        SafeAreaLogger.error('aboutToAppear, unable to get window props')
        return
      }
      const displayId = windowProps.displayId
      if (displayId) {
        SafeAreaLogger.debug(`aboutToAppear, window: ${this.window}, display id: ${displayId}`)
        this.display = display.getDisplayByIdSync(displayId)
      } else {
        SafeAreaLogger.warn(`aboutToAppear, unable to get display id from window: ${this.window}`)
        this.display = display.getDefaultDisplaySync()
      }
      SafeAreaLogger.info(`aboutToAppear out: ${this.window}, ${this.display}`)
    } catch (e) {
      SafeAreaLogger.businessError('aboutToAppear, init env error', e as BusinessError)
    }
  }

  build() {
    // 由于 @BuilderParam 无法直接修改通用属性，因此要在外部套一层组件，作为使通用属性生效的目标，这里用一个 Stack
    Stack() {
      // 调用 @BuilderParam 默认会创建一个包裹组件，占满可用空间
      this.contentBuilder()
    }
    .onSizeChange(() => {
      // 被 layout 时，计算安全区域
      this.calcSafeArea()
    })
    .padding(this.contentPadding)
    .width('100%')
    .height('100%')
  }

  private calcSafeArea(): void {
    try {
      const win = this.window
      if (!win) {
        return
      }

      const uiContext = this.getUIContext()

      if (canIUse('SystemCapability.Window.SessionManager')) {

        const windowStatusType = win.getWindowStatus()

        if (windowStatusType == window.WindowStatusType.FLOATING) {
          /**
           * 自由多窗和智慧多窗沉浸式适配
           * https://developer.huawei.com/consumer/cn/doc/architecture-guides/common-v1_26-ts_c92-0000002452538889
           *
           * 虽然智慧多窗有自己的文档，但是实测这个文档在 pad 上是生效不了的，智慧多窗的小窗口也要使用 decor 高度作为避让区
           * https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/multi-window-controlbar-adapt
           */
          const sdkInt = deviceInfo.sdkApiVersion
          SafeAreaLogger.debug(`calcSafeArea: floating, sdk: ${sdkInt}`)
          if (sdkInt < 18 || !win.getWindowDecorVisible() /* @since 18 */) {
            const decorHeight = win.getWindowDecorHeight()
            SafeAreaLogger.info(`calcSafeArea: apply floating decor padding, ${decorHeight}`)
            this.contentPadding = {
              left: 0,
              top: decorHeight,
              right: 0,
              bottom: 0
            }
            return
          }
        }

      }

      // 获取系统避让区
      const systemAvoidAreas = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM)
      // 获取底部导航栏避让区
      const navAvoidAreas = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR)
      SafeAreaLogger.debug(`calcSafeArea: sys: ${JSON.stringify(systemAvoidAreas)}, nav: ${JSON.stringify(navAvoidAreas)}`)

      this.contentPadding = {
        left: 0,
        top: uiContext.px2vp(systemAvoidAreas.topRect.height),
        right: 0,
        bottom: uiContext.px2vp(navAvoidAreas.bottomRect.height)
      }
    } catch (e) {
      SafeAreaLogger.businessError('calculateSafeAreaAndUpdate error', e as BusinessError)
    }
  }
}