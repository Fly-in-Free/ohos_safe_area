# SafeArea（安全区避让组件）

一个面向 HarmonyOS（API 20+，Stage 模型）的**通用安全区避让组件库**。

通过 `SafeArea` / `SafeAreaV2` 两个组件包裹内容，即可自动避开与组件自身区域重叠的系统避让区（状态栏、底部导航条、挖孔区域等）——**与组件在页面中的位置无关**：顶部区块自动避让状态栏，底部区块自动避让导航条，页面中部与避让区无交叠时 padding 自动归零。

组件同时提供状态管理 V1（`SafeArea`）与 V2（`SafeAreaV2`）两个版本，行为完全一致，按工程使用的状态管理范式二选一。

---

## 特性

- 🧩 **任意位置可用**：基于「组件自身区域 × 系统避让矩形」求交计算，不局限于页面顶部/底部；不与避让区相交时 padding 为 0
- 🔄 **系统级联动**：监听 `avoidAreaChange`，旋转屏幕、显示/隐藏系统栏、折叠屏折叠/展开、分屏/悬浮切换时自动刷新避让值
- ⚡ **首帧即正确**：Ability 阶段完成初始化并主动读取一次避让区，组件首帧渲染即带正确 padding，无闪跳
- 🧮 **V1 / V2 同构**：同一套数据分发与计算逻辑，仅状态管理装饰器不同（`@State`/`@Prop` vs `@Local`/`@Param`）
- 🎯 **按需避让**：通过 `types` 参数选择参与计算的避让区类型，默认组合为 SYSTEM + NAVIGATION_INDICATOR + CUTOUT（不含 KEYBOARD，避免与系统键盘避让机制叠加冲突）
- 🧪 **纯函数核心**：避让计算为无 UI 依赖的纯函数（`SafeAreaCalculator`），配套 22 个单元测试用例
- 📐 **单位统一**：`px → vp` 转换在初始化时统一完成一次，组件侧零单位转换心智负担

## 兼容性

| 项 | 值 |
|---|---|
| 系统 | HarmonyOS（HarmonyOS NEXT） |
| 模型 | Stage 模型 |
| `compatibleSdkVersion` | `6.0.0(20)` |
| `targetSdkVersion` | `6.1.0(23)` |

> 约束来源：API 20 下 `@Env(WINDOW_AVOID_AREA)`（22+）不可用，故采用「`SafeAreaInitUtil` 统一监听系统避让区变化 → 分发快照 → 组件消费」的方案。详见 [docs/DESIGN.md](docs/DESIGN.md)。

## 快速开始

### 1. 依赖引入

将 `safe_area` 目录作为 HAR 模块随工程编译，或在 `oh-package.json5` 中声明依赖：

```json5
{
  "dependencies": {
    "@feather/safe_area": "file:../safe_area"
  }
}
```

### 2. 初始化（必须，仅一次）

在 `EntryAbility.onWindowStageCreate` 的 `loadContent` 回调中调用（注意 `await`）：

```ts
import { SafeAreaInitUtil } from '@feather/safe_area';

onWindowStageCreate(windowStage: window.WindowStage): void {
  windowStage.loadContent('pages/Index', async (err) => {
    if (err.code) {
      return;
    }
    // 先进入沉浸式布局（await 生效），再读取/监听系统避让区
    await SafeAreaInitUtil.init(windowStage);
  });
}
```

> ⚠️ `init()` 是异步的：必须**先等待沉浸式布局生效再读取避让区**，否则拿到的是全 0 初始值。
> 未调用 `init()` 时组件退化为普通容器（padding 全 0），并输出警告日志。

### 3. 使用组件

