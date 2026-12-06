class_name DayNightSystem
extends Node

## Drives continuous astronomical Day -> Golden Hour -> Dusk -> Night -> Pre-Dawn -> Sunrise -> Morning
## lighting using cyclic keyframes, arc handoff at 0 brightness, and smooth fast-forward transitions.

const ATMOSPHERE_KEYS: Array[Dictionary] = [
	{
		"t": 0.00, "sun_col": Color(0.55, 0.48, 0.72), "sun_energy": 0.0,
		"shadow_op": 0.0, "amb_col": Color(0.16, 0.24, 0.40), "amb_energy": 0.56,
		"bg_col": Color(0.09, 0.14, 0.24), "fog_col": Color(0.14, 0.19, 0.30),
		"fog_density": 0.0062, "night_factor": 0.82,
	},
	{
		"t": 0.075, "sun_col": Color(1.0, 0.64, 0.44), "sun_energy": 0.74,
		"shadow_op": 0.62, "amb_col": Color(0.38, 0.36, 0.48), "amb_energy": 0.50,
		"bg_col": Color(0.28, 0.26, 0.28), "fog_col": Color(0.42, 0.36, 0.34),
		"fog_density": 0.0044, "night_factor": 0.36,
	},
	{
		"t": 0.15, "sun_col": Color(1.0, 0.96, 0.85), "sun_energy": 1.16,
		"shadow_op": 0.78, "amb_col": Color(0.24, 0.44, 0.68), "amb_energy": 0.46,
		"bg_col": Color(0.24, 0.44, 0.24), "fog_col": Color(0.30, 0.52, 0.30),
		"fog_density": 0.0018, "night_factor": 0.0,
	},
	{
		"t": 0.33, "sun_col": Color(1.0, 0.97, 0.89), "sun_energy": 1.26,
		"shadow_op": 0.80, "amb_col": Color(0.24, 0.46, 0.70), "amb_energy": 0.46,
		"bg_col": Color(0.24, 0.46, 0.26), "fog_col": Color(0.30, 0.54, 0.32),
		"fog_density": 0.0016, "night_factor": 0.0,
	},
	{
		"t": 0.47, "sun_col": Color(1.0, 0.85, 0.60), "sun_energy": 1.18,
		"shadow_op": 0.78, "amb_col": Color(0.34, 0.42, 0.50), "amb_energy": 0.47,
		"bg_col": Color(0.22, 0.34, 0.22), "fog_col": Color(0.32, 0.40, 0.26),
		"fog_density": 0.0028, "night_factor": 0.14,
	},
	{
		"t": 0.55, "sun_col": Color(1.0, 0.58, 0.24), "sun_energy": 0.96,
		"shadow_op": 0.70, "amb_col": Color(0.36, 0.26, 0.26), "amb_energy": 0.50,
		"bg_col": Color(0.18, 0.14, 0.16), "fog_col": Color(0.28, 0.19, 0.17),
		"fog_density": 0.0052, "night_factor": 0.52,
	},
	{
		"t": 0.645, "sun_col": Color(0.72, 0.40, 0.42), "sun_energy": 0.0,
		"shadow_op": 0.0, "amb_col": Color(0.15, 0.24, 0.36), "amb_energy": 0.58,
		"bg_col": Color(0.08, 0.15, 0.22), "fog_col": Color(0.10, 0.18, 0.26),
		"fog_density": 0.0068, "night_factor": 0.84,
	},
	{
		"t": 0.71, "sun_col": Color(0.26, 0.52, 0.68), "sun_energy": 0.48,
		"shadow_op": 0.48, "amb_col": Color(0.10, 0.31, 0.42), "amb_energy": 0.74,
		"bg_col": Color(0.05, 0.16, 0.22), "fog_col": Color(0.06, 0.19, 0.25),
		"fog_density": 0.0074, "night_factor": 1.0,
	},
	{
		"t": 0.86, "sun_col": Color(0.26, 0.52, 0.68), "sun_energy": 0.52,
		"shadow_op": 0.52, "amb_col": Color(0.10, 0.32, 0.42), "amb_energy": 0.76,
		"bg_col": Color(0.05, 0.16, 0.22), "fog_col": Color(0.06, 0.19, 0.25),
		"fog_density": 0.0075, "night_factor": 1.0,
	},
	{
		"t": 0.965, "sun_col": Color(0.42, 0.50, 0.68), "sun_energy": 0.08,
		"shadow_op": 0.06, "amb_col": Color(0.14, 0.26, 0.40), "amb_energy": 0.62,
		"bg_col": Color(0.08, 0.15, 0.24), "fog_col": Color(0.12, 0.19, 0.28),
		"fog_density": 0.0066, "night_factor": 0.90,
	},
	{
		"t": 1.00, "sun_col": Color(0.55, 0.48, 0.72), "sun_energy": 0.0,
		"shadow_op": 0.0, "amb_col": Color(0.16, 0.24, 0.40), "amb_energy": 0.56,
		"bg_col": Color(0.09, 0.14, 0.24), "fog_col": Color(0.14, 0.19, 0.30),
		"fog_density": 0.0062, "night_factor": 0.82,
	},
]

