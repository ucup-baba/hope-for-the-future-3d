extends Node

## Pooled retro-medieval SFX player + smooth crossfading Day/Night dynamic BGM manager.

const SFX_DIR := "res://assets/audio/sfx/"
const BGM_DIR := "res://assets/audio/bgm/"
const POOL_SIZE := 14

var _streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _next_idx: int = 0

var _bgm_day: AudioStreamPlayer = null
var _bgm_night: AudioStreamPlayer = null
var _bgm_tween: Tween = null
var _web_audio_unlocked: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i: int in range(POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.bus = &"Master"
		add_child(player)
		_pool.append(player)

	var names: Array[String] = [
		"sfx_slash",
		"sfx_cleave",
		"sfx_hit",
		"sfx_crit",
		"sfx_dash",
		"sfx_enemy_die",
		"sfx_phase_shift",
		"sfx_build_tick",
		"sfx_build_complete",
		"sfx_coin",
		"sfx_arrow",
		"sfx_lightning",
		"sfx_wall_hit",
		"sfx_wall_break",
		"sfx_relic_pickup",
		"sfx_portal_charge",
		"sfx_victory",
		"sfx_defeat",
		"sfx_boss_slam",
		"sfx_chop_wood",
		"sfx_mine_stone",
		"sfx_tree_fall",
		"sfx_hammer",
		"sfx_pickup",
		"sfx_fireball",
		"sfx_frost_nova",
		"sfx_meteor",
		"sfx_poison",
		"sfx_shadow_dash",
		"sfx_trap_snap",
		"sfx_falcon",
		"sfx_shield_bash",
	]
	for sfx_name: String in names:
		var path: String = SFX_DIR + sfx_name + ".wav"
		if ResourceLoader.exists(path):
			_streams[sfx_name] = load(path)

	_setup_bgm()
	EventBus.day_phase_changed.connect(_on_day_phase_changed)


func _setup_bgm() -> void:
	_bgm_day = AudioStreamPlayer.new()
	_bgm_day.bus = &"Master"
	_bgm_day.volume_db = -14.0
	add_child(_bgm_day)

	_bgm_night = AudioStreamPlayer.new()
	_bgm_night.bus = &"Master"
	_bgm_night.volume_db = -80.0
	add_child(_bgm_night)

	var day_path: String = BGM_DIR + "bgm_day.wav"
	if ResourceLoader.exists(day_path):
		var s_day: AudioStream = load(day_path)
		_configure_loop(s_day)
		_bgm_day.stream = s_day

	var night_path: String = BGM_DIR + "bgm_night.wav"
	if ResourceLoader.exists(night_path):
		var s_night: AudioStream = load(night_path)
		_configure_loop(s_night)
		_bgm_night.stream = s_night

	if DisplayServer.get_name() != "headless" and not OS.has_feature("web"):
		if _bgm_day.stream != null:
			_bgm_day.play()
		if _bgm_night.stream != null:
			_bgm_night.play()


func _input(event: InputEvent) -> void:
	if _web_audio_unlocked or not OS.has_feature("web"):
		return
	if (event is InputEventMouseButton or event is InputEventKey or event is InputEventScreenTouch) and event.is_pressed():
		_web_audio_unlocked = true
		if _bgm_day != null and _bgm_day.stream != null and not _bgm_day.playing:
			_bgm_day.play()
		if _bgm_night != null and _bgm_night.stream != null and not _bgm_night.playing:
			_bgm_night.play()


func _configure_loop(stream: AudioStream) -> void:
	if stream is AudioStreamWAV:
		var wav: AudioStreamWAV = stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(round(wav.get_length() * float(wav.mix_rate)))


func _on_day_phase_changed(phase: String, _day_number: int) -> void:
	play_bgm_for_phase(phase)


func play_bgm_for_phase(phase: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _bgm_day == null or _bgm_night == null:
		return
	var night_focus: bool = (phase == "night")
	var day_target: float = -80.0 if night_focus else (-18.0 if phase == "golden_hour" else -14.0)
	var night_target: float = -12.0 if night_focus else (-22.0 if phase == "golden_hour" else -80.0)
	if _bgm_tween != null:
		_bgm_tween.kill()
	_bgm_tween = create_tween()
	_bgm_tween.set_parallel(true)
	_bgm_tween.tween_property(_bgm_day, "volume_db", day_target, 1.4)
	_bgm_tween.tween_property(_bgm_night, "volume_db", night_target, 1.4)


func play_sfx(sfx_name: String, volume_db: float = -4.0, pitch_jitter: float = 0.08) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var stream_val: Variant = _streams.get(sfx_name, null)
	if stream_val == null or not (stream_val is AudioStream):
		return
	var player: AudioStreamPlayer = _pool[_next_idx]
	_next_idx = (_next_idx + 1) % _pool.size()
	player.stream = stream_val as AudioStream
	player.volume_db = volume_db
	player.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	player.play()
