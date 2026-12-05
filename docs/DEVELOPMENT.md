# 开发与自动验收

## 阶段提交

每个实现阶段在自动检查通过后创建 `feat: <阶段名>` 或对应修复本地提交；提交只包含该阶段已验证的源码、正式资源、测试和文档。推送和 Pages 发布仅在有当次明确指令时执行。

原始候选 ZIP、预览和授权清单入库；`assets/candidates/*/extracted/`、参考视频、`.godot/` 与 `artifacts/` 保持本地，不提交。不得通过覆盖原始素材修复正式资源。

## 工程基线

- Godot：4.7.2，路径 `/usr/local/bin/godot`。
- 渲染：OpenGL Compatibility，实时 3D；432×960，固定 9:20 竖屏比例。
- 逻辑：GDScript，XZ 地面平面；不采用刚体驱动物体吞噬。
- 操作：鼠标左键或单指拖动浮动摇杆；Esc 暂停/继续，C 切换投影，M 静音。
- 测试：项目内 GDScript 固定步进入口，不要求用户手工参与。
- 画质优先；性能组只报告采样，不设 30/60 FPS 通过门槛。

## 一键完整验收

```bash
python3 -I tools/acceptance.py
```

入口依次运行编辑器导入、全部逻辑（含 100 个固定种子）、预期失败自检、20 局混合结局 soak、13 检查点双投影真实截图、城市投影/分区、真实故障截图及独立重放、性能采样、当前源码 Web 导出及真实 Chrome 断点续传/缓存复用/连续中断恢复测试和素材审计。任一必需组失败均返回非零。

汇总：

- `artifacts/acceptance/summary.json`
- `artifacts/acceptance/summary.md`
- `artifacts/acceptance/<组名>.log`

干净提交验收使用：

```bash
python3 -I tools/acceptance.py --require-clean
```

验证汇总器自身能把必需组失败转换为退出码 1：

```bash
python3 -I tools/acceptance.py --verify-failure-exit
# 预期命令退出码为 1，并生成 passed=false 的汇总。
```

## 分组检查

```bash
/usr/local/bin/godot --headless --path . --editor --quit
/usr/local/bin/godot --headless --path . --script res://tests/smoke_test.gd
/usr/local/bin/godot --headless --path . --script res://tests/test_runner.gd -- --group=all --report=logic.json
/usr/local/bin/godot --headless --path . --script res://tests/test_runner.gd -- --group=unit --filter=swallowing_growth --report=swallowing_growth.json
/usr/local/bin/godot --headless --path . --script res://tests/test_runner.gd -- --group=integration --filter=soak --report=soak.json
/usr/local/bin/godot --headless --path . --script res://tests/test_runner.gd -- --group=unit --filter=input_controller --self-test-fail --report=self_test_failure.json
```

最后一条是故意失败自检，预期退出码 1；报告必须包含 `intentional_failure`。测试发现按文件名排序，编译失败、实例创建失败、零断言和空测试集都不能视为通过。`--skip=soak` 可在开发时拆分长 soak 组；正式完整验收不会跳过。

自动整局只通过 `AutoDriver` 选择输入并调用真实 `GameSession.step`。覆盖终点塔胜利、追逐大型对手被吞、自然 600 秒超时，以及暂停、鼠标/触摸、双投影和多重击倒组合。详细 20 局结果见 `artifacts/soak_matches.json`。

## 城市、围栏与音频

- 城市生成版本为 5。16 米道路街区仍保留，但街区内部按 L、庭院、扇形等不规则组团布置低层建筑；大型锚点使用相关高楼配对和低层附属楼，模型逐栋选择，保留道路、空地、出生点和高塔净空。
- 建筑材质使用原始 Kenney CC0 色板的蓝、橙、粉派生版本，复用已有布局 variant，不改变生成器随机调用、对象 ID 或布局签名。色板生成、来源和哈希见 `assets/game/ASSETS.md`；完整验收同时校验三个文件及确定性重建结果。
- 每个十字路口的四个入口各有 8 条灰白细纹，全部条纹共用一个 `MultiMeshInstance3D`、BoxMesh 和材质，不新增逐条纹节点。斑马线高度为 y=0.084，仅作为道路表面的视觉标记，不增加碰撞、可吞对象或生成器随机调用。
- 外缘和水岸使用 Kenney City Kit Suburban 的 `fence.glb`，注册为 `perimeter_fence`，缩放 1.5、footprint radius 0.36，一级黑洞严格半径判定可吞。围栏是普通 `Swallowable`，继续走认领、下沉、一次结算事务，不增加实体阻挡，也不改变水面自由通行。
- `AudioManager` 保留 6 个基础事件音，并新增大型建筑、围栏吞噬音和城市、移动、临水三层循环。小物件按稳定物体 ID 做轻微确定性音高变化；环境音不进入玩法事件计数或随机流。
- 新音频的来源、固定种子生成方式和 SHA-256 见 `assets/game/ASSETS.md`；复现工具为 `tools/generate_atmosphere.py`。

