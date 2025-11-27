import { SafeArea, SafeAreaImmersionUtil } from '@oh_safe_area/SafeArea'

@Entry
@Component
struct Index {
  aboutToAppear(): void {
    SafeAreaImmersionUtil.enterImmersion(this.getUIContext())
  }

  build() {
    RelativeContainer() {
      SafeArea() {
        Text('hello')
          .textAlign(TextAlign.Center)
          .backgroundColor(Color.Blue)
          .width('100%')
          .height('100%')
      }
    }
    .backgroundColor(Color.Yellow)
    .width('100%')
    .height('100%')
  }
}