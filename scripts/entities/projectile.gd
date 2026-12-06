class_name GameProjectile
extends Node3D

## Versatile projectile used by Watchtowers, Allied Archers, Cursed Mages,
## and playable Hero ranged classes (Wizard bolts/Fireballs & Hunter arrows/volleys).

const HIT_SPARKS_SCENE: PackedScene = preload("res://scenes/vfx/hit_sparks.tscn")

@onready var mesh_inst: MeshInstance3D = $Mesh

var is_friendly: bool = true
var owner_team_id: int = 0
var attacker_node: Node3D = null
var velocity_vec: Vector3 = Vector3.ZERO
var damage: float = 16.0
var burn_dps: float = 0.0
var hit_radius: float = 0.72
var pierce_left: int = 0
var aoe_radius: float = 0.0
var hits_resources: bool = false
var force_crit: bool = false
var slow_percent: float = 0.0
var slow_duration: float = 0.0
var _life: float = 2.4
var _color: Color = Color(1.0, 0.85, 0.35)
var _hit_ids: Dictionary = {}
var _trail_timer: float = 0.0


func setup(
	dir: Vector3,
	speed: float,
	p_damage: float,
	friendly: bool,
	p_color: Color,
	p_burn_dps: float = 0.0,
	p_team_id: int = 0,
	p_attacker: Node3D = null
) -> void:
	var flat: Vector3 = Vector3(dir.x, dir.y * 0.25, dir.z)
	if flat.length_squared() < 0.0001:
		flat = Vector3.FORWARD
	else:
		flat = flat.normalized()
	velocity_vec = flat * speed
	damage = p_damage
	is_friendly = friendly
	owner_team_id = p_team_id
	attacker_node = p_attacker
	_color = p_color
	burn_dps = p_burn_dps
	rotation.y = atan2(-flat.x, -flat.z)
	if mesh_inst != null:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = p_color
		mat.emission_enabled = true
		mat.emission = p_color
		mat.emission_energy_multiplier = 1.35
		mesh_inst.material_override = mat


func configure_special(
	p_pierce: int = 0,
	p_aoe_radius: float = 0.0,
	p_hits_resources: bool = false,
	p_scale: float = 1.0,
	p_force_crit: bool = false,
	p_slow_pct: float = 0.0,
	p_slow_dur: float = 0.0
) -> void:
	pierce_left = maxi(0, p_pierce)
	aoe_radius = maxf(0.0, p_aoe_radius)
	hits_resources = p_hits_resources
	force_crit = p_force_crit
	slow_percent = p_slow_pct
	slow_duration = p_slow_dur
	scale = Vector3.ONE * clampf(p_scale, 0.5, 4.0)
	if p_aoe_radius > 0.0:
		hit_radius = 0.92


func _physics_process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		if is_friendly and aoe_radius > 0.0:
			_detonate_aoe()
		queue_free()
		return
	global_position += velocity_vec * delta
	if aoe_radius > 0.0:
		_trail_timer -= delta
		if _trail_timer <= 0.0:
			_trail_timer = 0.06
			_spawn_impact(global_position, 3)
	if is_friendly:
		_check_friendly_hits()
	else:
		_check_enemy_hits()


func _check_friendly_hits() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var dir_xz: Vector3 = Vector3(velocity_vec.x, 0.0, velocity_vec.z)
	var dir_norm: Vector3 = dir_xz.normalized() if dir_xz.length_squared() > 0.001 else Vector3.FORWARD

	for enemy: Node3D in GameManager.get_hostile_targets_for(owner_team_id, true):
		var iid: int = enemy.get_instance_id()
		if _hit_ids.has(iid):
			continue
		var eff_r: float = hit_radius + (0.65 if enemy is BuildPlot else 0.0)
		var dx: float = enemy.global_position.x - global_position.x
		var dz: float = enemy.global_position.z - global_position.z
		if (dx * dx + dz * dz) <= (eff_r * eff_r):
			_hit_ids[iid] = true
			if aoe_radius > 0.0:
				_detonate_aoe()
				queue_free()
				return
			GameManager.apply_combat_damage(enemy, damage, attacker_node, dir_norm, force_crit)
			if burn_dps > 0.0 and enemy.has_method("apply_burn"):
				enemy.call("apply_burn", burn_dps, 3.0)
			if slow_percent > 0.0 and enemy.has_method("apply_slow"):
				enemy.call("apply_slow", slow_percent, slow_duration)
			EventBus.damage_dealt.emit(enemy.global_position + Vector3(0.0, 1.45, 0.0), int(round(damage)), force_crit, false)
			_spawn_impact(enemy.global_position + Vector3(0.0, 0.8, 0.0), 6)
			if pierce_left > 0:
				pierce_left -= 1
				continue
			queue_free()
			return

	if hits_resources:
		for rnode_raw: Node in tree.get_nodes_in_group("resource_nodes"):
			if not (rnode_raw is Node3D) or not is_instance_valid(rnode_raw) or not rnode_raw.has_method("hit_by_gatherer"):
				continue
			if rnode_raw.get("is_depleted") == true:
				continue
			var rnode: Node3D = rnode_raw as Node3D
			var iid_r: int = rnode.get_instance_id()
			if _hit_ids.has(iid_r):
				continue
			var dx: float = rnode.global_position.x - global_position.x
			var dz: float = rnode.global_position.z - global_position.z
			var r_limit: float = hit_radius + 0.45
			if (dx * dx + dz * dz) <= (r_limit * r_limit):
				_hit_ids[iid_r] = true
				rnode.call("hit_by_gatherer", damage, dir_norm, true)
				_spawn_impact(global_position, 5)
				if pierce_left > 0:
					pierce_left -= 1
					continue
				queue_free()
				return


