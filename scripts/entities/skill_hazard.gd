class_name SkillHazard
extends Node3D

## Persistent world hazard spawned by Assassin's Venom Mist ("venom_mist")
## and Hunter's Blast Trap ("blast_trap").

const HIT_SPARKS_SCENE: PackedScene = preload("res://scenes/vfx/hit_sparks.tscn")

var hazard_type: String = "venom_mist" # "venom_mist" or "blast_trap"
var owner_team_id: int = 0
var attacker_node: Node3D = null
var radius: float = 3.6
var duration: float = 4.2
var damage: float = 12.0
var slow_percent: float = 0.35
var slow_duration: float = 1.2

var _age: float = 0.0
var _tick_accum: float = 0.0
var _triggered: bool = false
var _core_mesh: MeshInstance3D = null
var _cloud_mesh: MeshInstance3D = null
var _bubbles: Array[MeshInstance3D] = []


func setup_venom_mist(p_radius: float, p_duration: float, p_tick_dmg: float, p_team_id: int = 0, p_attacker: Node3D = null) -> void:
	hazard_type = "venom_mist"
	owner_team_id = p_team_id
	attacker_node = p_attacker
	radius = p_radius
	duration = p_duration
	damage = p_tick_dmg
	slow_percent = 0.35
	slow_duration = 1.35


func setup_blast_trap(p_aoe_radius: float, p_damage: float, p_team_id: int = 0, p_attacker: Node3D = null) -> void:
	hazard_type = "blast_trap"
	owner_team_id = p_team_id
	attacker_node = p_attacker
	radius = p_aoe_radius
	duration = 25.0
	damage = p_damage
	slow_percent = 0.65
	slow_duration = 2.6


func _ready() -> void:
	if hazard_type == "blast_trap":
		add_to_group("hunter_traps")
		_prune_old_traps(3)
		_build_trap_visual()
	else:
		_build_venom_visual()


func _prune_old_traps(max_traps: int) -> void:
	var traps: Array[Node] = get_tree().get_nodes_in_group("hunter_traps")
	while traps.size() > max_traps:
		var oldest: Node = traps[0]
		traps.remove_at(0)
		if is_instance_valid(oldest) and oldest != self:
			oldest.queue_free()


func _build_venom_visual() -> void:
	var disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = 0.05
	cyl.radial_segments = 24
	disc.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.24, 0.88, 0.36, 0.36)
	disc.material_override = mat
	disc.position = Vector3(0.0, 0.04, 0.0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(disc)
	_cloud_mesh = disc

	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.albedo_color = Color(0.55, 1.0, 0.45, 0.9)
	for i: int in range(8):
		var b := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = randf_range(0.10, 0.18)
		sp.height = sp.radius * 2.0
		b.mesh = sp
		b.material_override = bmat
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ang: float = randf_range(0.0, TAU)
		var rr: float = randf_range(0.2, radius * 0.78)
		b.position = Vector3(cos(ang) * rr, randf_range(0.18, 0.75), sin(ang) * rr)
		add_child(b)
		_bubbles.append(b)


func _build_trap_visual() -> void:
	var iron_mat := StandardMaterial3D.new()
	iron_mat.albedo_color = Color(0.28, 0.32, 0.38)
	iron_mat.metallic = 0.65
	iron_mat.roughness = 0.45

	var base := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.68
	cyl.bottom_radius = 0.76
	cyl.height = 0.10
	cyl.radial_segments = 10
	base.mesh = cyl
	base.material_override = iron_mat
	base.position = Vector3(0.0, 0.05, 0.0)
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(base)

	for i: int in range(4):
		var jaw := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.14, 0.24, 0.36)
		jaw.mesh = box
		jaw.material_override = iron_mat
		var ang: float = float(i) * PI * 0.5 + 0.35
		jaw.position = Vector3(cos(ang) * 0.48, 0.14, sin(ang) * 0.48)
		jaw.rotation_degrees = Vector3(22.0, -rad_to_deg(ang) + 90.0, 0.0)
		jaw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(jaw)

	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = Color(1.0, 0.68, 0.18)
	_core_mesh = MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.22
	sp.height = 0.32
	_core_mesh.mesh = sp
	_core_mesh.material_override = core_mat
	_core_mesh.position = Vector3(0.0, 0.18, 0.0)
	_core_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_core_mesh)


