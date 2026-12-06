class_name MobileTouchHUD
extends Control

## Mobile Touch Controls Overlay adapted from hope-for-the-future (sentuh.ts + hud.ts):
## Supports two selectable modes persisted in GraphicsManager:
## - "joystick": Bottom-left analog Virtual Joystick moves Hero + right action pads (Attack/Dash/Skills/Interact)
##   + 1-finger map drag draws RTS selection marquee + 2-finger pinch zoom + smart tap.
## - "tapPintar": 1-finger map pan + 2-finger pinch zoom + smart tap (units/buildings/commands/hero tap-to-move)
##   + hold 0.35s or toggle [Kotak] button for marquee unit selection + Minimap touch + Build Ghost touch bar.

const JOY_RADIUS: float = 42.0
const DRAG_THRESHOLD_PX: float = 14.0
const HOLD_MARQUEE_SEC: float = 0.35

var kotak_active: bool = false
var _joy_vec: Vector2 = Vector2.ZERO
var _joy_touch_idx: int = -1
var _action_touch_owners: Dictionary = {} # touch_idx -> action_id
var _pressed_actions: Dictionary = {} # action_id -> count

var _map_touches: Dictionary = {} # touch_idx -> Vector2
var _map_pinch_active: bool = false
var _map_pinch_start_dist: float = 1.0
var _map_pinch_start_zoom: float = 1.0
var _map_start_pos: Vector2 = Vector2.ZERO
var _map_prev_pos: Vector2 = Vector2.ZERO
var _map_moved: bool = false
var _map_marquee_active: bool = false
var _map_hold_accum: float = 0.0
var _map_hold_eligible: bool = false

var _is_fishing: bool = false
var _interact_visible: bool = false
var _interact_title: String = ""
var _interact_progress: float = 0.0
var _interact_is_fish: bool = false
var _landscape_dismissed: bool = false

var _skill_short_names: Array[String] = ["S1", "S2", "S3"]
var _skill_cds: Array[float] = [0.0, 0.0, 0.0]
var _dash_cd: float = 0.0

var _util_bar: HBoxContainer = null
var _kotak_btn: Button = null
var _hero_cam_btn: Button = null
var _fs_btn: Button = null

var _joystick_pad: Control = null
var _action_pad: Control = null
var _interact_pad: Control = null
var _build_bar: HBoxContainer = null
var _fish_bar: HBoxContainer = null
var _landscape_layer: CanvasLayer = null
var _landscape_overlay: ColorRect = null

var _action_rects: Dictionary = {} # action_id -> Rect2 local to _action_pad (or _interact_pad for "interact")
var _blocking_chrome: Array = []
var _blocking_modals: Array = []

var _kotak_style_off: StyleBoxFlat = null
var _kotak_style_on: StyleBoxFlat = null
var _hero_cam_style_off: StyleBoxFlat = null
var _hero_cam_style_on: StyleBoxFlat = null
var _last_kotak_visual: int = -1
var _last_panned_visual: int = -1
var _util_poll_accum: float = 0.0
var _cd_redraw_accum: float = 0.0
var _had_active_cd: bool = false
var _style_refresh_count: int = 0


func _ready() -> void:
	name = "MobileTouchHUD"
	add_to_group("mobile_touch_hud")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS

	_build_ui()

	EventBus.touch_controls_changed.connect(func(_m: String, _v: String, _a: bool) -> void: _sync_visibility())
	EventBus.hero_class_selected.connect(func(cid: String) -> void:
		var cd: Dictionary = HeroClassCatalog.get_class_def(cid)
		_on_hero_skills_configured(cid, cd.get("skills", []) as Array)
	)
	EventBus.hero_skills_configured.connect(_on_hero_skills_configured)
	EventBus.hero_skill_cooldown.connect(_on_hero_skill_cooldown)
	EventBus.interact_prompt_updated.connect(_on_interact_prompt_updated)
	EventBus.build_mode_changed.connect(func(_act: bool, _bid: String) -> void: _sync_visibility())
	EventBus.fishing_state_changed.connect(_on_fishing_state_changed)
	EventBus.game_mode_changed.connect(func(_m: String, _t: int) -> void: _sync_visibility())
	EventBus.pvp_match_started.connect(func(_cfg: Dictionary) -> void: _sync_visibility())
	if get_viewport() != null:
		get_viewport().size_changed.connect(_sync_landscape_prompt)

	var init_cdef: Dictionary = HeroClassCatalog.get_class_def(GameManager.selected_hero_class)
	_on_hero_skills_configured(GameManager.selected_hero_class, init_cdef.get("skills", []) as Array)
	_sync_visibility()
	call_deferred("_sync_landscape_prompt")


func bind_hud_chrome(chrome_nodes: Array, modal_nodes: Array) -> void:
	_blocking_chrome = chrome_nodes
	_blocking_modals = modal_nodes