## 输入与镜头调试

- `InputController.handle_event()` 可直接注入鼠标、触摸、拖动和取消事件；`input_vector`、活动触摸 ID 和摇杆状态可断言。
- 第二指不夺取活动触摸 ID；取消、暂停和结算必须清输入。
- `FollowCamera.snapshot()` 提供投影、位置和观察范围。默认偏移为 `(7, 14.5, 11)`，透视 FOV 为 32°、初始正交 size 为 12，形成约 48° 俯角的斜向近景。玩家初始速度为 5.2，满级速度为 17.212；镜头在半径 1.0 前保持 zoom 1.0，之后逐渐拉远，满级 zoom 为 3.31。移动速度和镜头观察范围不再共用同一条前期曲线，吞噬资格和奖励仍由各自规则决定。
- 鼠标/触摸输入通过 `screen_to_ground()` 转成镜头相对方位；AutoDriver 继续使用世界坐标。投影切换不修改玩法状态。
- 遮挡淡出同时检查黑洞附近建筑和相机到黑洞之间的楼体，避免斜视角被相邻建筑挡住；它只修改表现材质与阴影。道路模型实际顶面为 y=0.08，洞口光晕、黑盘、厚环和外缘分别位于 y=0.090、0.105、0.135、0.150，避免大型黑洞被路砖穿入；这些只是渲染层高度，不改变逻辑位置或吞噬判定。
- `tests/integration/match_controls_test.gd` 用同一完整输入轨迹分别运行透视和正交，并比较最终逻辑快照。
- `input_edge` 截图把玩家和摇杆放在地图角落；`occlusion` 检查大型不可吞建筑遮挡，`water_hole` 检查水面黑洞。HUD 的 `safe_rects` 不得超出 432×960。

## 真实视觉回归

普通比较（不得改写基线）：

```bash
/usr/local/bin/godot --path . --script res://tests/visual/visual_regression.gd
/usr/local/bin/godot --path . --script res://tests/visual/projection_baseline_test.gd
/usr/local/bin/godot --path . --script res://tests/visual/city_sample_test.gd
```

13 个检查点为首页、初始、成长、普通物件下沉、一级围栏下沉、满级、二重击倒、终点塔、胜利、失败、地图边缘输入、不可吞建筑遮挡和水面黑洞。每个检查点分别保存透视和正交，共 26 张基线。固定种子为 `20261115`，黑洞与终点塔固定动画时刻为 `2.0`；不得用 headless 截图替代。

每通道容差为 `0.04`，允许变化像素比例为 `1%`。截图前最多读取 16 个真实渲染帧，必须出现两张完整像素数据一致的连续帧，避免把消失物体的瞬时旧阴影录成基线；无法在上限内稳定也判失败。报告中的 `rendered_frames` 记录实际等待帧数。普通模式缺基线、缺检查点、超容差、投影前后逻辑快照变化、基线 SHA-256 被改写或 HUD 越界均失败。

- 基线：`tests/baselines/`
- 实际图和差异图：`artifacts/visual/regression/`
- 报告：`artifacts/visual/regression/report.json`

只有审查实际图后才显式更新：

```bash
/usr/local/bin/godot --path . --script res://tests/visual/visual_regression.gd -- --update-baselines
/usr/local/bin/godot --path . --script res://tests/visual/projection_baseline_test.gd -- --update-baselines
```

完整回归更新会保留每个标签的 `_before.png`、`_after.png` 和 `artifacts/visual/baseline_updates/report.json`。更新后必须再运行不带参数的普通比较。

当前 Mac 使用 OpenGL Compatibility，避开 Intel UHD 630 / MoltenVK 的 compute pipeline 初始化错误。真实渲染日志仍完整保留；资源加载提示等警告不会被描述为不存在。

## 故障保存与重放

