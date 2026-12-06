class_name BuildPlot
extends Node3D

## Unified RTS & Tower Defense Structure supporting 10 buildable buildings:
## Town Hall ("town_hall"), Cottage House ("house"), Lumber Camp ("lumber_camp"),
## Stone Quarry ("stone_quarry"), Wheat Field ("wheat_field"), Barracks ("barracks"),
## Archery Range ("archery"), Garrisonable Watchtower ("watchtower"),
## Fortified Gate ("wooden_wall"), and Blacksmith Forge ("blacksmith").
## Supports physics-sized colliders, animated scaffold construction, fire damage & Repair,
## Demolish refund, RTS Training Queue + Rally Point, and 1-3 Archer Balcony Garrisoning.

const SPIKE_BARRICADE_GLB: PackedScene = preload("res://assets/models/spike_barricade.glb")
const WOOD_WALL_GLB: PackedScene = preload("res://assets/models/wood_wall.glb")
const STONE_WALL_GLB: PackedScene = preload("res://assets/models/stone_wall_ruin.glb")
const WATCHTOWER_GLB: PackedScene = preload("res://assets/models/watchtower.glb")
const HARVESTER_HUT_GLB: PackedScene = preload("res://assets/models/harvester_hut.glb")
const WHEAT_PLOT_GLB: PackedScene = preload("res://assets/models/wheat_plot.glb")
const LUMBER_CAMP_GLB: PackedScene = preload("res://assets/models/lumber_camp.glb")
const STONE_QUARRY_GLB: PackedScene = preload("res://assets/models/stone_quarry.glb")
const BLACKSMITH_GLB: PackedScene = preload("res://assets/models/blacksmith.glb")
const TOWN_HALL_GLB: PackedScene = preload("res://assets/models/town_hall.glb")
const HOUSE_GLB: PackedScene = preload("res://assets/models/house.glb")
const BARRACKS_GLB: PackedScene = preload("res://assets/models/barracks.glb")
const ARCHERY_RANGE_GLB: PackedScene = preload("res://assets/models/archery_range.glb")
const FISHING_PIER_GLB: PackedScene = preload("res://assets/models/fishing_pier.glb")
const WINDMILL_GLB: PackedScene = preload("res://assets/models/windmill.glb")
const CONSTRUCTION_SCAFFOLD_GLB: PackedScene = preload("res://assets/models/construction_scaffold.glb")

const HARVESTER_SCENE: PackedScene = preload("res://scenes/units/villager_harvester.tscn")
const GUARD_SCENE: PackedScene = preload("res://scenes/units/ally_guard.tscn")
const PROJECTILE_SCENE: PackedScene = preload("res://scenes/vfx/projectile.tscn")
const HIT_SPARKS_SCENE: PackedScene = preload("res://scenes/vfx/hit_sparks.tscn")

const TEX_WHEAT_STALK: Texture2D = preload("res://assets/textures/tex_wheat_stalk.png")
const FOLIAGE_SHADER: Shader = preload("res://assets/shaders/foliage_sway.gdshader")

const BUILDING_SPECS: Dictionary = {
	"town_hall": {
		"title": "Town Hall Keep",
		"icon": "res://assets/icons/buildings/icon_town_hall.png",
		"footprint": Vector2(3.2, 2.9),
		"costs": [40, 80, 140],
		"costs_wood": [60, 75, 110],
		"costs_stone": [0, 35, 65],
		"hps": [650.0, 950.0, 1300.0],
		"supply": [10, 14, 18],
		"trains": ["worker"],
		"build_times": [4.5, 6.0, 7.5],
		"requires": [],
		"desc": "Primary stronghold Keep (+Supply, Resource Drop-off, Healing Aura). Trains Workers.",
	},
	"house": {
		"title": "House Cottage",
		"icon": "res://assets/icons/buildings/icon_house.png",
		"footprint": Vector2(2.0, 2.0),
		"costs": [15, 30, 50],
		"costs_wood": [30, 40, 55],
		"costs_stone": [0, 10, 20],
		"hps": [240.0, 360.0, 500.0],
		"supply": [6, 8, 10],
		"trains": [],
		"build_times": [3.5, 4.2, 5.0],
		"requires": ["town_hall"],
		"desc": "Increases maximum Supply (+6/+8/+10) to support larger armies and workers.",
	},
	"lumber_camp": {
		"title": "Lumber Camp",
		"icon": "res://assets/icons/buildings/icon_lumber_camp.png",
		"footprint": Vector2(2.2, 2.2),
		"costs": [15, 30, 50],
		"costs_wood": [35, 45, 60],
		"costs_stone": [0, 8, 16],
		"hps": [240.0, 360.0, 520.0],
		"supply": [0, 0, 0],
		"trains": [],
		"build_times": [3.8, 4.6, 5.4],
		"requires": ["town_hall"],
		"desc": "Wood drop-off outpost (+25% Wood yield) and stations a Worker Lumberjack.",
	},
	"stone_quarry": {
		"title": "Stone Quarry",
		"icon": "res://assets/icons/buildings/icon_stone_quarry.png",
		"footprint": Vector2(2.2, 2.2),
		"costs": [15, 32, 55],
		"costs_wood": [35, 45, 60],
		"costs_stone": [10, 18, 28],
		"hps": [260.0, 400.0, 560.0],
		"supply": [0, 0, 0],
		"trains": [],
		"build_times": [4.0, 4.8, 5.6],
		"requires": ["town_hall"],
		"desc": "Stone/Gold drop-off hub (+25% Stone yield) and stations a Worker Miner.",
	},
	"windmill": {
		"title": "Windmill",
		"icon": "res://assets/icons/buildings/icon_windmill.png",
		"footprint": Vector2(2.3, 2.3),
		"costs": [25, 45, 75],
		"costs_wood": [45, 60, 80],
		"costs_stone": [10, 20, 35],
		"hps": [280.0, 420.0, 600.0],
		"supply": [0, 0, 0],
		"trains": [],
		"build_times": [4.2, 5.0, 5.8],
		"requires": ["town_hall"],
		"desc": "Unlocks Wheat Fields and boosts nearby farm Food yield (+25% within 10.5m).",
	},
	"wheat_field": {
		"title": "Wheat Field",
		"icon": "res://assets/icons/buildings/icon_wheat_field.png",
		"footprint": Vector2(2.2, 2.2),
		"costs": [15, 28, 45],
		"costs_wood": [25, 32, 42],
		"costs_stone": [0, 0, 6],
		"hps": [160.0, 260.0, 380.0],
		"harvest": [8, 12, 18],
		"dawn": [10, 18, 28],
		"supply": [0, 0, 0],
		"trains": [],
		"build_times": [3.2, 3.8, 4.4],
		"requires": ["town_hall", "windmill"],
		"desc": "Requires Windmill. Grows golden crops harvested for Food (+25% yield near Windmill).",
	},
	"fishing_pier": {
		"title": "Fishing Pier",
		"icon": "res://assets/icons/buildings/icon_fishing_pier.png",
		"footprint": Vector2(2.6, 3.6),
		"costs": [20, 40],
		"costs_wood": [45, 55],
		"costs_stone": [10, 20],
		"hps": [180.0, 290.0],
		"supply": [0, 0],
		"trains": [],
		"build_times": [4.2, 5.0],
		"requires": ["town_hall", "lumber_camp"],
		"desc": "Requires Lumber Camp. Shore dock for Hero Stardew Fishing & automatic Worker fishing.",
	},
	"barracks": {
		"title": "Barracks",
		"icon": "res://assets/icons/buildings/icon_barracks.png",
		"footprint": Vector2(2.6, 2.4),
		"costs": [40, 65, 100],
		"costs_wood": [55, 70, 95],
		"costs_stone": [10, 24, 40],
		"hps": [420.0, 620.0, 860.0],
		"supply": [0, 0, 0],
		"trains": ["swordsman"],
		"build_times": [4.8, 5.6, 6.5],
		"requires": ["town_hall", "house"],
		"desc": "Requires House. Trains Frontline Swordsmen armed with broadswords and shields.",
	},
	"archery": {
		"title": "Archery Range",
		"icon": "res://assets/icons/buildings/icon_archery.png",
		"footprint": Vector2(2.6, 2.4),
		"costs": [40, 65, 100],
		"costs_wood": [60, 75, 100],
		"costs_stone": [10, 20, 36],
		"hps": [380.0, 560.0, 780.0],
		"supply": [0, 0, 0],
		"trains": ["archer"],
		"build_times": [4.8, 5.6, 6.5],
		"requires": ["town_hall", "lumber_camp"],
		"desc": "Requires Lumber Camp. Trains Ranger Archers or Garrison marksmen for Watchtowers.",
	},
	"watchtower": {
		"title": "Watchtower",
		"icon": "res://assets/icons/buildings/icon_watchtower.png",
		"footprint": Vector2(2.1, 2.1),
		"costs": [25, 45, 75],
		"costs_wood": [40, 55, 75],
		"costs_stone": [12, 24, 40],
		"hps": [320.0, 520.0, 760.0],
		"ranges": [11.5, 12.5, 13.5],
		"damages": [16.0, 24.0, 32.0],
		"intervals": [1.70, 1.50, 1.35],
		"supply": [0, 0, 0],
		"trains": [],
		"build_times": [4.4, 5.2, 6.0],
		"requires": ["town_hall", "stone_quarry"],
		"desc": "Requires Stone Quarry. Garrison 1-3 Archers for +35% Range & multi-shot!",
	},
	"wooden_wall": {
		"title": "Fortified Gate",
		"icon": "res://assets/icons/buildings/icon_wooden_wall.png",
		"footprint": Vector2(3.2, 1.0),
		"costs": [10, 20, 35],
		"costs_wood": [12, 18, 24],
		"costs_stone": [0, 6, 14],
		"hps": [220.0, 400.0, 650.0],
		"thorns": [5.0, 10.0, 16.0],
		"supply": [0, 0, 0],
		"trains": [],
		"build_times": [3.2, 4.0, 4.8],
		"requires": ["town_hall"],
		"desc": "Blocks enemies while allies walk through freely. Reflects thorn damage.",
	},
	"blacksmith": {
		"title": "Blacksmith Forge",
		"icon": "res://assets/icons/buildings/icon_blacksmith.png",
		"footprint": Vector2(2.4, 2.1),
		"costs": [35, 60, 95],
		"costs_wood": [45, 60, 80],
		"costs_stone": [15, 28, 45],
		"hps": [320.0, 480.0, 680.0],
		"supply": [0, 0, 0],
		"trains": [],
		"build_times": [5.0, 5.8, 6.6],
		"requires": ["town_hall", "barracks", "stone_quarry"],
		"desc": "Requires Barracks & Stone Quarry. Upgrades Hero & Army Attack/Armor.",
	},
	"harvester_hut": {
		"title": "Harvester Hut",
		"footprint": Vector2(2.2, 2.2),
		"costs": [20, 35, 58],
		"costs_wood": [30, 42, 56],
		"costs_stone": [0, 8, 16],
		"hps": [240.0, 380.0, 540.0],
		"supply": [0, 0, 0],
		"trains": ["worker"],
		"build_times": [4.0, 4.8, 5.6],
		"requires": ["town_hall"],
		"desc": "Trains Workers to harvest Wheat Fields and resource nodes.",
	},
}