func _build_ui() -> void:
	# 1. Top-Right Map Utility Bar (Kotak, Reset Camera Hero, Fullscreen)
	_util_bar = HBoxContainer.new()
	_util_bar.anchor_left = 1.0
	_util_bar.anchor_right = 1.0
	_util_bar.anchor_top = 0.0
	_util_bar.anchor_bottom = 0.0
	_util_bar.offset_left = -580.0
	_util_bar.offset_right = -292.0
	_util_bar.offset_top = 48.0
	_util_bar.offset_bottom = 82.0
	_util_bar.alignment = BoxContainer.ALIGNMENT_END
	_util_bar.add_theme_constant_override("separation", 6)
	_util_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_util_bar)

	_kotak_btn = _make_util_button("Kotak", Color(0.82, 0.72, 0.42), Vector2(82, 32))
	_kotak_btn.pressed.connect(toggle_kotak)
	_util_bar.add_child(_kotak_btn)

	_hero_cam_btn = _make_util_button("Hero Cam", Color(0.45, 0.86, 1.0), Vector2(86, 32))
	_hero_cam_btn.pressed.connect(_on_hero_cam_pressed)
	_util_bar.add_child(_hero_cam_btn)

	_fs_btn = _make_util_button("Layar", Color(0.75, 0.85, 0.96), Vector2(68, 32))
	_fs_btn.pressed.connect(request_fullscreen_landscape)
	_util_bar.add_child(_fs_btn)

	# 2. Bottom-Left Analog Virtual Joystick (for "joystick" mode)
	_joystick_pad = Control.new()
	_joystick_pad.name = "VirtualJoystickPad"
	_joystick_pad.anchor_top = 1.0
	_joystick_pad.anchor_bottom = 1.0
	_joystick_pad.offset_left = 22.0
	_joystick_pad.offset_right = 154.0
	_joystick_pad.offset_top = -276.0
	_joystick_pad.offset_bottom = -144.0
	_joystick_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joystick_pad.draw.connect(_draw_joystick_pad)
	add_child(_joystick_pad)

	# 3. Bottom-Center-Left Contextual Interact Pad (appears near interactable buildings/piers/portal)
	_interact_pad = Control.new()
	_interact_pad.name = "TouchInteractPad"
	_interact_pad.anchor_top = 1.0
	_interact_pad.anchor_bottom = 1.0
	_interact_pad.offset_left = 176.0
	_interact_pad.offset_right = 344.0
	_interact_pad.offset_top = -186.0
	_interact_pad.offset_bottom = -140.0
	_interact_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_interact_pad.draw.connect(_draw_interact_pad)
	add_child(_interact_pad)

	# 4. Bottom-Right Action Pad Cluster (Attack, Dash, Skill 1-3)
	_action_pad = Control.new()
	_action_pad.name = "TouchActionPad"
	_action_pad.anchor_left = 1.0
	_action_pad.anchor_right = 1.0
	_action_pad.anchor_top = 1.0
	_action_pad.anchor_bottom = 1.0
	_action_pad.offset_left = -530.0
	_action_pad.offset_right = -294.0
	_action_pad.offset_top = -340.0
	_action_pad.offset_bottom = -136.0
	_action_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_action_pad.draw.connect(_draw_action_pad)
	add_child(_action_pad)

	_action_rects = {
		"attack": Rect2(Vector2(150.0, 118.0), Vector2(82.0, 82.0)),
		"dash": Rect2(Vector2(80.0, 144.0), Vector2(62.0, 56.0)),
		"skill_0": Rect2(Vector2(10.0, 144.0), Vector2(62.0, 56.0)),
		"skill_1": Rect2(Vector2(42.0, 80.0), Vector2(64.0, 56.0)),
		"skill_2": Rect2(Vector2(114.0, 56.0), Vector2(66.0, 56.0)),
	}

	# 5. Build Mode Touch Confirm Bar
	_build_bar = HBoxContainer.new()
	_build_bar.anchor_top = 1.0
	_build_bar.anchor_bottom = 1.0
	_build_bar.offset_left = 186.0
	_build_bar.offset_right = 590.0
	_build_bar.offset_top = -186.0
	_build_bar.offset_bottom = -140.0
	_build_bar.add_theme_constant_override("separation", 8)
	_build_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_build_bar)

	var place_btn := _make_util_button("Taruh [✓]", Color(0.36, 0.94, 0.56), Vector2(126, 42))
	place_btn.pressed.connect(func() -> void:
		var bm: Node = get_tree().get_first_node_in_group("build_manager")
		if bm != null and bm.has_method("confirm_touch_place"):
			bm.call("confirm_touch_place")
	)
	_build_bar.add_child(place_btn)

	var rot_btn := _make_util_button("Putar [R]", Color(0.96, 0.80, 0.34), Vector2(110, 42))
	rot_btn.pressed.connect(func() -> void:
		var bm: Node = get_tree().get_first_node_in_group("build_manager")
		if bm != null and bm.has_method("rotate_ghost"):
			bm.call("rotate_ghost")
	)
	_build_bar.add_child(rot_btn)

	var cancel_build_btn := _make_util_button("Batal [X]", Color(0.98, 0.42, 0.38), Vector2(110, 42))
	cancel_build_btn.pressed.connect(func() -> void:
		var bm: Node = get_tree().get_first_node_in_group("build_manager")
		if bm != null and bm.has_method("set_build_mode"):
			bm.call("set_build_mode", false)
	)
	_build_bar.add_child(cancel_build_btn)

	# 6. Fishing Touch Bar (hint + Batal button)
	_fish_bar = HBoxContainer.new()
	_fish_bar.anchor_top = 1.0
	_fish_bar.anchor_bottom = 1.0
	_fish_bar.offset_left = 186.0
	_fish_bar.offset_right = 560.0
	_fish_bar.offset_top = -186.0
	_fish_bar.offset_bottom = -140.0
	_fish_bar.add_theme_constant_override("separation", 8)
	_fish_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fish_bar)

	var fish_hint_panel := PanelContainer.new()
	fish_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fst := StyleBoxFlat.new()
	fst.bg_color = Color(0.06, 0.08, 0.12, 0.90)
	fst.border_color = Color(0.45, 0.86, 1.0, 0.92)
	fst.set_border_width_all(2)
	fst.set_corner_radius_all(5)
	fst.set_content_margin_all(8)
	fish_hint_panel.add_theme_stylebox_override("panel", fst)
	var fhl := Label.new()
	fhl.text = "Ketuk / Tahan Layar untuk Tarik Ikan!"
	fhl.add_theme_font_size_override("font_size", 12)
	fhl.add_theme_color_override("font_color", Color(0.68, 0.94, 1.0))
	fish_hint_panel.add_child(fhl)
	_fish_bar.add_child(fish_hint_panel)

	var fish_cancel_btn := _make_util_button("Batal Mancing", Color(0.98, 0.42, 0.38), Vector2(126, 42))
	fish_cancel_btn.add_to_group("fishing_cancel_btn")
	fish_cancel_btn.pressed.connect(func() -> void:
		var fm: Node = get_tree().get_first_node_in_group("fishing_minigame")
		if fm != null and fm.has_method("cancel_fishing"):
			fm.call("cancel_fishing")
	)
	_fish_bar.add_child(fish_cancel_btn)

	# 7. Portrait-to-Landscape Prompt Overlay (ATM #layar-putar, dedicated top CanvasLayer)
	_landscape_layer = CanvasLayer.new()
	_landscape_layer.name = "LandscapePromptLayer"
	_landscape_layer.layer = 100
	_landscape_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_landscape_layer)

	_landscape_overlay = ColorRect.new()
	_landscape_overlay.name = "LandscapePromptOverlay"
	_landscape_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_landscape_overlay.color = Color(0.03, 0.04, 0.07, 0.94)
	_landscape_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_landscape_overlay.visible = false
	_landscape_layer.add_child(_landscape_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_landscape_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(520, 0)
	var cst := StyleBoxFlat.new()
	cst.bg_color = Color(0.08, 0.10, 0.15, 0.98)
	cst.border_color = Color(0.90, 0.76, 0.36, 0.96)
	cst.set_border_width_all(2)
	cst.set_corner_radius_all(10)
	cst.set_content_margin_all(24)
	card.add_theme_stylebox_override("panel", cst)
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)

	var lt := Label.new()
	lt.text = "PUTAR HP KE MODE LANDSCAPE"
	lt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lt.add_theme_font_size_override("font_size", 24)
	lt.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
	vb.add_child(lt)

	var ld := Label.new()
	ld.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ld.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ld.text = "Putar HP ke posisi mendatar (Landscape) agar peta 3D, pasukan RTS & tombol sentuh nyaman dimainkan."
	ld.add_theme_font_size_override("font_size", 16)
	ld.add_theme_color_override("font_color", Color(0.88, 0.92, 0.96))
	vb.add_child(ld)

	var fs_land_btn := _make_util_button("⛶ Layar Penuh (Landscape)", Color(0.36, 0.94, 0.56), Vector2(300, 48))
	fs_land_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	fs_land_btn.pressed.connect(func() -> void:
		request_fullscreen_landscape()
		_sync_landscape_prompt()
	)
	vb.add_child(fs_land_btn)

	var cont_btn := _make_util_button("Tetap Lanjut (Portrait)", Color(0.74, 0.78, 0.86), Vector2(240, 44))
	cont_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cont_btn.pressed.connect(dismiss_landscape_prompt)
	vb.add_child(cont_btn)


