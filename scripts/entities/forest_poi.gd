class_name ForestPOI
extends Node3D

## Exploration Points of Interest scattered in the surrounding forest:
## "shrine" (+1 Rune Charge + Relic choice), "chest" (+30g gold), "lost_soul" (recruits free AllyGuard).

const SHRINE_GLB: PackedScene = preload("res://assets/models/forest_shrine.glb")
const CHEST_GLB: PackedScene = preload("res://assets/models/treasure_chest.glb")
const VILLAGER_SHEET: Texture2D = preload("res://assets/sprites/villager_sheet.png")
const GUARD_SCENE: PackedScene = preload("res://scenes/units/ally_guard.tscn")
const HIT_SPARKS_SCENE: PackedScene = preload("res://scenes/vfx/hit_sparks.tscn")

@export var poi_type: String = "shrine" # "shrine", "chest", "lost_soul"

@onready var visual_pivot: Node3D = $VisualPivot
@onready var collider_shape: CollisionShape3D = $StaticBody3D/CollisionShape3D

var consumed: bool = false
var _light: OmniLight3D = null
var _spr: Sprite3D = null


func setup(p_type: String) -> void:
	poi_type = p_type


func _ready() -> void:
	add_to_group("interactables")
	add_to_group("forest_pois")
	_build_visual()


func _build_visual() -> void:
	if visual_pivot == null:
		return
	for ch: Node in visual_pivot.get_children():
		ch.queue_free()

	if poi_type == "shrine":
		var inst: Node3D = SHRINE_GLB.instantiate() as Node3D
		visual_pivot.add_child(inst)
		PixelMaterialHelper.apply_nearest(inst)
		_light = OmniLight3D.new()
		_light.position = Vector3(0.0, 1.8, 0.0)
		_light.light_color = Color(0.24, 0.80, 1.0)
		_light.light_energy = 2.6
		_light.omni_range = 8.0
		visual_pivot.add_child(_light)
	elif poi_type == "chest":
		var inst: Node3D = CHEST_GLB.instantiate() as Node3D
		visual_pivot.add_child(inst)
		PixelMaterialHelper.apply_nearest(inst)
		_light = OmniLight3D.new()
		_light.position = Vector3(0.0, 1.1, 0.0)
		_light.light_color = Color(1.0, 0.78, 0.26)
		_light.light_energy = 1.6
		_light.omni_range = 5.5
		visual_pivot.add_child(_light)
		if collider_shape != null:
			var box := BoxShape3D.new()
			box.size = Vector3(1.1, 0.9, 0.8)
			collider_shape.shape = box
	else:
		_spr = Sprite3D.new()
		_spr.position = Vector3(0.0, 0.74, 0.0)
		_spr.texture = VILLAGER_SHEET
		_spr.hframes = 4
		_spr.vframes = 1
		_spr.frame = 0
		_spr.pixel_size = 0.035
		_spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		_spr.shaded = true
		_spr.double_sided = true
		_spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		_spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		visual_pivot.add_child(_spr)

		_light = OmniLight3D.new()
		_light.position = Vector3(0.0, 1.2, 0.0)
		_light.light_color = Color(0.42, 0.95, 0.62)
		_light.light_energy = 1.6
		_light.omni_range = 6.0
		visual_pivot.add_child(_light)
		if collider_shape != null:
			collider_shape.disabled = true
	if _light != null and is_instance_valid(_light):
		_light.add_to_group("dynamic_omni_lights")


func can_interact() -> bool:
	return not consumed


func get_interact_info() -> Dictionary:
	if poi_type == "shrine":
		return {
			"title": "Ancient Forest Shrine",
			"desc": "Channel +1 Rune Charge and choose a Relic.",
			"cost": 0,
			"level": 0,
			"max_level": 1,
			"can_afford": true,
		}
	elif poi_type == "chest":
		return {
			"title": "Hidden Treasure Chest",
			"desc": "Loot +30 Gold for stronghold construction.",
			"cost": 0,
			"level": 0,
			"max_level": 1,
			"can_afford": true,
		}
	return {
		"title": "Lost Villager",
		"desc": "Rescue captive survivor to gain a free Allied Archer.",
		"cost": 0,
		"level": 0,
		"max_level": 1,
		"can_afford": true,
	}


func complete_interact() -> bool:
	if consumed:
		return false
	consumed = true
	if _light != null:
		_light.light_energy = 0.0

	if poi_type == "shrine":
		_spawn_sparks(Color(0.32, 0.88, 1.0), 18)
		GameManager.add_rune_charge(1)
		var rs: Node = get_tree().get_first_node_in_group("relic_system")
		if rs != null and rs.has_method("offer_relic_choice"):
			rs.call("offer_relic_choice", 3)
	elif poi_type == "chest":
		_spawn_sparks(Color(1.0, 0.84, 0.25), 16)
		var gained: int = GameManager.add_gold(30, true)
		AudioManager.play_sfx("sfx_coin", -3.0, 0.05)
		EventBus.damage_dealt.emit(global_position + Vector3(0.0, 1.5, 0.0), gained, false, true)
		EventBus.status_banner_requested.emit("Treasure Looted! +%dg" % gained, Color(1.0, 0.85, 0.30))
	else:
		_spawn_sparks(Color(0.42, 0.95, 0.58), 16)
		if _spr != null:
			_spr.visible = false
		var unit_parent: Node = get_parent()
		if unit_parent != null:
			var guard: AllyGuard = GUARD_SCENE.instantiate() as AllyGuard
			var keep: Node3D = get_tree().get_first_node_in_group("town_halls") as Node3D
			var home: Vector3 = keep.global_position + Vector3(-2.6, 0.0, 1.8) if keep != null else global_position
			var role_pick: String = "swordsman" if int(absf(global_position.x)) % 2 == 0 else "archer"
			guard.configure_unit(role_pick, home, 2)
			unit_parent.add_child(guard)
			guard.global_position = global_position
			guard.command_follow_hero()
			GameManager.recalculate_supply()
			EventBus.ally_recruited.emit(role_pick, global_position)
			EventBus.status_banner_requested.emit("Mercenary Rescued! Joined as %s!" % role_pick.capitalize(), Color(0.45, 0.95, 0.65))
	return true


func _spawn_sparks(color: Color, count: int) -> void:
	var fx_parent: Node = get_tree().get_first_node_in_group("effects")
	if fx_parent == null:
		fx_parent = get_parent()
	if fx_parent == null:
		return
	var sparks: HitSparks = HIT_SPARKS_SCENE.instantiate() as HitSparks
	fx_parent.add_child(sparks)
	sparks.global_position = global_position + Vector3(0.0, 1.0, 0.0)
	sparks.configure_color(color, count)