const UNIT_TRAIN_SPECS: Dictionary = {
	"worker": {
		"id": "worker",
		"name": "Worker",
		"gold": 35,
		"wood": 0,
		"stone": 0,
		"food": 15,
		"pop": 1,
		"time": 4.0,
		"desc": "Gathers Wood, Stone, Gold, Wheat & Lake Fish; builds and repairs.",
	},
	"swordsman": {
		"id": "swordsman",
		"name": "Swordsman",
		"gold": 45,
		"wood": 10,
		"stone": 0,
		"food": 20,
		"pop": 1,
		"time": 5.0,
		"desc": "Sturdy melee shield-and-sword infantry.",
	},
	"archer": {
		"id": "archer",
		"name": "Archer",
		"gold": 45,
		"wood": 25,
		"stone": 0,
		"food": 15,
		"pop": 1,
		"time": 5.0,
		"desc": "Ranged marksman; can Garrison inside Watchtowers for +35% Range!",
	},
}

@export var building_id: String = "town_hall"
@export var initial_level: int = 0
@export var model_yaw_deg: float = 0.0

@onready var model_pivot: Node3D = $ModelPivot
@onready var foundation_root: Node3D = $Foundation
@onready var collider_body: StaticBody3D = $ColliderBody
@onready var collider_shape: CollisionShape3D = $ColliderBody/CollisionShape3D
@onready var health_bar_pivot: Node3D = $HealthBar
@onready var health_fill: MeshInstance3D = $HealthBar/Fill
@onready var build_bar_pivot: Node3D = $BuildBar
@onready var build_fill: MeshInstance3D = $BuildBar/Fill

var team_id: int = 0
var net_id: int = 0
var level: int = 0
var max_level: int = 3
var max_hp: float = 240.0
var current_hp: float = 240.0
var is_destroyed: bool = false
var is_selected: bool = false

var is_constructing: bool = false
var construction_progress: float = 0.0
var construction_duration: float = 4.5

var train_queue: Array[Dictionary] = []
var rally_point: Vector3 = Vector3.ZERO
var has_rally_point: bool = false
var garrisoned_archers: Array[AllyGuard] = []

var _pending_level: int = 0
var _pending_rebuild: bool = false
var _scaffold_node: Node3D = null
var _hammer_timer: float = 0.0
var _jolt_offset: Vector3 = Vector3.ZERO
var _hero_hammer_boost: float = 0.0
var _completion_tween: Tween = null
var _forge_flicker_t: float = 0.0
var _aura_heal_timer: float = 0.0
var _burn_fx_timer: float = 0.0
var fire_severity: int = 0

var _ring_mat: StandardMaterial3D = null
var _selection_ring: MeshInstance3D = null
var _rally_flag: Node3D = null
var _team_banner: Node3D = null
var _building_light: OmniLight3D = null
var _target_light_energy: float = 0.5
var _has_synced_light: bool = false
var _current_model_scene: PackedScene = null
var _model_node: Node3D = null
var _windmill_blades: Node3D = null
var _wheat_mmi: MultiMeshInstance3D = null
var _fire_fx: BuildingFireFX = null
var _fire_timer: float = 0.25
var _highlighted: bool = false
var _spawned_units: Array[Node3D] = []
var _rng := RandomNumberGenerator.new()


static func get_spec_for(bid: String) -> Dictionary:
	var val: Variant = BUILDING_SPECS.get(bid, BUILDING_SPECS["watchtower"])
	return val as Dictionary


static func get_footprint_for(bid: String) -> Vector2:
	var spec: Dictionary = get_spec_for(bid)
	return spec.get("footprint", Vector2(2.2, 2.2)) as Vector2


static func get_scene_for(bid: String, target_lv: int = 1) -> PackedScene:
	match bid:
		"town_hall": return TOWN_HALL_GLB
		"house": return HOUSE_GLB
		"barracks": return BARRACKS_GLB
		"archery": return ARCHERY_RANGE_GLB
		"wooden_wall":
			return SPIKE_BARRICADE_GLB if target_lv <= 1 else (WOOD_WALL_GLB if target_lv == 2 else STONE_WALL_GLB)
		"watchtower": return WATCHTOWER_GLB
		"windmill": return WINDMILL_GLB
		"fishing_pier": return FISHING_PIER_GLB
		"harvester_hut": return HARVESTER_HUT_GLB
		"wheat_field": return WHEAT_PLOT_GLB
		"lumber_camp": return LUMBER_CAMP_GLB
		"stone_quarry": return STONE_QUARRY_GLB
		"blacksmith": return BLACKSMITH_GLB
	return WATCHTOWER_GLB


static func get_level1_costs(bid: String) -> Dictionary:
	var spec: Dictionary = get_spec_for(bid)
	var golds: Array = spec.get("costs", [20]) as Array
	var woods: Array = spec.get("costs_wood", [0]) as Array
	var stones: Array = spec.get("costs_stone", [0]) as Array
	return {
		"gold": int(golds[0]),
		"wood": int(woods[0]),
		"stone": int(stones[0]),
	}


static func format_costs(costs: Dictionary) -> String:
	var parts: Array[String] = []
	var g: int = int(costs.get("gold", 0))
	var w: int = int(costs.get("wood", 0))
	var s: int = int(costs.get("stone", 0))
	var f: int = int(costs.get("food", 0))
	if g > 0: parts.append("%dg" % g)
	if w > 0: parts.append("%dw" % w)
	if s > 0: parts.append("%ds" % s)
	if f > 0: parts.append("%df" % f)
	if parts.is_empty():
		return "Free"
	return " · ".join(parts)


func setup(p_building_id: String, p_initial_level: int = 0, p_yaw_deg: float = 0.0, p_team_id: int = 0) -> void:
	building_id = p_building_id
	initial_level = clampi(p_initial_level, 0, max_level)
	model_yaw_deg = p_yaw_deg
	team_id = 1 if p_team_id == 1 else 0


func _ready() -> void:
	_rng.seed = hash(global_position) + hash(building_id)
	add_to_group("interactables")
	add_to_group("build_plots")
	rotation_degrees.y = model_yaw_deg
	_build_foundation_visual()
	_build_selection_ring()

	EventBus.gold_changed.connect(_on_gold_changed)
	EventBus.resources_changed.connect(_on_resources_changed)
	EventBus.relic_acquired.connect(_on_relic_acquired)
	EventBus.time_of_day_updated.connect(_on_time_of_day_updated)
	EventBus.night_wave_cleared.connect(_on_night_wave_cleared)

	if initial_level > 0:
		level = initial_level
		_recalc_max_hp(true)
	_rebuild_visuals()
	_sync_groups_and_collider()
	_sync_spawned_units()
	if building_id == "blacksmith" and level > 0:
		GameManager.recalculate_blacksmith_bonuses()
	if building_id in ["town_hall", "house"]:
		GameManager.recalculate_supply()


func _build_selection_ring() -> void:
	var fp: Vector2 = get_footprint_for(building_id)
	var outer_r: float = maxf(fp.x, fp.y) * 0.56 + 0.18
	var inner_r: float = outer_r - 0.14
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(32):
		var a0: float = (TAU * float(i)) / 32.0
		var a1: float = (TAU * float(i + 1)) / 32.0
		var p0 := Vector3(cos(a0) * inner_r, 0.05, sin(a0) * inner_r)
		var p1 := Vector3(cos(a0) * outer_r, 0.05, sin(a0) * outer_r)
		var p2 := Vector3(cos(a1) * outer_r, 0.05, sin(a1) * outer_r)
		var p3 := Vector3(cos(a1) * inner_r, 0.05, sin(a1) * inner_r)
		st.set_normal(Vector3.UP)
		st.add_vertex(p0)
		st.set_normal(Vector3.UP)
		st.add_vertex(p1)
		st.set_normal(Vector3.UP)
		st.add_vertex(p2)
		st.set_normal(Vector3.UP)
		st.add_vertex(p0)
		st.set_normal(Vector3.UP)
		st.add_vertex(p2)
		st.set_normal(Vector3.UP)
		st.add_vertex(p3)

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(0.32, 0.96, 0.54, 0.90)

	_selection_ring = MeshInstance3D.new()
	_selection_ring.mesh = st.commit()
	_selection_ring.material_override = mat
	_selection_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_selection_ring.visible = is_selected
	add_child(_selection_ring)


func set_selected(selected: bool) -> void:
	is_selected = selected
	if _selection_ring != null:
		_selection_ring.visible = selected
	if _rally_flag != null:
		_rally_flag.visible = selected and has_rally_point and not get_trainable_units().is_empty()


func _on_gold_changed(_new_gold: int) -> void:
	_update_foundation_color()


func _on_resources_changed(_gold: int, _wood: int, _stone: int) -> void:
	_update_foundation_color()


func _on_relic_acquired(relic_id: String, _stack: int) -> void:
	if relic_id == "ironbark_resin" and building_id == "wooden_wall" and level > 0 and not is_destroyed:
		var old_max: float = maxf(max_hp, 1.0)
		var ratio: float = current_hp / old_max
		_recalc_max_hp(false)
		current_hp = clampf(max_hp * ratio, 1.0, max_hp)
		_refresh_health_bar()


