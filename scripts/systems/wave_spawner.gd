class_name WaveSpawner
extends Node3D

## Manages escalating 5-night wave compositions (Swarmer, Raider, Brute, Cursed Archer,
## and Night 5+ Night Warden Mini-Boss), sub-wave pacing, and wave-clear rewards.

const ENEMY_SCENE: PackedScene = preload("res://scenes/units/enemy_raider.tscn")

const CARDINAL_GATES: Array[Vector3] = [
	Vector3(0.0, 0.0, -19.5),
	Vector3(0.0, 0.0, 19.5),
	Vector3(-19.5, 0.0, 0.0),
	Vector3(19.5, 0.0, 0.0),
]

var _enemies_container: Node3D = null
var _spawn_queue: Array[Dictionary] = []
var _spawn_timer: float = 0.0
var _wave_active: bool = false
var _active_night_day: int = 1
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("wave_spawner")
	_rng.seed = 20261206
	_enemies_container = Node3D.new()
	_enemies_container.name = "WaveEnemies"
	add_child(_enemies_container)

	EventBus.day_phase_changed.connect(_on_day_phase_changed)
	EventBus.wave_spawn_requested.connect(_on_test_wave_requested)
	EventBus.enemy_killed.connect(_on_enemy_killed)
	call_deferred("_notify_enemy_count")


func is_wave_active() -> bool:
	return _wave_active


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("spawn_test_wave"):
		_on_test_wave_requested()

	if GameManager.run_state != "playing":
		return

	if not _spawn_queue.is_empty():
		_spawn_timer -= delta
		while not _spawn_queue.is_empty() and _spawn_timer <= 0.0:
			var item: Dictionary = _spawn_queue.pop_front() as Dictionary
			var gate_idx: int = int(item.get("gate", 0))
			var base_pos: Vector3 = CARDINAL_GATES[gate_idx % CARDINAL_GATES.size()]
			var jitter := Vector3(_rng.randf_range(-2.2, 2.2), 0.0, _rng.randf_range(-2.2, 2.2))
			spawn_enemy(str(item.get("type", "raider")), base_pos + jitter, true, float(item.get("scale", 1.0)))
			if not _spawn_queue.is_empty():
				var next_item: Dictionary = _spawn_queue[0] as Dictionary
				_spawn_timer = float(next_item.get("delay", 0.35))

	if _wave_active and _spawn_queue.is_empty():
		var alive: int = _count_alive_enemies()
		if alive == 0:
			_complete_night_wave()


func _on_day_phase_changed(phase: String, day_number: int) -> void:
	if phase == "night" and not GameManager.is_pvp_mode():
		start_night_wave(day_number)


func _on_test_wave_requested() -> void:
	var roster: Array[String] = ["swarmer", "raider", "archer", "brute"]
	for i: int in range(roster.size()):
		var base_gate: Vector3 = CARDINAL_GATES[i % CARDINAL_GATES.size()]
		var jitter := Vector3(_rng.randf_range(-2.0, 2.0), 0.0, _rng.randf_range(-2.0, 2.0))
		spawn_enemy(roster[i], base_gate + jitter, true, 1.0)
	_notify_enemy_count()
	EventBus.status_banner_requested.emit("Test Squad Spawned (Swarmer, Raider, Archer, Brute)", Color(1.0, 0.56, 0.42))


func start_night_wave(day_number: int) -> void:
	_wave_active = true
	_active_night_day = day_number
	_spawn_queue.clear()
	_spawn_timer = 0.05

	var day_scale: float = 1.0 + maxf(0.0, float(day_number - 1)) * 0.14
	var specs: Dictionary = _get_night_roster(day_number)
	var flat_list: Array[String] = []
	for key: Variant in specs.keys():
		var count: int = int(specs.get(key, 0))
		for _k: int in range(count):
			flat_list.append(str(key))

	# Interleave enemy types cleanly while placing Night Warden in final burst
	var had_warden: bool = false
	if flat_list.has("warden"):
		flat_list.erase("warden")
		had_warden = true

	for i: int in range(flat_list.size()):
		var is_burst_break: bool = (i > 0 and i % 6 == 0)
		_spawn_queue.append({
			"type": flat_list[i],
			"gate": i % 4,
			"scale": day_scale,
			"delay": 4.2 if is_burst_break else 0.32,
		})

	if had_warden:
		_spawn_queue.append({
			"type": "warden",
			"gate": 0,
			"scale": day_scale,
			"delay": 2.5,
		})
		EventBus.status_banner_requested.emit("NIGHT WARDEN APPROACHES!", Color(0.55, 0.85, 1.0))


