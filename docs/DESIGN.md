# SafeArea / SafeAreaV2 组件设计文档

> 目标：**compatibleSdkVersion 6.0.0 (API 20)**，Stage 模型，`safearea` HAR 模块
> 关联文件：`safearea/src/main/ets/components/SafeArea.ets`、`SafeAreaV2.ets`、`safearea/src/main/ets/utils/SafeAreaInitUtil.ets`

---

## 〇、API 20 约束下的能力边界（先决结论）

| 能力 | 起始 API | API 20 可用 |
|---|---|---|
| `window.getWindowAvoidArea(type)` | 9+ | ✅ |
| `window.on('avoidAreaChange')` / `off` | 9+ | ✅ |
| `AvoidAreaType`：SYSTEM / CUTOUT / KEYBOARD | 9+ | ✅ |
| `AvoidAreaType.TYPE_NAVIGATION_INDICATOR` | 11+ | ✅ |
| `AvoidAreaOptions`（回调数据类型） | 12+ | ✅ |
| `setWindowLayoutFullScreen`（沉浸式布局） | 9+ | ✅ |
| `UIContext.px2vp` | 10+ | ✅ |
| `onAreaChange`（组件区域变化，含 `globalPosition`） | 8+ | ✅ |
| `@StorageProp`（AppStorage 单向同步，**V1 专属**） | 7+ | ✅ |
| `@ComponentV2` / `@Local` / `@Param` / `@Event` / `@BuilderParam` | 12+ | ✅ |
| `AppStorageV2.connect`（仅 class，需 `@ObservedV2`+`@Trace`） | 12+ | ✅ |
| `UIContext.getComponentUtils().getRectangleById` | 10+ | ✅ |
| `@Env`（含 `WINDOW_AVOID_AREA`） | 22+ / 23+ | ❌ **不可用** |

**结论**：上一版设计中"组件内 `@Env` 直接拿避让区"的方案整体作废（API 20 下编译期即不可用）。必须回到 TODO 注释的原始路线：**SafeAreaInitUtil 统一监听系统避让区变化 → 分发 → 组件消费**。

---

## 一、调研结论：避让区数据机制（API 20 可用方案）

### 1. 数据源：窗口避让区 API（唯一途径）

```
主窗口 Window
├── getWindowAvoidArea(type: AvoidAreaType): AvoidArea     // 主动读一次（px）
└── on('avoidAreaChange', cb: Callback<AvoidAreaOptions>)  // 监听变化（px）
       AvoidAreaOptions = { type: AvoidAreaType, area: AvoidArea }
```

- **坐标系**：`AvoidArea = { leftRect, topRect, rightRect, bottomRect }`，每个 `Rect = { left, top, width, height }`，**以窗口左上角为原点，单位 px**（与 `onAreaChange` 回调中 `Area.globalPosition` 同为窗口坐标系，但后者单位是 vp → 需要 `px2vp` 统一）。
- **触发场景**（文档明确）：全屏/悬浮/分屏切换、窗口旋转、折叠屏折叠/展开、窗口跨设备流转。
- **沉浸式前提**：非沉浸式布局下应用内容本身就在安全区内，避让区无意义；`setWindowLayoutFullScreen(true)` 进入沉浸式后才有避让需求（文档示例的标准做法）。
- 四种类型：`TYPE_SYSTEM`（状态栏+三键导航）、`TYPE_CUTOUT`（挖孔）、`TYPE_KEYBOARD`（固定态软键盘）、`TYPE_NAVIGATION_INDICATOR`（底部导航条，11+）。
- `visible` 字段无实际含义，**不要使用**。

### 2. 分发机制：SafeAreaInitUtil 单例 + 观察者订阅（V1/V2 唯一同构方案）

候选对比：