func _on_time_of_day_updated(normalized_time: float, _phase: String, _day_number: int) -> void:
	var nf: float = DayNightSystem.compute_night_factor(normalized_time)
	var night_peak: float = 2.8 if building_id in ["town_hall", "blacksmith"] else 2.4
	var day_base: float = 0.9 if building_id in ["town_hall", "blacksmith"] else 0.4
	_target_light_energy = lerpf(day_base, night_peak, nf)
	if not _has_synced_light and _building_light != null:
		_building_light.light_energy = _target_light_energy
		_has_synced_light = true


func _on_night_wave_cleared(_day_number: int) -> void:
	if level <= 0:
		return
	if is_destroyed and building_id != "town_hall":
		is_destroyed = false
		_recalc_max_hp(false)
		current_hp = max_hp * 0.5
		_rebuild_visuals()
		_sync_groups_and_collider()
		if building_id == "blacksmith":
			GameManager.recalculate_blacksmith_bonuses()
		if building_id in ["town_hall", "house"]:
			GameManager.recalculate_supply()
	elif not is_destroyed and current_hp < max_hp:
		current_hp = minf(max_hp, current_hp + max_hp * 0.30)
		_refresh_health_bar()
		_update_damage_fire_visuals()

	if building_id == "wheat_field" and not is_destroyed:
		var spec: Dictionary = _get_spec()
		var dawn_arr: Array = spec.get("dawn", [10, 18, 28]) as Array
		var idx: int = clampi(level - 1, 0, dawn_arr.size() - 1)
		var passive_food: int = int(dawn_arr[idx])
		if has_nearby_windmill():
			passive_food = int(round(float(passive_food) * 1.25))
		var earned_f: int = GameManager.add_team_resource(team_id, "food", passive_food, false)
		if team_id == GameManager.local_team_id:
			EventBus.resource_popup_requested.emit(global_position + Vector3(0.0, 1.6, 0.0), "+%d Food" % earned_f, Color(0.98, 0.72, 0.36))


func _process(delta: float) -> void:
	if GameManager.run_state != "playing":
		return
	_forge_flicker_t += delta
	if _building_light != null:
		var target_e: float = _target_light_energy
		if building_id == "blacksmith" or building_id == "town_hall":
			target_e *= 0.92 + 0.12 * sin(_forge_flicker_t * 8.5)
		_building_light.light_energy = lerpf(_building_light.light_energy, target_e, 1.0 - exp(-4.0 * delta))

	var cam: Camera3D = get_viewport().get_camera_3d()
	if health_bar_pivot != null and health_bar_pivot.visible and cam != null:
		health_bar_pivot.global_basis = cam.global_basis
	if build_bar_pivot != null and build_bar_pivot.visible and cam != null:
		build_bar_pivot.global_basis = cam.global_basis

	if is_constructing:
		_process_construction(delta)
		return

	if level > 0 and not is_destroyed:
		if building_id == "windmill" and _windmill_blades != null and is_instance_valid(_windmill_blades):
			_windmill_blades.rotation.z -= delta * (1.45 + float(maxi(0, level - 1)) * 0.35)
		_process_burning_fx(delta)
		_process_training_queue(delta)
		if building_id == "watchtower":
			_process_watchtower(delta)
		elif building_id == "town_hall":
			_process_town_hall_aura(delta)


func _process_burning_fx(delta: float) -> void:
	if fire_severity < 2 or DisplayServer.get_name() == "headless":
		return
	_burn_fx_timer -= delta
	if _burn_fx_timer <= 0.0:
		_burn_fx_timer = 0.75
		_spawn_build_sparks_at(Color(1.0, 0.45, 0.14), 3, 1.85)


func _process_town_hall_aura(delta: float) -> void:
	_aura_heal_timer -= delta
	if _aura_heal_timer > 0.0 or (GameManager.current_phase == "night" and not GameManager.is_pvp_mode()):
		return
	_aura_heal_timer = 1.0
	for n: Node in get_tree().get_nodes_in_group("heroes"):
		if n is HeroController and is_instance_valid(n):
			var h: HeroController = n as HeroController
			if not h._dead and h.team_id == team_id and h.global_position.distance_to(global_position) <= 8.0:
				h.heal(3.0)


func get_ally_attack_bonus() -> float:
	if level <= 0 or is_destroyed or is_constructing:
		return 0.0
	return 0.12 + float(level - 1) * 0.08


# --- TRAINING QUEUE & RALLY POINT ---
func get_trainable_units() -> Array:
	if level <= 0 or is_destroyed or is_constructing:
		return []
	var spec: Dictionary = _get_spec()
	return spec.get("trains", []) as Array


func get_queued_supply() -> int:
	var sum: int = 0
	for item: Dictionary in train_queue:
		sum += int(item.get("pop", 1))
	return sum


func queue_unit(unit_id: String) -> bool:
	var trainable: Array = get_trainable_units()
	if not (unit_id in trainable) or not UNIT_TRAIN_SPECS.has(unit_id):
		return false
	var is_local: bool = (team_id == GameManager.local_team_id)
	if train_queue.size() >= 5:
		if is_local:
			EventBus.status_banner_requested.emit("Training queue full (max 5)!", Color(1.0, 0.62, 0.34))
		return false
	var spec: Dictionary = UNIT_TRAIN_SPECS[unit_id] as Dictionary
	var pop_cost: int = int(spec.get("pop", 1))
	if not GameManager.has_team_supply_for(team_id, pop_cost):
		if is_local:
			EventBus.status_banner_requested.emit("Not enough Supply! Build Houses or Town Halls.", Color(1.0, 0.44, 0.36))
		return false
	var g: int = int(spec.get("gold", 0))
	var w: int = int(spec.get("wood", 0))
	var s: int = int(spec.get("stone", 0))
	var f: int = int(spec.get("food", 0))
	if not GameManager.spend_team_all(team_id, g, w, s, f):
		if is_local:
			EventBus.status_banner_requested.emit("Need %s!" % format_costs(spec), Color(1.0, 0.44, 0.36))
		return false

	var train_t: float = float(spec.get("time", 4.5))
	train_queue.append({
		"unit_id": unit_id,
		"name": str(spec.get("name", unit_id.capitalize())),
		"total": train_t,
		"remaining": train_t,
		"gold": g,
		"wood": w,
		"stone": s,
		"food": f,
		"pop": pop_cost,
	})
	GameManager.recalculate_supply()
	if is_local:
		AudioManager.play_sfx("sfx_pickup", -5.0, 0.08)
	return true


func cancel_queue_at(idx: int) -> bool:
	if idx < 0 or idx >= train_queue.size():
		return false
	var item: Dictionary = train_queue[idx]
	train_queue.remove_at(idx)
	GameManager.add_team_resource(team_id, "gold", int(item.get("gold", 0)), false)
	GameManager.add_team_resource(team_id, "wood", int(item.get("wood", 0)), false)
	GameManager.add_team_resource(team_id, "stone", int(item.get("stone", 0)), false)
	GameManager.add_team_resource(team_id, "food", int(item.get("food", 0)), false)
	GameManager.recalculate_supply()
	return true


func _process_training_queue(delta: float) -> void:
	if train_queue.is_empty():
		return
	var head: Dictionary = train_queue[0]
	var rem: float = float(head.get("remaining", 0.0)) - delta
	head["remaining"] = rem
	train_queue[0] = head
	if rem <= 0.0:
		var done_item: Dictionary = train_queue.pop_front() as Dictionary
		_spawn_trained_unit(str(done_item.get("unit_id", "worker")))
		GameManager.recalculate_supply()


func set_rally_point(world_pos: Vector3) -> void:
	rally_point = Vector3(world_pos.x, 0.0, world_pos.z)
	has_rally_point = true
	if _rally_flag == null:
		_rally_flag = Node3D.new()
		var pole := MeshInstance3D.new()
		var pmesh := CylinderMesh.new()
		pmesh.top_radius = 0.04
		pmesh.bottom_radius = 0.04
		pmesh.height = 1.1
		var pmat := StandardMaterial3D.new()
		pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pmat.albedo_color = Color(0.92, 0.88, 0.72)
		pmesh.material = pmat
		pole.mesh = pmesh
		pole.position.y = 0.55
		_rally_flag.add_child(pole)

		var banner := MeshInstance3D.new()
		var bmesh := BoxMesh.new()
		bmesh.size = Vector3(0.45, 0.28, 0.06)
		var bmat := StandardMaterial3D.new()
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat.albedo_color = Color(0.28, 0.96, 0.48)
		bmesh.material = bmat
		banner.mesh = bmesh
		banner.position = Vector3(0.22, 0.94, 0.0)
		_rally_flag.add_child(banner)
		add_child(_rally_flag)
	_rally_flag.global_position = rally_point
	_rally_flag.visible = is_selected


func _spawn_trained_unit(unit_id: String) -> void:
	var unit_parent: Node = get_parent()
	if unit_parent == null:
		return
	var spawn_offset: Vector3 = Vector3(0.0, 0.0, 2.15)
	if has_rally_point:
		var rdir: Vector3 = rally_point - global_position
		rdir.y = 0.0
		if rdir.length_squared() > 0.01:
			spawn_offset = rdir.normalized() * 2.15
	var spawn_pos: Vector3 = global_position + spawn_offset
	spawn_pos.y = 0.0
	var is_local: bool = (team_id == GameManager.local_team_id)

	if unit_id == "worker":
		var w: VillagerHarvester = HARVESTER_SCENE.instantiate() as VillagerHarvester
		w.configure_harvester(global_position, "wood", team_id)
		unit_parent.add_child(w)
		w.global_position = spawn_pos
		if has_rally_point:
			w.command_move(rally_point)
		if is_local:
			EventBus.ally_recruited.emit("worker", spawn_pos)
			EventBus.status_banner_requested.emit("Worker trained!", Color(0.55, 0.92, 0.68))
	else:
		var soldier: AllyGuard = GUARD_SCENE.instantiate() as AllyGuard
		soldier.configure_unit(unit_id, rally_point if has_rally_point else global_position, level, team_id)
		unit_parent.add_child(soldier)
		soldier.global_position = spawn_pos
		if has_rally_point:
			soldier.command_attack_move(rally_point)
		if is_local:
			EventBus.ally_recruited.emit(unit_id, spawn_pos)
			EventBus.status_banner_requested.emit("%s trained!" % unit_id.capitalize(), Color(0.45, 0.88, 1.0))