func _physics_process(delta: float) -> void:
	if _triggered or GameManager.run_state != "playing":
		return
	_age += delta
	if _age >= duration:
		queue_free()
		return

	if hazard_type == "venom_mist":
		_process_venom_mist(delta)
	else:
		_process_blast_trap()


func _process_venom_mist(delta: float) -> void:
	if _cloud_mesh != null:
		var pulse: float = 0.96 + 0.05 * sin(_age * 5.0)
		_cloud_mesh.scale = Vector3(pulse, 1.0, pulse)
	for i: int in range(_bubbles.size()):
		var b: MeshInstance3D = _bubbles[i]
		b.position.y = 0.18 + fposmod(b.position.y + delta * 0.9 + float(i) * 0.11, 0.85)

	_tick_accum += delta
	if _tick_accum < 0.45:
		return
	_tick_accum = 0.0

	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var r2: float = radius * radius
	for enemy: Node3D in GameManager.get_hostile_targets_for(owner_team_id, true):
		var dx: float = enemy.global_position.x - global_position.x
		var dz: float = enemy.global_position.z - global_position.z
		if (dx * dx + dz * dz) <= r2:
			GameManager.apply_combat_damage(enemy, damage, attacker_node, Vector3.ZERO, false)
			if enemy.has_method("apply_slow"):
				enemy.call("apply_slow", slow_percent, slow_duration, Color(0.55, 1.05, 0.62))
			EventBus.damage_dealt.emit(enemy.global_position + Vector3(0.0, 1.5, 0.0), int(round(damage)), false, false)


func _process_blast_trap() -> void:
	if _core_mesh != null:
		var s: float = 0.85 + 0.25 * sin(_age * 9.0)
		_core_mesh.scale = Vector3.ONE * s
	if _age < 0.22:
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var trigger_r2: float = 1.65 * 1.65
	for enemy: Node3D in GameManager.get_hostile_targets_for(owner_team_id, false):
		var dx: float = enemy.global_position.x - global_position.x
		var dz: float = enemy.global_position.z - global_position.z
		if (dx * dx + dz * dz) <= trigger_r2:
			detonate_trap()
			return


func detonate_trap() -> void:
	if _triggered:
		return
	_triggered = true
	var tree: SceneTree = get_tree()
	if tree != null:
		var r2: float = radius * radius
		for enemy: Node3D in GameManager.get_hostile_targets_for(owner_team_id, true):
			var diff: Vector3 = enemy.global_position - global_position
			diff.y = 0.0
			if diff.length_squared() <= r2:
				var push: Vector3 = diff.normalized() if diff.length_squared() > 0.01 else Vector3.FORWARD
				GameManager.apply_combat_damage(enemy, damage, attacker_node, push, true)
				if enemy.has_method("apply_slow"):
					enemy.call("apply_slow", slow_percent, slow_duration, Color(1.1, 0.82, 0.55))
				EventBus.damage_dealt.emit(enemy.global_position + Vector3(0.0, 1.6, 0.0), int(round(damage)), true, false)

	SkillVFXFactory.spawn_shockwave_ring(get_parent(), global_position, Color(1.0, 0.62, 0.18), 0.35, radius + 0.4, 0.34)
	_spawn_sparks(Color(1.0, 0.72, 0.24), 22)
	EventBus.camera_trauma_requested.emit(0.28)
	AudioManager.play_sfx("sfx_trap_snap", -3.0, 0.08)
	queue_free()


func _spawn_sparks(color: Color, count: int) -> void:
	var fx_parent: Node = get_parent()
	if fx_parent == null:
		return
	var sparks: HitSparks = HIT_SPARKS_SCENE.instantiate() as HitSparks
	fx_parent.add_child(sparks)
	sparks.global_position = global_position + Vector3(0.0, 0.55, 0.0)
	sparks.configure_color(color, count)