驱动达到 tick 上限会自动保存：种子、生成版本、布局签名、驱动模式、固定 delta、逐 tick 输入、最近 30 个事件、逻辑快照、观察结果和失败退出码。真实图形测试还会保存截图。

```bash
/usr/local/bin/godot --headless --path . --script res://tests/test_runner.gd -- --group=integration --filter=fault_replay --report=fault_replay.json
/usr/local/bin/godot --path . --script res://tests/test_runner.gd -- --group=integration --filter=fault_replay --report=fault_visual.json
/usr/local/bin/godot --headless --path . --script res://tests/gameplay/replay_failure.gd -- --report=artifacts/failures/self_test_tick_limit.json
```

重放器从种子重建城市，仅回放输入轨迹，比较布局签名、最终快照和故障类别，结果写入 `artifacts/failures/*_replay.json`。自检使用有界驱动故障夹具，不直接写完成度或结局。普通物件结算后的模型使用帧末 `queue_free()`；`spawn_manager_test` 在真实 SceneTree 中以 WeakRef 验证节点排队删除、下一帧销毁且不补生成，避免在 gameplay/physics 回调内立即释放渲染子树。高速 AutoDriver 每 120 个手动 tick 让出一次真实帧以排空退休模型，等待期间 `automatic=false`，不额外推进玩法或随机序列。

## 性能采样

```bash
/usr/local/bin/godot --path . --script res://tests/performance/performance_sample.gd
```

普通城市 120 帧、连续吞噬 240 帧、额外 144 栋建筑的高密度场景 120 帧；四个对手保持活动。报告实际帧时间 min/p50/p95/p99/max/mean、绘制调用、图元、节点、资源、静态内存和系统可用内存：

- `artifacts/performance/report.json`
- `artifacts/performance/high_density.png`

样本数和报告完整性是通过条件，帧率数值不是通过门槛。

## GitHub Pages Web 演示

### 层次与边界

- **Mac 桌面端是主开发环境**：逻辑、100 种子、完整对局、soak、故障重放、26 张真实视觉回归和性能采样仍在 Mac 执行。
- **GitHub Pages 是衍生演示环境**：同一源码的无多线程 Web 导出，只用于浏览器体验，不替代上述 Mac 验收。
- Web 需要支持 WebGL 2 的现代浏览器。浏览器效果、加载时间与性能不属于 Mac 像素基线，也不证明未来抖音小游戏兼容性。
- `variant/thread_support=false`，因此不依赖 GitHub Pages 无法自定义的 COOP/COEP 响应头。

### 字体子集与启动测量

运行界面加载 `assets/game/fonts/NotoSansSC-Game.ttf`，原始完整字体只用于来源审计和再生成，不进入 Web PCK。子集保留 327 个运行字符、完整可打印 ASCII 和 `wght` 可变字重；没有删减 UI 文案或降低模型、纹理质量。

```bash
# 字符来源变化后重新生成；正常开发只校验已提交子集
python3 -I tools/subset_font.py
python3 -I tools/subset_font.py --check
```

生成器读取 `scripts/**/*.gd` 和字体覆盖测试，使用 fontTools 4.51.0；完整素材审计会重新生成到内存并逐字节比较，防止新增动态文案后漏更新。授权、大小与 SHA-256 见 `assets/game/ASSETS.md`。

本地 Web 原始文件对比：

| 资源 | 优化前 | 优化后 |
| --- | ---: | ---: |
| `play.pck` | 14,585,320 字节 | 1,441,568 字节 |
| WASM + PCK + JavaScript | 54,379,889 字节 | 41,236,137 字节 |

2026-11-16 在同一台 Mac、同一 Chrome 测试脚本和各自全新浏览器上下文中的公网冷启动样本：

| 指标 | 优化前 | 优化后 |
| --- | ---: | ---: |
| 导航到 loading 消失 | 72.615 秒 | 39.183 秒 |
| WASM + PCK + JavaScript 实际传输 | 24,805,018 字节 | 11,667,284 字节 |
| PCK Resource Timing 耗时 | 65.598 秒 | 3.251 秒 |

独立 `play.html` 优化后冷启动样本为 45.818 秒，两种入口均通过实际开始、移动、投影和暂停检查。网络秒数只代表上述样本，不是设备性能承诺；核心传输量减少 53.0% 是更稳定的结构性指标。