func _make_util_style(border_col: Color, bg_col: Color) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg_col
	st.border_color = border_col
	st.set_border_width_all(2)
	st.set_corner_radius_all(5)
	st.set_content_margin_all(4)
	return st


func _make_util_button(txt: String, col: Color, min_sz: Vector2) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.custom_minimum_size = min_sz
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 12)
	btn.add_theme_stylebox_override("normal", _make_util_style(col, Color(0.06, 0.08, 0.13, 0.92)))
	btn.add_theme_color_override("font_color", col)
	return btn


func _ensure_util_styles() -> void:
	if _kotak_style_off == null:
		_kotak_style_off = _make_util_style(Color(0.82, 0.72, 0.42), Color(0.06, 0.08, 0.13, 0.92))
		_kotak_style_on = _make_util_style(Color(1.0, 0.86, 0.28), Color(0.24, 0.18, 0.06, 0.96))
	if _hero_cam_style_off == null:
		_hero_cam_style_off = _make_util_style(Color(0.70, 0.82, 0.92), Color(0.06, 0.08, 0.13, 0.92))
		_hero_cam_style_on = _make_util_style(Color(0.36, 0.96, 1.0), Color(0.08, 0.20, 0.28, 0.96))


func _refresh_util_button_styles(force: bool = false) -> void:
	_ensure_util_styles()
	if _kotak_btn != null:
		var next_k: int = 1 if kotak_active else 0
		if force or next_k != _last_kotak_visual:
			_last_kotak_visual = next_k
			_style_refresh_count += 1
			var k_col: Color = Color(1.0, 0.86, 0.28) if kotak_active else Color(0.82, 0.72, 0.42)
			_kotak_btn.add_theme_stylebox_override("normal", _kotak_style_on if kotak_active else _kotak_style_off)
			_kotak_btn.add_theme_color_override("font_color", k_col)
			_kotak_btn.text = "Kotak [ON]" if kotak_active else "Kotak"

	if _hero_cam_btn != null:
		var panned: bool = false
		var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() != null else null
		var cam_rig: IsoCamera = cam.get_parent() as IsoCamera if cam != null else null
		if cam_rig != null:
			panned = cam_rig.is_panned_away()
		var next_p: int = 1 if panned else 0
		if force or next_p != _last_panned_visual:
			_last_panned_visual = next_p
			_style_refresh_count += 1
			var h_col: Color = Color(0.36, 0.96, 1.0) if panned else Color(0.70, 0.82, 0.92)
			_hero_cam_btn.add_theme_stylebox_override("normal", _hero_cam_style_on if panned else _hero_cam_style_off)
			_hero_cam_btn.add_theme_color_override("font_color", h_col)