const SUN_ARC_KEYS: Array[Dictionary] = [
	{"t": 0.00, "pitch": -10.0, "yaw": -68.0},
	{"t": 0.075, "pitch": -18.0, "yaw": -62.0},
	{"t": 0.15, "pitch": -39.0, "yaw": -38.0},
	{"t": 0.33, "pitch": -51.0, "yaw": -4.0},
	{"t": 0.47, "pitch": -34.0, "yaw": 24.0},
	{"t": 0.55, "pitch": -19.0, "yaw": 46.0},
	{"t": 0.645, "pitch": -10.0, "yaw": 58.0},
]

const MOON_ARC_KEYS: Array[Dictionary] = [
	{"t": 0.645, "pitch": -24.0, "yaw": -115.0},
	{"t": 0.71, "pitch": -40.0, "yaw": -108.0},
	{"t": 0.86, "pitch": -45.0, "yaw": -68.0},
	{"t": 0.965, "pitch": -28.0, "yaw": -46.0},
	{"t": 1.00, "pitch": -18.0, "yaw": -42.0},
]

@export var cycle_duration_sec: float = 120.0
@export var sun_light_path: NodePath
@export var world_env_path: NodePath

var day_number: int = 1
var normalized_time: float = 0.16
var current_phase: String = "day"
var is_paused: bool = false

var _sun: DirectionalLight3D = null
var _env: Environment = null
var _announced_initial: bool = false

var _transition_active: bool = false
var _transition_remaining: float = 0.0
var _transition_speed: float = 0.0
var _atmo_accum: float = 0.0


static func sample_atmosphere(t_raw: float) -> Dictionary:
	var t: float = fposmod(t_raw, 1.0)
	var k0: Dictionary = ATMOSPHERE_KEYS[0]
	var k1: Dictionary = ATMOSPHERE_KEYS[ATMOSPHERE_KEYS.size() - 1]
	for i: int in range(ATMOSPHERE_KEYS.size() - 1):
		var a: Dictionary = ATMOSPHERE_KEYS[i]
		var b: Dictionary = ATMOSPHERE_KEYS[i + 1]
		if t >= float(a["t"]) and t <= float(b["t"]):
			k0 = a
			k1 = b
			break

	var span: float = maxf(0.0001, float(k1["t"]) - float(k0["t"]))
	var seg_u: float = clampf((t - float(k0["t"])) / span, 0.0, 1.0)
	var s: float = seg_u * seg_u * (3.0 - 2.0 * seg_u)

	var arc: Dictionary = _sample_arc(t)
	return {
		"sun_col": (k0["sun_col"] as Color).lerp(k1["sun_col"] as Color, s),
		"sun_energy": lerpf(float(k0["sun_energy"]), float(k1["sun_energy"]), s),
		"pitch": float(arc["pitch"]),
		"yaw": float(arc["yaw"]),
		"shadow_op": lerpf(float(k0["shadow_op"]), float(k1["shadow_op"]), s),
		"amb_col": (k0["amb_col"] as Color).lerp(k1["amb_col"] as Color, s),
		"amb_energy": lerpf(float(k0["amb_energy"]), float(k1["amb_energy"]), s),
		"bg_col": (k0["bg_col"] as Color).lerp(k1["bg_col"] as Color, s),
		"fog_col": (k0["fog_col"] as Color).lerp(k1["fog_col"] as Color, s),
		"fog_density": lerpf(float(k0["fog_density"]), float(k1["fog_density"]), s),
		"night_factor": lerpf(float(k0["night_factor"]), float(k1["night_factor"]), s),
	}