# --- GARRISONABLE WATCHTOWER ---
func get_garrison_capacity() -> int:
	if building_id != "watchtower" or level <= 0 or is_destroyed:
		return 0
	return clampi(level, 1, 3)


func can_garrison(unit: Node3D) -> bool:
	if building_id != "watchtower" or level <= 0 or is_destroyed or is_constructing:
		return false
	if not (unit is AllyGuard):
		return false
	var a: AllyGuard = unit as AllyGuard
	if a.unit_role != "archer" or a._dead or a.team_id != team_id:
		return false
	_prune_garrisoned()
	if garrisoned_archers.has(a):
		return true
	return garrisoned_archers.size() < get_garrison_capacity()


func garrison_archer(archer: AllyGuard) -> bool:
	if not can_garrison(archer):
		return false
	if not garrisoned_archers.has(archer):
		garrisoned_archers.append(archer)
	var idx: int = garrisoned_archers.find(archer)
	archer.enter_garrison(self, idx)
	AudioManager.play_sfx("sfx_build_complete", -6.0, 0.12)
	EventBus.selection_changed.emit([], self) if is_selected else null
	return true


func remove_garrisoned_archer(archer: AllyGuard) -> void:
	if garrisoned_archers.has(archer):
		var drop: Vector3 = global_position + Vector3(randf_range(-1.8, 1.8), 0.0, 2.0)
		garrisoned_archers.erase(archer)
		if is_instance_valid(archer) and not archer._dead:
			archer.leave_garrison(drop)
		for i: int in range(garrisoned_archers.size()):
			var rem_a: AllyGuard = garrisoned_archers[i]
			if is_instance_valid(rem_a):
				rem_a.garrison_slot_idx = i
	if is_selected:
		EventBus.selection_changed.emit([], self)


func eject_all_archers() -> int:
	_prune_garrisoned()
	var count: int = garrisoned_archers.size()
	var list_copy: Array[AllyGuard] = garrisoned_archers.duplicate()
	garrisoned_archers.clear()
	for i: int in range(list_copy.size()):
		var a: AllyGuard = list_copy[i]
		if a != null and is_instance_valid(a) and not a._dead:
			var ang: float = (TAU * float(i)) / maxf(1.0, float(list_copy.size()))
			var drop: Vector3 = global_position + Vector3(cos(ang) * 1.9, 0.0, sin(ang) * 1.9)
			a.leave_garrison(drop)
	if is_selected:
		EventBus.selection_changed.emit([], self)
	return count


func get_garrison_slot_world_pos(slot_idx: int) -> Vector3:
	var cap: int = maxi(1, garrisoned_archers.size())
	var y_deck: float = (2.56) * (0.96 + float(maxi(1, level) - 1) * 0.07)
	var local_pts: Array[Vector3] = [Vector3(0.0, y_deck, 0.0)]
	if cap == 2:
		local_pts = [Vector3(-0.46, y_deck, 0.42), Vector3(0.46, y_deck, -0.42)]
	elif cap >= 3:
		local_pts = [Vector3(-0.50, y_deck, 0.46), Vector3(0.50, y_deck, -0.46), Vector3(-0.32, y_deck, -0.32)]
	var local_off: Vector3 = local_pts[clampi(slot_idx, 0, local_pts.size() - 1)]
	return global_position + global_basis * local_off


func _prune_garrisoned() -> void:
	for i: int in range(garrisoned_archers.size() - 1, -1, -1):
		var a: AllyGuard = garrisoned_archers[i]
		if a == null or not is_instance_valid(a) or a._dead:
			garrisoned_archers.remove_at(i)


func get_watchtower_effective_range() -> float:
	var spec: Dictionary = _get_spec()
	var ranges: Array = spec.get("ranges", [11.5, 12.5, 13.5]) as Array
	var base_r: float = float(ranges[clampi(level - 1, 0, 2)])
	_prune_garrisoned()
	return base_r * 1.35 if garrisoned_archers.size() > 0 else base_r


func _process_watchtower(delta: float) -> void:
	_fire_timer -= delta
	if _fire_timer > 0.0:
		return
	_prune_garrisoned()
	var garrison_count: int = garrisoned_archers.size()
	var spec: Dictionary = _get_spec()
	var intervals: Array = spec.get("intervals", [1.70, 1.50, 1.35]) as Array
	var damages: Array = spec.get("damages", [16.0, 24.0, 32.0]) as Array
	var idx: int = clampi(level - 1, 0, 2)

	var atk_range: float = get_watchtower_effective_range()
	var target: Node3D = _find_nearest_enemy(atk_range)
	if target == null:
		_fire_timer = 0.22
		return

	var base_interval: float = float(intervals[idx])
	_fire_timer = (0.92 if garrison_count > 0 else base_interval)
	var fx_parent: Node = get_tree().get_first_node_in_group("effects")
	if fx_parent == null:
		fx_parent = get_parent()
	if fx_parent == null:
		return

	var team_ally_dmg: float = GameManager.get_team_blacksmith_ally_damage_bonus(team_id)
	var team_bolt_col: Color = Color(1.0, 0.42, 0.30) if (GameManager.is_pvp_mode() and team_id == 1) else (Color(1.0, 0.52, 0.16) if GameManager.tower_burn_dps > 0.0 else Color(0.55, 0.96, 0.65))
	if garrison_count > 0:
		for g_i: int in range(garrison_count):
			var arch: AllyGuard = garrisoned_archers[g_i]
			arch.play_garrison_shot_anim(target.global_position)
			var muzzle: Vector3 = arch.global_position + Vector3(0.0, 0.75, 0.0)
			var aim_pt: Vector3 = target.global_position + Vector3(0.0, 0.65, 0.0)
			var dir: Vector3 = aim_pt - muzzle
			var bolt: GameProjectile = PROJECTILE_SCENE.instantiate() as GameProjectile
			fx_parent.add_child(bolt)
			bolt.global_position = muzzle
			var g_dmg: float = (arch.base_damage + float(level) * 3.0) * (1.0 + team_ally_dmg)
			bolt.setup(dir, 24.0, g_dmg, true, team_bolt_col, GameManager.tower_burn_dps, team_id, self)
		AudioManager.play_sfx("sfx_arrow", -5.5, 0.12)
	else:
		var atk_dmg: float = float(damages[idx])
		var muzzle: Vector3 = global_position + Vector3(0.0, 3.2, 0.0)
		var dir: Vector3 = (target.global_position + Vector3(0.0, 0.65, 0.0)) - muzzle
		var bolt: GameProjectile = PROJECTILE_SCENE.instantiate() as GameProjectile
		fx_parent.add_child(bolt)
		bolt.global_position = muzzle
		var col: Color = Color(1.0, 0.36, 0.28) if (GameManager.is_pvp_mode() and team_id == 1) else (Color(1.0, 0.52, 0.16) if GameManager.tower_burn_dps > 0.0 else Color(1.0, 0.88, 0.42))
		bolt.setup(dir, 21.0, atk_dmg, true, col, GameManager.tower_burn_dps, team_id, self)
		AudioManager.play_sfx("sfx_arrow", -6.5, 0.10)


func get_full_repair_wood_cost() -> int:
	var spec: Dictionary = _get_spec()
	var woods: Array = spec.get("costs_wood", [0]) as Array
	var base_w: int = int(woods[0]) if woods.size() > 0 else 0
	if base_w <= 0:
		var golds: Array = spec.get("costs", [20]) as Array
		base_w = int(golds[0]) if golds.size() > 0 else 20
	return maxi(6, int(round(float(base_w) * 0.45)))


func get_remaining_repair_wood_cost() -> int:
	if is_destroyed or is_constructing or current_hp >= max_hp - 0.5:
		return 0
	var missing_ratio: float = clampf((max_hp - current_hp) / maxf(max_hp, 1.0), 0.0, 1.0)
	return maxi(1, int(ceil(float(get_full_repair_wood_cost()) * missing_ratio)))


func repair_tick_by_worker() -> Dictionary:
	if is_destroyed or is_constructing or level <= 0 or current_hp >= max_hp - 0.5:
		return {"repaired": false, "done": true, "out_of_wood": false}
	if not GameManager.spend_team_all(team_id, 0, 1, 0, 0):
		return {"repaired": false, "done": false, "out_of_wood": true}
	var full_w: int = maxi(1, get_full_repair_wood_cost())
	var hp_gain: float = maxf(max_hp / float(full_w), 12.0)
	current_hp = minf(max_hp, current_hp + hp_gain)
	_refresh_health_bar()
	_update_damage_fire_visuals()
	if team_id == GameManager.local_team_id:
		AudioManager.play_sfx("sfx_hammer", -6.5, 0.12)
	_spawn_build_sparks(Color(0.52, 0.94, 0.72), 6)
	return {
		"repaired": true,
		"done": current_hp >= max_hp - 0.5,
		"out_of_wood": false,
	}


func repair_building(amount_hp: float, wood_cost: int = -1) -> bool:
	if is_destroyed or is_constructing or level <= 0 or current_hp >= max_hp - 0.5 or amount_hp <= 0.0:
		return false
	var actual_heal: float = minf(amount_hp, max_hp - current_hp)
	var final_wood_cost: int = wood_cost
	if final_wood_cost < 0:
		var heal_ratio: float = clampf(actual_heal / maxf(max_hp, 1.0), 0.0, 1.0)
		final_wood_cost = maxi(1, int(ceil(float(get_full_repair_wood_cost()) * heal_ratio)))
	if final_wood_cost > 0 and not GameManager.spend_team_all(team_id, 0, final_wood_cost, 0, 0):
		return false
	current_hp = minf(max_hp, current_hp + actual_heal)
	_refresh_health_bar()
	_update_damage_fire_visuals()
	if team_id == GameManager.local_team_id:
		AudioManager.play_sfx("sfx_hammer", -6.5, 0.10)
	_spawn_build_sparks(Color(0.52, 0.94, 0.72), 6)
	return true