func set_kotak_active(active: bool) -> void:
	kotak_active = active
	_refresh_util_button_styles()


func toggle_kotak() -> bool:
	set_kotak_active(not kotak_active)
	if kotak_active:
		EventBus.status_banner_requested.emit("Mode Kotak: Seret jari untuk pilih banyak pasukan", Color(1.0, 0.86, 0.34))
	return kotak_active


func _on_hero_cam_pressed() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() != null else null
	var cam_rig: IsoCamera = cam.get_parent() as IsoCamera if cam != null else null
	if cam_rig != null:
		cam_rig.reset_pan_to_hero()
	_refresh_util_button_styles()


func request_fullscreen_landscape() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("if(window.__hftfRequestLandscape){window.__hftfRequestLandscape();}else{try{var el=document.documentElement;if(!document.fullscreenElement&&el.requestFullscreen){el.requestFullscreen().catch(function(){});}if(screen.orientation&&screen.orientation.lock){screen.orientation.lock('landscape').catch(function(){});}}catch(e){}}", false)
	elif DisplayServer.get_name() != "headless":
		var mode: DisplayServer.WindowMode = DisplayServer.window_get_mode()
		var next_mode: DisplayServer.WindowMode = DisplayServer.WINDOW_MODE_WINDOWED if mode == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(next_mode)


func dismiss_landscape_prompt() -> void:
	_landscape_dismissed = true
	_sync_landscape_prompt()


func is_landscape_prompt_visible() -> bool:
	return _landscape_overlay != null and _landscape_overlay.visible


func _has_html_landscape_overlay() -> bool:
	return OS.has_feature("web") and bool(JavaScriptBridge.eval("Boolean(window.__hftfHasHtmlLandscape)", false))


func _sync_landscape_prompt() -> void:
	if _landscape_overlay == null:
		return
	if _has_html_landscape_overlay():
		_landscape_overlay.visible = false
		return
	var active: bool = GraphicsManager.is_touch_ui_active()
	var vp_sz: Vector2 = size if (size.x > 1.0 and size.y > 1.0 and DisplayServer.get_name() == "headless") else get_viewport_rect().size
	var is_portrait_phone: bool = (vp_sz.y > vp_sz.x * 1.02)
	if not is_portrait_phone:
		_landscape_dismissed = false
	_landscape_overlay.visible = active and is_portrait_phone and not _landscape_dismissed


func _sync_visibility() -> void:
	var active: bool = GraphicsManager.is_touch_ui_active()
	var is_playing: bool = (GameManager.run_state == "playing")
	var build_on: bool = GameManager.build_mode_active
	var show_pads: bool = active and is_playing and not _is_fishing and not build_on
	var is_joy_mode: bool = (GraphicsManager.touch_mode == "joystick")

	if _util_bar != null:
		_util_bar.visible = active and is_playing and not _is_fishing
	if _joystick_pad != null:
		_joystick_pad.visible = show_pads and is_joy_mode
		if not _joystick_pad.visible:
			_reset_joystick()
	if _action_pad != null:
		_action_pad.visible = show_pads
		if not _action_pad.visible:
			_release_all_actions()
	if _interact_pad != null:
		_interact_pad.visible = show_pads and _interact_visible
		if not _interact_pad.visible and _pressed_actions.get("interact", 0) > 0:
			_set_action_pressed("interact", false)
	if _build_bar != null:
		_build_bar.visible = active and is_playing and build_on
	if _fish_bar != null:
		_fish_bar.visible = active and is_playing and _is_fishing

	_refresh_util_button_styles()
	_sync_landscape_prompt()
	queue_redraw_pads()


