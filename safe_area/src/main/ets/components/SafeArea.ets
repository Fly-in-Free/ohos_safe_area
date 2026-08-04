/**
 * SafeArea：通用安全区避让组件（状态管理 V1）
 *
 * 用法（尾随闭包）：
 * ```
 * SafeArea() {
 *   // 需要避让系统区域（状态栏/导航条/挖孔）的内容
 * }
 * // 可选配置：
 * SafeArea({ types: [AvoidAreaType.TYPE_SYSTEM], extraPadding: { top: 10 } }) {
 *   // ...
 * }
 * ```
 *
 * 行为：
 * - 内部为 Stack（宽度 100%、高度随内容自适应），包裹尾随闭包内容；
 * - 通过 onAreaChange 监听自身在窗口中的位置，与 SafeAreaInitUtil 分发的
 *   系统避让区快照（vp）求交，自动计算四边 padding，使内容避开与自身重叠的
 *   系统区域；不重叠时为 0（支持在页面任意位置使用）；
 * - 组件不依赖宿主初始化时序：未 init 时退化为普通容器（padding 全 0）。
 *
 * 收敛性说明：
 * - 顶部/左侧避让只依赖组件位置，任何布局下收敛；
 * - 底部/右侧避让依赖组件尺寸，请保证对应区块贴底/贴右布局（如
 *   Column justifyContent: SpaceBetween / FlexAlign.End），否则避让值可能
 *   随自身高度增长而放大。
 *
 * 限制：
 * - 仅响应布局位置变化（onAreaChange 不响应滚动/offset/translate 等绘制位移），
 *   请勿在滚动容器内使用；
 * - 尾随闭包场景不支持通用属性，组件宽度恒为父容器 100%；
 * - 背景延伸到避让区由内容自行 expandSafeArea 实现，本组件只负责布局避让。
 */
import { window } from '@kit.ArkUI';
import { AvoidAreaSnapshot, DEFAULT_AVOID_TYPES } from './SafeArea.types';
import { SafeAreaCalculator } from '../utils/SafeAreaCalculator';
import { SafeAreaInitUtil } from '../utils/SafeAreaInitUtil';

@Component
export struct SafeArea {
  /** 参与避让计算的系统区域类型（默认 SYSTEM + NAVIGATION_INDICATOR + CUTOUT） */
  types: window.AvoidAreaType[] = DEFAULT_AVOID_TYPES;
  /** 在计算出的避让 padding 之上叠加的附加 padding */
  extraPadding: Padding = {};

  /** 避让区快照（vp，来自 SafeAreaInitUtil） */
  @State snapshot: AvoidAreaSnapshot = {};
  /** 组件自身区域（窗口坐标系 vp，来自 onAreaChange） */
  @State selfArea: Area = {
    position: { x: 0, y: 0 },
    globalPosition: { x: 0, y: 0 },
    width: 0,
    height: 0,
  };

  private subId: number = -1;

  aboutToAppear(): void {
    // 先取初值（首帧即有正确避让值），再订阅变化
    this.snapshot = SafeAreaInitUtil.getSnapshot();
    this.subId = SafeAreaInitUtil.subscribe((snapshot: AvoidAreaSnapshot) => {
      this.snapshot = snapshot;
    });
  }

  aboutToDisappear(): void {
    SafeAreaInitUtil.unsubscribe(this.subId);
  }

  @Builder
  private placeholderBuilder() {
  }

  @BuilderParam content: () => void = this.placeholderBuilder;

  private computePadding(): Padding {
    return SafeAreaCalculator.computePadding(this.snapshot, this.types, this.selfArea, this.extraPadding);
  }

  build() {
    Stack() {
      this.content()
    }
    .width('100%')
    .padding(this.computePadding())
    .onAreaChange((_: Area, newValue: Area) => {
      this.selfArea = newValue;
    })
  }
}
