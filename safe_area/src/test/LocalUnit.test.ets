import { describe, it, expect } from '@ohos/hypium';
import { window } from '@kit.ArkUI';
import { SafeAreaCalculator, SelfArea } from '../main/ets/utils/SafeAreaCalculator';
import { AvoidAreaSnapshot, AvoidRect, AvoidRectSet } from '../main/ets/components/SafeArea.types';

/** 构造 onAreaChange 的 Area（globalPosition 即窗口坐标，vp） */
function makeArea(x: number, y: number, width: number, height: number): Area {
  return {
    position: { x, y },
    globalPosition: { x, y },
    width,
    height,
  };
}

function makeSelf(x: number, y: number, width: number, height: number): SelfArea {
  return { x, y, width, height };
}

function makeRect(left: number, top: number, width: number, height: number): AvoidRect {
  return { left, top, width, height };
}

/** 竖屏手机模拟：窗口 360×800，状态栏 47vp 高，导航条 47vp 高 */
const WINDOW_W = 360;
const WINDOW_H = 800;
const STATUS_BAR_H = 47;
const NAV_BAR_H = 47;

function topStatusBarRect(): AvoidRect {
  return makeRect(0, 0, WINDOW_W, STATUS_BAR_H);
}

function bottomNavBarRect(): AvoidRect {
  return makeRect(0, WINDOW_H - NAV_BAR_H, WINDOW_W, NAV_BAR_H);
}

function makeRectSet(topRect?: AvoidRect, bottomRect?: AvoidRect,
  leftRect?: AvoidRect, rightRect?: AvoidRect): AvoidRectSet {
  const zero = makeRect(0, 0, 0, 0);
  return {
    topRect: topRect ?? zero,
    bottomRect: bottomRect ?? zero,
    leftRect: leftRect ?? zero,
    rightRect: rightRect ?? zero,
  };
}