func queue_redraw_pads() -> void:
	if _joystick_pad != null:
		_joystick_pad.queue_redraw()
	if _action_pad != null:
		_action_pad.queue_redraw()
	if _interact_pad != null:
		_interact_pad.queue_redraw()


func _process(delta: float) -> void:
	if not GraphicsManager.is_touch_ui_active():
		return
	if _util_bar != null and _util_bar.visible:
		_util_poll_accum += delta
		if _util_poll_accum >= 0.25:
			_util_poll_accum = 0.0
			_refresh_util_button_styles(false)

	# Update 0.35s hold-to-marquee timer in tapPintar mode
	if _map_hold_eligible and not _map_moved and not _map_marquee_active and not _map_pinch_active and _map_touches.size() == 1:
		_map_hold_accum += delta
		if _map_hold_accum >= HOLD_MARQUEE_SEC:
			_map_marquee_active = true
			_map_hold_eligible = false
			var rts: Node = get_tree().get_first_node_in_group("rts_commands")
			if rts != null and rts.has_method("touch_update_marquee"):
				rts.call("touch_update_marquee", true, _map_start_pos, _map_prev_pos)
			if OS.get_name() in ["Android", "iOS"]:
				Input.vibrate_handheld(18)
			EventBus.status_banner_requested.emit("Kotak Seleksi Aktif — Geser untuk pilih pasukan", Color(0.45, 0.96, 0.62))

	var any_cd: bool = (_dash_cd > 0.05) or (_skill_cds[0] > 0.05) or (_skill_cds[1] > 0.05) or (_skill_cds[2] > 0.05)
	if any_cd:
		_had_active_cd = true
		_cd_redraw_accum += delta
		if _cd_redraw_accum >= 0.10:
			_cd_redraw_accum = 0.0
			if _action_pad != null and _action_pad.visible:
				_action_pad.queue_redraw()
	elif _had_active_cd:
		_had_active_cd = false
		_cd_redraw_accum = 0.0
		if _action_pad != null and _action_pad.visible:
			_action_pad.queue_redraw()


func _input(event: InputEvent) -> void:
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag):
		return
	GraphicsManager.notify_touch_seen()
	if not GraphicsManager.is_touch_ui_active():
		return
	if _landscape_overlay != null and _landscape_overlay.visible:
		return
	if _has_open_modal() or GameManager.run_state != "playing" or get_tree().paused:
		return

	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed:
			if _handle_touch_pressed(st):
				get_viewport().set_input_as_handled()
		else:
			if _handle_touch_released(st):
				get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		if _handle_touch_drag(sd):
			get_viewport().set_input_as_handled()


func _has_open_modal() -> bool:
	for m_var: Variant in _blocking_modals:
		if m_var is Control:
			var m: Control = m_var as Control
			if is_instance_valid(m) and m.visible:
				return true
	return false


func _is_point_over_hud_chrome(pt: Vector2) -> bool:
	for c_var: Variant in _blocking_chrome:
		if c_var is Control:
			var c: Control = c_var as Control
			if is_instance_valid(c) and c.visible and c.get_global_rect().has_point(pt):
				return true
	for bar: Control in [_util_bar, _build_bar, _fish_bar]:
		if bar != null and is_instance_valid(bar) and bar.visible:
			for ch: Node in bar.get_children():
				if ch is Control and (ch as Control).visible and (ch as Control).get_global_rect().has_point(pt):
					return true
	return false


func _handle_touch_pressed(st: InputEventScreenTouch) -> bool:
	# 1. Check Analog Joystick
	if _joystick_pad != null and _joystick_pad.visible:
		var jrect: Rect2 = _joystick_pad.get_global_rect().grow(18.0)
		if jrect.has_point(st.position) and _joy_touch_idx == -1:
			_joy_touch_idx = st.index
			_update_joystick_from_screen(st.position)
			return true

	# 2. Check Contextual Interact Pad
	if _interact_pad != null and _interact_pad.visible:
		if _interact_pad.get_global_rect().grow(8.0).has_point(st.position):
			_action_touch_owners[st.index] = "interact"
			_set_action_pressed("interact", true)
			return true

	# 3. Check Action Pad Cluster (Attack, Dash, Skill 1..3)
	if _action_pad != null and _action_pad.visible and _action_pad.get_global_rect().grow(12.0).has_point(st.position):
		var local_pt: Vector2 = st.position - _action_pad.get_global_rect().position
		var best_act: String = ""
		var best_d2: float = 1e9
		for act_id: String in _action_rects.keys():
			var r: Rect2 = _action_rects[act_id] as Rect2
			if r.grow(10.0).has_point(local_pt):
				var d2: float = local_pt.distance_squared_to(r.get_center())
				if d2 < best_d2:
					best_d2 = d2
					best_act = act_id
		if best_act != "":
			_action_touch_owners[st.index] = best_act
			_set_action_pressed(best_act, true)
			return true

	# 4. Open map area (skip HUD chrome & fishing mode)
	if _is_fishing or _is_point_over_hud_chrome(st.position):
		return false

	_map_touches[st.index] = st.position
	_on_map_touch_down(st.index, st.position)
	return true