| 方案 | V1 | V2 | 评价 |
|---|---|---|---|
| **观察者订阅：`subscribe(cb)` + `@State`/`@Local` 存快照** | ✅ | ✅ | **推荐**。一套代码，两版同构；组件生命周期内注册/注销；快照对象赋值触发刷新 |
| `@StorageProp('topAvoidHeight')` 等 4 键（官方 ImmersiveLayout 样例同款） | ✅ | ❌ V1 装饰器 | 声明式最简，但 V2 不可用；且是 px，组件内还要 `px2vp`；需要双存储才能覆盖两版 |
| `AppStorageV2.connect(SafeAreaInfo)`（class + `@Trace`） | ❌ V1 不感知 `@Trace` | ✅ | 与 @StorageProp 互补，但同样导致两版不同构 |
| 每个组件各自监听 `avoidAreaChange` | ✅ | ✅ | 违背 TODO"避免分别监听"的设计意图；组件多时重复注册 |

**设计定稿**：`SafeAreaInitUtil` 内部持有主窗口，**全局只注册一次** `on('avoidAreaChange')`；维护"四边避让值（vp）不可变快照"；对外提供 `getInsetsVp()` + `subscribe(listener)` + `unsubscribe(id)`。V1/V2 组件各自用 `@State`/`@Local` 存快照，`aboutToAppear` 里取初值并订阅，`aboutToDisappear` 里注销。

> 附带收益：px→vp 转换在 InitUtil 内**统一做一次**（存入快照），组件侧零转换、零单位心智负担；与 `onAreaChange` 的 vp 单位直接求交。

### 3. 组件自身位置感知

- **`onAreaChange`**（通用事件，8+）：布局变化回调 `(oldValue: Area, newValue: Area)`；`Area.globalPosition` 是组件左上角在**窗口坐标系**中的位置（vp）。声明式绑定，V1/V2 语法一致。
- `getRectangleById(id)`（10+）：主动查询，需布局完成后调用；作为可选兜底（一般不需要，见时序）。
- **限制（写入 README）**：`onAreaChange` 只响应布局变化，不响应绘制位移（`translate`/`offset`/`scale`/滚动容器内容位移）→ **SafeArea 不适用于滚动容器内**。

### 4. 尾随闭包（组件壳）约束

- 使用 `SafeArea() { ... }` 尾随闭包时，组件内**有且仅有一个无参 `@BuilderParam`**。
- 尾随闭包场景**不支持通用属性**（外部无法传 `.width/.height`）→ 组件内部固定 `Stack().width('100%').height('100%')`。
- 普通参数不受影响：`SafeArea({ types: [...] }) { ... }` 合法（`@Prop`/`@Param` 与 `@BuilderParam` 可共存）。
- `@ComponentV2` 同样支持尾随闭包初始化 `@BuilderParam`（API 12+）。

---

## 二、核心设计

### 1. 总体架构

```
宿主任意 Ability（或页面初始化处）
  └─ SafeAreaInitUtil.init(windowStage, options?)
        ├─ 拿主窗口：windowStage.getMainWindowSync()
        ├─ [可选] setWindowLayoutFullScreen(true)   // 沉浸式布局（避让前提）
        ├─ getWindowAvoidArea(各类型) 读初始值 → 生成快照（vp）
        ├─ 注册一次 on('avoidAreaChange') → 合并各类型 → px2vp → 更新快照
        │     └─ 通知所有订阅者 + [可选] 写 AppStorage 兜底键（px，官方同名）
        └─ 幂等：重复 init 直接返回

SafeArea (V1 @Component) / SafeAreaV2 (@ComponentV2)   —— 完全同构
  ├─ @State / @Local insets: SafeAreaInsets   ← aboutToAppear 订阅快照
  ├─ @State / @Local selfArea: Area           ← onAreaChange 更新
  ├─ 纯函数 SafeAreaCalculator.compute(insets, selfArea, types, extra) → Padding
  └─ Stack().width('100%').height('100%').padding(p) { @BuilderParam 内容 }
```

### 2. 数据契约（InitUtil ↔ 组件）

```ts
// utils/SafeAreaInsets.ets（或并入 SafeArea.types.ets）
interface SafeAreaInsets {          // 统一 vp、窗口坐标系
  top: number; bottom: number; left: number; right: number;
}
// 快照内部分量（组件不需要关心，计算时按 types 过滤用）：
interface AvoidRectSet {            // 每种类型的四个方向矩形（vp）
  topRect: RectInVP; bottomRect: RectInVP; leftRect: RectInVP; rightRect: RectInVP;
}
```

`SafeAreaInitUtil` 对外 API：