func demolish() -> void:
	if is_constructing:
		is_constructing = false
	eject_all_archers()
	while train_queue.size() > 0:
		cancel_queue_at(0)
	var costs: Dictionary = get_level1_costs(building_id)
	GameManager.add_team_resource(team_id, "gold", int(round(float(costs["gold"]) * 0.6)), false)
	GameManager.add_team_resource(team_id, "wood", int(round(float(costs["wood"]) * 0.6)), false)
	GameManager.add_team_resource(team_id, "stone", int(round(float(costs["stone"]) * 0.6)), false)
	if is_in_group("town_halls"):
		remove_from_group("town_halls")
	if is_in_group("houses"):
		remove_from_group("houses")
	if is_in_group("build_plots"):
		remove_from_group("build_plots")
	if team_id == GameManager.local_team_id:
		EventBus.status_banner_requested.emit("%s demolished (60%% refunded)" % str(_get_spec().get("title", "Building")), Color(0.95, 0.78, 0.42))
	GameManager.recalculate_supply()
	queue_free()


func boost_hero_hammer(duration: float = 0.25) -> void:
	_hero_hammer_boost = maxf(_hero_hammer_boost, duration)


func _process_construction(delta: float) -> void:
	# Pure Hero-timed construction (Thronefall style): no Worker hammering needed
	construction_progress = minf(1.0, construction_progress + delta / maxf(construction_duration, 0.5))
	_jolt_offset = _jolt_offset.lerp(Vector3.ZERO, 1.0 - exp(-14.0 * delta))
	_apply_constructing_pose()

	_hammer_timer -= delta
	if _hammer_timer <= 0.0:
		_hammer_timer = 0.52
		_jolt_offset = Vector3(0.05, -0.04, 0.05)
		var use_dust: bool = (_rng.randf() < 0.5)
		var spark_col: Color = Color(0.86, 0.82, 0.72) if use_dust else Color(0.95, 0.78, 0.34)
		_spawn_build_sparks_at(spark_col, 4, lerpf(0.35, 1.8, construction_progress))
		AudioManager.play_sfx("sfx_build_tick", -9.0, 0.14)

	if construction_progress >= 1.0:
		_finish_construction()


func apply_worker_build_boost(_extra_progress: float) -> void:
	pass


func _apply_constructing_pose() -> void:
	if model_pivot != null:
		var xz: float = lerpf(0.86, 1.0, construction_progress) + _jolt_offset.x
		var y_sc: float = lerpf(0.10, 0.96, ease(construction_progress, 0.75)) + _jolt_offset.y
		model_pivot.scale = Vector3(maxf(0.1, xz), maxf(0.08, y_sc), maxf(0.1, xz))
		if _wheat_mmi != null and is_instance_valid(_wheat_mmi):
			_wheat_mmi.scale = Vector3(1.0, maxf(0.15, construction_progress), 1.0)
	if _scaffold_node != null and is_instance_valid(_scaffold_node):
		var t1: Node3D = _scaffold_node.find_child("Tier1_Mid", true, false) as Node3D
		var t2: Node3D = _scaffold_node.find_child("Tier2_Top", true, false) as Node3D
		if t1 != null:
			t1.visible = (construction_progress >= 0.22)
		if t2 != null:
			t2.visible = (construction_progress >= 0.52)
	_refresh_build_bar()


func set_construction_preview(progress: float) -> void:
	is_constructing = true
	add_to_group("under_construction")
	_pending_level = maxi(1, level) if level > 0 else 1
	construction_progress = clampf(progress, 0.05, 0.95)
	_ensure_target_model_loaded(_pending_level)
	_spawn_scaffold()
	_apply_constructing_pose()


func _find_nearest_enemy(max_range: float) -> Node3D:
	var best: Node3D = null
	var best_d2: float = max_range * max_range
	for enemy: Node3D in GameManager.get_hostile_targets_for(team_id, false):
		var d2: float = global_position.distance_squared_to(enemy.global_position)
		if d2 < best_d2:
			best_d2 = d2
			best = enemy
	return best


func has_nearby_windmill(radius: float = 10.5) -> bool:
	var r2: float = radius * radius
	for n: Node in get_tree().get_nodes_in_group("windmills"):
		if not (n is BuildPlot) or not is_instance_valid(n):
			continue
		var wm: BuildPlot = n as BuildPlot
		if wm.team_id != team_id or wm.level <= 0 or wm.is_destroyed or wm.is_constructing:
			continue
		var diff: Vector3 = wm.global_position - global_position
		diff.y = 0.0
		if diff.length_squared() <= r2:
			return true
	return false


func get_harvest_value() -> int:
	if level <= 0 or is_destroyed or is_constructing:
		return 0
	var spec: Dictionary = _get_spec()
	var arr: Array = spec.get("harvest", [8, 12, 18]) as Array
	var idx: int = clampi(level - 1, 0, arr.size() - 1)
	var base_val: int = int(arr[idx])
	if building_id == "wheat_field" and has_nearby_windmill():
		return int(round(float(base_val) * 1.25))
	return base_val


func get_next_costs() -> Dictionary:
	var spec: Dictionary = _get_spec()
	var golds: Array = spec.get("costs", [20, 40, 70]) as Array
	var woods: Array = spec.get("costs_wood", [0, 0, 0]) as Array
	var stones: Array = spec.get("costs_stone", [0, 0, 0]) as Array
	if is_destroyed:
		var cur_idx: int = clampi(level - 1, 0, golds.size() - 1)
		return {
			"gold": maxi(5, int(round(float(golds[cur_idx]) * 0.5))),
			"wood": int(round(float(woods[cur_idx]) * 0.5)),
			"stone": int(round(float(stones[cur_idx]) * 0.5)),
		}
	if level >= max_level:
		return {"gold": 0, "wood": 0, "stone": 0}
	var next_idx: int = clampi(level, 0, golds.size() - 1)
	return {
		"gold": int(golds[next_idx]),
		"wood": int(woods[next_idx]),
		"stone": int(stones[next_idx]),
	}


func get_next_cost() -> int:
	return int(get_next_costs().get("gold", 0))


func can_interact() -> bool:
	if team_id != GameManager.local_team_id:
		return false
	return is_constructing or is_destroyed or level < max_level


func get_interact_info() -> Dictionary:
	var spec: Dictionary = _get_spec()
	var base_title: String = str(spec.get("title", "Structure"))
	if is_constructing:
		var pct: int = int(round(construction_progress * 100.0))
		var rem_sec: float = maxf(0.0, (1.0 - construction_progress) * construction_duration)
		return {
			"title": "Building %s (%d%%)" % [base_title, pct],
			"desc": "Construction completes automatically in %.1fs." % rem_sec,
			"cost": 0,
			"cost_text": "Building %d%% · %.1fs" % [pct, rem_sec],
			"level": _pending_level,
			"max_level": max_level,
			"can_afford": true,
			"is_constructing": true,
			"construction_progress": construction_progress,
		}

	if building_id == "fishing_pier" and level > 0 and not is_destroyed:
		return {
			"title": "Fishing Pier · Lv %d" % level,
			"desc": "Stand on pier and press [F] to play Hero Fishing Mini-Game (Workers also fish here automatically).",
			"cost": 0,
			"cost_text": "Press [F] · Fish Mini-Game",
			"level": level,
			"max_level": max_level,
			"can_afford": true,
			"is_constructing": false,
			"construction_progress": 0.0,
		}

	var costs: Dictionary = get_next_costs()
	var title: String = ""
	if is_destroyed:
		title = "Rebuild %s (Lv %d)" % [base_title, level]
	elif level == 0:
		title = "Build %s" % base_title
	else:
		title = "%s Lv %d → Lv %d" % [base_title, level, level + 1]
	return {
		"title": title,
		"desc": str(spec.get("desc", "")),
		"cost": int(costs["gold"]),
		"cost_text": format_costs(costs),
		"level": level,
		"max_level": max_level,
		"can_afford": GameManager.can_team_afford(team_id, int(costs["gold"]), int(costs["wood"]), int(costs["stone"])),
		"is_constructing": false,
		"construction_progress": 0.0,
	}


func set_highlighted(enabled: bool) -> void:
	if _highlighted == enabled:
		return
	_highlighted = enabled
	_update_foundation_color()


func complete_interact() -> bool:
	if is_constructing:
		return false
	if building_id == "fishing_pier" and level > 0 and not is_destroyed:
		EventBus.fishing_minigame_requested.emit(self)
		return true
	return build_or_upgrade(false, false)


func get_fishing_stand_pos() -> Vector3:
	return global_position + global_basis * Vector3(0.0, 0.32, 0.92)


func get_fishing_bobber_pos() -> Vector3:
	return global_position + global_basis * Vector3(0.0, 0.05, 3.15)


func harvest_fish_by_worker(amount: int = 12) -> int:
	var bonus: int = 6 if level >= 2 else 0
	var fx_parent: Node = get_tree().get_first_node_in_group("effects")
	if fx_parent == null:
		fx_parent = get_parent()
	if fx_parent != null:
		var sparks: HitSparks = HIT_SPARKS_SCENE.instantiate() as HitSparks
		fx_parent.add_child(sparks)
		sparks.global_position = get_fishing_bobber_pos() + Vector3(0.0, 0.14, 0.0)
		sparks.configure_color(Color(0.55, 0.94, 1.0), 8)
	AudioManager.play_sfx("sfx_pickup", -8.0, 0.15)
	return maxi(1, amount + bonus)


func build_or_upgrade(free_cost: bool = false, instant: bool = false) -> bool:
	if is_constructing:
		return false
	if not is_destroyed and level >= max_level:
		return false
	var is_local: bool = (team_id == GameManager.local_team_id)
	if not free_cost and GameManager.is_team_keep_emergency(team_id) and building_id != "town_hall":
		if is_local:
			EventBus.status_banner_requested.emit("Keep Hancur — Bangun ulang Town Hall Keep dulu!", Color(1.0, 0.36, 0.28))
		return false
	var costs: Dictionary = get_next_costs()
	if not free_cost and not GameManager.spend_team_all(team_id, int(costs["gold"]), int(costs["wood"]), int(costs["stone"]), 0):
		return false

	var target_lv: int = level if is_destroyed else (level + 1)
	var was_rebuild: bool = is_destroyed

	if instant:
		if was_rebuild:
			is_destroyed = false
		else:
			level = target_lv
			GameManager.register_team_building_built(team_id)
		_recalc_max_hp(true)
		_rebuild_visuals()
		_sync_groups_and_collider()
		_sync_spawned_units()
		if building_id == "blacksmith":
			GameManager.recalculate_blacksmith_bonuses()
		if building_id in ["town_hall", "house"]:
			GameManager.recalculate_supply()
		_update_damage_fire_visuals()
		_spawn_build_sparks(Color(0.95, 0.85, 0.45), 14)
		EventBus.building_constructed.emit(building_id, level, global_position)
		if is_local:
			var spec: Dictionary = _get_spec()
			EventBus.status_banner_requested.emit(
				"%s (Lv %d) Ready!" % [str(spec.get("title", "Structure")), level],
				Color(0.96, 0.84, 0.42)
			)
		return true

	_start_construction(target_lv, was_rebuild)
	return true