`tools/web_smoke.py` 的 `startup_seconds` 记录外部导航到 Godot `#status` 消失，`engine_ready_ms` 记录游戏页面自身的 `performance.now()`；`resources` 保存 Resource Timing 的传输量、解码体积、耗时与发起类型。`elapsed_seconds` 还包含固定等待、点击和移动，不能当作纯启动时间。公网优化前后使用同一脚本和新的浏览器上下文测量，报告分别保存在 `artifacts/web/startup-before/` 与最终复验目录。

### 可恢复加载与版本缓存

Godot 默认加载器会把单个文件自动重试四次，并在每次请求时把该文件的下载计数归零；WASM 流式编译失败还会退回 ArrayBuffer 再读取。发布工作流因此在导出后运行 `tools/patch_web_loader.py`，只修改生成的 `play.html` 和介绍页中的版本参数，不改 Godot 引擎或玩法：

- JavaScript、WASM、PCK 发布为带完整提交 SHA 的独立文件名，介绍页 iframe 也带版本参数。Pages 保留最近 24 小时的版本化资源，防止旧缓存 HTML 指向已经替换的固定文件名；固定文件仍保留当前版本，兼容修复前的缓存页面。
- 启动引擎前下载完整 PCK/WASM，校验发布清单中的字节数和构建时计算的 SHA-256，阻止新旧资源混用。
- 网络流中断后使用 HTTP Range 从已接收字节继续，进度不归零；连续失败会显示原因和手动重试按钮，不自动整页刷新。
- 完整资源写入按版本隔离的 Cache Storage；同一版本刷新或再次打开时直接复用，引擎初始化不再访问网络。旧版本缓存只在成功启动后清理。
- 下载和 WebGL 初始化分别显示状态。缓存不可用或写满时，当前会话仍使用内存中的完整资源启动。
- 下载失败的手动重试保留内存中的完整资源。Godot 的初始化 Promise 跨 Engine 实例共享，因此引擎启动失败后，按钮会明确提示并在用户点击时手动刷新页面以重置引擎闭包；不会自动刷新，完整缓存资源也不会重新下载。
- 加载器在引擎初始化前把 `window.devicePixelRatio` 的有效值封顶为常规 2.0、稳定模式 1.5。iPhone 的 3 倍屏原本会产生 1170×2532（2.96 MP）的后备缓冲，封顶后为 780×1688（1.32 MP），稳定模式为 585×1266（0.74 MP）；下载完成的资源在构造 Blob 后立即释放分块数组，避免校验阶段再驻留一份 39 MB 级 WASM 副本。状态文案与诊断快照会显示当前渲染比上限。
- Web 端统一使用较低渲染预算：关闭 3D MSAA、方向光阴影图集 2048，并把预算写入诊断快照的 `renderBudget`；稳定模式额外把 3D 缩放降到 0.75 并关闭方向光阴影。Mac 桌面端不进入该分支，`project.godot` 的 4× MSAA 与 4096 阴影保持不变。
- 当前标签页的 `sessionStorage` 保存少量启动阶段、2 秒玩法快照、即时最后吞噬和浏览器/WebGL 故障记录，不向外部服务发送。吞噬事件在模型退休前同步留证，避免下一次心跳前中断丢失现场。运行或初始化中的异常中断会在下次启动创建 WebGL 上下文前关闭 canvas 抗锯齿，并使用 75% 3D 分辨率、关闭 MSAA/阴影和静音；连续第二次异常中断会停止自动启动，必须由用户点击“重试稳定模式”。正常 `pagehide`/手动刷新不计为异常，但已有运行时异常或 WebGL context loss 会跨恢复导航保留；同源 `BroadcastChannel` 握手可识别仍在运行的原标签页，避免复制标签页误计为中断，探测不到原页面时仍按中断保护处理。稳定模式不改变玩法状态或随机序列。浏览器进程自身崩溃无法由 JavaScript 阻止，本机制只负责留证、降低恢复负载和阻止后续连续初始化。