func _handle_touch_drag(sd: InputEventScreenDrag) -> bool:
	if sd.index == _joy_touch_idx:
		_update_joystick_from_screen(sd.position)
		return true
	if _action_touch_owners.has(sd.index):
		return true
	if _map_touches.has(sd.index):
		_map_touches[sd.index] = sd.position
		_on_map_touch_drag(sd.index, sd.position)
		return true
	return false


func _handle_touch_released(st: InputEventScreenTouch) -> bool:
	if st.index == _joy_touch_idx:
		_reset_joystick()
		return true
	if _action_touch_owners.has(st.index):
		var act_id: String = str(_action_touch_owners[st.index])
		_action_touch_owners.erase(st.index)
		_set_action_pressed(act_id, false)
		return true
	if _map_touches.has(st.index):
		_map_touches.erase(st.index)
		_on_map_touch_up(st.index, st.position)
		return true
	return false


func simulate_joystick_vector(vec: Vector2) -> void:
	_joy_vec = vec.limit_length(1.0)
	var hero: HeroController = get_tree().get_first_node_in_group("hero") as HeroController
	if hero != null:
		hero.set_touch_move_vector(_joy_vec)
	queue_redraw_pads()


func _update_joystick_from_screen(screen_pos: Vector2) -> void:
	if _joystick_pad == null:
		return
	var r: Rect2 = _joystick_pad.get_global_rect()
	var center: Vector2 = r.get_center()
	var delta: Vector2 = screen_pos - center
	var dist: float = delta.length()
	var dir: Vector2 = (delta / dist) if dist > 0.001 else Vector2.ZERO
	var clamped_ratio: float = minf(1.0, dist / JOY_RADIUS)
	simulate_joystick_vector(dir * clamped_ratio)


func _reset_joystick() -> void:
	_joy_touch_idx = -1
	simulate_joystick_vector(Vector2.ZERO)


func _set_action_pressed(act_id: String, pressed: bool) -> void:
	var cur: int = int(_pressed_actions.get(act_id, 0))
	_pressed_actions[act_id] = cur + 1 if pressed else maxi(0, cur - 1)
	var hero: HeroController = get_tree().get_first_node_in_group("hero") as HeroController
	if hero == null or not is_instance_valid(hero):
		return
	match act_id:
		"attack":
			hero.set_touch_attack_held(int(_pressed_actions.get("attack", 0)) > 0)
		"interact":
			hero.set_touch_interact_held(int(_pressed_actions.get("interact", 0)) > 0)
		"dash":
			if pressed:
				hero.trigger_touch_dash()
		"skill_0":
			if pressed:
				hero.trigger_touch_skill(0)
		"skill_1":
			if pressed:
				hero.trigger_touch_skill(1)
		"skill_2":
			if pressed:
				hero.trigger_touch_skill(2)
	queue_redraw_pads()


func _release_all_actions() -> void:
	_action_touch_owners.clear()
	_pressed_actions.clear()
	var hero: HeroController = get_tree().get_first_node_in_group("hero") as HeroController
	if hero != null and is_instance_valid(hero):
		hero.set_touch_attack_held(false)
		hero.set_touch_interact_held(false)


func _on_map_touch_down(_touch_idx: int, pos: Vector2) -> void:
	if _map_touches.size() >= 2:
		var pts: Array = _map_touches.values()
		var p0: Vector2 = pts[0] as Vector2
		var p1: Vector2 = pts[1] as Vector2
		_map_pinch_active = true
		_map_marquee_active = false
		_map_hold_eligible = false
		_map_pinch_start_dist = maxf(10.0, p0.distance_to(p1))
		var cam_rig: IsoCamera = _get_cam_rig()
		_map_pinch_start_zoom = cam_rig.get_zoom_factor() if cam_rig != null else 1.0
		var rts: Node = get_tree().get_first_node_in_group("rts_commands")
		if rts != null and rts.has_method("touch_update_marquee"):
			rts.call("touch_update_marquee", false, Vector2.ZERO, Vector2.ZERO)
		return

	_map_pinch_active = false
	_map_start_pos = pos
	_map_prev_pos = pos
	_map_moved = false
	_map_marquee_active = false
	_map_hold_accum = 0.0
	var is_tap_pintar: bool = (GraphicsManager.touch_mode == "tapPintar")
	_map_hold_eligible = is_tap_pintar and (not kotak_active) and (not GameManager.build_mode_active)

	if GameManager.build_mode_active:
		var bm: Node = get_tree().get_first_node_in_group("build_manager")
		if bm != null and bm.has_method("set_touch_ghost_screen_pos"):
			bm.call("set_touch_ghost_screen_pos", pos)


