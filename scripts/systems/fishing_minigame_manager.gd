class_name FishingMinigameManager
extends Node

## Hero Fishing Mini-Game adapted from wolrd-of-craft (src/game/fishing.js):
## Waiting -> Bite! (1.35s reaction window) -> Stardew Vertical Reeling Bar (hold LMB/Space) -> Caught/Missed.

const HIT_SPARKS_SCENE: PackedScene = preload("res://scenes/vfx/hit_sparks.tscn")

const FISH_PROFILES: Dictionary = {
	"ikan_kecil": {
		"name": "Lake Carp",
		"weight": 42,
		"food": 15,
		"gold": 0,
		"wood": 0,
		"bar_size": 0.34,
		"speed": 0.42,
		"dash_chance": 0.35,
		"fill_rate": 0.36,
		"drain_rate": 0.16,
	},
	"ikan_sedang": {
		"name": "Silver Pike",
		"weight": 30,
		"food": 25,
		"gold": 0,
		"wood": 0,
		"bar_size": 0.29,
		"speed": 0.62,
		"dash_chance": 0.55,
		"fill_rate": 0.33,
		"drain_rate": 0.18,
	},
	"ikan_besar": {
		"name": "Golden Trout",
		"weight": 18,
		"food": 40,
		"gold": 15,
		"wood": 0,
		"bar_size": 0.25,
		"speed": 0.85,
		"dash_chance": 0.72,
		"fill_rate": 0.30,
		"drain_rate": 0.20,
	},
	"sepatu_bekas": {
		"name": "Driftwood Boot",
		"weight": 10,
		"food": 0,
		"gold": 0,
		"wood": 6,
		"bar_size": 0.38,
		"speed": 0.22,
		"dash_chance": 0.15,
		"fill_rate": 0.42,
		"drain_rate": 0.12,
	},
}

var phase: String = "idle"
var fish_pos: float = 0.56
var bar_pos: float = 0.45
var bar_size: float = 0.32
var catch_progress: float = 0.34
var in_zone: bool = true
var candidate_item: String = "ikan_kecil"

var _active_pier: Node3D = null
var _rig: FishingRig3D = null
var _holding: bool = false
var _bite_timer: float = 0.0
var _reaction_timer: float = 0.0
var _result_timer: float = 0.0
var _fish_target: float = 0.72
var _fish_retarget_in: float = 0.45
var _bar_vel: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	add_to_group("fishing_minigame")
	EventBus.fishing_minigame_requested.connect(_on_fishing_requested)
	EventBus.run_ended.connect(func(_v: bool, _s: Dictionary) -> void: cancel_fishing())


func is_active() -> bool:
	return phase != "idle"


func _on_fishing_requested(pier: Node3D) -> void:
	start_fishing(pier, false)


func start_fishing(pier: Node3D, force_reeling: bool = false) -> bool:
	if pier == null or not is_instance_valid(pier):
		return false
	if phase != "idle":
		return false

	_active_pier = pier
	var stand_p: Vector3 = pier.call("get_fishing_stand_pos") as Vector3 if pier.has_method("get_fishing_stand_pos") else pier.global_position
	var bob_p: Vector3 = pier.call("get_fishing_bobber_pos") as Vector3 if pier.has_method("get_fishing_bobber_pos") else (pier.global_position + Vector3(0.0, 0.05, 3.0))

	var hero: HeroController = get_tree().get_first_node_in_group("hero") as HeroController
	if hero != null:
		hero.start_fishing_stance(stand_p, bob_p)

	if _rig == null or not is_instance_valid(_rig):
		_rig = FishingRig3D.new()
		var fx_parent: Node = get_tree().get_first_node_in_group("effects")
		if fx_parent == null:
			fx_parent = get_parent()
		if fx_parent != null:
			fx_parent.add_child(_rig)
	if _rig != null:
		_rig.start_rig(stand_p, bob_p)

	_holding = false
	_bar_vel = 0.0
	if force_reeling:
		_enter_reeling()
	else:
		phase = "waiting"
		_bite_timer = _rng.randf_range(1.9, 3.8)
		_emit_state()
	AudioManager.play_sfx("sfx_pickup", -5.0, 0.10)
	return true