`tools/web_loader_test.py` 使用真实 Chrome 和可中断的本地 HTTP 服务，故意在版本化 WASM 的 2 MiB 处断开，要求下一请求从准确字节恢复、每次页面加载内的进度分别单调、引擎成功启动，并在同浏览器刷新时确认 WASM/PCK 没有新增网络请求。`mobile_viewport` 用例用 390×844 / `deviceScaleFactor=3` / `is_mobile` 的上下文模拟 iPhone，要求常规模式 canvas 不超过 2 倍 CSS 尺寸（实测 780×1688，1.32 MP）、稳定模式不超过 1.5 倍（实测 585×1266，0.74 MP），并校验诊断快照里的 `renderBudget` 为 MSAA 关闭、阴影 2048。另一个故障用例在引擎实际初始化完成后注入一次 startGame 拒绝，要求点击“重新初始化”发生一次手动导航、复用缓存并成功恢复。连续中断用例抑制 `pagehide` 的干净退出标记，模拟 WebContent 崩溃留下的状态，验证跨页故障/吞噬记录、稳定模式真实渲染参数、第二次中断阻断、无导航的手动稳定重试，以及正常刷新不误判。额外用例驱动物体真实吞噬并在下一次心跳前立即中断，验证最后吞噬已同步写入；让 `startGame()` 保持 pending 后连续中断，验证初始化阶段同样计入恢复保护；在 context loss 后执行正常手动刷新，验证故障不会被 `pagehide` 清除；捕获 WebGL 创建参数验证稳定模式在引擎初始化前关闭 antialias，并检查实际阴影状态。另有 `window.open` 同源复制标签页控制，验证仍存活的原页面不会导致新页面误计中断。故障用例只豁免各自精确预期的断网或注入错误日志；其它 console error 仍判失败。正常 `web_smoke.py` 路径不接受 console error。

`tools/verify_web_loader.py` 串联当前源码导出、发布 patch、静态标记检查和上述故障测试；完整验收的 `web_loader` 组调用该入口，报告保存为 `artifacts/web/acceptance-loader/report.json`。

### 本地导出与浏览器验证

```bash
/usr/local/bin/godot --headless --path . --editor --quit
python3 -I tools/subset_font.py --check
mkdir -p build/web
/usr/local/bin/godot --headless --path . --export-release "Web / GitHub Pages" build/web/play.html
cp web/index.html build/web/index.html
python3 -I tools/patch_web_loader.py --input build/web/play.html --index build/web/index.html --version local
touch build/web/.nojekyll
python3 -I -m http.server 8765 --bind 127.0.0.1 --directory build/web
```

不能用 `file://` 判断 Web 导出是否可用。服务启动后，在另一个终端运行真实 Chrome 冒烟测试：

```bash
python3 -I tools/web_smoke.py --url http://127.0.0.1:8765/ --output artifacts/web/local
python3 -I tools/web_smoke.py --url http://127.0.0.1:8765/play.html --output artifacts/web/direct
```

测试依赖 Playwright、Pillow 和本机 Chrome；可加 `--headless`。它检查无多线程配置、WASM/PCK/JavaScript 请求、console/page error、canvas 非空渲染，并实际点击开始、拖动、切换投影、暂停和静音。首页 iframe 与直接打开 `play.html` 分别验证，截图及 JSON 报告只写入 `artifacts/web/`。

`build/web/` 是导出产物，不进入 Git。当前原始文件约为 38 MiB WASM + 1.4 MiB PCK；GitHub Pages 会提供 gzip，真实传输量以浏览器 Resource Timing 为准。

### 自动部署

`.github/workflows/pages.yml` 在 `main` 推送或手动触发时运行：下载指定版本的官方 Godot Linux 引擎与导出模板、导入资源、导出 Web、复制介绍页、加入可恢复的版本化加载器并校验 patch 标记和文件，再把纯运行文件提交到独立的 `gh-pages` 分支。发布时按 Git 提交时间保留最近 24 小时的 SHA 版本化资源，旧文件随后自动从站点工作树清理。仓库 Pages 使用 **`gh-pages` / 根目录** 作为发布源；`main` 始终保持源码与 Mac 开发结构，Web 构建产物不会进入 `main`。分支更新后由 GitHub Pages 完成公开站点构建。

公开地址：

- 介绍与嵌入演示：`https://adrianandroid.github.io/godot-blackhole-io/`
- 独立游戏画面：`https://adrianandroid.github.io/godot-blackhole-io/play.html`

部署后可用同一个 `tools/web_smoke.py` 指向上述公网地址复验。Pages 工作流成功不等于 Mac 完整验收已通过，两类证据分别保留。

## 验证边界

- Mac 原型不证明未来抖音小游戏兼容性。
- 像素回归验证预设视觉不变量，不证明主观美术与参考视频完全一致。
- 音效测试验证资源、事件次数、静音和玩法继续，不替代主观听感评审。
