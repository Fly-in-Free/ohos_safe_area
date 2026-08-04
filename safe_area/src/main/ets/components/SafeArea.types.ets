/**
 * SafeArea / SafeAreaV2 组件公共类型定义与常量
 *
 * 单位约定：所有对外暴露的避让数据均为 vp（与 onAreaChange 回调中 Area.globalPosition
 * 的坐标系/单位一致，可直接求交计算，无需转换）。
 */
import { window } from '@kit.ArkUI';

/**
 * 窗口坐标系下的矩形（单位 vp，窗口左上角为原点）
 * 与 window.Rect（px）结构一致，避免引入 API 23+ 的 RectInVP 类型。
 */
export interface AvoidRect {
  left: number;
  top: number;
  width: number;
  height: number;
}

/** 某一类型避让区的四个方向矩形（vp），方向由窗口对角线划分决定 */
export interface AvoidRectSet {
  leftRect: AvoidRect;
  topRect: AvoidRect;
  rightRect: AvoidRect;
  bottomRect: AvoidRect;
}

/**
 * 避让区快照：避让类型 → 四向矩形集合。
 * 不可变对象：更新时整体替换（组件侧整体赋值触发 @State/@Local 刷新）。
 */
export interface AvoidAreaSnapshot {
  system?: AvoidRectSet;
  cutout?: AvoidRectSet;
  keyboard?: AvoidRectSet;
  navigationIndicator?: AvoidRectSet;
}

/** 四边避让值（vp） */
export interface SafeAreaInsets {
  top: number;
  bottom: number;
  left: number;
  right: number;
}

/**
 * 避让类型枚举值 → 快照键映射
 * （ArkTS 不支持计算属性名/索引访问，用 switch 函数代替 Record）
 */
export function avoidTypeToKey(type: window.AvoidAreaType): keyof AvoidAreaSnapshot | undefined {
  switch (type) {
    case window.AvoidAreaType.TYPE_SYSTEM:
      return 'system';
    case window.AvoidAreaType.TYPE_CUTOUT:
      return 'cutout';
    case window.AvoidAreaType.TYPE_KEYBOARD:
      return 'keyboard';
    case window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR:
      return 'navigationIndicator';
    default:
      return undefined;
  }
}

/**
 * 默认监听的避让类型。
 * 不含 TYPE_KEYBOARD：页面级键盘避让由系统 KeyboardAvoidMode 机制管理，
 * 如确需由 SafeArea 计算键盘避让，需在 init 的 types 与组件的 types 两侧同时显式加入。
 */
export const DEFAULT_AVOID_TYPES: window.AvoidAreaType[] = [
  window.AvoidAreaType.TYPE_SYSTEM,
  window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR,
  window.AvoidAreaType.TYPE_CUTOUT,
];

/** AppStorage 兜底键集合（值单位 px，与官方 ImmersiveLayout 样例保持一致） */
export interface AppStorageKeys {
  topAvoidHeight: string;
  bottomAvoidHeight: string;
  leftAvoidWidth: string;
  rightAvoidWidth: string;
}

export const APP_STORAGE_KEYS: AppStorageKeys = {
  topAvoidHeight: 'topAvoidHeight',
  bottomAvoidHeight: 'bottomAvoidHeight',
  leftAvoidWidth: 'leftAvoidWidth',
  rightAvoidWidth: 'rightAvoidWidth',
};
