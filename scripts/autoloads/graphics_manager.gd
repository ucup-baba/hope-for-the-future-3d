extends Node

## Manages Mobile & Desktop graphics presets, 3D resolution scaling (keeping UI/HUD native HD),
## spatial foliage density, dynamic OmniLight3D budget (<= 8 per mesh on Mobile renderer),
## DoF / Glow / Shadow toggles, and persistent ConfigFile storage in user://.

const CONFIG_PATH: String = "user://graphics_settings.cfg"

const PRESETS: Dictionary = {
	"low": {
		"label": "Rendah (HP Hemat)",
		"scale": 0.78,
		"msaa": Viewport.MSAA_DISABLED,
		"fxaa": true,
		"dof": false,
		"glow": false,
		"shadows": true,
		"shadow_size": 1024,
		"shadow_distance": 32.0,
		"foliage_density": 0.28,
		"foliage_scale_boost": 1.22,
		"max_omni_lights": 3,
		"particles": false,
		"lod": 2.5,
		"target_fps": 60,
	},
	"medium": {
		"label": "Sedang (HD HP)",
		"scale": 0.88,
		"msaa": Viewport.MSAA_2X,
		"fxaa": false,
		"dof": false,
		"glow": true,
		"shadows": true,
		"shadow_size": 2048,
		"shadow_distance": 40.0,
		"foliage_density": 0.55,
		"foliage_scale_boost": 1.12,
		"max_omni_lights": 6,
		"particles": true,
		"lod": 1.5,
		"target_fps": 60,
	},
	"high": {
		"label": "Tinggi (Ultra PC)",
		"scale": 1.0,
		"msaa": Viewport.MSAA_4X,
		"fxaa": false,
		"dof": true,
		"glow": true,
		"shadows": true,
		"shadow_size": 2048,
		"shadow_distance": 52.0,
		"foliage_density": 1.0,
		"foliage_scale_boost": 1.0,
		"max_omni_lights": 24,
		"particles": true,
		"lod": 0.8,
		"target_fps": 60,
	},
}

var current_preset: String = "high"
var config: Dictionary = {}
var show_fps_overlay: bool = false
var active_omni_count: int = 0
var total_omni_count: int = 0

var touch_mode: String = "joystick" # "joystick" (Joystick Hero + Marquee) or "tapPintar" (Tap Pintar + Camera Pan)
var touch_visibility: String = "auto" # "auto", "on", "off"
var touch_detected: bool = false
var _force_mobile_preview: bool = false