func _start_construction(target_lv: int, was_rebuild: bool) -> void:
	_pending_level = clampi(target_lv, 1, max_level)
	_pending_rebuild = was_rebuild
	is_constructing = true
	construction_progress = 0.04
	var spec: Dictionary = _get_spec()
	var times: Array = spec.get("build_times", [4.2, 5.0, 5.8]) as Array
	construction_duration = float(times[clampi(_pending_level - 1, 0, times.size() - 1)])
	_hammer_timer = 0.16
	_jolt_offset = Vector3.ZERO
	add_to_group("under_construction")

	if _completion_tween != null:
		_completion_tween.kill()
		_completion_tween = null

	if foundation_root != null:
		foundation_root.visible = true
	_ensure_target_model_loaded(_pending_level)
	_spawn_scaffold()
	_apply_constructing_pose()
	_spawn_thronefall_build_orbs()
	if team_id == GameManager.local_team_id:
		AudioManager.play_sfx("sfx_build_tick", -4.0, 0.08)
		EventBus.status_banner_requested.emit(
			"Constructing %s (Lv %d)..." % [str(spec.get("title", "Structure")), _pending_level],
			Color(0.96, 0.80, 0.42)
		)
	_spawn_build_sparks(Color(0.84, 0.65, 0.36), 8)
	EventBus.building_construction_started.emit(building_id, _pending_level, global_position)


func _finish_construction() -> void:
	if not is_constructing:
		return
	is_constructing = false
	construction_progress = 1.0
	if is_in_group("under_construction"):
		remove_from_group("under_construction")
	if build_bar_pivot != null:
		build_bar_pivot.visible = false

	level = maxi(1, _pending_level)
	is_destroyed = false
	if not _pending_rebuild:
		GameManager.register_team_building_built(team_id)
	_recalc_max_hp(true)
	_rebuild_visuals()
	_sync_groups_and_collider()
	_sync_spawned_units()
	if building_id == "blacksmith":
		GameManager.recalculate_blacksmith_bonuses()
	if building_id in ["town_hall", "house"]:
		GameManager.recalculate_supply()
	_update_damage_fire_visuals()

	_collapse_scaffold()
	_play_completion_celebration()
	EventBus.building_constructed.emit(building_id, level, global_position)
	if team_id == GameManager.local_team_id:
		var spec: Dictionary = _get_spec()
		EventBus.status_banner_requested.emit(
			"%s (Lv %d) Complete!" % [str(spec.get("title", "Structure")), level],
			Color(0.98, 0.86, 0.38)
		)


func _spawn_scaffold() -> void:
	if _scaffold_node != null and is_instance_valid(_scaffold_node):
		return
	var sc_inst: Node3D = CONSTRUCTION_SCAFFOLD_GLB.instantiate() as Node3D
	add_child(sc_inst)
	PixelMaterialHelper.apply_nearest(sc_inst)
	if building_id == "wooden_wall":
		sc_inst.scale = Vector3(1.25, 0.88, 0.72)
	elif building_id == "watchtower":
		sc_inst.scale = Vector3(0.96, 1.38, 0.96)
	elif building_id == "town_hall":
		sc_inst.scale = Vector3(1.32, 1.15, 1.25)
	_scaffold_node = sc_inst


func _collapse_scaffold() -> void:
	if _scaffold_node == null or not is_instance_valid(_scaffold_node):
		_scaffold_node = null
		return
	var sc: Node3D = _scaffold_node
	_scaffold_node = null
	var tw: Tween = sc.create_tween()
	tw.set_parallel(true)
	tw.tween_property(sc, "scale", Vector3(1.22, 0.04, 1.22), 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(sc, "position:y", -0.15, 0.24)
	tw.chain().tween_callback(func() -> void:
		if is_instance_valid(sc):
			PixelMaterialHelper.clear_overrides(sc)
			sc.queue_free()
	)


func _play_completion_celebration() -> void:
	if model_pivot != null:
		if _completion_tween != null:
			_completion_tween.kill()
		model_pivot.scale = Vector3(1.20, 0.78, 1.20)
		_completion_tween = create_tween()
		_completion_tween.tween_property(model_pivot, "scale", Vector3(0.95, 1.12, 0.95), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_completion_tween.tween_property(model_pivot, "scale", Vector3.ONE, 0.24).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		_completion_tween.tween_callback(func() -> void: _completion_tween = null)

	_spawn_completion_ring()
	_spawn_build_sparks_at(Color(0.90, 0.84, 0.68), 10, 0.35)
	_spawn_build_sparks_at(Color(1.0, 0.86, 0.38), 14, 1.25)
	if _building_light != null:
		_building_light.light_energy = maxf(_target_light_energy * 1.85, 2.2)
	EventBus.camera_trauma_requested.emit(0.11)
	AudioManager.play_sfx("sfx_build_complete", -4.0, 0.04)


func _spawn_completion_ring() -> void:
	var fx_parent: Node = get_tree().get_first_node_in_group("effects")
	if fx_parent == null:
		fx_parent = get_parent()
	if fx_parent == null:
		return

	var segs: int = 24
	var inner_r: float = 0.88
	var outer_r: float = 1.08
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(segs):
		var a0: float = (TAU * float(i)) / float(segs)
		var a1: float = (TAU * float(i + 1)) / float(segs)
		var p_in0 := Vector3(cos(a0) * inner_r, 0.0, sin(a0) * inner_r)
		var p_out0 := Vector3(cos(a0) * outer_r, 0.0, sin(a0) * outer_r)
		var p_out1 := Vector3(cos(a1) * outer_r, 0.0, sin(a1) * outer_r)
		var p_in1 := Vector3(cos(a1) * inner_r, 0.0, sin(a1) * inner_r)
		st.set_normal(Vector3.UP)
		st.add_vertex(p_in0)
		st.set_normal(Vector3.UP)
		st.add_vertex(p_out0)
		st.set_normal(Vector3.UP)
		st.add_vertex(p_out1)
		st.set_normal(Vector3.UP)
		st.add_vertex(p_in0)
		st.set_normal(Vector3.UP)
		st.add_vertex(p_out1)
		st.set_normal(Vector3.UP)
		st.add_vertex(p_in1)

	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ring_mat.albedo_color = Color(1.0, 0.86, 0.34, 0.88)

	var ring := MeshInstance3D.new()
	ring.mesh = st.commit()
	ring.material_override = ring_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fx_parent.add_child(ring)
	ring.global_position = global_position + Vector3(0.0, 0.06, 0.0)
	ring.scale = Vector3.ONE * 0.45

	var tw: Tween = ring.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector3.ONE * 2.65, 0.48).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring_mat, "albedo_color:a", 0.0, 0.48).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(ring.queue_free)


func take_damage(amount: float, attacker: Node3D = null) -> void:
	if level <= 0 or is_destroyed or amount <= 0.0:
		return
	current_hp = maxf(0.0, current_hp - amount)
	_refresh_health_bar()
	_update_damage_fire_visuals()
	if building_id == "town_hall":
		GameManager.recalculate_supply()
	AudioManager.play_sfx("sfx_wall_hit", -6.5, 0.12)
	_spawn_build_sparks(Color(0.82, 0.62, 0.36), 6)

	if building_id == "wooden_wall" and attacker != null and is_instance_valid(attacker) and attacker.has_method("take_damage"):
		var spec: Dictionary = _get_spec()
		var thorns_arr: Array = spec.get("thorns", [5.0, 10.0, 16.0]) as Array
		var thorn_dmg: float = float(thorns_arr[clampi(level - 1, 0, thorns_arr.size() - 1)])
		var push: Vector3 = attacker.global_position - global_position
		push.y = 0.0
		if push.length_squared() > 0.01 and push.length() < 3.2:
			GameManager.apply_combat_damage(attacker, thorn_dmg, self, push.normalized(), false)

	if current_hp <= 0.0:
		is_destroyed = true
		if building_id == "watchtower":
			eject_all_archers()
		while train_queue.size() > 0:
			train_queue.pop_back()
		if is_constructing:
			is_constructing = false
			if is_in_group("under_construction"):
				remove_from_group("under_construction")
			if build_bar_pivot != null:
				build_bar_pivot.visible = false
			_collapse_scaffold()
		AudioManager.play_sfx("sfx_wall_break", -3.5, 0.08)
		_spawn_build_sparks(Color(0.55, 0.38, 0.25), 16)
		_rebuild_visuals()
		_sync_groups_and_collider()
		if building_id == "blacksmith":
			GameManager.recalculate_blacksmith_bonuses()
		if building_id in ["town_hall", "house"]:
			GameManager.recalculate_supply()
		EventBus.building_destroyed.emit(building_id, global_position)
		if building_id == "town_hall":
			GameManager.check_town_hall_defeat(team_id)
			if GameManager.is_pvp_mode() and get_tree() != null:
				var pvp: Node = get_tree().get_first_node_in_group("pvp_controller")
				if pvp != null and pvp.has_method("check_pvp_victory"):
					pvp.call("check_pvp_victory")


func _recalc_max_hp(fill_hp: bool) -> void:
	var spec: Dictionary = _get_spec()
	var hps: Array = spec.get("hps", [220.0, 360.0, 540.0]) as Array
	var base_hp: float = float(hps[clampi(level - 1, 0, hps.size() - 1)])
	if building_id == "wooden_wall":
		base_hp *= GameManager.wall_hp_multiplier
	max_hp = base_hp
	if fill_hp:
		current_hp = max_hp