func _on_map_touch_drag(_touch_idx: int, pos: Vector2) -> void:
	if _map_pinch_active and _map_touches.size() >= 2:
		var pts: Array = _map_touches.values()
		var p0: Vector2 = pts[0] as Vector2
		var p1: Vector2 = pts[1] as Vector2
		var cur_dist: float = maxf(10.0, p0.distance_to(p1))
		var cam_rig: IsoCamera = _get_cam_rig()
		if cam_rig != null:
			# Fingers spreading apart zooms IN (smaller _zoom_factor)
			cam_rig.set_zoom_factor(_map_pinch_start_zoom * (_map_pinch_start_dist / cur_dist))
		return

	if GameManager.build_mode_active:
		_map_moved = _map_moved or pos.distance_to(_map_start_pos) > DRAG_THRESHOLD_PX
		var bm: Node = get_tree().get_first_node_in_group("build_manager")
		if bm != null and bm.has_method("set_touch_ghost_screen_pos"):
			bm.call("set_touch_ghost_screen_pos", pos)
		_map_prev_pos = pos
		return

	if not _map_moved and pos.distance_to(_map_start_pos) > DRAG_THRESHOLD_PX:
		_map_moved = true
		_map_hold_eligible = false
		if GraphicsManager.touch_mode == "joystick" or kotak_active:
			_map_marquee_active = true

	var rts: Node = get_tree().get_first_node_in_group("rts_commands")
	if _map_marquee_active:
		if rts != null and rts.has_method("touch_update_marquee"):
			rts.call("touch_update_marquee", true, _map_start_pos, pos)
	elif _map_moved and GraphicsManager.touch_mode == "tapPintar" and not kotak_active:
		var pan_delta: Vector2 = pos - _map_prev_pos
		var cam_rig: IsoCamera = _get_cam_rig()
		if cam_rig != null:
			var speed_scale: float = 0.022 * cam_rig.get_zoom_factor()
			var w_delta: Vector3 = (HeroController.ISO_RIGHT * (-pan_delta.x * speed_scale)) + (HeroController.ISO_FORWARD * (pan_delta.y * speed_scale))
			cam_rig.add_pan_offset(w_delta)

	_map_prev_pos = pos


func _on_map_touch_up(_touch_idx: int, pos: Vector2) -> void:
	if _map_touches.size() > 0:
		return

	var rts: Node = get_tree().get_first_node_in_group("rts_commands")
	var was_pinch: bool = _map_pinch_active
	var was_marquee: bool = _map_marquee_active
	var was_moved: bool = _map_moved

	_map_pinch_active = false
	_map_marquee_active = false
	_map_hold_eligible = false
	_map_hold_accum = 0.0

	if GameManager.build_mode_active:
		var bm: Node = get_tree().get_first_node_in_group("build_manager")
		if bm != null and bm.has_method("set_touch_ghost_screen_pos"):
			bm.call("set_touch_ghost_screen_pos", pos)
		return

	if was_marquee:
		if rts != null and rts.has_method("touch_select_in_marquee"):
			rts.call("touch_select_in_marquee", _map_start_pos, pos)
		if kotak_active:
			set_kotak_active(false)
		return

	if not was_pinch and not was_moved:
		if rts != null and rts.has_method("touch_smart_tap"):
			rts.call("touch_smart_tap", pos, GraphicsManager.touch_mode == "tapPintar")


func _get_cam_rig() -> IsoCamera:
	var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() != null else null
	return cam.get_parent() as IsoCamera if cam != null else null


func _on_hero_skills_configured(_cid: String, skills: Array) -> void:
	for i: int in range(mini(3, skills.size())):
		var s: Dictionary = skills[i] as Dictionary
		var title: String = str(s.get("name", "Skill %d" % (i + 1)))
		var words: PackedStringArray = title.split(" ", false)
		var short_n: String = words[0].substr(0, 6) if not words.is_empty() else "S%d" % (i + 1)
		_skill_short_names[i] = short_n
	queue_redraw_pads()


func _on_hero_skill_cooldown(skill_id: String, remaining: float, _duration: float) -> void:
	match skill_id:
		"skill_1": _skill_cds[0] = remaining
		"skill_2": _skill_cds[1] = remaining
		"skill_3": _skill_cds[2] = remaining
		"dash": _dash_cd = remaining


func _on_interact_prompt_updated(
	is_visible: bool,
	title: String,
	_desc: String,
	_cost: int,
	_level: int,
	_max_level: int,
	progress: float,
	_can_afford: bool,
	_world_pos: Vector3,
	_cost_text: String
) -> void:
	_interact_visible = is_visible
	_interact_title = title
	_interact_progress = progress
	_interact_is_fish = ("Fishing" in title or "Pier" in title or "Mancing" in title)
	_sync_visibility()


func _on_fishing_state_changed(active: bool, _phase: String, _data: Dictionary) -> void:
	_is_fishing = active
	_sync_visibility()


