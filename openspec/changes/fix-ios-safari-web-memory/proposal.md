# Proposal

## Why

iPhone 通过 Safari 打开 GitHub Pages 上的游戏时，页面重复加载并崩溃，无法正常游玩。

实测定位到两个叠加因素：

- **渲染分辨率失控**：Web 导出使用 `html/canvas_resize_policy=2 (Adaptive)`，canvas 后备缓冲按 `CSS 尺寸 × devicePixelRatio` 计算。iPhone 的 DPR 为 3，390×844 的视口产生 **1170×2532 = 2.96 MP** 的后备缓冲，是 432×960 设计基准（0.41 MP）的 7.2 倍像素；叠加 `msaa_3d=2`（4× MSAA）与 4096×4096 方向光阴影，主渲染目标与阴影贴图合计占用超过 170 MB 显存。
- **加载阶段内存峰值过高**：加载器把 39.5 MB 的 WASM 完整读入 `chunks` 数组，构造 Blob 后再用 `blob.arrayBuffer()` 复制一次做 SHA-256 校验，加载期间同时存在约 3 份全量副本。

iOS Safari 在内存压力下会终止 WebContent 进程并自动重新加载页面，重新加载又会重新下载资源，形成"重复加载 → 再崩溃"的循环。现有"稳定模式"只降低 3D scale 与关闭 MSAA/阴影，没有降低 canvas 分辨率，也没有减少加载峰值，因此在 iPhone 上不足以跳出循环。

## What Changes

- 在 Web 加载器中限制 `devicePixelRatio`：常规上限 2.0，稳定模式上限 1.5，使 iPhone 后备缓冲从 2.96 MP 降到 1.32 MP（约 44%）与 0.74 MP。
- 加载器在构造 Blob 后立即释放 `chunks`，并在校验完成后不再保留额外的 ArrayBuffer 副本，降低加载期峰值内存。
- Web 端渲染预算：在 Web 导出运行时关闭 3D MSAA 并把方向光阴影图集从 4096 降到 2048；稳定模式再叠加 3D scale 0.75 与关闭阴影。Mac 桌面端保持现有高画质，不受影响。
- Web 诊断面板与安全模式提示补充当前像素比上限，便于在真机上确认生效。

## Impact

- 修改：`tools/patch_web_loader.py`、`scripts/core/web_diagnostics.gd`、`tools/web_loader_test.py`、`docs/DEVELOPMENT.md`、`openspec` 文档。
- 不修改：任何玩法规则、随机生成、成长与目标数值、视觉基线。
- 不影响：Mac 桌面端画质与 `tests/baselines/`；Web 端仅降低抗锯齿与阴影分辨率，画面构图与配色不变。
- 不在本次范围：抖音/小游戏适配、真机 iOS 自动化、Service Worker 离线缓存。