var _cli_override: bool = false
var _light_cull_accum: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var is_mobile_env: bool = (OS.get_name() in ["Android", "iOS"]) or is_mobile_renderer()
	var web_touch: bool = false
	if OS.has_feature("web"):
		web_touch = bool(JavaScriptBridge.eval("('ontouchstart' in window) || (navigator.maxTouchPoints > 0) || (window.matchMedia && window.matchMedia('(pointer: coarse)').matches)", false))
	touch_detected = (OS.get_name() in ["Android", "iOS"]) or OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") or web_touch or (DisplayServer.get_name() != "headless" and DisplayServer.is_touchscreen_available())
	current_preset = "medium" if is_mobile_env else "high"
	config = (PRESETS[current_preset] as Dictionary).duplicate()

	if DisplayServer.get_name() != "headless":
		_load_settings()

	var all_args: PackedStringArray = OS.get_cmdline_args() + OS.get_cmdline_user_args()
	for arg: String in all_args:
		if arg.begins_with("--graphics="):
			var p: String = arg.substr(11).strip_edges().to_lower()
			if PRESETS.has(p):
				_cli_override = true
				current_preset = p
				config = (PRESETS[p] as Dictionary).duplicate()
		elif arg == "--show-fps":
			show_fps_overlay = true
		elif arg == "--preview-mobile":
			_cli_override = true
			_force_mobile_preview = true
			touch_detected = true
			touch_visibility = "on"
		elif arg.begins_with("--touch-mode="):
			var tm: String = arg.substr(13).strip_edges()
			touch_mode = "tapPintar" if tm == "tapPintar" else "joystick"

	call_deferred("apply_current_config", false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and not _cli_override and DisplayServer.get_name() != "headless":
		save_settings()


func is_mobile_renderer() -> bool:
	return RenderingServer.get_current_rendering_method() != "forward_plus"


func get_renderer_label() -> String:
	var m: String = RenderingServer.get_current_rendering_method()
	if m == "forward_plus":
		return "Forward+"
	if m == "mobile":
		return "Mobile"
	if m == "gl_compatibility":
		return "Compatibility"
	return m.capitalize()


func get_current_config() -> Dictionary:
	return config.duplicate()


func apply_preset(preset_name: String, persist: bool = true) -> void:
	var key: String = preset_name if PRESETS.has(preset_name) else "medium"
	current_preset = key
	config = (PRESETS[key] as Dictionary).duplicate()
	apply_current_config(persist)


func set_target_fps(fps: int) -> void:
	config["target_fps"] = clampi(fps, 30, 120)
	apply_current_config(not _cli_override)


func set_3d_scale(scale_val: float) -> void:
	config["scale"] = clampf(scale_val, 0.5, 1.0)
	apply_current_config(not _cli_override)


func set_dof(enabled: bool) -> void:
	config["dof"] = enabled
	apply_current_config(not _cli_override)


func set_shadows(enabled: bool) -> void:
	config["shadows"] = enabled
	apply_current_config(not _cli_override)


func set_glow(enabled: bool) -> void:
	config["glow"] = enabled
	apply_current_config(not _cli_override)


func set_show_fps(enabled: bool) -> void:
	show_fps_overlay = enabled
	if not _cli_override and DisplayServer.get_name() != "headless":
		save_settings()
	EventBus.graphics_settings_changed.emit(current_preset, config.duplicate())


func reapply_to_scene() -> void:
	apply_current_config(false)


func apply_current_config(persist: bool = true) -> void:
	var is_headless: bool = (DisplayServer.get_name() == "headless")
	Engine.max_fps = 0 if is_headless else int(config.get("target_fps", 60))

	var vp: Viewport = get_viewport()
	if vp != null and not is_headless:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = clampf(float(config.get("scale", 1.0)), 0.5, 1.0)
		vp.msaa_3d = int(config.get("msaa", Viewport.MSAA_2X)) as Viewport.MSAA
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if bool(config.get("fxaa", false)) else Viewport.SCREEN_SPACE_AA_DISABLED
		vp.mesh_lod_threshold = float(config.get("lod", 1.0))
		RenderingServer.directional_shadow_atlas_set_size(int(config.get("shadow_size", 2048)), true)

	if get_tree() != null:
		for s_node: Node in get_tree().get_nodes_in_group("sun"):
			if s_node is DirectionalLight3D and is_instance_valid(s_node):
				var sun: DirectionalLight3D = s_node as DirectionalLight3D
				sun.shadow_enabled = bool(config.get("shadows", true))
				sun.directional_shadow_max_distance = float(config.get("shadow_distance", 48.0))

		var env: Environment = null
		for e_node: Node in get_tree().get_nodes_in_group("world_env"):
			if e_node is WorldEnvironment and is_instance_valid(e_node):
				env = (e_node as WorldEnvironment).environment
				break
		if env == null and vp != null and vp.find_world_3d() != null:
			env = vp.find_world_3d().environment
		if env != null:
			env.glow_enabled = bool(config.get("glow", true))

	_cull_dynamic_omni_lights()
	EventBus.graphics_settings_changed.emit(current_preset, config.duplicate())

	if persist and not _cli_override and not is_headless:
		save_settings()


func _process(delta: float) -> void:
	_light_cull_accum += delta
	if _light_cull_accum >= 0.25:
		_light_cull_accum = 0.0
		_cull_dynamic_omni_lights()


func cull_lights_now() -> void:
	_cull_dynamic_omni_lights()


func _cull_dynamic_omni_lights() -> void:
	if get_tree() == null:
		return
	var focus_pos: Vector3 = Vector3.ZERO
	var hero: Node3D = get_tree().get_first_node_in_group("hero") as Node3D
	if hero != null and is_instance_valid(hero):
		focus_pos = hero.global_position
	elif get_viewport() != null and get_viewport().get_camera_3d() != null:
		focus_pos = get_viewport().get_camera_3d().global_position

	var items: Array[Dictionary] = []
	for n: Node in get_tree().get_nodes_in_group("dynamic_omni_lights"):
		if n is OmniLight3D and is_instance_valid(n):
			var ol: OmniLight3D = n as OmniLight3D
			var d2: float = focus_pos.distance_squared_to(ol.global_position)
			items.append({"light": ol, "d2": d2})

	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["d2"]) < float(b["d2"])
	)
	var max_lights: int = maxi(1, int(config.get("max_omni_lights", 6)))
	total_omni_count = items.size()
	var active: int = 0
	for i: int in range(items.size()):
		var ol: OmniLight3D = items[i]["light"] as OmniLight3D
		var allow: bool = (i < max_lights)
		ol.visible = allow
		if allow:
			active += 1
	active_omni_count = active


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("graphics", "preset", current_preset)
	cfg.set_value("graphics", "show_fps", show_fps_overlay)
	cfg.set_value("graphics", "scale", float(config.get("scale", 1.0)))
	cfg.set_value("graphics", "target_fps", int(config.get("target_fps", 60)))
	cfg.set_value("graphics", "dof", bool(config.get("dof", false)))
	cfg.set_value("graphics", "shadows", bool(config.get("shadows", true)))
	cfg.set_value("graphics", "glow", bool(config.get("glow", true)))
	cfg.set_value("controls", "touch_mode", touch_mode)
	cfg.set_value("controls", "touch_visibility", touch_visibility)
	cfg.save(CONFIG_PATH)


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) != OK:
		return
	var saved_p: String = str(cfg.get_value("graphics", "preset", current_preset))
	if PRESETS.has(saved_p):
		current_preset = saved_p
		config = (PRESETS[saved_p] as Dictionary).duplicate()
	show_fps_overlay = bool(cfg.get_value("graphics", "show_fps", false))
	config["scale"] = clampf(float(cfg.get_value("graphics", "scale", config["scale"])), 0.5, 1.0)
	config["target_fps"] = clampi(int(cfg.get_value("graphics", "target_fps", config["target_fps"])), 30, 120)
	config["dof"] = bool(cfg.get_value("graphics", "dof", config["dof"]))
	config["shadows"] = bool(cfg.get_value("graphics", "shadows", config["shadows"]))
	config["glow"] = bool(cfg.get_value("graphics", "glow", config["glow"]))
	var tm: String = str(cfg.get_value("controls", "touch_mode", touch_mode))
	touch_mode = "tapPintar" if tm == "tapPintar" else "joystick"
	var tv: String = str(cfg.get_value("controls", "touch_visibility", touch_visibility))
	touch_visibility = tv if tv in ["auto", "on", "off"] else "auto"