func _get_spec() -> Dictionary:
	return get_spec_for(building_id)


func _build_foundation_visual() -> void:
	if foundation_root == null:
		return
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var fp: Vector2 = get_footprint_for(building_id)
	var outer_r: float = maxf(fp.x, fp.y) * 0.50
	var inner_r: float = outer_r - 0.11
	var segs: int = 24
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(segs):
		var a0: float = (TAU * float(i)) / float(segs)
		var a1: float = (TAU * float(i + 1)) / float(segs)
		var p_in0 := Vector3(cos(a0) * inner_r, 0.03, sin(a0) * inner_r)
		var p_out0 := Vector3(cos(a0) * outer_r, 0.03, sin(a0) * outer_r)
		var p_out1 := Vector3(cos(a1) * outer_r, 0.03, sin(a1) * outer_r)
		var p_in1 := Vector3(cos(a1) * inner_r, 0.03, sin(a1) * inner_r)
		st.set_normal(Vector3.UP)
		st.add_vertex(p_in0)
		st.set_normal(Vector3.UP)
		st.add_vertex(p_out0)
		st.set_normal(Vector3.UP)
		st.add_vertex(p_out1)
		st.set_normal(Vector3.UP)
		st.add_vertex(p_in0)
		st.set_normal(Vector3.UP)
		st.add_vertex(p_out1)
		st.set_normal(Vector3.UP)
		st.add_vertex(p_in1)

	var ring := MeshInstance3D.new()
	ring.mesh = st.commit()
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.material_override = _ring_mat
	foundation_root.add_child(ring)

	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color(0.45, 0.48, 0.52)
	stone_mat.roughness = 0.94
	var peg_mesh := BoxMesh.new()
	peg_mesh.size = Vector3(0.24, 0.16, 0.24)
	peg_mesh.material = stone_mat
	var half: float = outer_r * 0.85
	for sx: float in [-half, half]:
		for sz: float in [-half, half]:
			var peg := MeshInstance3D.new()
			peg.mesh = peg_mesh
			peg.position = Vector3(sx, 0.08, sz)
			peg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			foundation_root.add_child(peg)
	_update_foundation_color()


func _update_foundation_color() -> void:
	if _ring_mat == null:
		return
	var costs: Dictionary = get_next_costs()
	var can_pay: bool = GameManager.can_team_afford(team_id, int(costs["gold"]), int(costs["wood"]), int(costs["stone"]))
	if _highlighted:
		_ring_mat.albedo_color = Color(0.35, 0.90, 1.0, 0.78)
	elif GameManager.is_pvp_mode():
		var tc: Color = GameManager.get_team_color(team_id)
		tc.a = 0.55 if can_pay else 0.28
		_ring_mat.albedo_color = tc
	elif can_pay:
		_ring_mat.albedo_color = Color(0.95, 0.78, 0.32, 0.42)
	else:
		_ring_mat.albedo_color = Color(0.55, 0.58, 0.52, 0.22)


func _ensure_target_model_loaded(target_lv: int) -> void:
	var scene_to_spawn: PackedScene = get_scene_for(building_id, target_lv)
	var extra_scale: float = 1.0
	match building_id:
		"wooden_wall":
			extra_scale = 1.15 if target_lv <= 2 else 1.35
		"watchtower", "town_hall", "house", "barracks", "archery", "harvester_hut", "lumber_camp", "stone_quarry", "blacksmith", "fishing_pier", "windmill":
			extra_scale = 0.96 + float(target_lv - 1) * 0.06

	var need_new_glb: bool = (_current_model_scene != scene_to_spawn or _model_node == null or not is_instance_valid(_model_node))
	if need_new_glb and model_pivot != null:
		if _model_node != null and is_instance_valid(_model_node):
			PixelMaterialHelper.clear_overrides(_model_node)
			model_pivot.remove_child(_model_node)
			_model_node.queue_free()
			_model_node = null
		_windmill_blades = null
		if scene_to_spawn != null:
			var inst: Node3D = scene_to_spawn.instantiate() as Node3D
			model_pivot.add_child(inst)
			PixelMaterialHelper.apply_nearest(inst)
			_model_node = inst
			_current_model_scene = scene_to_spawn
			if building_id == "windmill":
				_windmill_blades = inst.find_child("WindmillBlades", true, false) as Node3D

	if _model_node != null and is_instance_valid(_model_node):
		if building_id == "wooden_wall":
			_model_node.scale = Vector3(extra_scale, 1.0, 1.0)
		else:
			_model_node.scale = Vector3.ONE * extra_scale

	if building_id == "wheat_field" and model_pivot != null:
		if _wheat_mmi == null or not is_instance_valid(_wheat_mmi):
			_add_wheat_cushion(target_lv)
		else:
			_wheat_mmi.scale = Vector3(1.0, 0.95 + float(target_lv - 1) * 0.16, 1.0)
	elif building_id in ["watchtower", "town_hall", "house", "barracks", "archery", "harvester_hut", "lumber_camp", "stone_quarry", "blacksmith", "fishing_pier", "windmill"] and _building_light == null and model_pivot != null:
		_building_light = OmniLight3D.new()
		if building_id == "watchtower":
			_building_light.position = Vector3(0.0, 3.0, 1.0)
			_building_light.omni_range = 8.5
		elif building_id == "fishing_pier":
			_building_light.position = Vector3(-0.62, 1.55, -1.02)
			_building_light.omni_range = 7.5
		elif building_id == "blacksmith":
			_building_light.position = Vector3(-0.46, 0.95, 0.35)
			_building_light.omni_range = 8.5
		elif building_id == "town_hall":
			_building_light.position = Vector3(0.0, 1.8, 1.5)
			_building_light.omni_range = 10.5
		elif building_id == "windmill":
			_building_light.position = Vector3(0.58, 1.48, 0.95)
			_building_light.omni_range = 7.5
		else:
			_building_light.position = Vector3(0.85, 1.4, 1.0)
			_building_light.omni_range = 7.5
		_building_light.light_color = Color(1.0, 0.56, 0.20)
		_building_light.light_energy = _target_light_energy
		_building_light.add_to_group("dynamic_omni_lights")
		model_pivot.add_child(_building_light)
		GraphicsManager.cull_lights_now()


func _rebuild_visuals() -> void:
	if foundation_root != null:
		foundation_root.visible = (level == 0 or is_destroyed or is_constructing)
		_update_foundation_color()

	if level <= 0 or is_destroyed:
		if _team_banner != null and is_instance_valid(_team_banner):
			_team_banner.visible = false
		if model_pivot != null:
			for ch: Node in model_pivot.get_children():
				PixelMaterialHelper.clear_overrides(ch)
				model_pivot.remove_child(ch)
				ch.queue_free()
		_current_model_scene = null
		_model_node = null
		_windmill_blades = null
		_wheat_mmi = null
		_building_light = null
		_refresh_health_bar()
		_update_damage_fire_visuals()
		return

	if model_pivot != null and not is_constructing:
		model_pivot.scale = Vector3.ONE
	_ensure_target_model_loaded(level)
	_sync_team_banner()

	if health_bar_pivot != null:
		health_bar_pivot.position.y = 4.65 if building_id == "watchtower" else (3.65 if building_id == "windmill" else (3.35 if building_id == "town_hall" else 2.55))
	_refresh_health_bar()
	_update_damage_fire_visuals()


func _sync_team_banner() -> void:
	var show_b: bool = GameManager.is_pvp_mode() and level > 0 and not is_destroyed
	if not show_b:
		if _team_banner != null and is_instance_valid(_team_banner):
			_team_banner.visible = false
		return
	if _team_banner == null:
		_team_banner = Node3D.new()
		var pole := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.035
		pm.bottom_radius = 0.035
		pm.height = 1.05
		var pmat := StandardMaterial3D.new()
		pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pmat.albedo_color = Color(0.85, 0.80, 0.66)
		pm.material = pmat
		pole.mesh = pm
		pole.position.y = 0.52
		pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_team_banner.add_child(pole)

		var cloth := MeshInstance3D.new()
		cloth.name = "Cloth"
		var bm := BoxMesh.new()
		bm.size = Vector3(0.58, 0.34, 0.06)
		var bmat := StandardMaterial3D.new()
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat.albedo_color = GameManager.get_team_color(team_id)
		bm.material = bmat
		cloth.mesh = bm
		cloth.position = Vector3(0.29, 0.84, 0.0)
		cloth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_team_banner.add_child(cloth)
		add_child(_team_banner)

	var top_y: float = 3.55 if building_id == "watchtower" else (2.75 if building_id in ["town_hall", "windmill"] else 1.85)
	_team_banner.position = Vector3(0.0, top_y, 0.0)
	_team_banner.visible = true
	var cloth_n: MeshInstance3D = _team_banner.get_node_or_null("Cloth") as MeshInstance3D
	if cloth_n != null and cloth_n.mesh != null:
		var mat: StandardMaterial3D = cloth_n.mesh.surface_get_material(0) as StandardMaterial3D
		if mat != null:
			mat.albedo_color = GameManager.get_team_color(team_id)


func _ensure_fire_fx() -> BuildingFireFX:
	if _fire_fx != null and is_instance_valid(_fire_fx):
		return _fire_fx
	_fire_fx = BuildingFireFX.new()
	_fire_fx.name = "FireFX"
	add_child(_fire_fx)
	var fp: Vector2 = get_footprint_for(building_id)
	var roof_h: float = 3.8 if building_id == "watchtower" else (3.2 if building_id in ["town_hall", "windmill"] else (0.95 if building_id in ["wheat_field", "fishing_pier"] else 2.2))
	_fire_fx.configure_footprint(fp, roof_h)
	return _fire_fx


func _update_damage_fire_visuals() -> void:
	var hp_ratio: float = clampf(current_hp / maxf(max_hp, 1.0), 0.0, 1.0)
	var new_sev: int = 0
	if level > 0 and not is_destroyed and not is_constructing:
		if hp_ratio < 0.35:
			new_sev = 2
		elif hp_ratio < 0.65:
			new_sev = 1
	fire_severity = new_sev
	if new_sev > 0:
		_ensure_fire_fx().set_severity(new_sev)
	elif _fire_fx != null and is_instance_valid(_fire_fx):
		_fire_fx.set_severity(0)

	var char_shade: float = 1.0 if new_sev == 0 else (0.80 if new_sev == 1 else 0.56)
	if _model_node != null and is_instance_valid(_model_node):
		_apply_char_tint_recursive(_model_node, char_shade)


