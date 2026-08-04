/**
 * SafeAreaV2：通用安全区避让组件（状态管理 V2）
 *
 * 与 SafeArea（V1）行为完全一致，仅状态管理装饰器不同（@Local/@Param），
 * 用法：
 * ```
 * SafeAreaV2() {
 *   // 需要避让系统区域（状态栏/导航条/挖孔）的内容
 * }
 * SafeAreaV2({ types: [AvoidAreaType.TYPE_SYSTEM] }) {
 *   // ...
 * }
 * ```
 *
 * 收敛性：顶部/左侧避让任何布局下收敛；底部/右侧避让请保证区块贴底/贴右布局。
 *
 * 数据流：SafeAreaInitUtil 统一监听系统避让区 → 快照（vp）→ 本组件 @Local 保存；
 * 自身位置由 onAreaChange 提供，两者求交得出四边 padding。
 */
import { window } from '@kit.ArkUI';
import { AvoidAreaSnapshot, DEFAULT_AVOID_TYPES } from './SafeArea.types';
import { SafeAreaCalculator } from '../utils/SafeAreaCalculator';
import { SafeAreaInitUtil } from '../utils/SafeAreaInitUtil';

@ComponentV2
export struct SafeAreaV2 {
  /** 参与避让计算的系统区域类型（默认 SYSTEM + NAVIGATION_INDICATOR + CUTOUT） */
  @Param types: window.AvoidAreaType[] = DEFAULT_AVOID_TYPES;
  /** 在计算出的避让 padding 之上叠加的附加 padding */
  @Param extraPadding: Padding = {};

  /** 避让区快照（vp，来自 SafeAreaInitUtil） */
  @Local snapshot: AvoidAreaSnapshot = {};
  /** 组件自身区域（窗口坐标系 vp，来自 onAreaChange） */
  @Local selfArea: Area = {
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
