/**
 * SafeArea（V1）验证页面：
 * - 顶部区块贴顶，padding.top 自动避让状态栏
 * - 中部区块（外层撑满剩余空间）不与避让区相交，padding = 0
 * - 底部区块贴底，padding.bottom 自动避让导航条
 * 旋转设备 / 隐藏系统栏可观察避让区变化驱动的自动刷新。
 */
import { SafeArea, SafeAreaInitUtil } from '@feather/safe_area';

@Entry
@Component
struct Index {
  build() {
    Column() {
      // 顶部区块：位于窗口顶部（y=0），自动产生 padding.top = 状态栏高度，
      // 内容在 Stack 内容区内被整体下推，完整显示在状态栏之下
      SafeArea() {
        Column() {
          Text('TOP · padding.top 自动避让状态栏')
            .fontSize(16)
            .fontColor(Color.White)
        }
        .width('100%')
        .height(80)
        .justifyContent(FlexAlign.Center)
        .backgroundColor('#2786d9')
      }

      // 中部区域：外层撑满剩余可用空间，内部 SafeArea 不与避让区相交（padding = 0）
      Column() {
        SafeArea() {
          Column({ space: 8 }) {
            Text('CENTER · 不与避让区相交，padding = 0')
              .fontSize(16)
              .fontColor(Color.White)
            Text(`isInitialized: ${SafeAreaInitUtil.isInitialized()}`)
              .fontSize(12)
              .fontColor('#d0d0d0')
            Text('旋转设备 / 隐藏系统栏可观察避让区变化')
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

      // 底部区块：位于窗口底部，自动产生 padding.bottom = 导航条高度
      SafeArea() {
        Column() {
          Text('BOTTOM · padding.bottom 自动避让导航条')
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