func _detonate_aoe() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var r2: float = aoe_radius * aoe_radius
	for enemy: Node3D in GameManager.get_hostile_targets_for(owner_team_id, true):
		var diff: Vector3 = enemy.global_position - global_position
		diff.y = 0.0
		if diff.length_squared() <= r2:
			var push: Vector3 = diff.normalized() if diff.length_squared() > 0.01 else Vector3.FORWARD
			GameManager.apply_combat_damage(enemy, damage, attacker_node, push, force_crit)
			if burn_dps > 0.0 and enemy.has_method("apply_burn"):
				enemy.call("apply_burn", burn_dps, 3.5)
			if slow_percent > 0.0 and enemy.has_method("apply_slow"):
				enemy.call("apply_slow", slow_percent, slow_duration)
			EventBus.damage_dealt.emit(enemy.global_position + Vector3(0.0, 1.5, 0.0), int(round(damage)), force_crit, false)
	if hits_resources:
		for r_raw: Node in tree.get_nodes_in_group("resource_nodes"):
			if r_raw is Node3D and is_instance_valid(r_raw) and r_raw.get("is_depleted") != true and r_raw.has_method("hit_by_gatherer"):
				var rn: Node3D = r_raw as Node3D
				var diff_r: Vector3 = rn.global_position - global_position
				diff_r.y = 0.0
				if diff_r.length_squared() <= r2:
					rn.call("hit_by_gatherer", damage, diff_r.normalized() if diff_r.length_squared() > 0.01 else Vector3.FORWARD, true)
	_spawn_impact(global_position, 18)
	SkillVFXFactory.spawn_shockwave_ring(get_parent(), global_position, _color, 0.35, aoe_radius, 0.32)
	EventBus.camera_trauma_requested.emit(0.24)
	AudioManager.play_sfx("sfx_meteor", -6.0, 0.14)


func _check_enemy_hits() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	for node: Node in tree.get_nodes_in_group("destructible_buildings"):
		if not (node is Node3D) or not is_instance_valid(node) or not node.has_method("take_damage"):
			continue
		var b: Node3D = node as Node3D
		var dx: float = b.global_position.x - global_position.x
		var dz: float = b.global_position.z - global_position.z
		if (dx * dx + dz * dz) <= ((hit_radius + 0.55) * (hit_radius + 0.55)):
			b.call("take_damage", damage, self)
			_spawn_impact(global_position)
			queue_free()
			return
	for node: Node in tree.get_nodes_in_group("allies"):
		if not (node is Node3D) or not is_instance_valid(node) or not node.has_method("take_damage"):
			continue
		var ally: Node3D = node as Node3D
		var dx: float = ally.global_position.x - global_position.x
		var dz: float = ally.global_position.z - global_position.z
		if (dx * dx + dz * dz) <= (hit_radius * hit_radius):
			ally.call("take_damage", damage, global_position)
			_spawn_impact(global_position)
			queue_free()
			return
	var hero: Node3D = tree.get_first_node_in_group("hero") as Node3D
	if hero != null and is_instance_valid(hero) and hero.has_method("take_damage"):
		var dx: float = hero.global_position.x - global_position.x
		var dz: float = hero.global_position.z - global_position.z
		if (dx * dx + dz * dz) <= (hit_radius * hit_radius):
			hero.call("take_damage", damage, global_position)
			_spawn_impact(global_position)
			queue_free()
			return
	var bonfire: Node3D = tree.get_first_node_in_group("bonfire") as Node3D
	if bonfire != null and is_instance_valid(bonfire) and bonfire.has_method("take_damage"):
		var dx: float = bonfire.global_position.x - global_position.x
		var dz: float = bonfire.global_position.z - global_position.z
		if (dx * dx + dz * dz) <= ((hit_radius + 0.8) * (hit_radius + 0.8)):
			bonfire.call("take_damage", damage, self)
			_spawn_impact(global_position)
			queue_free()
			return


func _spawn_impact(pos: Vector3, count: int = 6) -> void:
	var fx_parent: Node = get_tree().get_first_node_in_group("effects")
	if fx_parent == null:
		fx_parent = get_parent()
	if fx_parent == null:
		return
	var sparks: HitSparks = HIT_SPARKS_SCENE.instantiate() as HitSparks
	fx_parent.add_child(sparks)
	sparks.global_position = pos
	sparks.configure_color(_color, count)