```ts
export class SafeAreaInitUtil {
  static init(windowStage: window.WindowStage, options?: {
    immersive?: boolean;          // 默认 true：进入沉浸式布局
    writeAppStorage?: boolean;    // 默认 true：写 topAvoidHeight/bottomAvoidHeight/leftAvoidWidth/rightAvoidWidth (px，官方样例同键)
    types?: AvoidAreaType[];      // 默认 [SYSTEM, NAVIGATION_INDICATOR, CUTOUT]
  }): void;
  static getInsetsVp(): SafeAreaInsets;                    // 快照（未 init 返回全 0）
  static subscribe(listener: (v: SafeAreaInsets) => void): number;  // 返回订阅 id
  static unsubscribe(id: number): void;
}
```

> 快照用**不可变对象**（每次变化 new 一个），组件赋值触发 `@State`/`@Local` 刷新，避免可变对象深层观测的坑。

### 3. SafeArea 组件结构（V1；V2 仅装饰器差异）

```ts
@Component
export struct SafeArea {
  // 构造参数（与尾随闭包共存）
  types: AvoidAreaType[] = [AvoidAreaType.TYPE_SYSTEM,
    AvoidAreaType.TYPE_NAVIGATION_INDICATOR, AvoidAreaType.TYPE_CUTOUT];
  extraPadding: Padding = {};          // 附加 padding（如"避让高度 + 10vp"）

  // 状态
  @State insets: SafeAreaInsets = { top: 0, bottom: 0, left: 0, right: 0 };
  @State selfArea: Area = { position: {x:0,y:0}, globalPosition: {x:0,y:0}, width:0, height:0 };
  private subId: number = -1;

  aboutToAppear(): void {
    this.insets = SafeAreaInitUtil.getInsetsVp();          // 初值（无首帧闪跳）
    this.subId = SafeAreaInitUtil.subscribe((v) => { this.insets = v; });
  }
  aboutToDisappear(): void {
    SafeAreaInitUtil.unsubscribe(this.subId);
  }

  @Builder placeholder() {}
  @BuilderParam content: () => void = this.placeholder;

  build() {
    Stack() {
      this.content()
    }
    .width('100%').height('100%')
    .padding(this.computePadding())        // 见算法
    .onAreaChange((_, nv) => { this.selfArea = nv; })
  }
}
```

### 4. 核心算法：重叠避让计算（纯函数 `SafeAreaCalculator`，V1/V2 共用、可单测）

```
输入：insets（各类型四向矩形，vp）+ selfArea（窗口坐标 vp）+ types 过滤 + extraPadding
输出：Padding { top, bottom, left, right }

矩形求交（纵向，a 为组件、b 为避让矩形，均为窗口坐标）：
  overlapH(a, b) = max(0, min(a.y+a.h, b.y+b.h) - max(a.y, b.y))

逐类型逐矩形（topRect/bottomRect/leftRect/rightRect）与组件区域求交：
  顶部 padding   = max(所有 topRect 与组件上缘的交叠高度)
  底部 padding   = max(所有 bottomRect 与组件下缘的交叠高度)
  左/右侧同理用 overlapW
最后叠加 extraPadding 并 clamp 到组件尺寸（padding ≤ 组件宽高）
```

**语义示例**（竖屏手机，状态栏 47vp、导航条 47vp）：
- 包住页面顶部区块（`globalPosition.y = 0`）→ `padding.top = 47`，内容自动下沉
- 包住页面底部区块 → `padding.bottom = 47`
- 页面中部、不与任何避让区相交 → padding = 0（"任意位置"能力的核心）
- 系统栏隐藏/沉浸式退出 → 避让矩形为 0 → padding 归零，自动恢复

> **方向归属细节**：`topRect`/`bottomRect`/`leftRect`/`rightRect` 的方向由窗口对角线划分决定——**横屏时状态栏矩形会出现在 `leftRect` 或 `rightRect`**。因此实现时对"矩形数组"统一求交，按"交叠落在组件哪条边"归属 padding，而不是按 Rect 名字硬编码方向。这是本组件正确性最关键的一点。

### 5. 时序与收敛性（关键正确性论证）