func _input(event: InputEvent) -> void:
	if phase == "idle" or GameManager.run_state != "playing" or get_tree().paused:
		return

	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if kev.keycode == KEY_ESCAPE and kev.pressed and not kev.echo:
			cancel_fishing()
			get_viewport().set_input_as_handled()
			return
		if kev.keycode == KEY_SPACE or kev.keycode == KEY_F:
			if kev.pressed and not kev.echo:
				if phase in ["waiting", "bite"]:
					tap_action()
				elif phase == "reeling":
					set_holding(true)
			elif not kev.pressed and phase == "reeling":
				set_holding(false)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			cancel_fishing()
			get_viewport().set_input_as_handled()
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if phase in ["waiting", "bite"]:
					tap_action()
				elif phase == "reeling":
					set_holding(true)
			else:
				set_holding(false)
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		for btn_n: Node in get_tree().get_nodes_in_group("fishing_cancel_btn"):
			if btn_n is Control and is_instance_valid(btn_n) and (btn_n as Control).visible and (btn_n as Control).get_global_rect().has_point(st.position):
				return
		if st.pressed:
			if phase in ["waiting", "bite"]:
				tap_action()
			elif phase == "reeling":
				set_holding(true)
		else:
			set_holding(false)
		get_viewport().set_input_as_handled()


func set_holding(down: bool) -> void:
	_holding = down


func tap_action() -> void:
	if phase == "waiting":
		_enter_missed("Pulled too early! Fish escaped...")
	elif phase == "bite":
		_enter_reeling()


func _process(delta: float) -> void:
	if phase == "idle":
		return
	tick_minigame(delta)


func tick_minigame(delta: float) -> void:
	var dt: float = minf(0.08, maxf(0.001, delta))
	match phase:
		"waiting":
			_bite_timer -= dt
			if _bite_timer <= 0.0:
				phase = "bite"
				_reaction_timer = 1.35
				if _rig != null:
					_rig.set_phase("bite")
				_spawn_bite_splash()
				AudioManager.play_sfx("sfx_coin", -2.0, 0.14)
				_emit_state()
		"bite":
			_reaction_timer -= dt
			if _reaction_timer <= 0.0:
				_enter_missed("Too slow! The fish swam away...")
		"reeling":
			var prof: Dictionary = FISH_PROFILES.get(candidate_item, FISH_PROFILES["ikan_kecil"]) as Dictionary
			_fish_retarget_in -= dt
			if _fish_retarget_in <= 0.0:
				_fish_retarget_in = _rng.randf_range(0.45, 1.35)
				var jump: float = 0.45 if _rng.randf() < float(prof.get("dash_chance", 0.35)) else 0.22
				_fish_target = clampf(0.1 + _rng.randf() * 0.8 + (_rng.randf() - 0.5) * jump, 0.04, 0.96)
			var fdx: float = _fish_target - fish_pos
			var max_mv: float = float(prof.get("speed", 0.45)) * dt
			if absf(fdx) <= max_mv:
				fish_pos = _fish_target
			else:
				fish_pos = clampf(fish_pos + signf(fdx) * max_mv, 0.03, 0.97)

			var accel: float = 2.65 if _holding else -2.25
			_bar_vel = clampf(_bar_vel * exp(-7.2 * dt) + accel * dt, -1.45, 1.45)
			var half: float = bar_size * 0.5
			bar_pos += _bar_vel * dt
			if bar_pos < half:
				bar_pos = half
				if _bar_vel < 0.0:
					_bar_vel = -_bar_vel * 0.2
			elif bar_pos > 1.0 - half:
				bar_pos = 1.0 - half
				if _bar_vel > 0.0:
					_bar_vel = -_bar_vel * 0.2

			in_zone = absf(fish_pos - bar_pos) <= (half + 0.025)
			var rate: float = float(prof.get("fill_rate", 0.35)) if in_zone else -float(prof.get("drain_rate", 0.16))
			catch_progress = clampf(catch_progress + rate * dt, 0.0, 1.0)
			if catch_progress >= 1.0:
				_enter_caught()
			elif catch_progress <= 0.0:
				_enter_missed("Line snapped! Keep fish inside green bar!")
			else:
				_emit_state()
		"caught", "missed":
			_result_timer -= dt
			if _result_timer <= 0.0:
				cancel_fishing()