```ts
import { SafeArea } from '@feather/safe_area';
// 或使用 V2 版本：import { SafeAreaV2 } from '@feather/safe_area';

@Entry
@Component
struct Index {
  build() {
    Column() {
      // 顶部区块：自动避让状态栏
      SafeArea() {
        Column() { Text('TOP · 自动避让状态栏') }
          .width('100%').height(80)
          .justifyContent(FlexAlign.Center)
          .backgroundColor('#2786d9')
      }

      // 中部区块：不与避让区相交，padding = 0
      Column() {
        SafeArea() { /* ... */ }
      }
      .layoutWeight(1).width('100%').justifyContent(FlexAlign.Center)

      // 底部区块：自动避让导航条
      SafeArea() {
        Column() { Text('BOTTOM · 自动避让导航条') }
          .width('100%').height(80)
          .justifyContent(FlexAlign.Center)
          .backgroundColor('#96dffa')
      }
    }
    .width('100%').height('100%')
  }
}
```

## API 参考

### SafeAreaInitUtil（初始化工具，单例）

| API | 说明 |
|---|---|
| `init(windowStage, options?): Promise<void>` | 初始化（幂等）。拿主窗口 → 可选进入沉浸式布局 → 读取初始避让区 → 注册一次 `avoidAreaChange` 监听。重复调用仅告警并忽略 |
| `getSnapshot(): AvoidAreaSnapshot` | 获取当前避让区快照（vp，浅拷贝） |
| `subscribe(listener): number` | 订阅避让区变化，返回订阅 id |
| `unsubscribe(id): void` | 取消订阅 |
| `isInitialized(): boolean` | 是否已初始化（排查用） |

`SafeAreaInitOptions`：

```ts
interface SafeAreaInitOptions {
  immersive?: boolean;        // 是否进入沉浸式布局（setWindowLayoutFullScreen），默认 true
  types?: AvoidAreaType[];    // 监听类型，默认 [SYSTEM, NAVIGATION_INDICATOR, CUTOUT]
  writeAppStorage?: boolean;  // 是否写 AppStorage 兜底键（px），默认 true
}
```

### SafeArea / SafeAreaV2（组件）

| 参数 | 类型 | 默认值 | 说明 |
|---|---|---|---|
| `types` | `AvoidAreaType[]` | `[SYSTEM, NAVIGATION_INDICATOR, CUTOUT]` | 参与避让计算的系统区域类型（V2 为 `@Param`） |
| `extraPadding` | `Padding` | `{}` | 在避让 padding 之上叠加的附加 padding（如「避让高度 + 10vp」） |
| 内容 | 尾随闭包 `@BuilderParam` | — | 需要避让系统区域的内容 |

### 核心类型

```ts
interface AvoidRect {           // 窗口坐标系矩形（vp）
  left: number; top: number; width: number; height: number;
}
interface AvoidRectSet {        // 某类型避让区的四向矩形
  leftRect: AvoidRect; topRect: AvoidRect; rightRect: AvoidRect; bottomRect: AvoidRect;
}
interface AvoidAreaSnapshot {   // 避让区快照（不可变，整体替换）
  system?: AvoidRectSet; cutout?: AvoidRectSet;
  keyboard?: AvoidRectSet; navigationIndicator?: AvoidRectSet;
}
interface SafeAreaInsets {      // 四边避让值（vp）
  top: number; bottom: number; left: number; right: number;
}
```

## 工作原理

```
宿主任意 Ability（onWindowStageCreate）
  └─ SafeAreaInitUtil.init(windowStage)
        ├─ getMainWindowSync() 拿主窗口
        ├─ [可选] await setWindowLayoutFullScreen(true)   // 沉浸式布局（避让前提）
        ├─ getWindowAvoidArea(各类型) 读初始值 → px2vp → 生成不可变快照
        ├─ 全局只注册一次 on('avoidAreaChange') → 更新快照 → 通知订阅者
        └─ 幂等：重复 init 直接返回

SafeArea (V1) / SafeAreaV2 (V2)  —— 行为完全同构
  ├─ @State / @Local snapshot   ← aboutToAppear 取初值 + 订阅，aboutToDisappear 注销
  ├─ @State / @Local selfArea   ← onAreaChange 提供组件自身在窗口中的位置（vp）
  └─ SafeAreaCalculator.computePadding(snapshot, types, selfArea, extraPadding) → Padding
        └─ Stack().width('100%').padding(...) { 内容 }
```

