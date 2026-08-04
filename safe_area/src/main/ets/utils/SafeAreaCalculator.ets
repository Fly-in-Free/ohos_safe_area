/**
 * SafeArea 避让计算纯函数（无 UI 依赖，V1/V2 组件共用，可单元测试）
 *
 * 算法：将组件自身区域（窗口坐标系，vp）与各类型避让矩形（窗口坐标系，vp）求交，
 * 交叠落在组件哪条边，就为该边生成对应 padding。
 *
 * 方向归属说明：避让矩形 topRect/bottomRect/leftRect/rightRect 的方向由窗口对角线
 * 划分决定（横屏时状态栏可能落入 leftRect/rightRect），因此不能按 Rect 名字硬编码
 * 方向，而是对每个矩形统一求交后按"交叠位置"归属。
 */
import { window } from '@kit.ArkUI';
import {
  AvoidAreaSnapshot,
  AvoidRect,
  AvoidRectSet,
  SafeAreaInsets,
} from '../components/SafeArea.types';

/** 组件自身区域（窗口坐标系，vp） */
export interface SelfArea {
  x: number;
  y: number;
  width: number;
  height: number;
}

/** 从 onAreaChange 回调的 Area 中提取组件区域（globalPosition 为窗口坐标系，vp） */
function toSelfArea(area: Area): SelfArea {
  return {
    x: toVpNumber(area.globalPosition.x),
    y: toVpNumber(area.globalPosition.y),
    width: toVpNumber(area.width),
    height: toVpNumber(area.height),
  };
}

/** 附加 padding 值转 number（仅支持 number 或 'xxvp'/'xx' 形式的字符串） */
function toNumber(value: Length | undefined): number {
  if (value === undefined || value === null) {
    return 0;
  }
  if (typeof value === 'number') {
    return value;
  }
  if (typeof value === 'string') {
    const parsed = parseFloat(value);
    return Number.isNaN(parsed) ? 0 : parsed;
  }
  return 0;
}

/** onAreaChange 回调中位置/尺寸实际为 number（vp），此处做统一转换兜底 */
function toVpNumber(value: Length | undefined): number {
  const num = Number(value);
  return Number.isNaN(num) ? 0 : num;
}

/** 矩形与组件在水平方向的重叠宽度 */
function overlapW(self: SelfArea, rect: AvoidRect): number {
  return Math.max(0, Math.min(self.x + self.width, rect.left + rect.width) - Math.max(self.x, rect.left));
}

/** 矩形与组件在垂直方向的重叠高度 */
function overlapH(self: SelfArea, rect: AvoidRect): number {
  return Math.max(0, Math.min(self.y + self.height, rect.top + rect.height) - Math.max(self.y, rect.top));
}

export class SafeAreaCalculator {
  /**
   * 计算 SafeArea 组件四边 padding（vp）
   *
   * @param snapshot 避让区快照（来自 SafeAreaInitUtil.getSnapshot/subscribe）
   * @param types 参与计算的避让类型（组件配置）
   * @param area 组件自身区域（onAreaChange 回调的 newValue）
   * @param extraPadding 在避让 padding 之上叠加的附加 padding
   */
  static computePadding(snapshot: AvoidAreaSnapshot, types: window.AvoidAreaType[],
    area: Area, extraPadding: Padding): Padding {
    const self = toSelfArea(area);
    let top = 0;
    let bottom = 0;
    let left = 0;
    let right = 0;

    for (const type of types) {
      let rectSet: AvoidRectSet | undefined = undefined;
      switch (type) {
        case window.AvoidAreaType.TYPE_SYSTEM:
          rectSet = snapshot.system;
          break;
        case window.AvoidAreaType.TYPE_CUTOUT:
          rectSet = snapshot.cutout;
          break;
        case window.AvoidAreaType.TYPE_KEYBOARD:
          rectSet = snapshot.keyboard;
          break;
        case window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR:
          rectSet = snapshot.navigationIndicator;
          break;
        default:
          break;
      }
      if (!rectSet) {
        continue;
      }
      const insets = SafeAreaCalculator.computeInsetsForRectSet(rectSet, self);
      top = Math.max(top, insets.top);
      bottom = Math.max(bottom, insets.bottom);
      left = Math.max(left, insets.left);
      right = Math.max(right, insets.right);
    }

    // 叠加附加 padding，并 clamp 到组件自身尺寸，避免内容区被挤出组件
    top = Math.min(top + toNumber(extraPadding.top), self.height);
    bottom = Math.min(bottom + toNumber(extraPadding.bottom), self.height);
    left = Math.min(left + toNumber(extraPadding.left), self.width);
    right = Math.min(right + toNumber(extraPadding.right), self.width);

    return { top, bottom, left, right };
  }

  /** 单类型四向矩形与组件区域求交（对每个矩形按交叠位置归属四边） */
  static computeInsetsForRectSet(rectSet: AvoidRectSet, self: SelfArea): SafeAreaInsets {
    return {
      top: SafeAreaCalculator.computeTopInset(self, rectSet.topRect),
      bottom: SafeAreaCalculator.computeBottomInset(self, rectSet.bottomRect),
      left: SafeAreaCalculator.computeLeftInset(self, rectSet.leftRect),
      right: SafeAreaCalculator.computeRightInset(self, rectSet.rightRect),
    };
  }

  /** 顶部 padding：矩形覆盖组件上部时，取矩形下缘到组件顶部的距离 */
  static computeTopInset(self: SelfArea, rect: AvoidRect): number {
    if (overlapW(self, rect) <= 0 || overlapH(self, rect) <= 0) {
      return 0;
    }
    return Math.min(rect.top + rect.height, self.y + self.height) - self.y;
  }

  /** 底部 padding：矩形覆盖组件下部时，取组件底部到矩形上缘的距离 */
  static computeBottomInset(self: SelfArea, rect: AvoidRect): number {
    if (overlapW(self, rect) <= 0 || overlapH(self, rect) <= 0) {
      return 0;
    }
    return self.y + self.height - Math.max(rect.top, self.y);
  }

  /** 左侧 padding：矩形覆盖组件左侧时，取矩形右缘到组件左边的距离 */
  static computeLeftInset(self: SelfArea, rect: AvoidRect): number {
    if (overlapW(self, rect) <= 0 || overlapH(self, rect) <= 0) {
      return 0;
    }
    return Math.min(rect.left + rect.width, self.x + self.width) - self.x;
  }

  /** 右侧 padding：矩形覆盖组件右侧时，取组件右边到矩形左缘的距离 */
  static computeRightInset(self: SelfArea, rect: AvoidRect): number {
    if (overlapW(self, rect) <= 0 || overlapH(self, rect) <= 0) {
      return 0;
    }
    return self.x + self.width - Math.max(rect.left, self.x);
  }
}
