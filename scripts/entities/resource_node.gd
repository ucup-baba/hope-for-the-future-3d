class_name ResourceNode
extends StaticBody3D

## Harvestable Pine Tree ("wood") or Stone Outcrop ("stone") with hit shake,
## wood/stone chip particles, topple/shatter depletion animation, and dawn regrowth.

const PINE_TREE_GLB: PackedScene = preload("res://assets/models/pine_tree.glb")
const TREE_STUMP_GLB: PackedScene = preload("res://assets/models/tree_stump.glb")
const STONE_OUTCROP_GLB: PackedScene = preload("res://assets/models/stone_outcrop.glb")
const GOLD_VEIN_GLB: PackedScene = preload("res://assets/models/gold_vein.glb")
const HIT_SPARKS_SCENE: PackedScene = preload("res://scenes/vfx/hit_sparks.tscn")

@export var resource_type: String = "wood" # "wood", "stone", or "gold"

@onready var col_shape: CollisionShape3D = $CollisionShape3D
@onready var visual_pivot: Node3D = $VisualPivot
@onready var depleted_pivot: Node3D = $DepletedPivot

var max_hp: float = 60.0
var current_hp: float = 60.0
var yield_per_hit: int = 2
var yield_on_break: int = 5
var is_depleted: bool = false

var _shake_tween: Tween = null
var _base_scale: float = 1.0
var _yaw_deg: float = 0.0


func setup(p_type: String, p_scale: float = 1.0, p_yaw_deg: float = 0.0) -> void:
	resource_type = p_type
	_base_scale = clampf(p_scale, 0.65, 1.55)
	_yaw_deg = p_yaw_deg


func _ready() -> void:
	add_to_group("resource_nodes")
	_sync_groups()
	rotation_degrees.y = _yaw_deg

	if resource_type == "stone":
		max_hp = 80.0
		yield_per_hit = 2
		yield_on_break = 4
	elif resource_type == "gold":
		max_hp = 90.0
		yield_per_hit = 6
		yield_on_break = 14
	else:
		max_hp = 60.0
		yield_per_hit = 2
		yield_on_break = 5
	current_hp = max_hp

	_configure_collider()
	_build_visuals()
	EventBus.night_wave_cleared.connect(_on_night_wave_cleared)


func _sync_groups() -> void:
	var target_group: String = "stone_nodes" if resource_type == "stone" else ("gold_nodes" if resource_type == "gold" else "wood_nodes")
	if is_depleted:
		if is_in_group(target_group):
			remove_from_group(target_group)
	else:
		if not is_in_group(target_group):
			add_to_group(target_group)


func _configure_collider() -> void:
	if col_shape == null:
		return
	var cyl := CylinderShape3D.new()
	if resource_type == "stone" or resource_type == "gold":
		cyl.radius = 0.72 * _base_scale
		cyl.height = 1.35 * _base_scale
		col_shape.position = Vector3(0.0, cyl.height * 0.5, 0.0)
	else:
		cyl.radius = 0.42 * _base_scale
		cyl.height = 2.0
		col_shape.position = Vector3(0.0, 1.0, 0.0)
	col_shape.shape = cyl
	col_shape.disabled = is_depleted


func _build_visuals() -> void:
	if visual_pivot != null:
		for ch: Node in visual_pivot.get_children():
			PixelMaterialHelper.clear_overrides(ch)
			visual_pivot.remove_child(ch)
			ch.queue_free()
		visual_pivot.scale = Vector3.ONE * _base_scale
		var glb_scene: PackedScene = STONE_OUTCROP_GLB if resource_type == "stone" else (GOLD_VEIN_GLB if resource_type == "gold" else PINE_TREE_GLB)
		var inst: Node3D = glb_scene.instantiate() as Node3D
		visual_pivot.add_child(inst)
		PixelMaterialHelper.apply_nearest(inst)

	if depleted_pivot != null:
		for ch: Node in depleted_pivot.get_children():
			PixelMaterialHelper.clear_overrides(ch)
			depleted_pivot.remove_child(ch)
			ch.queue_free()
		depleted_pivot.visible = false
		depleted_pivot.scale = Vector3.ONE * _base_scale
		if resource_type == "wood":
			var stump: Node3D = TREE_STUMP_GLB.instantiate() as Node3D
			depleted_pivot.add_child(stump)
			PixelMaterialHelper.apply_nearest(stump)
		else:
			_build_stone_rubble(depleted_pivot)


func _build_stone_rubble(parent: Node3D) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.38, 0.41, 0.46)
	mat.roughness = 0.95
	var offsets: Array[Vector3] = [
		Vector3(-0.28, 0.07, -0.18),
		Vector3(0.24, 0.08, 0.14),
		Vector3(-0.08, 0.06, 0.30),
	]
	for idx: int in range(offsets.size()):
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.36 - float(idx) * 0.05, 0.14, 0.28)
		box.material = mat
		mi.mesh = box
		mi.position = offsets[idx]
		mi.rotation_degrees = Vector3(4.0, float(idx) * 37.0, 6.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)


