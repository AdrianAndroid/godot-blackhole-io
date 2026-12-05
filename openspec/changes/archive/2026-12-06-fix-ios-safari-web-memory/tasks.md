# Tasks

## 1. 变更与规格

- [x] 1.1 建立 `openspec/changes/fix-ios-safari-web-memory/` 的 proposal、design、tasks 与 spec delta，说明渲染分辨率与加载峰值两个根因
- [x] 1.2 在 `specs/web-runtime-budget/spec.md` 固化像素比上限、Web 渲染预算与内存峰值要求

## 2. 加载器修复

- [x] 2.1 在加载器中封顶 `devicePixelRatio`：常规 2.0、稳定模式 1.5，并在 `new Engine` 之前生效
- [x] 2.2 把当前生效的像素比上限写入诊断与状态文案，便于真机确认
- [x] 2.3 `download()` 构造 Blob 后释放 `chunks`，降低加载峰值内存
- [x] 2.4 `patch_web_loader.py --check` 增加像素比封顶与分块释放标记断言

## 3. Web 渲染预算

- [x] 3.1 `WebDiagnostics` 增加纯函数 `web_budget(safe_mode)`，返回 MSAA、阴影图集与 3D scale
- [x] 3.2 `configure_viewport()` 在 Web 下关闭 3D MSAA 并把方向光阴影图集降到 2048；稳定模式叠加 scale 0.75 与关阴影
- [x] 3.3 新增单元测试覆盖常规与稳定模式预算取值，确认 Mac 桌面端不进入该分支

## 4. 验证

- [x] 4.1 导出 Web 构建并打补丁，在 `deviceScaleFactor=3` 的 WebKit 中断言 canvas ≤ 2× CSS 尺寸且对局进入 running
- [x] 4.2 断言稳定模式下 canvas ≤ 1.5× CSS 尺寸且 MSAA 关闭、阴影关闭
- [x] 4.3 跑逻辑测试确认玩法、成长、目标与视觉基线无回归
- [x] 4.4 记录真机 iPhone 待验证边界：Playwright WebKit 不等于真实 Safari