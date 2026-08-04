/**
 * SafeArea 初始化工具（单例）
 *
 * 职责：
 * 1. 由宿主在 Ability 的 onWindowStageCreate / loadContent 回调中调用 init()，
 *    统一获取主窗口并（可选）进入沉浸式布局；
 * 2. 全局只注册一次 on('avoidAreaChange') 监听，维护"避让区快照"（vp，不可变）；
 * 3. 向所有 SafeArea / SafeAreaV2 组件实例分发快照（观察者模式），
 *    避免每个组件分别监听系统避让区；
 * 4. （可选）将避让值写入 AppStorage（px，键名与官方 ImmersiveLayout 样例一致），
 *    供业务代码或其他组件读取。
 *
 * 限制（v1）：
 * - 单窗口假设：init 幂等，重复调用忽略并告警；多窗口场景需扩展为按窗口管理实例。
 * - 单位：快照统一为 vp（px→vp 转换在 init 内完成一次），与 onAreaChange 可直接求交。
 */
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import {
  APP_STORAGE_KEYS,
  AvoidAreaSnapshot,
  AvoidRect,
  AvoidRectSet,
  avoidTypeToKey,
  DEFAULT_AVOID_TYPES,
} from '../components/SafeArea.types';

const DOMAIN = 0x0000;
const TAG = 'SafeAreaInitUtil';

/** init 配置 */
export interface SafeAreaInitOptions {
  /**
   * 是否进入沉浸式布局（setWindowLayoutFullScreen(true)），默认 true。
   * 非沉浸式布局下避让区无意义；自由窗口等不支持场景调用失败仅告警不中断。
   */
  immersive?: boolean;
  /** 监听的避让类型，默认 [SYSTEM, NAVIGATION_INDICATOR, CUTOUT]（不含 KEYBOARD） */
  types?: window.AvoidAreaType[];
  /** 是否写入 AppStorage 兜底键（px，官方样例同款），默认 true */
  writeAppStorage?: boolean;
}

export class SafeAreaInitUtil {
  private static initialized: boolean = false;
  private static uiContext: UIContext | undefined;
  private static watchTypes: window.AvoidAreaType[] = DEFAULT_AVOID_TYPES;
  private static writeAppStorage: boolean = true;
  private static snapshot: AvoidAreaSnapshot = {};
  private static listeners: Map<number, (snapshot: AvoidAreaSnapshot) => void> = new Map();
  private static nextId: number = 1;

  /**
   * 初始化（幂等）。
   * 建议在 windowStage.loadContent 的回调中调用（await），此时主窗口已加载内容。
   * 时序保证：先 await 沉浸式布局生效，再读取避让区初始值（非沉浸式下避让区为 0）。
   */
  static async init(windowStage: window.WindowStage, options?: SafeAreaInitOptions): Promise<void> {
    if (SafeAreaInitUtil.initialized) {
      hilog.warn(DOMAIN, TAG, 'init already called, ignore duplicated init');
      return;
    }
    if (!windowStage) {
      hilog.error(DOMAIN, TAG, 'init failed: windowStage is null');
      return;
    }

    let win: window.Window;
    try {
      win = windowStage.getMainWindowSync();
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'init failed to get main window: %{public}s', JSON.stringify(err));
      return;
    }