**方向归属要点**：避让矩形 `topRect`/`bottomRect`/`leftRect`/`rightRect` 的方向由窗口对角线划分决定——横屏时状态栏矩形会落入 `leftRect`/`rightRect`。因此计算时不按矩形名字硬编码方向，而是统一求交后按「交叠落在组件哪条边」归属 padding。

**收敛性**：
- 顶部/左侧避让只依赖组件位置，任何布局下收敛；
- 底部/右侧避让依赖组件尺寸，请保证对应区块**贴底/贴右**布局（如 `Column` 的 `SpaceBetween`/`FlexAlign.End`）；
- padding 施加在固定宽度 Stack 上，不改变组件自身 frame，不会因 padding 变化二次触发 `onAreaChange`，无布局震荡。

## 限制与注意事项

1. **滚动容器内无效**：`onAreaChange` 不响应滚动、`offset`/`translate`/`scale` 等绘制位移，组件仅适用于页面级固定区块
2. **必须初始化**：依赖 `SafeAreaInitUtil.init()` 被调用；未初始化时退化为普通容器（可用 `isInitialized()` 排查）
3. **键盘避让默认关闭**：页面级键盘避让由系统 `KeyboardAvoidMode` 机制管理；确需计算键盘避让时，需在 `init` 的 `types` 与组件的 `types` **两侧同时**显式加入 `TYPE_KEYBOARD`
4. **尾随闭包限制**：不支持通用属性，组件宽度恒为父容器 100%，高度随内容自适应；背景铺满避让区由内容自行 `expandSafeArea` 实现（与布局避让互补）
5. **单窗口假设**：`init` 绑定初始化时传入的窗口，多窗口场景暂不支持（重复 `init` 被忽略并告警）
6. **自由窗口**：`setWindowLayoutFullScreen` 不适用时 init 仅告警不中断，避让值为 0，组件正常降级

## 工程结构

```
ohos_safe_area/
├── safe_area/                          # HAR 库模块（@feather/safe_area）
│   └── src/main/ets/
│       ├── components/
│       │   ├── SafeArea.ets            # V1 组件（@Component）
│       │   ├── SafeAreaV2.ets          # V2 组件（@ComponentV2）
│       │   └── SafeArea.types.ets      # 公共类型与常量
│       ├── utils/
│       │   ├── SafeAreaInitUtil.ets    # 单例：窗口获取、沉浸式、统一监听、快照分发
│       │   └── SafeAreaCalculator.ets  # 纯函数：避让矩形 × 组件区域 → Padding
│       └── test/                       # 单元测试（22 个用例，@ohos/hypium）
├── entry/                              # Demo 验证工程
│   └── src/main/ets/pages/
│       ├── Index.ets                   # V1 验证页（顶/中/底三个区块）
│       └── IndexV2.ets                 # V2 验证页
└── docs/DESIGN.md                      # 设计文档（能力边界调研、算法、时序论证）
```

## 测试

- **单元测试**（`safe_area/src/test/LocalUnit.test.ets`，22 个用例）：
  - `SafeAreaCalculator`：顶/底/左/右重叠、部分重叠、无重叠、完全包含、多类型合并取 max、extraPadding 叠加、padding clamp
  - 横屏（状态栏落入 `leftRect`/`rightRect`）的边归属
- **页面验证**（entry）：顶部/中部/底部三区块对照 padding 表现；旋转、隐藏系统栏观察 `avoidAreaChange` 驱动刷新；未初始化时验证降级行为

在 DevEco Studio 中运行 `safe_area` 模块的单元测试，或执行：

```bash
hvigorw --mode module -p module=safe_area@default -p product=default test
```

## License

[Apache-2.0](LICENSE)
