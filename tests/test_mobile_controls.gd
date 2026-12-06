extends SceneTree

## Headless integration tests for Mobile Touch Controls (ATM hope-for-the-future):
## - GraphicsManager touch mode ("joystick" / "tapPintar"), visibility ("auto"/"on"/"off") & persistence
## - MobileTouchHUD joystick visibility toggle, Kotak marquee toggle & Portrait-to-Landscape prompt
## - Joystick analog movement, touch SERANG / Skills Q-E-R / Dash / Interact hold
## - tapPintar camera pan + Pinch-zoom + Smart Tap unit selection, command & Hero tap-to-move
## - Build Mode touch ghost placement & Fishing Mini-Game touch input

var _failures: int = 0


func _init() -> void:
	create_timer(25.0).timeout.connect(func() -> void:
		printerr("[TIMEOUT] Mobile controls test exceeded 25s limit.")
		quit(2)
	)
	call_deferred("_run_all")


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		push_error("[FAIL] " + msg)
		printerr("[FAIL] " + msg)
	else:
		print("[PASS] " + msg)


func _step_frames(frames: int) -> void:
	for _i: int in range(frames):
		await physics_frame
		await process_frame


func _run_all() -> void:
	var game_mgr: Node = root.get_node_or_null("GameManager")
	var gfx_mgr: Node = root.get_node_or_null("GraphicsManager")
	_assert(game_mgr != null and gfx_mgr != null, "Autoloads GameManager & GraphicsManager loaded")

	# 1. GraphicsManager touch mode & visibility persistence
	gfx_mgr.call("set_touch_visibility", "on", true)
	gfx_mgr.call("set_touch_mode", "tapPintar", true)
	gfx_mgr.call("save_settings")
	_assert(
		str(gfx_mgr.get("touch_mode")) == "tapPintar"
		and str(gfx_mgr.get("touch_visibility")) == "on"
		and bool(gfx_mgr.call("is_touch_ui_active")),
		"GraphicsManager switched to tapPintar + active touch UI"
	)

	var cfg := ConfigFile.new()
	var err: Error = cfg.load("user://graphics_settings.cfg")
	_assert(
		err == OK
		and str(cfg.get_value("controls", "touch_mode", "")) == "tapPintar"
		and str(cfg.get_value("controls", "touch_visibility", "")) == "on",
		"GraphicsManager persisted touch_mode & touch_visibility to user://graphics_settings.cfg"
	)

	gfx_mgr.call("set_touch_mode", "joystick", true)
	_assert(str(gfx_mgr.get("touch_mode")) == "joystick", "GraphicsManager switched back to joystick mode cleanly")

	# 1b. OS/Hardware auto-tier classification & auto_graphics persistence
	_assert(
		str(gfx_mgr.call("classify_device_tier", {"os": "android", "is_mobile": true, "cores": 4, "mem_gb": 3.0, "gpu": "Mali-G52"})) == "ultra_low",
		"Budget Android (3GB, 4 core) classifies as ultra_low"
	)
	_assert(
		str(gfx_mgr.call("classify_device_tier", {"os": "android", "is_mobile": true, "cores": 8, "mem_gb": 4.0, "gpu": "Mali-G57"})) == "low",
		"Mid Android Web (4GB, Mali-G57) classifies as low"
	)
	_assert(
		str(gfx_mgr.call("classify_device_tier", {"os": "android", "is_mobile": true, "cores": 8, "mem_gb": 12.0, "gpu": "Adreno (TM) 740"})) == "medium",
		"Flagship Android (12GB, 8 core, Adreno 740) classifies as medium"
	)
	_assert(
		str(gfx_mgr.call("classify_device_tier", {"os": "ios", "is_mobile": true, "cores": 6, "mem_gb": 0.0, "gpu": "Apple GPU"})) == "medium",
		"iOS Web (6 core, Apple GPU) classifies as medium"
	)
	_assert(
		str(gfx_mgr.call("classify_device_tier", {"os": "desktop", "is_mobile": false, "cores": 8, "mem_gb": 16.0, "gpu": "NVIDIA"})) == "high",
		"Desktop classifies as high"
	)

	gfx_mgr.call("set_auto_graphics", false, true)
	gfx_mgr.call("save_settings")
	var cfg_auto_off := ConfigFile.new()
	cfg_auto_off.load("user://graphics_settings.cfg")
	_assert(
		not bool(cfg_auto_off.get_value("graphics", "auto_graphics", true)),
		"Manual override persisted auto_graphics = false"
	)
	gfx_mgr.call("set_auto_graphics", true, true)
	gfx_mgr.call("save_settings")
	var cfg_auto_on := ConfigFile.new()
	cfg_auto_on.load("user://graphics_settings.cfg")
	_assert(
		bool(cfg_auto_on.get_value("graphics", "auto_graphics", false))
		and str(gfx_mgr.get("current_preset")) == str(gfx_mgr.get("detected_os_preset")),
		"Re-enabling auto_graphics persists true and restores detected_os_preset"
	)

	# 2. Load Main scene cleanly (never reference autoload-dependent class_names statically in --script!)
	var main_packed: PackedScene = load("res://scenes/main/main.tscn") as PackedScene
	var main_scene: Node = main_packed.instantiate()
	root.add_child(main_scene)
	await _step_frames(6)

	var touch_hud: Control = get_first_node_in_group("mobile_touch_hud") as Control
	var hero: Node3D = main_scene.get_node_or_null("Hero") as Node3D
	var cam_rig: Node3D = main_scene.get_node_or_null("CameraRig") as Node3D
	var rts: Node = main_scene.get_node_or_null("RTSCommandManager")
	var build_mgr: Node = main_scene.get_node_or_null("BuildManager")
	var wave_spawner: Node = main_scene.get_node_or_null("WaveSpawner")
	_assert(
		touch_hud != null and hero != null and cam_rig != null and rts != null and build_mgr != null and wave_spawner != null,
		"Main scene mobile nodes (MobileTouchHUD, Hero, CameraRig, RTS, BuildManager) active"
	)

	game_mgr.call("select_hero_class", "knight")
	game_mgr.set("run_state", "playing")
	touch_hud.call("_sync_visibility")
	await _step_frames(2)

	# 3. Verify mode switching toggles Virtual Joystick Pad & Kotak toggle
	var joy_pad: Control = touch_hud.get_node_or_null("VirtualJoystickPad") as Control
	var act_pad: Control = touch_hud.get_node_or_null("TouchActionPad") as Control
	_assert(joy_pad != null and joy_pad.visible and act_pad != null and act_pad.visible, "Joystick mode shows VirtualJoystickPad & TouchActionPad")

	gfx_mgr.call("set_touch_mode", "tapPintar", false)
	await _step_frames(2)
	_assert(not joy_pad.visible and act_pad.visible, "tapPintar mode hides VirtualJoystickPad while keeping TouchActionPad")

	touch_hud.call("toggle_kotak")
	_assert(bool(touch_hud.get("kotak_active")), "Kotak marquee toggle enabled in tapPintar")
	touch_hud.call("set_kotak_active", false)
	_assert(not bool(touch_hud.get("kotak_active")), "Kotak marquee toggle cleared cleanly")

	# 4. Verify Portrait-to-Landscape prompt, layer Z-order, stretched portrait & auto-reset
	var land_layer: CanvasLayer = touch_hud.get_node_or_null("LandscapePromptLayer") as CanvasLayer
	_assert(land_layer != null and land_layer.layer >= 100, "LandscapePromptLayer sits above HUD & modals (layer >= 100)")
	touch_hud.set("_landscape_dismissed", false)
	touch_hud.set_size(Vector2(540.0, 960.0))
	touch_hud.call("_sync_landscape_prompt")
	await _step_frames(1)
	_assert(bool(touch_hud.call("is_landscape_prompt_visible")), "Portrait viewport triggers LandscapePromptOverlay")
	touch_hud.set_size(Vector2(1280.0, 2770.0))
	touch_hud.call("_sync_landscape_prompt")
	await _step_frames(1)
	_assert(bool(touch_hud.call("is_landscape_prompt_visible")), "Stretched mobile portrait viewport (1280x2770) triggers LandscapePromptOverlay")
	touch_hud.call("dismiss_landscape_prompt")
	_assert(not bool(touch_hud.call("is_landscape_prompt_visible")), "Dismissing LandscapePromptOverlay hides prompt cleanly")
	touch_hud.set_size(Vector2(1280.0, 720.0))
	touch_hud.call("_sync_landscape_prompt")
	touch_hud.set_size(Vector2(1280.0, 2770.0))
	touch_hud.call("_sync_landscape_prompt")
	_assert(bool(touch_hud.call("is_landscape_prompt_visible")), "Rotating to Landscape resets dismiss state and re-prompts on return to Portrait")
	touch_hud.set_size(Vector2(1280.0, 720.0))
	touch_hud.call("_sync_landscape_prompt")

	# 5. Test Virtual Joystick movement + Touch Action Pads (Attack, Skills 1..3, Dash, Interact)
	gfx_mgr.call("set_touch_mode", "joystick", false)
	await _step_frames(2)
	var start_pos: Vector3 = hero.global_position
	touch_hud.call("simulate_joystick_vector", Vector2(1.0, 0.0))
	await _step_frames(10)
	var joy_dist: float = hero.global_position.distance_to(start_pos)
	_assert(joy_dist > 0.4, "Virtual Joystick moved Hero cleanly along isometric axis (dist=%.2f)" % joy_dist)
	touch_hud.call("simulate_joystick_vector", Vector2.ZERO)

	var dummy: Node3D = wave_spawner.call("spawn_enemy", "raider", hero.global_position + Vector3(1.8, 0.0, 0.0), false, 1.0) as Node3D
	dummy.set("max_hp", 500.0)
	dummy.set("_hp", 500.0)
	await _step_frames(2)

	hero.call("set_touch_attack_held", true)
	await _step_frames(6)
	hero.call("set_touch_attack_held", false)
	var hp_after_atk: float = float(dummy.get("_hp"))
	_assert(hp_after_atk < 500.0, "Touch SERANG held damaged nearby Enemy (%d/500)" % int(hp_after_atk))

	var hp_before_skill: float = float(dummy.get("_hp"))
	var sk_ok: bool = bool(hero.call("trigger_touch_skill", 0))
	await _step_frames(3)
	var hp_after_skill: float = float(dummy.get("_hp"))
	_assert(sk_ok and hp_after_skill < hp_before_skill, "Touch Skill 1 auto-aimed & damaged Enemy (%d -> %d)" % [int(hp_before_skill), int(hp_after_skill)])

	var pos_pre_dash: Vector3 = hero.global_position
	hero.call("trigger_touch_dash")
	await _step_frames(4)
	_assert(hero.global_position.distance_to(pos_pre_dash) > 0.35, "Touch DASH propelled Hero cleanly")

	# 6. Test tapPintar Camera Pan, Pinch-Zoom, Hero Tap-to-Move & RTS Smart Tap
	gfx_mgr.call("set_touch_mode", "tapPintar", false)
	await _step_frames(2)
	cam_rig.call("add_pan_offset", Vector3(6.5, 0.0, -4.0))
	await _step_frames(2)
	_assert(bool(cam_rig.call("is_panned_away")), "Camera pan offset shifts away from Hero")
	var z0: float = float(cam_rig.call("get_zoom_factor"))
	cam_rig.call("set_zoom_factor", 0.75)
	_assert(absf(float(cam_rig.call("get_zoom_factor")) - 0.75) < 0.02 and z0 != 0.75, "Pinch-zoom adjusted IsoCamera zoom factor (%.2f)" % float(cam_rig.call("get_zoom_factor")))
	cam_rig.call("reset_pan_to_hero")
	_assert(not bool(cam_rig.call("is_panned_away")), "Hero Cam button reset pan offset back to Hero")

	# Spawn Keep in open space + test Smart Tap selection & Touch Build Ghost
	var clear_pos := Vector3(-1.5, 0.0, -2.5)
	var keep: Node3D = build_mgr.call("place_building", clear_pos, "town_hall", 0.0, true, true) as Node3D
	_assert(keep != null, "Placed Town Hall Keep for mobile RTS & Hold-F tests")

	# Test Hold Interact Touch near Keep
	hero.global_position = clear_pos + Vector3(0.0, 0.0, 2.0)
	await _step_frames(2)
	hero.call("set_touch_interact_held", true)
	await _step_frames(12)
	hero.call("set_touch_interact_held", false)
	_assert(int(keep.get("level")) >= 1, "Touch Interact state runs cleanly near Keep")

	# Smart tap selects unit
	var workers: Array = get_nodes_in_group("workers")
	_assert(not workers.is_empty(), "Starter workers exist for touch Smart Tap")
	if not workers.is_empty():
		var w0: Node3D = workers[0] as Node3D
		var cam3d: Camera3D = root.get_camera_3d()
		var sp_w: Vector2 = cam3d.unproject_position(w0.global_position + Vector3(0.0, 0.9, 0.0))
		rts.call("touch_smart_tap", sp_w, true)
		_assert((rts.get("selected_units") as Array).has(w0), "Smart Tap selected friendly Worker")
		rts.call("clear_selection")

	# Tap open ground in tapPintar moves Hero
	var tap_cam: Camera3D = root.get_camera_3d()
	var target_ground: Vector3 = hero.global_position + Vector3(3.0, 0.0, 0.0)
	var sp_ground: Vector2 = tap_cam.unproject_position(target_ground)
	var pre_tap_pos: Vector3 = hero.global_position
	rts.call("touch_smart_tap", sp_ground, true)
	await _step_frames(12)
	_assert(hero.global_position.distance_to(pre_tap_pos) > 0.35, "tapPintar open-ground tap steered Hero toward tapped destination")

	# 7. Test Build Mode Touch Ghost placement
	game_mgr.call("add_gold", 200)
	game_mgr.call("add_wood", 200)
	game_mgr.call("add_stone", 100)
	build_mgr.call("select_building", "house")
	build_mgr.call("set_build_mode", true)
	var sp_house: Vector2 = tap_cam.unproject_position(Vector3(-5.2, 0.0, -2.0))
	build_mgr.call("set_touch_ghost_screen_pos", sp_house)
	var placed_ok: bool = bool(build_mgr.call("confirm_touch_place"))
	_assert(placed_ok, "Build Mode touch ghost confirm placed House cleanly")
	build_mgr.call("set_build_mode", false)

	# 8. Test Fishing Mini-Game ScreenTouch strike & hold
	var fm: Node = main_scene.get_node_or_null("FishingMinigameManager")
	var pier_spot: Vector3 = main_scene.get_node("WorldBuilder").call("_find_lake_shore_spot", -2.38, 0.68) as Vector3
	var pier: Node3D = build_mgr.call("place_building", pier_spot, "fishing_pier", 0.0, true, true, true) as Node3D
	_assert(pier != null and fm != null, "Placed Fishing Pier for mobile touch fishing test")
	if pier != null and fm != null:
		fm.call("start_fishing", pier, false)
		fm.set("phase", "bite")
		var touch_down := InputEventScreenTouch.new()
		touch_down.index = 0
		touch_down.pressed = true
		touch_down.position = Vector2(360, 360)
		fm.call("_input", touch_down)
		_assert(str(fm.get("phase")) == "reeling", "InputEventScreenTouch during bite triggered reeling phase")
		fm.call("cancel_fishing")

	# 9. Verify ultra_low preset limits & MobileTouchHUD zero idle style churn
	var wb: Node = main_scene.get_node_or_null("WorldBuilder")
	if wb != null:
		gfx_mgr.call("apply_preset", "low", false, true)
		await _step_frames(2)
		var f_low: int = int((wb.call("get_foliage_stats") as Dictionary).get("visible_cards", 0))
		gfx_mgr.call("apply_preset", "ultra_low", false, true)
		await _step_frames(2)
		var f_ulow: int = int((wb.call("get_foliage_stats") as Dictionary).get("visible_cards", 0))
		var u_cfg: Dictionary = gfx_mgr.call("get_current_config") as Dictionary
		_assert(
			not bool(u_cfg.get("shadows", true))
			and f_ulow < f_low
			and int(gfx_mgr.get("active_omni_count")) <= 1,
			"ultra_low preset disables shadows, trims foliage (%d < %d) & caps OmniLights <= 1" % [f_ulow, f_low]
		)

	gfx_mgr.call("set_touch_visibility", "on", false)
	await _step_frames(2)
	var pre_style_cnt: int = int(touch_hud.get("_style_refresh_count"))
	touch_hud.call("_process", 0.30)
	touch_hud.call("_process", 0.30)
	_assert(
		int(touch_hud.get("_style_refresh_count")) == pre_style_cnt,
		"MobileTouchHUD._process performs zero style rebuilds while button states are unchanged"
	)

	# Restore clean defaults in user://
	gfx_mgr.call("set_touch_visibility", "auto", true)
	gfx_mgr.call("set_touch_mode", "joystick", true)
	gfx_mgr.call("set_auto_graphics", true, true)
	gfx_mgr.call("save_settings")

	if _failures > 0:
		printerr("=== MOBILE CONTROLS TESTS FAILED: %d failures ===" % _failures)
		quit(1)
	else:
		print("=== ALL MOBILE CONTROLS TESTS PASSED ===")
		quit(0)
