### 实现一个 ArkUI 消失的 **SafeArea** 组件

#### 背景

在实现沉浸式界面（将界面元素扩展到状态栏和导航栏区域）上，iOS 为应用提供了 `safeAreaLayoutGuide`，只要相对安全区进行约束，就可以将按钮，文本等需要避让系统元素的组件正确布局，而背景图片，颜色等设计，只需要相对完整屏幕区进行约束，就可以渲染到全屏幕区域。

Flutter 在移动端先行引入声明式 UI 时，也参照了这个思路，提供了 SafeArea 组件，需要避让的元素只需要嵌套在组件内，就能自动避让系统元素

而 ArkUI 作为 Flutter 的后来者（至少公开时间上应该是的），设计则比较... “传统”，系统允许应用查询避让区高度，避让区区分了多个类型，状态栏属于系统避让区，导航条有导航避让区，同时避让区在多窗口下不生效，此时应用需要查询标题栏高度获取自由窗口的避让区

因此，本仓库作为读文档的结果，将这些接口判断拼在一起，简单做了一个 `SafeArea` 自定义组件

#### 使用

```ts
import { SafeArea, SafeAreaImmersionUtil } from '@oh_safe_area/SafeArea'

@Entry
@Component
struct Index {
  aboutToAppear(): void {
    // 简单封装进入沉浸式模式
    SafeAreaImmersionUtil.enterImmersion(this.getUIContext())
  }

  build() {
    RelativeContainer() {
        // 使用 SafeArea 很简单
        // FIXME: 如果你已经在使用 @ComponentV2，可能需要自行修改一下
        SafeArea() {
            Text('hello')
            .textAlign(TextAlign.Center)
            .backgroundColor(Color.Blue)
            .width('100%')
            .height('100%')
        }
        // 但是，受到自定义组件尾随闭包限制，你无法在这里自定义组件参数
        // 只能在它的内部或外部使用 ArkUI 自带组件控制其区域
        // 自定义组件默认会填满可用空间，所以至少你不需要写两个 '100%' 了
    }
    .backgroundColor(Color.Yellow)
    .width('100%')
    .height('100%')
  }
}
```

```ts
class SafeAreaLogAdapterImpl implements SafeAreaLogAdapter {
  log(level: number, message: string): void {
    hilog.info(0x000a, "SafeArea", "%{public}s", message);
  }
}

// 可以设置 logging adapter 来查看内部的打印
SafeAreaLogger.adapter = new SafeAreaLogAdapterImpl();
```

#### 效果

<img src="./screenshots/phone_default.png" width=160/>
<img src="./screenshots/phone_split.png" width=160/>
<img src="./screenshots/phone_floating.png" width=160/>

> 备注: API 17 的 Pad 模拟器无法正确在多窗下读取到 decor height，因此没有正确显示出避让区

<img src="./screenshots/pad_default.png" width=200/>
<img src="./screenshots/pad_split.png" width=200/>
<img src="./screenshots/pad_floating.png" width=200/>

#### 文档参考

- [沉浸式页面实现](https://developer.huawei.com/consumer/cn/doc/best-practices/bpta-immersive#section1052895593418)
- [不同设备定制沉浸式策略](https://developer.huawei.com/consumer/cn/doc/best-practices/bpta-multi-device-window-immersive#section19488122113212)
- [顶部窗口控制条避让适配智慧多窗](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/multi-window-controlbar-adapt)
- [自由多窗模式下，应用页面与标题栏三键区域重叠](https://developer.huawei.com/consumer/cn/doc/architecture-guides/common-v1_26-ts_c92-0000002452538889)
- [组件安全区方案](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/arkts-develop-apply-immersive-effects#section202081847174413)
- [尾随闭包初始化组件](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/arkts-builderparam#%E5%B0%BE%E9%9A%8F%E9%97%AD%E5%8C%85%E5%88%9D%E5%A7%8B%E5%8C%96%E7%BB%84%E4%BB%B6)