export default function localUnitTest() {
  describe('SafeAreaCalculator.computeTopInset', () => {
    it('topOverlap: 组件贴顶被状态栏覆盖，padding.top = 状态栏高', 0, () => {
      const self = makeSelf(0, 0, WINDOW_W, 80);
      expect(SafeAreaCalculator.computeTopInset(self, topStatusBarRect())).assertEqual(STATUS_BAR_H);
    });
    it('noOverlap: 组件在状态栏下方，padding.top = 0', 0, () => {
      const self = makeSelf(0, 100, WINDOW_W, 80);
      expect(SafeAreaCalculator.computeTopInset(self, topStatusBarRect())).assertEqual(0);
    });
    it('fullyContained: 组件完全在状态栏内，padding.top = 组件高度', 0, () => {
      const self = makeSelf(0, 0, WINDOW_W, 30);
      expect(SafeAreaCalculator.computeTopInset(self, topStatusBarRect())).assertEqual(30);
    });
    it('horizontalNoOverlap: 横屏组件在右侧，状态栏在左侧(leftRect)，padding.top = 0', 0, () => {
      // 状态栏矩形水平方向与组件无交集（模拟矩形落在 leftRect 时的水平错位）
      const self = makeSelf(400, 0, 300, 800);
      expect(SafeAreaCalculator.computeTopInset(self, makeRect(0, 0, 100, 800))).assertEqual(0);
    });
    it('rectBelow: 矩形在组件下方，padding.top = 0', 0, () => {
      const self = makeSelf(0, 100, WINDOW_W, 80);
      expect(SafeAreaCalculator.computeTopInset(self, bottomNavBarRect())).assertEqual(0);
    });
  });

  describe('SafeAreaCalculator.computeBottomInset', () => {
    it('bottomOverlap: 组件贴底被导航条覆盖，padding.bottom = 导航条高', 0, () => {
      const self = makeSelf(0, WINDOW_H - 80, WINDOW_W, 80);
      expect(SafeAreaCalculator.computeBottomInset(self, bottomNavBarRect())).assertEqual(NAV_BAR_H);
    });
    it('noOverlap: 组件在导航条上方，padding.bottom = 0', 0, () => {
      const self = makeSelf(0, 400, WINDOW_W, 80);
      expect(SafeAreaCalculator.computeBottomInset(self, bottomNavBarRect())).assertEqual(0);
    });
    it('rectAbove: 矩形在组件上方，padding.bottom = 0', 0, () => {
      const self = makeSelf(0, 400, WINDOW_W, 80);
      expect(SafeAreaCalculator.computeBottomInset(self, topStatusBarRect())).assertEqual(0);
    });
    it('fullyContained: 组件完全在导航条内，padding.bottom = 组件高度', 0, () => {
      const self = makeSelf(0, WINDOW_H - 30, WINDOW_W, 30);
      expect(SafeAreaCalculator.computeBottomInset(self, bottomNavBarRect())).assertEqual(30);
    });
  });

  describe('SafeAreaCalculator.computeLeftInset / computeRightInset', () => {
    it('leftOverlap: 横屏状态栏在左侧，组件贴左时 padding.left = 状态栏宽', 0, () => {
      const self = makeSelf(0, 0, 300, WINDOW_H);
      expect(SafeAreaCalculator.computeLeftInset(self, makeRect(0, 0, 100, WINDOW_H))).assertEqual(100);
    });
    it('leftNoOverlap: 组件在右侧不与左避让区相交，padding.left = 0', 0, () => {
      const self = makeSelf(400, 0, 300, WINDOW_H);
      expect(SafeAreaCalculator.computeLeftInset(self, makeRect(0, 0, 100, WINDOW_H))).assertEqual(0);
    });
    it('rightOverlap: 导航条在右侧（横屏），组件贴右时 padding.right = 导航条宽', 0, () => {
      // 组件与窗口等宽（右缘对齐窗口右缘），右侧导航条矩形也到窗口右缘
      const self = makeSelf(0, 0, WINDOW_W, WINDOW_H);
      const rightRect = makeRect(WINDOW_W - 100, 0, 100, WINDOW_H);
      expect(SafeAreaCalculator.computeRightInset(self, rightRect)).assertEqual(100);
    });
    it('rightNoOverlap: 组件在左侧不与右避让区相交，padding.right = 0', 0, () => {
      const self = makeSelf(0, 0, 100, WINDOW_H);
      const rightRect = makeRect(WINDOW_W - 100, 0, 100, WINDOW_H);
      expect(SafeAreaCalculator.computeRightInset(self, rightRect)).assertEqual(0);
    });
  });

  describe('SafeAreaCalculator.computeInsetsForRectSet', () => {
    it('landscape: 状态栏落入 leftRect（横屏），顶部组件得到 padding.left 而非 padding.top', 0, () => {
      const rectSet = makeRectSet(undefined, undefined, makeRect(0, 0, 100, WINDOW_H));
      const self = makeSelf(0, 0, 300, WINDOW_H);
      const insets = SafeAreaCalculator.computeInsetsForRectSet(rectSet, self);
      expect(insets.left).assertEqual(100);
      expect(insets.top).assertEqual(0);
      expect(insets.bottom).assertEqual(0);
      expect(insets.right).assertEqual(0);
    });
    it('portrait: 状态栏 topRect + 导航条 bottomRect 同时生效', 0, () => {
      const rectSet = makeRectSet(topStatusBarRect(), bottomNavBarRect());
      // 组件同时触及顶部状态栏与底部导航条（大区块）
      const self = makeSelf(0, 0, WINDOW_W, WINDOW_H);
      const insets = SafeAreaCalculator.computeInsetsForRectSet(rectSet, self);
      expect(insets.top).assertEqual(STATUS_BAR_H);
      expect(insets.bottom).assertEqual(NAV_BAR_H);
    });
  });

  describe('SafeAreaCalculator.computePadding', () => {
    const snapshot: AvoidAreaSnapshot = {
      system: makeRectSet(topStatusBarRect()),
      navigationIndicator: makeRectSet(undefined, bottomNavBarRect()),
    };

    it('topBlock: 顶部区块只避让状态栏', 0, () => {
      const area = makeArea(0, 0, WINDOW_W, 80);
      const padding = SafeAreaCalculator.computePadding(snapshot,
        [window.AvoidAreaType.TYPE_SYSTEM, window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR], area, {});
      expect(padding.top).assertEqual(STATUS_BAR_H);
      expect(padding.bottom).assertEqual(0);
    });
    it('bottomBlock: 底部区块只避让导航条', 0, () => {
      const area = makeArea(0, WINDOW_H - 80, WINDOW_W, 80);
      const padding = SafeAreaCalculator.computePadding(snapshot,
        [window.AvoidAreaType.TYPE_SYSTEM, window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR], area, {});
      expect(padding.top).assertEqual(0);
      expect(padding.bottom).assertEqual(NAV_BAR_H);
    });
    it('centerBlock: 中部区块不与避让区相交，padding 全 0', 0, () => {
      const area = makeArea(0, 200, WINDOW_W, 200);
      const padding = SafeAreaCalculator.computePadding(snapshot,
        [window.AvoidAreaType.TYPE_SYSTEM, window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR], area, {});
      expect(padding.top).assertEqual(0);
      expect(padding.bottom).assertEqual(0);
      expect(padding.left).assertEqual(0);
      expect(padding.right).assertEqual(0);
    });
    it('typesFilter: 快照中无对应类型数据时跳过', 0, () => {
      const area = makeArea(0, 0, WINDOW_W, 80);
      const padding = SafeAreaCalculator.computePadding(snapshot,
        [window.AvoidAreaType.TYPE_KEYBOARD], area, {});
      expect(padding.top).assertEqual(0);
    });
    it('extraPadding: 在避让值之上叠加附加 padding', 0, () => {
      const area = makeArea(0, 0, WINDOW_W, 80);
      const padding = SafeAreaCalculator.computePadding(snapshot,
        [window.AvoidAreaType.TYPE_SYSTEM], area, { top: 10 });
      expect(padding.top).assertEqual(STATUS_BAR_H + 10);
    });
    it('clamp: padding 不超过组件尺寸', 0, () => {
      const area = makeArea(0, 0, WINDOW_W, 30);
      const padding = SafeAreaCalculator.computePadding(snapshot,
        [window.AvoidAreaType.TYPE_SYSTEM], area, {});
      expect(padding.top).assertEqual(30);
    });
    it('emptySnapshot: 未初始化时 padding 全 0（降级为普通容器）', 0, () => {
      const area = makeArea(0, 0, WINDOW_W, 80);
      const padding = SafeAreaCalculator.computePadding({}, [window.AvoidAreaType.TYPE_SYSTEM], area, {});
      expect(padding.top).assertEqual(0);
      expect(padding.bottom).assertEqual(0);
      expect(padding.left).assertEqual(0);
      expect(padding.right).assertEqual(0);
    });
  });
}
