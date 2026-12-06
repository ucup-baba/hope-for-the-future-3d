extends Node

## Manages Mobile & Desktop graphics presets, 3D resolution scaling (keeping UI/HUD native HD),
## spatial foliage density, dynamic OmniLight3D budget (<= 8 per mesh on Mobile renderer),
## DoF / Glow / Shadow toggles, and persistent ConfigFile storage in user://.

const CONFIG_PATH: String = "user://graphics_settings.cfg"
const PRESET_ORDER: Array[String] = ["ultra_low", "low", "medium", "high"]

const PRESETS: Dictionary = {
	"ultra_low": {
		"label": "Sangat Ringan (HP Hemat)",
		"scale": 0.68,
		"msaa": Viewport.MSAA_DISABLED,
		"fxaa": false,
		"dof": false,
		"glow": false,
		"shadows": false,
		"shadow_size": 512,
		"shadow_mode": DirectionalLight3D.SHADOW_ORTHOGONAL,
		"shadow_distance": 24.0,
		"foliage_density": 0.14,
		"foliage_scale_boost": 1.32,
		"max_omni_lights": 1,
		"particles": false,
		"lod": 3.2,
		"target_fps": 60,
		"fog": false,
		"fast_water": true,
		"inner_mist": false,
	},
	"low": {
		"label": "Rendah (HP Hemat)",
		"scale": 0.78,
		"msaa": Viewport.MSAA_DISABLED,
		"fxaa": false,
		"dof": false,
		"glow": false,
		"shadows": true,
		"shadow_size": 1024,
		"shadow_mode": DirectionalLight3D.SHADOW_ORTHOGONAL,
		"shadow_distance": 30.0,
		"foliage_density": 0.24,
		"foliage_scale_boost": 1.26,
		"max_omni_lights": 3,
		"particles": false,
		"lod": 2.5,
		"target_fps": 60,
		"fog": true,
		"fast_water": true,
		"inner_mist": true,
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
		"shadow_mode": DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
		"shadow_distance": 38.0,
		"foliage_density": 0.45,
		"foliage_scale_boost": 1.16,
		"max_omni_lights": 6,
		"particles": true,
		"lod": 1.5,
		"target_fps": 60,
		"fog": true,
		"fast_water": false,
		"inner_mist": true,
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
		"shadow_mode": DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS,
		"shadow_distance": 52.0,
		"foliage_density": 1.0,
		"foliage_scale_boost": 1.0,
		"max_omni_lights": 24,
		"particles": true,
		"lod": 0.8,
		"target_fps": 60,
		"fog": true,
		"fast_water": false,
		"inner_mist": true,
	},
}

var current_preset: String = "high"
var config: Dictionary = {}
var auto_graphics: bool = true
var device_profile: Dictionary = {}
var detected_os_preset: String = "high"
var show_fps_overlay: bool = false
var active_omni_count: int = 0
var total_omni_count: int = 0

var touch_mode: String = "joystick" # "joystick" (Joystick Hero + Marquee) or "tapPintar" (Tap Pintar + Camera Pan)
var touch_visibility: String = "auto" # "auto", "on", "off"
var touch_detected: bool = false
var _force_mobile_preview: bool = false

var _cli_override: bool = false
var _manual_glow_override: bool = false
var _light_cull_accum: float = 0.0
var _fps_sample_accum: float = 0.0
var _fps_sample_frames: int = 0
var _fps_low_windows: int = 0
var _fps_stepdown_cooldown: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	device_profile = detect_device_profile()
	detected_os_preset = classify_device_tier(device_profile)
	var web_touch: bool = false
	if OS.has_feature("web"):
		web_touch = bool(JavaScriptBridge.eval("('ontouchstart' in window) || (navigator.maxTouchPoints > 0) || (window.matchMedia && window.matchMedia('(pointer: coarse)').matches)", false))
	touch_detected = bool(device_profile.get("is_mobile", false)) or (OS.get_name() in ["Android", "iOS"]) or OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") or web_touch or (DisplayServer.get_name() != "headless" and DisplayServer.is_touchscreen_available())
	auto_graphics = true
	current_preset = detected_os_preset
	config = (PRESETS[current_preset] as Dictionary).duplicate()

	if DisplayServer.get_name() != "headless":
		_load_settings()

	var all_args: PackedStringArray = OS.get_cmdline_args() + OS.get_cmdline_user_args()
	for arg: String in all_args:
		if arg.begins_with("--graphics="):
			var p: String = arg.substr(11).strip_edges().to_lower()
			if PRESETS.has(p):
				_cli_override = true
				auto_graphics = false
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


