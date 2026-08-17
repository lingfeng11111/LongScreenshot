# LongScreenshot

面向 macOS 的屏幕端长截图基础项目。

LongScreenshot 用于处理屏幕上任意可见的滚动内容，不是浏览器整页截图插件。

## 当前状态

已完成：

- 阶段 1：无 Dock、无菜单栏图标的隐形常驻 App 骨架。可从启动台打开；关闭主页窗口后进程继续运行。
- 阶段 2.1：全局快捷键服务，默认快捷键为 `⇧⌘2`。
- 快捷键触发后的当前行为是发布“下一步进入框选”的事件边界。

框选覆盖层、ScreenCaptureKit 屏幕采集、跟随滚动拼接、安全保存和编辑预览尚未实现，当前版本不是可用的完整截图成品。

## 技术栈

- macOS 14+
- Swift、SwiftUI、AppKit
- Carbon `RegisterEventHotKey` 窄适配器

## 构建和运行

可以用 Xcode 打开 `LongScreenshot.xcodeproj`，也可以在项目根目录运行：

```sh
./script/build_and_run.sh
./script/build_and_run.sh --verify
```

项目按 `arm64` 和 `x86_64` Universal 目标构建。`--verify` 用于启动并确认正常 App 进程存在。

## 权限与隐私

当前全局快捷键不申请 Accessibility 或 Input Monitoring 权限，也不监听或记录全键盘事件。未来实现屏幕捕获时，才会按需申请屏幕录制权限，并提供明确的状态反馈。

## Roadmap

1. 阶段 2.2：跨显示器框选覆盖层。
2. ScreenCaptureKit 屏幕采集。
3. 跟随滚动的画面拼接。
4. 安全保存和预览编辑。

## 许可证

当前未添加开源许可证。除非另有明确授权，项目内容保留所有权。