static func get_wave_preview_text(day_number: int) -> String:
	var roster: Dictionary = {}
	match day_number:
		1: roster = {"swarmer": 5, "raider": 4}
		2: roster = {"swarmer": 7, "raider": 5, "archer": 2}
		3: roster = {"swarmer": 9, "raider": 6, "archer": 3, "brute": 2}
		4: roster = {"swarmer": 10, "raider": 7, "archer": 4, "brute": 3}
		_:
			var extra: int = maxi(0, day_number - 5) * 2
			roster = {"swarmer": 11 + extra, "raider": 8 + extra, "archer": 5, "brute": 4, "warden": 1}
	var parts: Array[String] = []
	var labels: Dictionary = {"swarmer": "Imp", "raider": "Raider", "archer": "Mage", "brute": "Brute", "warden": "Warden"}
	for k: String in ["swarmer", "raider", "archer", "brute", "warden"]:
		var cnt: int = int(roster.get(k, 0))
		if cnt > 0:
			parts.append("%d %s" % [cnt, str(labels.get(k, k))])
	return "Night %d: %s" % [day_number, " · ".join(parts)]


func _get_night_roster(day_number: int) -> Dictionary:
	match day_number:
		1:
			return {"swarmer": 5, "raider": 4}
		2:
			return {"swarmer": 7, "raider": 5, "archer": 2}
		3:
			return {"swarmer": 9, "raider": 6, "archer": 3, "brute": 2}
		4:
			return {"swarmer": 10, "raider": 7, "archer": 4, "brute": 3}
		_:
			var extra: int = maxi(0, day_number - 5) * 2
			return {"swarmer": 11 + extra, "raider": 8 + extra, "archer": 5, "brute": 4, "warden": 1}


func spawn_enemy(type_id: String, pos: Vector3, night_raid: bool = false, day_scale: float = 1.0) -> EnemyRaider:
	var enemy: EnemyRaider = ENEMY_SCENE.instantiate() as EnemyRaider
	enemy.configure_archetype(type_id, day_scale)
	_enemies_container.add_child(enemy)
	enemy.global_position = pos
	enemy.set_night_raid(night_raid)
	_notify_enemy_count()
	return enemy


func _complete_night_wave() -> void:
	_wave_active = false
	var bonus_gold: int = 20 + _active_night_day * 10
	var earned: int = GameManager.add_gold(bonus_gold, true)
	GameManager.add_rune_charge(1)
	EventBus.night_wave_cleared.emit(_active_night_day)
	EventBus.status_banner_requested.emit(
		"Night %d Survived! +%dg & +1 Rune Charge" % [_active_night_day, earned],
		Color(0.55, 0.95, 0.68)
	)
	var rs: Node = get_tree().get_first_node_in_group("relic_system")
	if rs != null and rs.has_method("offer_relic_choice"):
		rs.call("offer_relic_choice", 3)


func _on_enemy_killed(_pos: Vector3, _reward: int) -> void:
	call_deferred("_notify_enemy_count")


func _count_alive_enemies() -> int:
	var total: int = 0
	for n: Node in get_tree().get_nodes_in_group("enemies"):
		if n != null and is_instance_valid(n) and n.get("_dead") != true:
			total += 1
	return total


func _notify_enemy_count() -> void:
	EventBus.enemies_count_changed.emit(_count_alive_enemies())
