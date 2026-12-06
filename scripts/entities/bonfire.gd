class_name Bonfire
extends StaticBody3D

## Central Bonfire: core stronghold heart with HP pool, upgradeable light/healing aura,
## world-space HP bar, and night recovery. Extinguishing triggers Defeat.

const HIT_SPARKS_SCENE: PackedScene = preload("res://scenes/vfx/hit_sparks.tscn")

@export var max_level: int = 3
@export var upgrade_costs: Array[int] = [45, 90]

var level: int = 1
var max_hp: float = 500.0
var current_hp: float = 500.0

@onready var model_root: Node3D = $Model
@onready var fire_light: OmniLight3D = $FireLight
@onready var health_bar_pivot: Node3D = $HealthBar
@onready var health_fill: MeshInstance3D = $HealthBar/Fill

var _base_energy: float = 2.6
var _base_range: float = 14.0
var _target_energy: float = 2.6
var _target_range: float = 14.0
var _has_synced_time: bool = false
var _flicker_time: float = 0.0


func _ready() -> void:
	add_to_group("bonfire")
	add_to_group("interactables")
	PixelMaterialHelper.apply_nearest(model_root)
	EventBus.time_of_day_updated.connect(_on_time_of_day_updated)
	EventBus.night_wave_cleared.connect(_on_night_wave_cleared)
	_apply_night_factor(0.0, true)
	_refresh_health_bar()
	call_deferred("_emit_hp")


func _emit_hp() -> void:
	EventBus.bonfire_hp_changed.emit(current_hp, max_hp, level)


func _on_time_of_day_updated(normalized_time: float, _phase: String, _day_number: int) -> void:
	var nf: float = DayNightSystem.compute_night_factor(normalized_time)
	_apply_night_factor(nf, not _has_synced_time)
	_has_synced_time = true


func _on_night_wave_cleared(_day_number: int) -> void:
	heal_amount(max_hp * 0.25)


func _apply_night_factor(nf: float, snap: bool = false) -> void:
	var lv_bonus: float = float(level - 1) * 0.22
	_target_energy = lerpf(2.4, 7.4, nf) * (1.0 + lv_bonus)
	_target_range = lerpf(12.0, 20.5, nf) + float(level - 1) * 3.5
	if snap:
		_base_energy = _target_energy
		_base_range = _target_range
	if fire_light != null:
		fire_light.shadow_enabled = (nf > 0.25)


func _process(delta: float) -> void:
	var damp: float = 1.0 - exp(-4.0 * delta)
	_base_energy = lerpf(_base_energy, _target_energy, damp)
	_base_range = lerpf(_base_range, _target_range, damp)
	_flicker_time += delta
	if fire_light != null:
		var pulse: float = 0.90 + 0.10 * sin(_flicker_time * 8.5) + 0.05 * sin(_flicker_time * 17.3)
		fire_light.light_energy = _base_energy * pulse
		fire_light.omni_range = _base_range * (0.97 + 0.03 * sin(_flicker_time * 5.2))
	if health_bar_pivot != null and health_bar_pivot.visible:
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam != null:
			health_bar_pivot.global_basis = cam.global_basis


func get_hero_heal_rate() -> float:
	if level == 2:
		return 10.0
	if level >= 3:
		return 15.0
	return 6.0


func get_ally_attack_bonus() -> float:
	if level == 2:
		return 0.15
	if level >= 3:
		return 0.30
	return 0.0


func heal_amount(amount: float) -> void:
	if current_hp <= 0.0 or amount <= 0.0:
		return
	current_hp = minf(max_hp, current_hp + amount)
	_refresh_health_bar()
	EventBus.bonfire_hp_changed.emit(current_hp, max_hp, level)


func take_damage(amount: float, _attacker: Node3D = null) -> void:
	if current_hp <= 0.0 or amount <= 0.0:
		return
	current_hp = maxf(0.0, current_hp - amount)
	_refresh_health_bar()
	EventBus.bonfire_hp_changed.emit(current_hp, max_hp, level)
	EventBus.camera_trauma_requested.emit(0.20)
	AudioManager.play_sfx("sfx_wall_hit", -5.0, 0.1)
	_spawn_ember_sparks()
	if current_hp <= 0.0:
		EventBus.bonfire_destroyed.emit()
		GameManager.trigger_defeat("The Central Bonfire was extinguished!")


func drain_for_revive(amount: float) -> void:
	if current_hp <= 0.0:
		return
	current_hp = maxf(0.0, current_hp - amount)
	_refresh_health_bar()
	EventBus.bonfire_hp_changed.emit(current_hp, max_hp, level)
	if current_hp <= 0.0:
		EventBus.bonfire_destroyed.emit()
		GameManager.trigger_defeat("The Central Bonfire burned out reviving the Hero!")


func get_next_upgrade_cost() -> int:
	if level >= max_level:
		return 0
	var idx: int = clampi(level - 1, 0, upgrade_costs.size() - 1)
	return upgrade_costs[idx]


func upgrade_bonfire(free_cost: bool = false) -> bool:
	if level >= max_level:
		return false
	var cost: int = 0 if free_cost else get_next_upgrade_cost()
	if not free_cost and not GameManager.spend_gold(cost):
		return false
	level += 1
	max_hp = 750.0 if level == 2 else 1050.0
	current_hp = minf(max_hp, current_hp + 250.0)
	GameManager.buildings_built += 1
	var day_sys: Node = get_tree().get_first_node_in_group("day_night")
	var cur_t: float = float(day_sys.get("normalized_time")) if day_sys != null else 0.16
	_apply_night_factor(DayNightSystem.compute_night_factor(cur_t), false)
	_refresh_health_bar()
	EventBus.building_constructed.emit("bonfire", level, global_position)
	EventBus.bonfire_hp_changed.emit(current_hp, max_hp, level)
	EventBus.status_banner_requested.emit("Central Bonfire Upgraded to Lv %d!" % level, Color(1.0, 0.76, 0.30))
	return true


func can_interact() -> bool:
	return level < max_level and current_hp > 0.0


func get_interact_info() -> Dictionary:
	var cost: int = get_next_upgrade_cost()
	var can_afford: bool = GameManager.gold >= cost
	return {
		"title": "Central Bonfire Lv %d" % level,
		"desc": "Upgrade aura healing, max HP (+250) & ally haste (+15%).",
		"cost": cost,
		"level": level,
		"max_level": max_level,
		"can_afford": can_afford,
	}


func complete_interact() -> bool:
	return upgrade_bonfire(false)


func _refresh_health_bar() -> void:
	if health_bar_pivot == null or health_fill == null:
		return
	health_bar_pivot.visible = (current_hp > 0.0 and current_hp < max_hp)
	var ratio: float = clampf(current_hp / maxf(max_hp, 1.0), 0.0, 1.0)
	health_fill.scale.x = maxf(0.01, ratio)
	health_fill.position.x = -1.05 * (1.0 - ratio)


func _spawn_ember_sparks() -> void:
	var fx_parent: Node = get_tree().get_first_node_in_group("effects")
	if fx_parent == null:
		fx_parent = get_parent()
	if fx_parent == null:
		return
	var sparks: HitSparks = HIT_SPARKS_SCENE.instantiate() as HitSparks
	fx_parent.add_child(sparks)
	sparks.global_position = global_position + Vector3(0.0, 1.0, 0.0)
	sparks.configure_color(Color(1.0, 0.45, 0.14), 10)