func apply_preset(preset_name: String, persist: bool = true, from_auto: bool = false) -> void:
	var key: String = preset_name if PRESETS.has(preset_name) else "low"
	if not from_auto and persist:
		auto_graphics = false
	_manual_glow_override = false
	current_preset = key
	config = (PRESETS[key] as Dictionary).duplicate()
	apply_current_config(persist)


func set_auto_graphics(enabled: bool, persist: bool = true) -> void:
	auto_graphics = enabled
	_fps_low_windows = 0
	_fps_sample_accum = 0.0
	_fps_sample_frames = 0
	if auto_graphics:
		if device_profile.is_empty():
			device_profile = detect_device_profile()
		detected_os_preset = classify_device_tier(device_profile)
		apply_preset(detected_os_preset, persist, true)
	else:
		if persist and not _cli_override and DisplayServer.get_name() != "headless":
			save_settings()
		EventBus.graphics_settings_changed.emit(current_preset, config.duplicate())


func set_target_fps(fps: int) -> void:
	auto_graphics = false
	config["target_fps"] = clampi(fps, 30, 120)
	apply_current_config(not _cli_override)


func set_3d_scale(scale_val: float) -> void:
	auto_graphics = false
	config["scale"] = clampf(scale_val, 0.5, 1.0)
	apply_current_config(not _cli_override)


func set_dof(enabled: bool) -> void:
	auto_graphics = false
	config["dof"] = enabled
	apply_current_config(not _cli_override)


func set_shadows(enabled: bool) -> void:
	auto_graphics = false
	config["shadows"] = enabled
	apply_current_config(not _cli_override)


func set_glow(enabled: bool) -> void:
	auto_graphics = false
	_manual_glow_override = true
	config["glow"] = enabled
	apply_current_config(not _cli_override)


func is_mobile_device() -> bool:
	var os_name: String = str(device_profile.get("os", "")).to_lower()
	return bool(device_profile.get("is_mobile", false)) or (os_name in ["android", "ios", "mobile"]) or (OS.get_name() in ["Android", "iOS"]) or OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")


func get_device_summary() -> String:
	var prof: Dictionary = device_profile if not device_profile.is_empty() else detect_device_profile()
	var os_raw: String = str(prof.get("os", "desktop")).to_lower()
	var os_label: String = "Desktop"
	if os_raw == "android":
		os_label = "Android Web" if OS.has_feature("web") else "Android"
	elif os_raw == "ios":
		os_label = "iOS Web" if OS.has_feature("web") else "iOS"
	elif os_raw == "mobile":
		os_label = "Mobile Web" if OS.has_feature("web") else "Mobile"
	elif OS.has_feature("web"):
		os_label = "Desktop Web"
	var parts: Array[String] = [os_label]
	var mem_gb: float = float(prof.get("mem_gb", 0.0))
	if mem_gb > 0.0:
		parts.append("%dGB RAM" % int(round(mem_gb)))
	var cores: int = int(prof.get("cores", 0))
	if cores > 0:
		parts.append("%d Core" % cores)
	return " · ".join(parts)