func _draw_joystick_pad() -> void:
	if _joystick_pad == null or not _joystick_pad.visible:
		return
	var center: Vector2 = _joystick_pad.size * 0.5
	var base_col := Color(0.06, 0.08, 0.13, 0.72) if _joy_touch_idx == -1 else Color(0.08, 0.12, 0.18, 0.86)
	var ring_col := Color(0.86, 0.74, 0.40, 0.85) if _joy_touch_idx == -1 else Color(1.0, 0.88, 0.44, 0.98)
	_joystick_pad.draw_circle(center, 52.0, base_col)
	_joystick_pad.draw_arc(center, 52.0, 0.0, TAU, 36, ring_col, 2.5, true)
	_joystick_pad.draw_arc(center, 22.0, 0.0, TAU, 24, Color(0.86, 0.74, 0.40, 0.25), 1.2, true)
	var knob_pos: Vector2 = center + _joy_vec * JOY_RADIUS
	var knob_col := Color(0.95, 0.82, 0.42, 0.92) if _joy_touch_idx != -1 else Color(0.76, 0.80, 0.88, 0.78)
	_joystick_pad.draw_circle(knob_pos, 22.0, knob_col)
	_joystick_pad.draw_arc(knob_pos, 22.0, 0.0, TAU, 24, Color(1.0, 0.96, 0.84, 0.95), 2.0, true)


func _draw_action_pad() -> void:
	if _action_pad == null or not _action_pad.visible:
		return
	_draw_touch_btn(_action_pad, _action_rects["attack"], "SERANG", "", Color(1.0, 0.44, 0.32), int(_pressed_actions.get("attack", 0)) > 0, 0.0, 14)
	_draw_touch_btn(_action_pad, _action_rects["dash"], "DASH", "SPC", Color(0.42, 0.90, 1.0), int(_pressed_actions.get("dash", 0)) > 0, _dash_cd, 12)
	_draw_touch_btn(_action_pad, _action_rects["skill_0"], _skill_short_names[0], "Q", Color(1.0, 0.80, 0.30), int(_pressed_actions.get("skill_0", 0)) > 0, _skill_cds[0], 10)
	_draw_touch_btn(_action_pad, _action_rects["skill_1"], _skill_short_names[1], "E", Color(0.45, 0.86, 1.0), int(_pressed_actions.get("skill_1", 0)) > 0, _skill_cds[1], 10)
	_draw_touch_btn(_action_pad, _action_rects["skill_2"], _skill_short_names[2], "R", Color(0.94, 0.56, 1.0), int(_pressed_actions.get("skill_2", 0)) > 0, _skill_cds[2], 10)


func _draw_touch_btn(canvas: Control, rect: Rect2, label_txt: String, sub_txt: String, accent: Color, pressed: bool, cd: float, fsize: int) -> void:
	var c: Vector2 = rect.get_center()
	var rad: float = minf(rect.size.x, rect.size.y) * 0.5
	var on_cd: bool = cd > 0.05
	var fill := Color(accent.r * 0.35, accent.g * 0.35, accent.b * 0.35, 0.92) if pressed else (Color(0.05, 0.06, 0.10, 0.65) if on_cd else Color(0.07, 0.09, 0.14, 0.84))
	var edge := Color(0.42, 0.46, 0.54, 0.72) if on_cd else accent
	canvas.draw_circle(c, rad, fill)
	canvas.draw_arc(c, rad, 0.0, TAU, 32, edge, 2.5 if not pressed else 3.5, true)
	var font: Font = ThemeDB.fallback_font
	if font != null:
		var main_str: String = "%.1fs" % cd if on_cd else label_txt
		var col: Color = Color(0.86, 0.88, 0.94) if on_cd else Color(1.0, 0.97, 0.90)
		canvas.draw_string(font, Vector2(rect.position.x, c.y + (3.0 if sub_txt == "" else 1.0)), main_str, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, fsize, col)
		if sub_txt != "" and not on_cd:
			canvas.draw_string(font, Vector2(rect.position.x, c.y + 15.0), sub_txt, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 9, accent)


func _draw_interact_pad() -> void:
	if _interact_pad == null or not _interact_pad.visible:
		return
	var r := Rect2(Vector2.ZERO, _interact_pad.size)
	var pressed: bool = int(_pressed_actions.get("interact", 0)) > 0
	var fill := Color(0.14, 0.22, 0.14, 0.94) if pressed else Color(0.06, 0.09, 0.13, 0.90)
	_interact_pad.draw_rect(r, fill, true)
	if _interact_progress > 0.01:
		var prog_r := Rect2(Vector2(2.0, 2.0), Vector2((r.size.x - 4.0) * clampf(_interact_progress, 0.0, 1.0), r.size.y - 4.0))
		_interact_pad.draw_rect(prog_r, Color(0.32, 0.86, 0.56, 0.48), true)
	var edge := Color(0.40, 0.94, 0.62) if _interact_is_fish else Color(1.0, 0.84, 0.36)
	_interact_pad.draw_rect(r, edge, false, 2.0)
	var font: Font = ThemeDB.fallback_font
	if font != null:
		var txt: String = "MANCING [F]" if _interact_is_fish else "TAHAN AKSI [F]"
		_interact_pad.draw_string(font, Vector2(0.0, r.size.y * 0.62), txt, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 12, Color(0.98, 0.96, 0.86))
