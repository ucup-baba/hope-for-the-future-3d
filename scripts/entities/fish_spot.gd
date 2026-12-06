class_name FishSpot
extends Node3D

## Interactive Lake Fishing Spot on the sandy Runehold Lake rim.
## Hero can fish with [F], and Workers can be right-click ordered to fish continuously for Food.

const HIT_SPARKS_SCENE: PackedScene = preload("res://scenes/vfx/hit_sparks.tscn")

@export var stand_pos: Vector3 = Vector3.ZERO
@export var water_dir: Vector3 = Vector3.RIGHT

var _ripple_ring: MeshInstance3D = null
var _ripple_mat: StandardMaterial3D = null
var _phase: float = 0.0


func setup(p_water_pos: Vector3, p_stand_pos: Vector3) -> void:
	position = Vector3(p_water_pos.x, 0.06, p_water_pos.z)
	stand_pos = Vector3(p_stand_pos.x, 0.0, p_stand_pos.z)
	var d: Vector3 = p_water_pos - p_stand_pos
	d.y = 0.0
	if d.length_squared() > 0.01:
		water_dir = d.normalized()


func _ready() -> void:
	add_to_group("fish_spots")
	add_to_group("interactables")
	_phase = randf_range(0.0, TAU)
	_build_visual()


func _build_visual() -> void:
	var segs: int = 24
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(segs):
		var a0: float = (TAU * float(i)) / float(segs)
		var a1: float = (TAU * float(i + 1)) / float(segs)
		var r_in: float = 0.36
		var r_out: float = 0.56
		var p0 := Vector3(cos(a0) * r_in, 0.02, sin(a0) * r_in)
		var p1 := Vector3(cos(a0) * r_out, 0.02, sin(a0) * r_out)
		var p2 := Vector3(cos(a1) * r_out, 0.02, sin(a1) * r_out)
		var p3 := Vector3(cos(a1) * r_in, 0.02, sin(a1) * r_in)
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

	_ripple_mat = StandardMaterial3D.new()
	_ripple_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ripple_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ripple_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ripple_mat.albedo_color = Color(0.62, 0.94, 1.0, 0.72)

	_ripple_ring = MeshInstance3D.new()
	_ripple_ring.mesh = st.commit()
	_ripple_ring.material_override = _ripple_mat
	_ripple_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ripple_ring)

	var fish_dot := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.24, 0.10, 0.14)
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.albedo_color = Color(1.0, 0.68, 0.34, 0.95)
	box.material = fmat
	fish_dot.mesh = box
	fish_dot.position = Vector3(0.0, 0.06, 0.0)
	fish_dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fish_dot)


func _process(delta: float) -> void:
	_phase += delta * 1.6
	var cyc: float = fmod(_phase, 1.0)
	if _ripple_ring != null:
		_ripple_ring.scale = Vector3.ONE * (0.55 + cyc * 1.15)
	if _ripple_mat != null:
		_ripple_mat.albedo_color.a = (1.0 - cyc) * 0.72


func can_interact() -> bool:
	return GameManager.run_state == "playing"


func get_interact_info() -> Dictionary:
	return {
		"title": "Lake Fishing Spot",
		"desc": "Fish in the enchanted lake to gather Food (+15 Food).",
		"cost": 0,
		"level": 0,
		"max_level": 1,
		"can_afford": true,
		"cost_text": "Hold [F] · +15 Food",
	}


func complete_interact() -> bool:
	var gained: int = GameManager.add_food(15)
	_spawn_splash()
	AudioManager.play_sfx("sfx_pickup", -4.5, 0.14)
	EventBus.resource_popup_requested.emit(global_position + Vector3(0.0, 1.4, 0.0), "+%d Food" % gained, Color(0.45, 0.94, 1.0))
	return true


func harvest_fish_by_worker(amount: int = 12) -> int:
	_spawn_splash()
	AudioManager.play_sfx("sfx_pickup", -8.0, 0.15)
	return maxi(1, amount)


func _spawn_splash() -> void:
	var fx_parent: Node = get_tree().get_first_node_in_group("effects")
	if fx_parent == null:
		fx_parent = get_parent()
	if fx_parent == null:
		return
	var sparks: HitSparks = HIT_SPARKS_SCENE.instantiate() as HitSparks
	fx_parent.add_child(sparks)
	sparks.global_position = global_position + Vector3(0.0, 0.18, 0.0)
	sparks.configure_color(Color(0.55, 0.94, 1.0), 8)