- **无首帧闪跳**：`init()` 在 Ability 阶段已主动读一次避让区；组件 `aboutToAppear` 先 `getInsetsVp()` 拿初值再订阅 → 首帧即有正确 insets。相比 @Env 方案（无主动读时机）更稳。
- **无布局震荡**：padding 施加在固定尺寸（100%×100%）Stack 上，只收缩内容区、不改变 Stack 自身 frame → `onAreaChange` 不会因 padding 变化二次触发。
- **回调顺序**：`avoidAreaChange` → InitUtil 更新快照 → 通知订阅者 → 组件 `@State` 赋值 → build 重算 padding；`onAreaChange` → `selfArea` 赋值 → 重算。两条链互不依赖、各自收敛。
- **订阅泄漏防护**：`aboutToDisappear` 注销；InitUtil 内部对已注销 id 静默忽略；组件销毁后回调不落地（id 校验）。

### 6. 边界情况与限制（写入 README/注释）

1. **滚动容器内无效**：`onAreaChange` 不响应绘制位移，SafeArea 置于 Scroll/List 内滚动时位置不更新。用于页面级固定区块。
2. `offset`/`translate` 等绘制位移同理不响应。
3. **必须初始化**：组件依赖 `SafeAreaInitUtil.init()` 被调用过（Ability 的 `onWindowStageCreate`）；未初始化时 insets 全 0，组件退化为普通容器。InitUtil 提供 `isInitialized()` 供排查，未初始化时 `subscribe` 打 hilog 警告。
4. 键盘避让（`TYPE_KEYBOARD`）：页面级键盘避让由 `setKeyboardAvoidMode` 机制管理；SafeArea 默认不纳入 KEYBOARD（避免与系统机制叠加冲突），使用方按需在 `types` 中加入。
5. 非沉浸式布局下避让值为 0 → SafeArea 自动退化为普通容器，行为正确。
6. 尾随闭包不支持通用属性：SafeArea 恒为 100%×100%；背景铺满避让区由闭包内内容自行 `expandSafeArea`（API 10+，绘制延伸，与 SafeArea 的布局避让互补）。
7. 多窗口场景：InitUtil 绑定的是**初始化时传入的窗口**；子窗口/独立窗口的页面如需避让，需用对应窗口再次 `init`（幂等设计支持多次 init 切换窗口？——**v1 设计先不支持**，文档注明单窗口假设，后续可扩展为按窗口管理多实例）。
8. 自由窗口（freeform）：`setWindowLayoutFullScreen` 不适用自由窗口（需 `setWindowDecorVisible`），init 的 `immersive` 选项应容错处理（失败仅告警不中断）。

### 7. V1/V2 差异对照（最小化）

| 项 | SafeArea (V1) | SafeAreaV2 (V2) |
|---|---|---|
| 避让快照 | `@State insets` | `@Local insets` |
| 自身区域 | `@State selfArea` | `@Local selfArea` |
| 配置入参 | `@Prop`/普通成员 | `@Param` |
| 生命周期 | `aboutToAppear`/`aboutToDisappear` | 同名（12+） |
| 尾随闭包 | `@BuilderParam` | `@BuilderParam` |
| 共用 | `SafeAreaCalculator` 纯函数 + `SafeAreaInsets`/常量/`SafeAreaInitUtil` | 同左 |

---

## 三、文件规划

```
safearea/src/main/ets/
├── components/
│   ├── SafeArea.ets          # V1 组件（尾随闭包 + 订阅 + onAreaChange）
│   ├── SafeAreaV2.ets        # V2 组件（同构，@Local/@Param）
│   └── SafeArea.types.ets    # SafeAreaInsets / AvoidRectSet / 常量（AppStorage 键名等）
├── utils/
│   ├── SafeAreaInitUtil.ets  # 单例：窗口获取、沉浸式、统一监听、快照分发、AppStorage 兜底
│   └── SafeAreaCalculator.ets # 纯函数：避让矩形 × 组件区域 → Padding（可单测）
└── Index.ets                 # 导出 SafeArea / SafeAreaV2 / SafeAreaInitUtil / 类型
```

HAR 的 `build-profile.json5` / `oh-package.json5` 中 `compatibleSdkVersion` 对齐 `6.0.0(20)`（放行方确认是否改），保证 CI 编译即校验无超版本 API。