func is_touch_ui_active() -> bool:
	return _force_mobile_preview or touch_visibility == "on" or (touch_visibility == "auto" and touch_detected)


func notify_touch_seen() -> void:
	if touch_detected:
		return
	touch_detected = true
	EventBus.touch_controls_changed.emit(touch_mode, touch_visibility, is_touch_ui_active())


func set_touch_mode(mode: String, persist: bool = true) -> void:
	touch_mode = "tapPintar" if mode == "tapPintar" else "joystick"
	if persist and not _cli_override and DisplayServer.get_name() != "headless":
		save_settings()
	EventBus.touch_controls_changed.emit(touch_mode, touch_visibility, is_touch_ui_active())


func set_touch_visibility(vis: String, persist: bool = true) -> void:
	touch_visibility = vis if vis in ["auto", "on", "off"] else "auto"
	_force_mobile_preview = (touch_visibility == "on")
	if persist and not _cli_override and DisplayServer.get_name() != "headless":
		save_settings()
	EventBus.touch_controls_changed.emit(touch_mode, touch_visibility, is_touch_ui_active())


func get_perf_stats() -> Dictionary:
	return {
		"fps": int(Performance.get_monitor(Performance.TIME_FPS)),
		"draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"primitives": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		"vram_mb": float(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / 1048576.0,
		"renderer": get_renderer_label(),
		"preset": current_preset,
		"scale_pct": int(round(float(config.get("scale", 1.0)) * 100.0)),
		"active_lights": active_omni_count,
		"total_lights": total_omni_count,
	}
