# Design

## Context

- Web 导出预设：`html/canvas_resize_policy=2`、`variant/thread_support=false`、面向桌面的 VRAM 压缩。
- 引擎在初始化与窗口变化时读取 `window.devicePixelRatio`（`devicePixelRatio||1`，无上限）。
- 入口 `play.html` 由 `tools/patch_web_loader.py` 注入加载器：版本化资源名、Range 断点续传、Cache Storage、SHA-256 校验、异常中断检测与稳定模式。
- 现有稳定模式（`scripts/core/web_diagnostics.gd`）：`scaling_3d_scale=0.75`、`msaa_3d=DISABLED`、关闭方向光阴影、静音。

实测（Playwright WebKit，390×844、DPR 3）：`canvas.width=1170`、`canvas.height=2532`、`2.96 MP`，渲染器 `Apple GPU`。

## Goals / Non-Goals

**Goals**

- iPhone 上的后备缓冲降到 2× CSS 尺寸以内，常规模式 ≈1.32 MP，稳定模式 ≈0.74 MP。
- 加载期峰值内存减少一份 39.5 MB 的全量 WASM 副本。
- Web 端在移动 GPU 上关闭 4× MSAA 并把阴影图集降到 2048。
- Mac 桌面端画质与视觉基线完全不变。

**Non-Goals**

- 不改变设计分辨率 432×960 与 `stretch/aspect=keep`。
- 不在本次实现真机 iOS 自动化或崩溃上报服务。
- 不引入 Service Worker 或离线首启。

## Decisions

### 1. 在加载器里封顶 devicePixelRatio，而不是改导出预设

`canvas_resize_policy` 改成 `Project` 会把后备缓冲固定为 432×960，在 iPhone 3 倍屏上放大约 2.7 倍，画面明显发软，且桌面 2 倍屏也会被限制；而直接封顶 DPR 能保留 2 倍清晰度，同时按设备能力分级。

实现：在 `BLACKHOLE_LOADER` 内用 `Object.defineProperty` 覆盖 `window.devicePixelRatio` 的 getter，返回 `Math.min(原始值, 上限)`。常规上限 2.0，稳定模式上限 1.5。属性以 `configurable: true` 定义，便于测试恢复。必须在 `new Engine(...)` 之前生效。

**备选方案**：改导出预设（见上，画质损失大）；在引擎 init 后调用 `window_set_size`（无法影响 canvas 后备缓冲）。

### 2. 峰值内存：Blob 构造后立即释放分块数组

`download()` 结束前执行 `chunks.length = 0`。Blob 在构造时已复制数据，保留 `chunks` 只是重复占用。校验仍用 `blob.arrayBuffer()`，但该缓冲在 `blobMatches` 返回后即失去引用，不再与 Blob、Response 同时长期驻留。

不引入自研流式 SHA-256：收益（再省一份 32 MB 级临时缓冲）低于在 iOS 上多跑一遍纯 JS 哈希带来的时长与复杂度风险。

### 3. Web 端渲染预算由运行时统一下调

`WebDiagnostics.configure_viewport()` 在 Web 特性下始终应用：

- `viewport.msaa_3d = MSAA_DISABLED`（GL Compatibility 的 4× MSAA 在移动 GPU 上收益远低于开销）
- `RenderingServer.directional_shadow_atlas_set_size(2048, true)`

稳定模式额外：`scaling_3d_scale = 0.75`、关闭方向光阴影（沿用现状）。

Mac 桌面端（无 `web` 特性）不进入该分支，`project.godot` 保持 `msaa_3d=2`、阴影 4096，因此 `tests/baselines/` 24+ 张基线不受影响。

**备选方案**：直接改 `project.godot`（会让 Mac 也降档，破坏视觉基线，不可接受）；按 `navigator.userAgent` 判断 iOS（脆弱，且 Android WebView 同样受益于预算下调）。

### 4. 可测性

- Python 侧：`patch_web_loader.py --check` 增加像素比封顶与分块释放的标记断言；`tools/web_loader_test.py` 新增 `exercise_mobile_viewport`，在 `deviceScaleFactor=3` 的上下文中断言 `canvas.width <= 2 * CSS 宽度`、诊断 `pixelRatioCap` 生效、对局能进入 `running`。
- GDScript 侧：把预算计算抽成纯函数 `WebDiagnostics.web_budget(safe_mode) -> Dictionary`，单元测试断言常规与稳定模式的 MSAA、阴影尺寸取值，避免只靠真实渲染验证。

## Risks / Trade-offs

- **2 倍上限在 3 倍屏上略有软化** → 采用 2.0 而非 1.0，保留大部分清晰度；稳定模式才降到 1.5。
- **关闭 MSAA 后边缘锯齿** → Web 端仍保留 `screen_space_aa`（如启用）；Mac 桌面端不受影响。
- **iOS 内存限制仍可能被其他因素触发** → 本次按实测最大项削减；保留诊断与稳定模式，若真机仍崩溃可继续用同一面板定位阶段。
- **桌面浏览器 2 倍屏同样被封顶** → 属于一致行为，且高 DPI 桌面下 2.96 MP 本来就无必要。

## Migration Plan

1. 落地 OpenSpec 变更与 spec delta。
2. 修改加载器与 GDScript 预算，补 Python 与 GDScript 测试。
3. 导出 Web 构建，打补丁，在 DPR 3 的 WebKit 中验证 canvas 尺寸与对局启动。
4. 跑逻辑测试与（可选）完整验收，确认 Mac 侧无回归。
5. 用户实机 iPhone 验证后再决定是否发布 Pages。