## 四、测试规划

- **单元测试**（`src/test`，纯函数全覆盖）：
  - `SafeAreaCalculator`：顶/底/左/右重叠、部分重叠、无重叠、完全包含、多类型合并取 max、extraPadding 叠加、padding clamp
  - 横屏（状态栏落入 leftRect/rightRect）的边归属——**必测**
  - `SafeAreaInitUtil`：mock Window（hamock）验证幂等 init、订阅/注销、快照不可变
- **页面验证**（`entry/src/main/ets/pages/Index.ets` / `IndexV2.ets`）：
  - 顶部 / 中部 / 底部三个区块各包一个 SafeArea，对照 padding 表现
  - 旋转、显示/隐藏系统栏、折叠屏（真机）验证 `avoidAreaChange` 驱动刷新
  - 未调用 init 时验证降级行为 + 警告日志

## 五、实现确认项（已定稿）

1. ✅ `compatibleSdkVersion` = `6.0.0(20)`（targetSdkVersion 保持 `6.1.0(23)`）
2. ✅ SafeAreaInitUtil 的 `immersive` 选项**默认开启** `setWindowLayoutFullScreen`，失败仅告警不中断（自由窗口等场景容错）
3. ✅ 多窗口场景 v1 按"单窗口"假设：`init` 幂等，重复调用忽略并告警；组件侧订阅单例快照
4. ✅ 避让类型默认集合：`[TYPE_SYSTEM, TYPE_NAVIGATION_INDICATOR, TYPE_CUTOUT]`（不含 KEYBOARD；需要时 init 与组件两侧同时显式加入）
5. ✅ 组件入参 `types`/`extraPadding` 用普通成员变量（构造参数传入，无需响应式），`@BuilderParam` 承担尾随闭包内容

## 六、实现偏差记录（与设计文档的差异）

1. **组件尺寸设计**：SafeArea 内部 Stack 为 `.width('100%')` + **高度随内容自适应**（非 100%×100%）。原因：尾随闭包场景不支持通用属性（无法外部 layoutWeight/固定高度），100% 高度在 Column 中会溢出；wrap 高度时 padding 撑大总高、内容区收缩避让。收敛性：顶部/左侧避让只依赖组件位置，任何布局下收敛；底部/右侧避让依赖组件尺寸，要求区块贴底/贴右布局（SpaceBetween/End），已写入组件注释。
2. **`getWindowAvoidArea` 为同步 API**（since 11/12 返回 `AvoidArea`，非 Promise），init 中同步读取 + try/catch，快照在 init 完成时即就绪（组件 aboutToAppear 必然能拿到初值）。
3. **ArkTS 严格模式约束**：不支持对象 spread、计算属性名、`Record` 字面量、索引访问（`snapshot[key]`）——类型→快照键映射改为 `switch` 函数 `avoidTypeToKey()`；快照更新用显式字段构造。
4. **SDK 类型坑**：`Area`/`Position` 的 `x/y/width/height` 声明为 `Length`（可为 undefined），onAreaChange 运行时实际为 number（vp），统一经 `toVpNumber()` 转换。
5. **测试**：`rightOverlap` 用例初版数据不合法（组件宽 500 > 窗口 360），已修正；22 个用例全部通过。

6. **init 时序修复（关键）**：`setWindowLayoutFullScreen(true)` 是异步的，而 `getWindowAvoidArea` 是同步 API——初版 init 在沉浸式生效**前**同步读取避让区，拿到全 0（非沉浸式下避让区恒为 0），导致 TOP/BOTTOM 区块不避让。修复：`init` 改为 `async`，**先 `await` 沉浸式布局生效再读取避让区**，并统一通知一次订阅者（覆盖"组件先于 init 完成订阅"的时序）。EntryAbility 中 `await SafeAreaInitUtil.init(windowStage)`。
7. **验证页面布局**：中部区块用"外层 Column `layoutWeight(1)` 撑满 + 内部 SafeArea 内容 `height('100%')`"实现填满剩余空间（尾随闭包场景 SafeArea 自身无法加通用属性，故由外层容器撑满）。
