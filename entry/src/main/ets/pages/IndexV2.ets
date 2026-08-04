/**
 * SafeAreaV2（状态管理 V2）验证页面：
 * 与 Index.ets 布局一致，验证 V2 组件（@Local/@Param/@BuilderParam）行为。
 */
import { SafeAreaV2, SafeAreaInitUtil } from '@feather/safe_area';

@Entry
@ComponentV2
struct IndexV2 {
  build() {
    Column() {
      // 顶部区块：自动产生 padding.top = 状态栏高度
      SafeAreaV2() {
        Column() {
          Text('TOP · padding.top 自动避让状态栏 (V2)')
            .fontSize(16)
            .fontColor(Color.White)
        }
        .width('100%')
        .height(80)
        .justifyContent(FlexAlign.Center)
        .backgroundColor('#2786d9')
      }

      // 中部区域：外层撑满剩余可用空间，内部 SafeAreaV2 不与避让区相交（padding = 0）
      Column() {
        SafeAreaV2() {
          Column({ space: 8 }) {
            Text('CENTER · 不与避让区相交，padding = 0 (V2)')
              .fontSize(16)
              .fontColor(Color.White)
            Text(`isInitialized: ${SafeAreaInitUtil.isInitialized()}`)
              .fontSize(12)
              .fontColor('#d0d0d0')
          }
          .width('100%')
          .height('100%')
          .justifyContent(FlexAlign.Center)
          .backgroundColor('#0a7a5a')
        }
      }
      .layoutWeight(1)
      .width('100%')
      .justifyContent(FlexAlign.Center)

      // 底部区块：自动产生 padding.bottom = 导航条高度
      SafeAreaV2() {
        Column() {
          Text('BOTTOM · padding.bottom 自动避让导航条 (V2)')
            .fontSize(16)
            .fontColor(Color.White)
        }
        .width('100%')
        .height(80)
        .justifyContent(FlexAlign.Center)
        .backgroundColor('#96dffa')
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#fff2cf')
  }
}