static func _sample_arc(t: float) -> Dictionary:
	var keys: Array[Dictionary] = SUN_ARC_KEYS if t < 0.645 else MOON_ARC_KEYS
	var a0: Dictionary = keys[0]
	var a1: Dictionary = keys[keys.size() - 1]
	for i: int in range(keys.size() - 1):
		var cur: Dictionary = keys[i]
		var nxt: Dictionary = keys[i + 1]
		if t >= float(cur["t"]) and t <= float(nxt["t"]):
			a0 = cur
			a1 = nxt
			break
	var span: float = maxf(0.0001, float(a1["t"]) - float(a0["t"]))
	var u: float = clampf((t - float(a0["t"])) / span, 0.0, 1.0)
	return {
		"pitch": lerpf(float(a0["pitch"]), float(a1["pitch"]), u),
		"yaw": lerpf(float(a0["yaw"]), float(a1["yaw"]), u),
	}


static func compute_night_factor(t_raw: float) -> float:
	var sat: Dictionary = sample_atmosphere(t_raw)
	return float(sat.get("night_factor", 0.0))


func _ready() -> void:
	add_to_group("day_night")
	_sun = get_node_or_null(sun_light_path) as DirectionalLight3D
	if _sun != null:
		_sun.add_to_group("sun")
	var world_env: WorldEnvironment = get_node_or_null(world_env_path) as WorldEnvironment
	if world_env != null:
		world_env.add_to_group("world_env")
		_env = world_env.environment
		if _env != null:
			_env.tonemap_mode = Environment.TONE_MAPPER_AGX
	GraphicsManager.call_deferred("reapply_to_scene")
	EventBus.skip_phase_requested.connect(skip_to_next_phase)
	EventBus.night_wave_cleared.connect(_on_night_wave_cleared)

	for arg: String in OS.get_cmdline_user_args():
		if arg == "--preview-sunset":
			normalized_time = 0.56
		elif arg == "--preview-night":
			normalized_time = 0.78
		elif arg.begins_with("--preview-time="):
			var raw: String = arg.trim_prefix("--preview-time=")
			if raw.is_valid_float():
				normalized_time = fposmod(float(raw), 1.0)

	_evaluate_phase()
	_apply_atmosphere()
	call_deferred("_emit_initial_state")


func _emit_initial_state() -> void:
	EventBus.day_phase_changed.emit(current_phase, day_number)
	EventBus.time_of_day_updated.emit(normalized_time, current_phase, day_number)
	_announced_initial = true


func _on_night_wave_cleared(_cleared_day: int) -> void:
	if current_phase == "night" or normalized_time >= 0.64:
		_start_smooth_advance_to(0.13, 3.6, true)


func _start_smooth_advance_to(target_t: float, duration_sec: float, wrap_to_next_day: bool = false) -> void:
	var tgt: float = fposmod(target_t, 1.0)
	var delta_t: float = tgt - normalized_time
	if wrap_to_next_day or delta_t <= 0.0:
		delta_t = (1.0 - normalized_time) + tgt
	delta_t = maxf(delta_t, 0.005)
	_transition_remaining = delta_t
	_transition_speed = delta_t / maxf(duration_sec, 0.2)
	_transition_active = true