    try {
      SafeAreaInitUtil.uiContext = win.getUIContext();
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'getUIContext failed, px2vp will be unavailable: %{public}s', JSON.stringify(err));
      SafeAreaInitUtil.uiContext = undefined;
    }
    SafeAreaInitUtil.watchTypes = options?.types ?? DEFAULT_AVOID_TYPES;
    SafeAreaInitUtil.writeAppStorage = options?.writeAppStorage ?? true;

    // 沉浸式布局：避让区数据生效的前提（失败仅告警，如自由窗口场景）。
    // 必须先等它生效，否则下面同步读取的避让区为 0。
    if (options?.immersive !== false) {
      try {
        await win.setWindowLayoutFullScreen(true);
      } catch (err) {
        hilog.warn(DOMAIN, TAG, 'setWindowLayoutFullScreen failed (ignored): %{public}s', JSON.stringify(err));
      }
    }

    // 主动读取各类型避让区初始值（同步 API，可能抛 BusinessError）
    for (const type of SafeAreaInitUtil.watchTypes) {
      try {
        const area = win.getWindowAvoidArea(type);
        SafeAreaInitUtil.applyArea(type, area);
      } catch (err) {
        hilog.warn(DOMAIN, TAG, 'getWindowAvoidArea(%{public}d) failed: %{public}s', type, JSON.stringify(err));
      }
    }

    // 全局只注册一次避让区变化监听
    win.on('avoidAreaChange', (options: window.AvoidAreaOptions) => {
      SafeAreaInitUtil.applyArea(options.type, options.area);
    });

    SafeAreaInitUtil.initialized = true;
    // 通知所有订阅者（可能先于 init 完成订阅）：确保拿到 init 后的最新快照
    SafeAreaInitUtil.listeners.forEach((listener: (s: AvoidAreaSnapshot) => void) => {
      listener(SafeAreaInitUtil.snapshot);
    });
    hilog.info(DOMAIN, TAG, 'init done, watchTypes: %{public}s', JSON.stringify(SafeAreaInitUtil.watchTypes));
  }

  /** 是否已初始化 */
  static isInitialized(): boolean {
    return SafeAreaInitUtil.initialized;
  }

  /** 获取当前避让区快照（浅拷贝，内部矩形视为只读） */
  static getSnapshot(): AvoidAreaSnapshot {
    const s = SafeAreaInitUtil.snapshot;
    return {
      system: s.system,
      cutout: s.cutout,
      keyboard: s.keyboard,
      navigationIndicator: s.navigationIndicator,
    };
  }

  /**
   * 订阅避让区变化（避让区变化时回调最新快照，快照为不可变对象）。
   * @returns 订阅 id，用于 unsubscribe
   */
  static subscribe(listener: (snapshot: AvoidAreaSnapshot) => void): number {
    if (!SafeAreaInitUtil.initialized) {
      hilog.warn(DOMAIN, TAG, 'subscribe before init(), call SafeAreaInitUtil.init() in Ability first');
    }
    const id = SafeAreaInitUtil.nextId++;
    SafeAreaInitUtil.listeners.set(id, listener);
    return id;
  }

  /** 取消订阅 */
  static unsubscribe(id: number): void {
    SafeAreaInitUtil.listeners.delete(id);
  }

  /** 避让区数据更新入口：不可变快照更新 + 通知订阅者 + 可选写 AppStorage */
  private static applyArea(type: window.AvoidAreaType, area: window.AvoidArea): void {
    const key = avoidTypeToKey(type);
    if (!key || !SafeAreaInitUtil.watchTypes.includes(type)) {
      return; // 未监听的类型（如默认不监听 KEYBOARD）忽略
    }
    const prev = SafeAreaInitUtil.snapshot;
    const rectSet = SafeAreaInitUtil.toRectSet(area);
    const next: AvoidAreaSnapshot = {
      system: prev.system,
      cutout: prev.cutout,
      keyboard: prev.keyboard,
      navigationIndicator: prev.navigationIndicator,
    };
    switch (key) {
      case 'system':
        next.system = rectSet;
        break;
      case 'cutout':
        next.cutout = rectSet;
        break;
      case 'keyboard':
        next.keyboard = rectSet;
        break;
      case 'navigationIndicator':
        next.navigationIndicator = rectSet;
        break;
      default:
        break;
    }
    SafeAreaInitUtil.snapshot = next;

    if (SafeAreaInitUtil.writeAppStorage) {
      SafeAreaInitUtil.writeStorage(type, area);
    }
    SafeAreaInitUtil.listeners.forEach((listener: (s: AvoidAreaSnapshot) => void) => {
      listener(next);
    });
  }

  /** px → vp 矩形 */
  private static toRectSet(area: window.AvoidArea): AvoidRectSet {
    const c = SafeAreaInitUtil.uiContext;
    // px2vp 不可用时原样保留（单位退化为 px，计算相对关系仍成立，但建议保证 init 时序）
    const convert = (px: number): number => c ? c.px2vp(px) : px;
    return {
      leftRect: SafeAreaInitUtil.toRect(area.leftRect, convert),
      topRect: SafeAreaInitUtil.toRect(area.topRect, convert),
      rightRect: SafeAreaInitUtil.toRect(area.rightRect, convert),
      bottomRect: SafeAreaInitUtil.toRect(area.bottomRect, convert),
    };
  }

  private static toRect(rect: window.Rect, convert: (px: number) => number): AvoidRect {
    return {
      left: convert(rect.left),
      top: convert(rect.top),
      width: convert(rect.width),
      height: convert(rect.height),
    };
  }

  /** 兜底写入 AppStorage（px，键名与官方 ImmersiveLayout 样例一致，取各类型同向最大值） */
  private static writeStorage(type: window.AvoidAreaType, area: window.AvoidArea): void {
    const keys = APP_STORAGE_KEYS;
    const merge = (key: string, value: number): void => {
      const prev = AppStorage.get<number>(key) ?? 0;
      AppStorage.setOrCreate(key, Math.max(prev, value));
    };
    switch (type) {
      case window.AvoidAreaType.TYPE_SYSTEM:
        merge(keys.topAvoidHeight, area.topRect.height);
        merge(keys.bottomAvoidHeight, area.bottomRect.height);
        break;
      case window.AvoidAreaType.TYPE_CUTOUT:
        merge(keys.topAvoidHeight, area.topRect.height);
        merge(keys.bottomAvoidHeight, area.bottomRect.height);
        merge(keys.leftAvoidWidth, area.leftRect.width);
        merge(keys.rightAvoidWidth, area.rightRect.width);
        break;
      case window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR:
        merge(keys.bottomAvoidHeight, area.bottomRect.height);
        break;
      default:
        break;
    }
  }
}
