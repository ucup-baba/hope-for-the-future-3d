class_name ResourcePickup
extends Node3D

## Physical Wood / Stone / Gold drop that hops outward from a harvested node
## and magnetically flies into the Hero with popup & SFX feedback.

var resource_type: String = "wood"
var amount: int = 2

var _vel: Vector3 = Vector3.ZERO
var _age: float = 0.0
var _hop_time: float = 0.28
var _magnet_speed: float = 13.0
var _collected: bool = false
var _mesh_node: MeshInstance3D = null


func setup(p_resource_type: String, p_amount: int, launch_dir: Vector3) -> void:
	resource_type = p_resource_type
	amount = maxi(1, p_amount)
	var dir: Vector3 = launch_dir
	dir.y = 0.0
	if dir.length_squared() < 0.01:
		var ang: float = randf_range(0.0, TAU)
		dir = Vector3(cos(ang), 0.0, sin(ang))
	else:
		dir = dir.normalized()
	_vel = dir * randf_range(2.2, 3.6) + Vector3(0.0, randf_range(4.2, 5.4), 0.0)


func _ready() -> void:
	_build_visual()


func _build_visual() -> void:
	_mesh_node = MeshInstance3D.new()
	_mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.roughness = 0.85

	if resource_type == "wood":
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.13
		cyl.bottom_radius = 0.14
		cyl.height = 0.42
		cyl.radial_segments = 6
		_mesh_node.mesh = cyl
		_mesh_node.rotation_degrees = Vector3(0.0, randf_range(0.0, 180.0), 82.0)
		mat.albedo_color = Color(0.62, 0.38, 0.20)
	elif resource_type == "stone":
		var box := BoxMesh.new()
		box.size = Vector3(0.28, 0.24, 0.28)
		_mesh_node.mesh = box
		_mesh_node.rotation_degrees = Vector3(18.0, randf_range(0.0, 180.0), 22.0)
		mat.albedo_color = Color(0.64, 0.68, 0.75)
	elif resource_type == "food":
		var box := BoxMesh.new()
		box.size = Vector3(0.26, 0.20, 0.22)
		_mesh_node.mesh = box
		_mesh_node.rotation_degrees = Vector3(10.0, randf_range(0.0, 180.0), 14.0)
		mat.albedo_color = Color(0.96, 0.48, 0.38)
	else:
		var box := BoxMesh.new()
		box.size = Vector3(0.22, 0.22, 0.22)
		_mesh_node.mesh = box
		mat.albedo_color = Color(1.0, 0.84, 0.28)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.80, 0.20)
		mat.emission_energy_multiplier = 0.6

	_mesh_node.material_override = mat
	add_child(_mesh_node)


func _process(delta: float) -> void:
	if _collected or GameManager.run_state != "playing":
		return
	_age += delta
	if _mesh_node != null:
		_mesh_node.rotate_y(delta * 4.5)

	if _age < _hop_time:
		_vel.y -= 18.0 * delta
		global_position += _vel * delta
		if global_position.y < 0.22:
			global_position.y = 0.22
			_vel.y = absf(_vel.y) * 0.35
		return

	var hero: Node3D = get_tree().get_first_node_in_group("hero") as Node3D
	if hero == null or not is_instance_valid(hero):
		_collect(global_position)
		return

	var target_pos: Vector3 = hero.global_position + Vector3(0.0, 0.85, 0.0)
	var to_hero: Vector3 = target_pos - global_position
	var dist: float = to_hero.length()
	if dist <= 0.75 or _age >= 3.2:
		_collect(hero.global_position + Vector3(0.0, 1.9, 0.0))
		return

	_magnet_speed = minf(26.0, _magnet_speed + 22.0 * delta)
	global_position += (to_hero / maxf(dist, 0.001)) * (_magnet_speed * delta)


func _collect(popup_pos: Vector3) -> void:
	if _collected:
		return
	_collected = true
	if resource_type == "wood":
		var gained: int = GameManager.add_wood(amount)
		EventBus.resource_popup_requested.emit(popup_pos, "+%d Wood" % gained, Color(0.90, 0.68, 0.36))
		AudioManager.play_sfx("sfx_pickup", -6.0, 0.12)
	elif resource_type == "stone":
		var gained: int = GameManager.add_stone(amount)
		EventBus.resource_popup_requested.emit(popup_pos, "+%d Stone" % gained, Color(0.76, 0.86, 0.96))
		AudioManager.play_sfx("sfx_pickup", -6.0, 0.10)
	elif resource_type == "food":
		var gained: int = GameManager.add_food(amount)
		EventBus.resource_popup_requested.emit(popup_pos, "+%d Food" % gained, Color(0.98, 0.56, 0.44))
		AudioManager.play_sfx("sfx_pickup", -6.0, 0.10)
	else:
		var gained: int = GameManager.add_gold(amount, true)
		EventBus.damage_dealt.emit(popup_pos, gained, false, true)
		AudioManager.play_sfx("sfx_coin", -6.0, 0.10)
	queue_free()