func hit_by_gatherer(damage: float, hit_dir: Vector3, spawn_pickup: bool = true) -> int:
	if is_depleted or damage <= 0.0:
		return 0
	current_hp = maxf(0.0, current_hp - damage)
	var broke: bool = (current_hp <= 0.0)
	var yielded: int = yield_on_break if broke else yield_per_hit

	if resource_type == "stone":
		AudioManager.play_sfx("sfx_mine_stone", -5.5, 0.12)
		_spawn_sparks(Color(0.76, 0.80, 0.88), 10 if broke else 6, 0.55)
	elif resource_type == "gold":
		AudioManager.play_sfx("sfx_mine_stone", -5.0, 0.14)
		_spawn_sparks(Color(1.0, 0.84, 0.28), 12 if broke else 7, 0.60)
	else:
		AudioManager.play_sfx("sfx_chop_wood", -5.5, 0.12)
		_spawn_sparks(Color(0.76, 0.52, 0.26), 10 if broke else 6, 0.95)

	if spawn_pickup:
		_spawn_pickup(yielded, -hit_dir)

	if broke:
		_deplete(hit_dir)
	else:
		_play_hit_shake(hit_dir)
	return yielded


func _play_hit_shake(hit_dir: Vector3) -> void:
	if visual_pivot == null:
		return
	if _shake_tween != null:
		_shake_tween.kill()
	var d: Vector3 = hit_dir
	d.y = 0.0
	if d.length_squared() < 0.01:
		d = Vector3.FORWARD
	else:
		d = d.normalized()

	var local_dir: Vector3 = global_basis.inverse() * d
	if resource_type == "wood":
		var tilt := Vector3(local_dir.z * 0.13, 0.0, -local_dir.x * 0.13)
		visual_pivot.rotation = tilt
		visual_pivot.scale = Vector3(_base_scale * 1.04, _base_scale * 0.95, _base_scale * 1.04)
		_shake_tween = create_tween()
		_shake_tween.set_parallel(true)
		_shake_tween.tween_property(visual_pivot, "rotation", Vector3.ZERO, 0.34).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		_shake_tween.tween_property(visual_pivot, "scale", Vector3.ONE * _base_scale, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		visual_pivot.scale = Vector3(_base_scale * 1.12, _base_scale * 0.84, _base_scale * 1.12)
		_shake_tween = create_tween()
		_shake_tween.tween_property(visual_pivot, "scale", Vector3.ONE * _base_scale, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _deplete(fall_dir: Vector3) -> void:
	is_depleted = true
	_sync_groups()
	if col_shape != null:
		col_shape.disabled = true
	if depleted_pivot != null:
		depleted_pivot.visible = true

	if visual_pivot == null:
		return
	if _shake_tween != null:
		_shake_tween.kill()

	var d: Vector3 = fall_dir
	d.y = 0.0
	if d.length_squared() < 0.01:
		d = Vector3.RIGHT
	else:
		d = d.normalized()
	var local_dir: Vector3 = (global_basis.inverse() * d).normalized()

	_shake_tween = create_tween()
	if resource_type == "wood":
		AudioManager.play_sfx("sfx_tree_fall", -4.5, 0.08)
		var fall_rot := Vector3(local_dir.z * deg_to_rad(82.0), 0.0, -local_dir.x * deg_to_rad(82.0))
		_shake_tween.tween_property(visual_pivot, "rotation", fall_rot, 0.52).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_shake_tween.tween_callback(func() -> void: _spawn_sparks(Color(0.54, 0.72, 0.34), 10, 0.6))
		_shake_tween.tween_property(visual_pivot, "scale", Vector3.ONE * 0.02, 0.16)
		_shake_tween.tween_callback(func() -> void: visual_pivot.visible = false)
	else:
		AudioManager.play_sfx("sfx_wall_break", -8.0, 0.12)
		_shake_tween.tween_property(visual_pivot, "scale", Vector3(_base_scale * 1.15, _base_scale * 0.12, _base_scale * 1.15), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_shake_tween.tween_callback(func() -> void: visual_pivot.visible = false)


func _on_night_wave_cleared(_day_number: int) -> void:
	_regrow()


func _regrow() -> void:
	if not is_depleted:
		current_hp = max_hp
		return
	is_depleted = false
	current_hp = max_hp
	_sync_groups()
	if col_shape != null:
		col_shape.disabled = false
	if depleted_pivot != null:
		depleted_pivot.visible = false
	if visual_pivot != null:
		if _shake_tween != null:
			_shake_tween.kill()
		visual_pivot.rotation = Vector3.ZERO
		visual_pivot.scale = Vector3.ONE * (_base_scale * 0.15)
		visual_pivot.visible = true
		_shake_tween = create_tween()
		_shake_tween.tween_property(visual_pivot, "scale", Vector3.ONE * _base_scale, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _spawn_pickup(amount: int, out_dir: Vector3) -> void:
	var fx_parent: Node = get_tree().get_first_node_in_group("effects")
	if fx_parent == null:
		fx_parent = get_parent()
	if fx_parent == null:
		return
	var pickup := ResourcePickup.new()
	pickup.setup(resource_type, amount, out_dir)
	fx_parent.add_child(pickup)
	pickup.global_position = global_position + Vector3(0.0, 0.75, 0.0)


func _spawn_sparks(color: Color, count: int, height: float) -> void:
	var fx_parent: Node = get_tree().get_first_node_in_group("effects")
	if fx_parent == null:
		fx_parent = get_parent()
	if fx_parent == null:
		return
	var sparks: HitSparks = HIT_SPARKS_SCENE.instantiate() as HitSparks
	fx_parent.add_child(sparks)
	sparks.global_position = global_position + Vector3(0.0, height, 0.0)
	sparks.configure_color(color, count)