func _enter_reeling() -> void:
	candidate_item = _roll_catch_item()
	var prof: Dictionary = FISH_PROFILES.get(candidate_item, FISH_PROFILES["ikan_kecil"]) as Dictionary
	phase = "reeling"
	bar_size = float(prof.get("bar_size", 0.32))
	fish_pos = 0.56
	bar_pos = 0.45
	catch_progress = 0.34
	in_zone = true
	_fish_target = 0.72
	_fish_retarget_in = 0.45
	_bar_vel = 0.0
	if _rig != null:
		_rig.set_phase("reeling", candidate_item)
	_emit_state()


func _enter_caught() -> void:
	phase = "caught"
	_result_timer = 1.25
	var prof: Dictionary = FISH_PROFILES.get(candidate_item, FISH_PROFILES["ikan_kecil"]) as Dictionary
	var fg: int = int(prof.get("food", 0))
	var gg: int = int(prof.get("gold", 0))
	var wg: int = int(prof.get("wood", 0))
	if fg > 0:
		GameManager.add_food(fg)
	if gg > 0:
		GameManager.add_gold(gg, true)
	if wg > 0:
		GameManager.add_wood(wg)
	if _rig != null:
		_rig.set_phase("caught", candidate_item)
	AudioManager.play_sfx("sfx_build_complete", -2.0, 0.06)
	var popup_txt: String = "+%d Food" % fg if fg > 0 else ("+%d Wood" % wg)
	if gg > 0:
		popup_txt += " +%dg" % gg
	if _active_pier != null and is_instance_valid(_active_pier):
		EventBus.resource_popup_requested.emit(_active_pier.global_position + Vector3(0.0, 2.0, 0.0), "%s! (%s)" % [str(prof.get("name", "Fish")), popup_txt], Color(0.45, 0.96, 1.0))
	EventBus.fishing_catch_completed.emit(candidate_item, fg, gg, wg)
	_emit_state()


func _enter_missed(_reason: String) -> void:
	phase = "missed"
	_result_timer = 1.05
	if _rig != null:
		_rig.set_phase("missed")
	AudioManager.play_sfx("sfx_hurt", -6.0, 0.12)
	_emit_state({"reason": _reason})


func cancel_fishing() -> void:
	phase = "idle"
	_holding = false
	_active_pier = null
	if _rig != null and is_instance_valid(_rig):
		_rig.stop_rig()
	var hero: HeroController = get_tree().get_first_node_in_group("hero") as HeroController
	if hero != null:
		hero.end_fishing_stance()
	EventBus.fishing_state_changed.emit(false, "idle", {})


func _emit_state(extra: Dictionary = {}) -> void:
	var prof: Dictionary = FISH_PROFILES.get(candidate_item, FISH_PROFILES["ikan_kecil"]) as Dictionary
	var payload: Dictionary = {
		"fish_pos": fish_pos,
		"bar_pos": bar_pos,
		"bar_size": bar_size,
		"catch_progress": catch_progress,
		"in_zone": in_zone,
		"item_id": candidate_item,
		"item_name": str(prof.get("name", "Fish")),
	}
	for k: Variant in extra.keys():
		payload[k] = extra[k]
	EventBus.fishing_state_changed.emit(true, phase, payload)


func _roll_catch_item() -> String:
	var total: int = 0
	for k: Variant in FISH_PROFILES.keys():
		total += int((FISH_PROFILES[k] as Dictionary).get("weight", 1))
	var r: int = _rng.randi_range(0, maxi(0, total - 1))
	for k: Variant in FISH_PROFILES.keys():
		r -= int((FISH_PROFILES[k] as Dictionary).get("weight", 1))
		if r < 0:
			return str(k)
	return "ikan_kecil"


func _spawn_bite_splash() -> void:
	if _active_pier == null or not is_instance_valid(_active_pier) or not _active_pier.has_method("get_fishing_bobber_pos"):
		return
	var fx_parent: Node = get_tree().get_first_node_in_group("effects")
	if fx_parent == null:
		fx_parent = get_parent()
	if fx_parent == null:
		return
	var sparks: HitSparks = HIT_SPARKS_SCENE.instantiate() as HitSparks
	fx_parent.add_child(sparks)
	sparks.global_position = (_active_pier.call("get_fishing_bobber_pos") as Vector3) + Vector3(0.0, 0.12, 0.0)
	sparks.configure_color(Color(0.65, 0.96, 1.0), 10)