func _apply_char_tint_recursive(node: Node, shade: float) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			for surf_idx: int in range(mi.mesh.get_surface_count()):
				var mat: Material = mi.get_surface_override_material(surf_idx)
				if mat is BaseMaterial3D:
					var bmat: BaseMaterial3D = mat as BaseMaterial3D
					if not bmat.has_meta("clean_albedo"):
						bmat.set_meta("clean_albedo", bmat.albedo_color)
					var base_col: Color = bmat.get_meta("clean_albedo") as Color
					bmat.albedo_color = Color(
						base_col.r * shade,
						base_col.g * lerpf(1.0, shade * 0.92, clampf((1.0 - shade) * 2.0, 0.0, 1.0)),
						base_col.b * lerpf(1.0, shade * 0.85, clampf((1.0 - shade) * 2.0, 0.0, 1.0)),
						base_col.a
					)
	for ch: Node in node.get_children():
		_apply_char_tint_recursive(ch, shade)


func _add_wheat_cushion(target_lv: int = 1) -> void:
	var lv_eff: int = maxi(1, target_lv)
	var grid_n: int = 8 + lv_eff
	var mmi := MultiMeshInstance3D.new()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var w_size: float = 0.50 + float(lv_eff - 1) * 0.05
	var h: float = 0.62 + float(lv_eff - 1) * 0.14
	var hw: float = w_size * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ang_deg: float in [0.0, 90.0]:
		var ang: float = deg_to_rad(ang_deg)
		var c: float = cos(ang)
		var s: float = sin(ang)
		var p_bl := Vector3(-hw * c, 0.0, -hw * s)
		var p_br := Vector3(hw * c, 0.0, hw * s)
		var p_tr := Vector3(hw * c, h, hw * s)
		var p_tl := Vector3(-hw * c, h, -hw * s)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.0, 1.0))
		st.add_vertex(p_bl)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(1.0, 1.0))
		st.add_vertex(p_br)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(1.0, 0.0))
		st.add_vertex(p_tr)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.0, 1.0))
		st.add_vertex(p_bl)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(1.0, 0.0))
		st.add_vertex(p_tr)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.0, 0.0))
		st.add_vertex(p_tl)
	var wheat_mesh: ArrayMesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = FOLIAGE_SHADER
	mat.set_shader_parameter("albedo_tex", TEX_WHEAT_STALK)
	mat.set_shader_parameter("wind_strength", 0.09)
	wheat_mesh.surface_set_material(0, mat)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = wheat_mesh
	mm.instance_count = grid_n * grid_n

	var idx: int = 0
	var span: float = 2.0
	var step: float = span / float(maxi(1, grid_n - 1))
	for gx: int in range(grid_n):
		for gz: int in range(grid_n):
			var wx: float = -1.0 + float(gx) * step + _rng.randf_range(-0.07, 0.07)
			var wz: float = -1.0 + float(gz) * step + _rng.randf_range(-0.07, 0.07)
			var sc: float = _rng.randf_range(0.86, 1.18)
			var yaw: float = _rng.randf_range(0.0, PI)
			var basis := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc)
			mm.set_instance_transform(idx, Transform3D(basis, Vector3(wx, 0.10, wz)))
			mm.set_instance_custom_data(
				idx,
				Color(1.0 if _rng.randf() < 0.5 else 0.0, _rng.randf_range(0.35, 0.85), _rng.randf(), 1.0)
			)
			idx += 1
	mmi.multimesh = mm
	_wheat_mmi = mmi
	model_pivot.add_child(mmi)


func _set_group_state(grp: String, enabled: bool) -> void:
	if enabled:
		if not is_in_group(grp):
			add_to_group(grp)
	else:
		if is_in_group(grp):
			remove_from_group(grp)


func _sync_groups_and_collider() -> void:
	var alive_struct: bool = (level > 0 and not is_destroyed)
	_set_group_state("destructible_buildings", alive_struct)
	_set_group_state("town_halls", alive_struct and building_id == "town_hall")
	_set_group_state("bonfire", alive_struct and building_id == "town_hall" and not GameManager.is_pvp_mode())
	_set_group_state("houses", alive_struct and building_id == "house")
	_set_group_state("watchtowers", alive_struct and building_id == "watchtower")
	_set_group_state("windmills", alive_struct and building_id == "windmill")
	_set_group_state("lumber_camps", alive_struct and building_id == "lumber_camp")
	_set_group_state("stone_quarries", alive_struct and building_id == "stone_quarry")
	_set_group_state("wheat_fields", alive_struct and building_id == "wheat_field")
	_set_group_state("blacksmiths", alive_struct and building_id == "blacksmith")
	_set_group_state("fishing_piers", alive_struct and building_id == "fishing_pier")
	_set_group_state("fish_spots", alive_struct and building_id == "fishing_pier")
	var can_int_grp: bool = (team_id == GameManager.local_team_id) and (is_constructing or level == 0 or (alive_struct and (building_id == "fishing_pier" or level < max_level)) or is_destroyed)
	_set_group_state("interactables", can_int_grp)

	if collider_body == null or collider_shape == null:
		return
	if not alive_struct or building_id in ["wheat_field", "fishing_pier"]:
		collider_shape.disabled = true
	else:
		var fp: Vector2 = get_footprint_for(building_id)
		collider_body.collision_layer = 32 if building_id == "wooden_wall" else 4
		var box := BoxShape3D.new()
		box.size = Vector3(fp.x, 2.2, fp.y)
		collider_shape.shape = box
		collider_shape.disabled = false


func _sync_spawned_units() -> void:
	if level <= 0 or not (building_id in ["harvester_hut", "lumber_camp", "stone_quarry"]):
		return
	var target_count: int = 1
	var unit_parent: Node = get_parent()
	if unit_parent == null:
		return
	while _spawned_units.size() < target_count:
		if not GameManager.has_team_supply_for(team_id, 1):
			break
		var idx: int = _spawned_units.size()
		var offset := Vector3(1.8 * cos(float(idx) * 2.1), 0.0, 1.8 * sin(float(idx) * 2.1))
		var vill: VillagerHarvester = HARVESTER_SCENE.instantiate() as VillagerHarvester
		var role_str: String = "wood" if building_id == "lumber_camp" else ("stone" if building_id == "stone_quarry" else "wheat")
		vill.configure_harvester(global_position, role_str, team_id)
		unit_parent.add_child(vill)
		vill.global_position = global_position + offset
		_spawned_units.append(vill)
		if team_id == GameManager.local_team_id:
			EventBus.ally_recruited.emit("harvester", vill.global_position)


func _refresh_health_bar() -> void:
	if health_bar_pivot == null or health_fill == null:
		return
	health_bar_pivot.visible = (not is_constructing and level > 0 and not is_destroyed and current_hp > 0.0 and current_hp < max_hp)
	var ratio: float = clampf(current_hp / maxf(max_hp, 1.0), 0.0, 1.0)
	health_fill.scale.x = maxf(0.01, ratio)
	health_fill.position.x = -0.83 * (1.0 - ratio)


func _refresh_build_bar() -> void:
	if build_bar_pivot == null or build_fill == null:
		return
	build_bar_pivot.visible = is_constructing
	build_bar_pivot.position.y = 4.65 if building_id == "watchtower" else (3.35 if building_id == "town_hall" else 2.85)
	var ratio: float = clampf(construction_progress, 0.02, 1.0)
	build_fill.scale.x = ratio
	build_fill.position.x = -0.83 * (1.0 - ratio)


func _spawn_build_sparks(color: Color, count: int) -> void:
	_spawn_build_sparks_at(color, count, 0.85)


func _spawn_build_sparks_at(color: Color, count: int, height: float) -> void:
	var fx_parent: Node = get_tree().get_first_node_in_group("effects")
	if fx_parent == null:
		fx_parent = get_parent()
	if fx_parent == null:
		return
	var sparks: HitSparks = HIT_SPARKS_SCENE.instantiate() as HitSparks
	fx_parent.add_child(sparks)
	sparks.global_position = global_position + Vector3(0.0, height, 0.0)
	sparks.configure_color(color, count)


func _spawn_thronefall_build_orbs() -> void:
	if DisplayServer.get_name() == "headless" or team_id != GameManager.local_team_id:
		return
	var fx_parent: Node = get_tree().get_first_node_in_group("effects")
	if fx_parent == null:
		fx_parent = get_parent()
	if fx_parent == null:
		return
	var hero: Node3D = get_tree().get_first_node_in_group("hero") as Node3D
	var start_base: Vector3 = (hero.global_position + Vector3(0.0, 1.15, 0.0)) if (hero != null and is_instance_valid(hero)) else (global_position + Vector3(-1.5, 2.2, 1.5))
	var end_pos: Vector3 = global_position + Vector3(0.0, 0.95, 0.0)
	var orb_colors: Array[Color] = [
		Color(1.0, 0.84, 0.24),
		Color(0.84, 0.56, 0.26),
		Color(0.76, 0.84, 0.94),
	]
	for i: int in range(6):
		var orb := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3.ONE * 0.24
		var mat := StandardMaterial3D.new()
		var col: Color = orb_colors[i % orb_colors.size()]
		mat.albedo_color = col
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 1.6
		box.material = mat
		orb.mesh = box
		orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fx_parent.add_child(orb)
		orb.global_position = start_base + Vector3(randf_range(-0.35, 0.35), randf_range(-0.15, 0.25), randf_range(-0.35, 0.35))
		var p0: Vector3 = orb.global_position
		var mid: Vector3 = p0.lerp(end_pos, 0.5) + Vector3(randf_range(-0.4, 0.4), 1.85 + float(i) * 0.14, randf_range(-0.4, 0.4))
		var delay_t: float = float(i) * 0.055
		var tw: Tween = create_tween()
		if delay_t > 0.0:
			tw.tween_interval(delay_t)
		tw.tween_property(orb, "global_position", mid, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(orb, "global_position", end_pos, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(orb, "scale", Vector3.ONE * 0.35, 0.22)
		tw.tween_callback(orb.queue_free)