static func classify_device_tier(profile: Dictionary) -> String:
	var os_name: String = str(profile.get("os", "desktop")).to_lower()
	var is_mob: bool = bool(profile.get("is_mobile", false)) or (os_name in ["android", "ios", "mobile"])
	if not is_mob:
		return "high"

	var cores: int = int(profile.get("cores", 4))
	var mem_gb: float = float(profile.get("mem_gb", 0.0))
	var gpu: String = str(profile.get("gpu", "")).to_lower()

	var weak_re := RegEx.create_from_string("swiftshader|llvmpipe|mali-4|mali-t|powervr|adreno[^0-9]*5[0-9]{2}|adreno[^0-9]*61[0-9]")
	var is_weak_gpu: bool = (weak_re != null and weak_re.search(gpu) != null)
	if (mem_gb > 0.0 and mem_gb <= 3.0) or cores <= 4 or is_weak_gpu:
		return "ultra_low"

	var strong_re := RegEx.create_from_string("adreno[^0-9]*[78][0-9]{2}|immortalis|xclipse|mali-g7[12][0-9]|apple gpu")
	var is_strong_gpu: bool = (strong_re != null and strong_re.search(gpu) != null)
	if (os_name == "ios" and cores >= 6) or (mem_gb >= 8.0 and cores >= 8 and is_strong_gpu):
		return "medium"

	return "low"


func detect_device_profile() -> Dictionary:
	if OS.has_feature("web"):
		var raw_json: String = str(JavaScriptBridge.eval("window.__hftfDeviceProfile ? JSON.stringify(window.__hftfDeviceProfile) : ''", false))
		if raw_json != "":
			var parsed: Variant = JSON.parse_string(raw_json)
			if parsed is Dictionary:
				var d: Dictionary = parsed as Dictionary
				return {
					"os": str(d.get("os", "desktop")).to_lower(),
					"is_mobile": bool(d.get("isMobile", false)),
					"cores": maxi(1, int(d.get("cores", 4))),
					"mem_gb": float(d.get("memGb", 0.0)),
					"gpu": str(d.get("gpu", "")),
					"native_dpr": float(d.get("nativeDpr", 1.0)),
					"capped_dpr": float(d.get("cappedDpr", 1.0)),
				}

	var raw_os: String = OS.get_name()
	var os_tag: String = "desktop"
	if raw_os == "Android" or OS.has_feature("web_android"):
		os_tag = "android"
	elif raw_os == "iOS" or OS.has_feature("web_ios"):
		os_tag = "ios"
	elif OS.has_feature("mobile"):
		os_tag = "mobile"

	var mob_flag: bool = (os_tag != "desktop") or (raw_os in ["Android", "iOS"]) or OS.has_feature("mobile")
	var gpu_name: String = ""
	if DisplayServer.get_name() != "headless":
		gpu_name = RenderingServer.get_video_adapter_name()
	return {
		"os": os_tag,
		"is_mobile": mob_flag,
		"cores": maxi(1, OS.get_processor_count()),
		"mem_gb": 0.0,
		"gpu": gpu_name,
		"native_dpr": 1.0,
		"capped_dpr": 1.0,
	}


func set_show_fps(enabled: bool) -> void:
	show_fps_overlay = enabled
	if not _cli_override and DisplayServer.get_name() != "headless":
		save_settings()
	EventBus.graphics_settings_changed.emit(current_preset, config.duplicate())


func reapply_to_scene() -> void:
	apply_current_config(false)


