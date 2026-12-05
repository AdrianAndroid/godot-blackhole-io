# web-runtime-budget Specification

## Purpose

规定 Web 导出在移动设备（尤其 iOS Safari）上的渲染预算、后备缓冲上限与加载期内存占用，使游戏在内存受限的 WebKit 环境中不会因渲染目标过大或加载副本过多而被系统终止并反复重载。

## Requirements

### Requirement: 后备缓冲像素比上限

系统 SHALL 在 Web 导出启动前把 `window.devicePixelRatio` 的有效值限制在常规 2.0、稳定模式 1.5 以内，使 canvas 后备缓冲不超过 `CSS 尺寸 × 2`。

#### Scenario: 三倍屏 iPhone 首次打开
- **WHEN** 用户在 `devicePixelRatio = 3` 的移动浏览器中打开游戏
- **THEN** canvas 后备缓冲宽度不超过视口 CSS 宽度的 2 倍，且对局能进入运行状态

#### Scenario: 稳定模式重试
- **WHEN** 页面因异常中断进入稳定模式后重新启动
- **THEN** 有效像素比上限降为 1.5，状态文案显示当前上限

### Requirement: Web 端渲染预算

系统 SHALL 在 Web 特性下应用较低渲染预算：关闭 3D MSAA、方向光阴影图集不超过 2048；稳定模式额外把 3D 缩放降为 0.75 并关闭方向光阴影。

#### Scenario: Web 常规对局
- **WHEN** 游戏在 Web 导出中完成初始化
- **THEN** 视口 MSAA 为禁用、方向光阴影图集为 2048，画面构图与配色与桌面端一致

#### Scenario: Mac 桌面端
- **WHEN** 游戏在 Mac 桌面端运行
- **THEN** 渲染预算保持项目默认（MSAA 与 4096 阴影），视觉基线不发生像素变化

### Requirement: 加载期内存峰值

系统 SHALL 在构造资源 Blob 后立即释放下载分块数组，使加载阶段不同时保留多份完整 WASM 副本。

#### Scenario: 下载 39.5 MB WASM
- **WHEN** 加载器完成一次完整或不完整续传的下载
- **THEN** 分块数组在构造 Blob 后被清空，后续校验与引擎初始化只使用 Blob 与校验缓冲

### Requirement: 可观测的诊断

系统 SHALL 在诊断快照中暴露当前像素比上限与渲染预算，供真机排查使用，且不得向外部服务发送数据。

#### Scenario: 真机排查
- **WHEN** 用户在移动设备上查看诊断或状态文案
- **THEN** 可以读到当前像素比上限与是否处于稳定模式
