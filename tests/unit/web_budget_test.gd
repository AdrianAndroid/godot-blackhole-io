extends TestCase


func run() -> void:
	var normal := WebDiagnostics.web_budget(false)
	expect(int(normal.msaa_3d) == Viewport.MSAA_DISABLED, "Web 常规模式关闭 3D MSAA")
	expect(int(normal.shadow_atlas_size) == 2048, "Web 常规模式阴影图集降到 2048")
	expect(is_equal_approx(float(normal.scaling_3d_scale), 1.0), "Web 常规模式保持 3D 缩放")
	expect(bool(normal.shadows_enabled), "Web 常规模式保留方向光阴影")
	var safe := WebDiagnostics.web_budget(true)
	expect(is_equal_approx(float(safe.scaling_3d_scale), 0.75), "稳定模式把 3D 缩放降到 0.75")
	expect(not bool(safe.shadows_enabled), "稳定模式关闭方向光阴影")
	expect(int(safe.shadow_atlas_size) == 2048, "稳定模式阴影图集不超过 2048")
	expect(int(safe.msaa_3d) == int(normal.msaa_3d), "两种模式共用同一 MSAA 预算")
	var diagnostics := WebDiagnostics.new()
	diagnostics.configure_viewport(null)
	expect(not diagnostics.enabled, "非 Web 运行时不进入渲染预算分支")