func apply_current_config(persist: bool = true) -> void:
	var is_headless: bool = (DisplayServer.get_name() == "headless")
	var is_gl_compat: bool = (RenderingServer.get_current_rendering_method() == "gl_compatibility")
	var mob_dev: bool = is_mobile_device()
	Engine.max_fps = 0 if is_headless else int(config.get("target_fps", 60))

	var eff_msaa: int = int(config.get("msaa", Viewport.MSAA_2X))
	if is_gl_compat and current_preset != "high":
		eff_msaa = Viewport.MSAA_DISABLED

	var eff_shadow_sz: int = int(config.get("shadow_size", 2048))
	if (is_gl_compat or mob_dev) and current_preset != "high":
		eff_shadow_sz = mini(eff_shadow_sz, 1024)

	var eff_glow: bool = bool(config.get("glow", true))
	if is_gl_compat and mob_dev and not _manual_glow_override and current_preset == "medium":
		eff_glow = false

	var vp: Viewport = get_viewport()
	if vp != null and not is_headless:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = clampf(float(config.get("scale", 1.0)), 0.5, 1.0)
		vp.msaa_3d = eff_msaa as Viewport.MSAA
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if bool(config.get("fxaa", false)) else Viewport.SCREEN_SPACE_AA_DISABLED
		vp.mesh_lod_threshold = float(config.get("lod", 1.0))
		RenderingServer.directional_shadow_atlas_set_size(eff_shadow_sz, true)

	if get_tree() != null:
		for s_node: Node in get_tree().get_nodes_in_group("sun"):
			if s_node is DirectionalLight3D and is_instance_valid(s_node):
				var sun: DirectionalLight3D = s_node as DirectionalLight3D
				sun.shadow_enabled = bool(config.get("shadows", true))
				sun.directional_shadow_mode = int(config.get("shadow_mode", DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS)) as DirectionalLight3D.ShadowMode
				sun.directional_shadow_max_distance = float(config.get("shadow_distance", 48.0))

		var env: Environment = null
		for e_node: Node in get_tree().get_nodes_in_group("world_env"):
			if e_node is WorldEnvironment and is_instance_valid(e_node):
				env = (e_node as WorldEnvironment).environment
				break
		if env == null and vp != null and vp.find_world_3d() != null:
			env = vp.find_world_3d().environment
		if env != null:
			env.glow_enabled = eff_glow
			env.fog_enabled = bool(config.get("fog", true))

	_cull_dynamic_omni_lights()
	EventBus.graphics_settings_changed.emit(current_preset, config.duplicate())

	if persist and not _cli_override and not is_headless:
		save_settings()


func _process(delta: float) -> void:
	_light_cull_accum += delta
	if _light_cull_accum >= 0.25:
		_light_cull_accum = 0.0
		_cull_dynamic_omni_lights()

	if _fps_stepdown_cooldown > 0.0:
		_fps_stepdown_cooldown = maxf(0.0, _fps_stepdown_cooldown - delta)
	elif auto_graphics and is_mobile_device() and DisplayServer.get_name() != "headless":
		var tree_ok: bool = (get_tree() != null and not get_tree().paused)
		if tree_ok and GameManager.run_state == "playing":
			_fps_sample_accum += delta
			_fps_sample_frames += 1
			if _fps_sample_accum >= 3.5:
				var avg_fps: float = float(_fps_sample_frames) / maxf(0.01, _fps_sample_accum)
				_fps_sample_accum = 0.0
				_fps_sample_frames = 0
				if avg_fps < 26.0:
					_fps_low_windows += 1
					if _fps_low_windows >= 2:
						_fps_low_windows = 0
						if _step_down_preset_for_fps(avg_fps):
							_fps_stepdown_cooldown = 15.0
				else:
					_fps_low_windows = 0
		else:
			_fps_sample_accum = 0.0
			_fps_sample_frames = 0
			_fps_low_windows = 0


func _step_down_preset_for_fps(avg_fps: float) -> bool:
	var idx: int = PRESET_ORDER.find(current_preset)
	if idx <= 0:
		return false
	var next_p: String = PRESET_ORDER[idx - 1]
	apply_preset(next_p, false, true)
	var lbl: String = str((PRESETS[next_p] as Dictionary).get("label", next_p))
	EventBus.status_banner_requested.emit("Auto Grafis -> %s (%.0f FPS)" % [lbl, avg_fps], Color(0.55, 0.90, 1.0))
	return true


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
	cfg.set_value("graphics", "auto_graphics", auto_graphics)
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
	auto_graphics = bool(cfg.get_value("graphics", "auto_graphics", true))
	show_fps_overlay = bool(cfg.get_value("graphics", "show_fps", false))
	if not auto_graphics:
		var saved_p: String = str(cfg.get_value("graphics", "preset", current_preset))
		if PRESETS.has(saved_p):
			current_preset = saved_p
			config = (PRESETS[saved_p] as Dictionary).duplicate()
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