func _process(delta: float) -> void:
	if GameManager.run_state != "playing":
		return
	if Input.is_action_just_pressed("skip_time"):
		skip_to_next_phase()
	elif Input.is_action_just_pressed("toggle_time_pause"):
		is_paused = not is_paused
		var msg: String = "Time Paused" if is_paused else "Time Resumed"
		EventBus.status_banner_requested.emit(msg, Color(0.85, 0.88, 0.95))

	if not is_paused:
		if _transition_active:
			var step: float = minf(_transition_remaining, _transition_speed * delta)
			_transition_remaining -= step
			normalized_time += step
			if normalized_time >= 1.0:
				normalized_time -= 1.0
				day_number += 1
			if _transition_remaining <= 0.0001:
				_transition_active = false
		else:
			normalized_time += delta / maxf(cycle_duration_sec, 10.0)
			var wave_holding: bool = false
			if current_phase == "night":
				var ws: Node = get_tree().get_first_node_in_group("wave_spawner")
				if ws != null and ws.has_method("is_wave_active") and bool(ws.call("is_wave_active")):
					wave_holding = true
			if wave_holding:
				normalized_time = minf(normalized_time, 0.90)
			elif day_number == 1 and not GameManager.has_town_hall:
				normalized_time = minf(normalized_time, 0.44)
			elif normalized_time >= 1.0:
				normalized_time -= 1.0
				day_number += 1

	var prev_phase: String = current_phase
	_evaluate_phase()
	_atmo_accum += delta
	if _transition_active or current_phase != prev_phase or _atmo_accum >= 0.08:
		_atmo_accum = 0.0
		_apply_atmosphere()
		EventBus.time_of_day_updated.emit(normalized_time, current_phase, day_number)


func skip_to_next_phase() -> void:
	if current_phase == "day":
		_start_smooth_advance_to(0.55, 2.0, false)
	elif current_phase == "golden_hour":
		_start_smooth_advance_to(0.70, 1.8, false)
	else:
		var ws: Node = get_tree().get_first_node_in_group("wave_spawner")
		if ws != null and ws.has_method("is_wave_active") and bool(ws.call("is_wave_active")):
			EventBus.status_banner_requested.emit("Defeat the Night Wave before Dawn!", Color(1.0, 0.52, 0.38))
			return
		_start_smooth_advance_to(0.13, 2.6, true)


func _evaluate_phase() -> void:
	var next_phase: String = "day"
	if normalized_time >= 0.64:
		next_phase = "night"
	elif normalized_time >= 0.48:
		next_phase = "golden_hour"

	if next_phase != current_phase:
		current_phase = next_phase
		EventBus.day_phase_changed.emit(current_phase, day_number)
		if _announced_initial:
			AudioManager.play_sfx("sfx_phase_shift", -5.0, 0.02)
		match current_phase:
			"day":
				EventBus.status_banner_requested.emit("Day %d — Dawn Breaks" % day_number, Color(0.95, 0.82, 0.62))
			"golden_hour":
				EventBus.status_banner_requested.emit("Golden Hour — Prepare Your Defenses", Color(1.0, 0.74, 0.34))
			"night":
				EventBus.status_banner_requested.emit("Night %d — Shadow Raiders Attack!" % day_number, Color(0.55, 0.82, 1.0))


func _apply_atmosphere() -> void:
	var sat: Dictionary = sample_atmosphere(normalized_time)

	if _sun != null:
		_sun.light_color = sat["sun_col"] as Color
		_sun.light_energy = float(sat["sun_energy"])
		_sun.rotation_degrees = Vector3(float(sat["pitch"]), float(sat["yaw"]), 0.0)
		_sun.shadow_opacity = float(sat["shadow_op"])

	if _env != null:
		_env.background_color = sat["bg_col"] as Color
		_env.ambient_light_color = sat["amb_col"] as Color
		_env.ambient_light_energy = float(sat["amb_energy"])
		_env.fog_light_color = sat["fog_col"] as Color
		_env.fog_density = float(sat["fog_density"])
