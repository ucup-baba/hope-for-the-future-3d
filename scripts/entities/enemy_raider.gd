class_name EnemyRaider
extends CharacterBody3D

## Versatile HD-2D Shadow Enemy supporting 5 PRD archetypes:
## "swarmer" (Shadow Imp), "raider" (Skeleton Raider), "brute" (Siege Wall-Breaker),
## "archer" (Cursed Mage), and "warden" (Night Warden Mini-Boss with AoE Slam).

const HIT_SPARKS_SCENE: PackedScene = preload("res://scenes/vfx/hit_sparks.tscn")
const PROJECTILE_SCENE: PackedScene = preload("res://scenes/vfx/projectile.tscn")

const SHEET_IMP: Texture2D = preload("res://assets/sprites/imp_sheet.png")
const SHEET_RAIDER: Texture2D = preload("res://assets/sprites/raider_sheet.png")
const SHEET_BRUTE: Texture2D = preload("res://assets/sprites/brute_sheet.png")
const SHEET_ARCHER: Texture2D = preload("res://assets/sprites/cursed_mage_sheet.png")
const SHEET_WARDEN: Texture2D = preload("res://assets/sprites/warden_boss_sheet.png")

const ISO_RIGHT: Vector3 = Vector3(0.70710678, 0.0, -0.70710678)

const ARCHETYPE_SPECS: Dictionary = {
	"swarmer": {
		"hp": 38.0, "speed": 4.8, "dmg": 8.0, "siege": 0.85,
		"range": 1.75, "cd": 0.85, "reward": 4, "px": 0.032, "ranged": false, "boss": false,
	},
	"raider": {
		"hp": 65.0, "speed": 3.45, "dmg": 12.0, "siege": 1.15,
		"range": 1.95, "cd": 1.15, "reward": 5, "px": 0.035, "ranged": false, "boss": false,
	},
	"brute": {
		"hp": 180.0, "speed": 2.35, "dmg": 22.0, "siege": 2.5,
		"range": 2.25, "cd": 1.50, "reward": 10, "px": 0.042, "ranged": false, "boss": false,
	},
	"archer": {
		"hp": 52.0, "speed": 3.15, "dmg": 14.0, "siege": 1.0,
		"range": 8.0, "cd": 1.65, "reward": 7, "px": 0.035, "ranged": true, "boss": false,
	},
	"warden": {
		"hp": 620.0, "speed": 2.75, "dmg": 28.0, "siege": 1.6,
		"range": 2.55, "cd": 1.35, "reward": 45, "px": 0.045, "ranged": false, "boss": true,
	},
}

@export var archetype: String = "raider"
@export var max_hp: float = 65.0
@export var move_speed: float = 3.45
@export var attack_damage: float = 12.0
@export var attack_range: float = 1.95
@export var attack_cooldown: float = 1.15
@export var aggro_radius: float = 12.5
@export var siege_multiplier: float = 1.15
@export var gold_reward: int = 5
@export var is_ranged: bool = false
@export var is_boss: bool = false

@onready var visual_pivot: Node3D = $VisualPivot
@onready var sprite: Sprite3D = $VisualPivot/Sprite
@onready var health_bar_pivot: Node3D = $HealthBar
@onready var health_fill: MeshInstance3D = $HealthBar/Fill

var _hp: float = 65.0
var _dead: bool = false
var _aggro: bool = false
var _home_pos: Vector3 = Vector3.ZERO
var _wander_target: Vector3 = Vector3.ZERO
var _wander_timer: float = 0.0
var _attack_timer: float = 0.0
var _windup_timer: float = 0.0
var _attack_anim_timer: float = 0.0
var _is_winding_up: bool = false
var _windup_target: Node3D = null
var _knockback_vel: Vector3 = Vector3.ZERO
var _anim_time: float = 0.0
var _face_dir: Vector3 = Vector3(0.0, 0.0, 1.0)
var _scale_tween: Tween = null

var _burn_dps: float = 0.0
var _burn_timer: float = 0.0
var _burn_tick_accum: float = 0.0

var _slow_factor: float = 1.0
var _slow_timer: float = 0.0
var _slow_tint: Color = Color.WHITE

var _slam_cd: float = 4.0
var _slam_windup: float = 0.0
var _slam_ring: MeshInstance3D = null


func configure_archetype(type_id: String, day_scale: float = 1.0) -> void:
	archetype = type_id if ARCHETYPE_SPECS.has(type_id) else "raider"
	var spec: Dictionary = ARCHETYPE_SPECS[archetype] as Dictionary
	max_hp = float(spec["hp"]) * day_scale
	_hp = max_hp
	move_speed = float(spec["speed"])
	attack_damage = float(spec["dmg"]) * (1.0 + (day_scale - 1.0) * 0.65)
	siege_multiplier = float(spec["siege"])
	attack_range = float(spec["range"])
	attack_cooldown = float(spec["cd"])
	gold_reward = int(spec["reward"])
	is_ranged = bool(spec["ranged"])
	is_boss = bool(spec["boss"])
	if is_inside_tree():
		_apply_archetype_visuals()


func _ready() -> void:
	add_to_group("enemies")
	collision_mask = 45
	_home_pos = global_position
	_wander_target = _home_pos
	_anim_time = randf_range(0.0, 2.0)
	_apply_archetype_visuals()
	_hp = max_hp
	if health_bar_pivot != null:
		health_bar_pivot.visible = false
	if is_boss:
		_build_boss_slam_ring()


func _apply_archetype_visuals() -> void:
	if sprite == null:
		return
	var spec: Dictionary = ARCHETYPE_SPECS.get(archetype, ARCHETYPE_SPECS["raider"]) as Dictionary
	sprite.pixel_size = float(spec["px"])
	match archetype:
		"swarmer":
			sprite.texture = SHEET_IMP
			sprite.position.y = 0.68
		"brute":
			sprite.texture = SHEET_BRUTE
			sprite.position.y = 0.92
		"archer":
			sprite.texture = SHEET_ARCHER
			sprite.position.y = 0.76
		"warden":
			sprite.texture = SHEET_WARDEN
			sprite.position.y = 1.32
			if health_bar_pivot != null:
				health_bar_pivot.position.y = 2.85
		_:
			sprite.texture = SHEET_RAIDER
			sprite.position.y = 0.76


func _build_boss_slam_ring() -> void:
	if _slam_ring != null:
		return
	_slam_ring = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 4.2
	cyl.bottom_radius = 4.2
	cyl.height = 0.03
	cyl.radial_segments = 24
	_slam_ring.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.22, 0.28, 0.38)
	_slam_ring.material_override = mat
	_slam_ring.position = Vector3(0.0, 0.04, 0.0)
	_slam_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_slam_ring.visible = false
	add_child(_slam_ring)


func set_night_raid(enabled: bool) -> void:
	if enabled:
		_aggro = true


func apply_burn(dps: float, duration: float) -> void:
	_burn_dps = maxf(_burn_dps, dps)
	_burn_timer = maxf(_burn_timer, duration)


func apply_slow(slow_percent: float, duration: float, tint: Color = Color(0.65, 0.88, 1.15)) -> void:
	var factor: float = clampf(1.0 - slow_percent, 0.25, 1.0)
	if factor < _slow_factor or _slow_timer <= 0.0:
		_slow_factor = factor
		_slow_tint = tint
	_slow_timer = maxf(_slow_timer, duration)
	if sprite != null and not _dead:
		sprite.modulate = _slow_tint


func _physics_process(delta: float) -> void:
	if _dead or GameManager.run_state != "playing":
		return

	_attack_timer = maxf(0.0, _attack_timer - delta)
	_attack_anim_timer = maxf(0.0, _attack_anim_timer - delta)
	_knockback_vel = _knockback_vel.move_toward(Vector3.ZERO, 24.0 * delta)
	if _slow_timer > 0.0:
		_slow_timer -= delta
		if _slow_timer <= 0.0:
			_slow_factor = 1.0
			_slow_tint = Color.WHITE
			if sprite != null and not _dead:
				sprite.modulate = Color.WHITE
	_process_burn(delta)
	if _dead:
		return

	if is_boss:
		_slam_cd = maxf(0.0, _slam_cd - delta)
		if _slam_windup > 0.0:
			_slam_windup -= delta
			if _slam_windup <= 0.0:
				_execute_boss_slam()
			_update_sprite_anim(delta, 0.0)
			_orient_health_bar()
			return

	var target_info: Dictionary = _select_target()
	var target_node: Node3D = target_info.get("node", null) as Node3D
	var target_is_struct: bool = bool(target_info.get("is_struct", false))
	var desired_vel: Vector3 = Vector3.ZERO

	if _is_winding_up:
		_windup_timer -= delta
		if _windup_target != null and is_instance_valid(_windup_target):
			_set_facing(_windup_target.global_position)
		if _windup_timer <= 0.0:
			_finish_attack(_windup_target)
	elif target_node != null and is_instance_valid(target_node):
		var to_target: Vector3 = target_node.global_position - global_position
		to_target.y = 0.0
		var dist: float = to_target.length()
		if dist > 0.05:
			_set_facing(target_node.global_position)

		if is_boss and _slam_cd <= 0.0 and dist <= 4.0:
			_start_boss_slam()
			return

		var eff_range: float = attack_range + (0.95 if target_is_struct and not is_ranged else 0.0)
		if dist <= eff_range:
			if _attack_timer <= 0.0:
				_start_attack_windup(target_node)
		else:
			desired_vel = to_target.normalized() * move_speed
	else:
		_wander_timer -= delta
		if _wander_timer <= 0.0:
			_wander_timer = randf_range(2.0, 4.0)
			var ang: float = randf_range(0.0, TAU)
			var rad: float = randf_range(1.2, 3.6)
			_wander_target = _home_pos + Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
		var to_wander: Vector3 = _wander_target - global_position
		to_wander.y = 0.0
		if to_wander.length() > 0.35:
			_set_facing(_wander_target)
			desired_vel = to_wander.normalized() * (move_speed * 0.45)

	desired_vel = (desired_vel * _slow_factor) + _compute_separation() * 2.2
	velocity = Vector3(desired_vel.x + _knockback_vel.x, 0.0, desired_vel.z + _knockback_vel.z)
	move_and_slide()
	global_position.y = 0.0

	_update_sprite_anim(delta, desired_vel.length())
	_orient_health_bar()


func _select_target() -> Dictionary:
	var tree: SceneTree = get_tree()
	var is_night: bool = (GameManager.current_phase == "night")

	# 1. Blocking destructible walls/buildings right in front of enemy
	var near_struct: Node3D = null
	var near_struct_d2: float = 2.85 * 2.85
	for b_node: Node in tree.get_nodes_in_group("destructible_buildings"):
		if not (b_node is Node3D) or not is_instance_valid(b_node):
			continue
		var b: Node3D = b_node as Node3D
		if b.get("building_id") == "wheat_field":
			continue
		var d2: float = global_position.distance_squared_to(b.global_position)
		if d2 < near_struct_d2:
			near_struct_d2 = d2
			near_struct = b
	if near_struct != null:
		_aggro = true
		return {"node": near_struct, "is_struct": true}

	# 2. Hero within engagement range
	var hero: Node3D = tree.get_first_node_in_group("hero") as Node3D
	if hero != null and is_instance_valid(hero):
		var hero_dist: float = global_position.distance_to(hero.global_position)
		if hero_dist <= (8.5 if _aggro else aggro_radius):
			_aggro = true
			return {"node": hero, "is_struct": false}

	# 3. Allied soldiers & nearby workers
	var near_ally: Node3D = null
	var near_ally_d2: float = 6.5 * 6.5
	for grp: String in ["allies", "workers"]:
		var max_r2: float = near_ally_d2 if grp == "allies" else minf(near_ally_d2, 4.8 * 4.8)
		for a_node: Node in tree.get_nodes_in_group(grp):
			if not (a_node is Node3D) or not is_instance_valid(a_node):
				continue
			var ally: Node3D = a_node as Node3D
			if ally.get("_dead") == true or (ally.has_method("is_garrisoned") and bool(ally.call("is_garrisoned"))):
				continue
			var d2: float = global_position.distance_squared_to(ally.global_position)
			if d2 < max_r2:
				near_ally_d2 = d2
				max_r2 = d2
				near_ally = ally
	if near_ally != null:
		_aggro = true
		return {"node": near_ally, "is_struct": false}

	# 4. During night raids (or once aggroed), march on nearest Town Hall (Keep) or Building
	if is_night or _aggro:
		var best_keep: Node3D = null
		var best_d2: float = 1e12
		for k_grp: String in ["town_halls", "bonfire", "destructible_buildings"]:
			for kn: Node in tree.get_nodes_in_group(k_grp):
				if not (kn is Node3D) or not is_instance_valid(kn):
					continue
				if bool(kn.get("is_destroyed")) or float(kn.get("current_hp")) <= 0.0:
					continue
				var d2: float = global_position.distance_squared_to((kn as Node3D).global_position)
				if d2 < best_d2:
					best_d2 = d2
					best_keep = kn as Node3D
			if best_keep != null:
				return {"node": best_keep, "is_struct": true}
		if hero != null and is_instance_valid(hero):
			return {"node": hero, "is_struct": false}

	return {"node": null, "is_struct": false}


func _process_burn(delta: float) -> void:
	if _burn_timer <= 0.0:
		return
	_burn_timer = maxf(0.0, _burn_timer - delta)
	_burn_tick_accum += delta
	if _burn_tick_accum >= 0.5:
		_burn_tick_accum -= 0.5
		var burn_dmg: float = maxf(1.0, _burn_dps * 0.5)
		_apply_raw_damage(burn_dmg, Vector3.ZERO, false)
		_spawn_sparks(Color(1.0, 0.45, 0.14), 5)
		EventBus.damage_dealt.emit(global_position + Vector3(0.0, 1.4, 0.0), int(round(burn_dmg)), false, false)


func _start_boss_slam() -> void:
	_slam_windup = 0.85
	_slam_cd = 5.5
	if _slam_ring != null:
		_slam_ring.visible = true
	if sprite != null:
		sprite.frame = 8


func _execute_boss_slam() -> void:
	if _slam_ring != null:
		_slam_ring.visible = false
	var tree: SceneTree = get_tree()
	var slam_dmg: float = 30.0
	AudioManager.play_sfx("sfx_boss_slam", -2.5, 0.05)
	EventBus.camera_trauma_requested.emit(0.45)
	_spawn_sparks(Color(1.0, 0.25, 0.35), 22)

	var hero: Node3D = tree.get_first_node_in_group("hero") as Node3D
	if hero != null and is_instance_valid(hero) and global_position.distance_to(hero.global_position) <= 4.3:
		hero.call("take_damage", slam_dmg, global_position)
	for a_node: Node in tree.get_nodes_in_group("allies"):
		if a_node is Node3D and is_instance_valid(a_node) and global_position.distance_to((a_node as Node3D).global_position) <= 4.3:
			a_node.call("take_damage", slam_dmg, global_position)
	for b_node: Node in tree.get_nodes_in_group("destructible_buildings"):
		if b_node is Node3D and is_instance_valid(b_node) and global_position.distance_to((b_node as Node3D).global_position) <= 4.6:
			b_node.call("take_damage", slam_dmg * siege_multiplier, self)
	var bonfire: Node3D = tree.get_first_node_in_group("bonfire") as Node3D
	if bonfire != null and is_instance_valid(bonfire) and not bonfire.is_in_group("destructible_buildings") and global_position.distance_to(bonfire.global_position) <= 4.6:
		bonfire.call("take_damage", slam_dmg, self)


func _compute_separation() -> Vector3:
	var push: Vector3 = Vector3.ZERO
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if node == self or not (node is Node3D):
			continue
		var other: Node3D = node as Node3D
		var diff: Vector3 = global_position - other.global_position
		diff.y = 0.0
		var d: float = diff.length()
		if d > 0.01 and d < 1.25:
			push += diff.normalized() * ((1.25 - d) / 1.25)
	return push


func _set_facing(target_pos: Vector3) -> void:
	var dir: Vector3 = target_pos - global_position
	dir.y = 0.0
	if dir.length_squared() > 0.001:
		_face_dir = dir.normalized()


func _start_attack_windup(target_node: Node3D) -> void:
	_is_winding_up = true
	_windup_target = target_node
	_windup_timer = 0.30 if is_ranged else 0.34
	if sprite != null:
		sprite.frame = 8


func _finish_attack(target_node: Node3D) -> void:
	_is_winding_up = false
	_attack_timer = attack_cooldown
	_attack_anim_timer = 0.24
	if target_node == null or not is_instance_valid(target_node):
		return

	if is_ranged:
		_fire_enemy_bolt(target_node)
		return

	var is_struct: bool = target_node.is_in_group("destructible_buildings") or target_node.is_in_group("bonfire")
	var hit_limit: float = attack_range + (1.35 if is_struct else 0.65)
	if global_position.distance_to(target_node.global_position) <= hit_limit and target_node.has_method("take_damage"):
		if target_node.is_in_group("destructible_buildings"):
			target_node.call("take_damage", attack_damage * siege_multiplier, self)
		elif target_node.is_in_group("bonfire"):
			target_node.call("take_damage", attack_damage, self)
		else:
			target_node.call("take_damage", attack_damage, global_position)


func _fire_enemy_bolt(target_node: Node3D) -> void:
	var fx_parent: Node = get_tree().get_first_node_in_group("effects")
	if fx_parent == null:
		fx_parent = get_parent()
	if fx_parent == null:
		return
	var dir: Vector3 = target_node.global_position - global_position
	dir.y = 0.0
	var bolt: GameProjectile = PROJECTILE_SCENE.instantiate() as GameProjectile
	fx_parent.add_child(bolt)
	bolt.global_position = global_position + Vector3(0.0, 0.9, 0.0)
	bolt.setup(dir, 14.5, attack_damage, false, Color(1.0, 0.24, 0.56), 0.0)


func _update_sprite_anim(delta: float, speed: float) -> void:
	if sprite == null:
		return
	_anim_time += delta
	var screen_x: float = ISO_RIGHT.dot(_face_dir)
	if absf(screen_x) > 0.05:
		sprite.flip_h = screen_x < 0.0

	if _is_winding_up or _slam_windup > 0.0:
		sprite.frame = 8
	elif _attack_anim_timer > 0.0:
		var prog: float = clampf(1.0 - (_attack_anim_timer / 0.24), 0.0, 0.99)
		sprite.frame = 9 + int(prog * 3.0)
	elif speed > 0.2:
		sprite.frame = 4 + (int(_anim_time * 9.0) % 4)
	else:
		sprite.frame = int(_anim_time * 4.0) % 4


func _orient_health_bar() -> void:
	if health_bar_pivot == null or not health_bar_pivot.visible:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null:
		health_bar_pivot.global_basis = cam.global_basis


func take_damage(amount: float, knockback_dir: Vector3, is_crit: bool) -> void:
	_apply_raw_damage(amount, knockback_dir, is_crit)


func _apply_raw_damage(amount: float, knockback_dir: Vector3, is_crit: bool) -> void:
	if _dead:
		return
	_aggro = true
	_hp = maxf(0.0, _hp - amount)
	if knockback_dir.length_squared() > 0.001:
		var kb_scale: float = 0.35 if is_boss or archetype == "brute" else 1.0
		_knockback_vel = Vector3(knockback_dir.x, 0.0, knockback_dir.z).normalized() * (8.5 if is_crit else 5.5) * kb_scale

	if health_bar_pivot != null and health_fill != null:
		health_bar_pivot.visible = true
		var ratio: float = clampf(_hp / maxf(max_hp, 1.0), 0.0, 1.0)
		health_fill.scale.x = maxf(0.01, ratio)
		health_fill.position.x = -0.55 * (1.0 - ratio)

	if knockback_dir != Vector3.ZERO:
		_play_hit_feedback(is_crit)

	if _hp <= 0.0:
		_die()


func _play_hit_feedback(is_crit: bool) -> void:
	if _scale_tween != null:
		_scale_tween.kill()
	if visual_pivot != null:
		visual_pivot.scale = Vector3(1.22, 0.78, 1.0) if is_crit else Vector3(1.14, 0.86, 1.0)
		_scale_tween = create_tween()
		_scale_tween.tween_property(visual_pivot, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	_spawn_sparks(Color(1.0, 0.82, 0.25) if is_crit else Color(1.0, 0.48, 0.36), 14 if is_crit else 8)
	_flash_white()


func _flash_white() -> void:
	if sprite == null:
		return
	sprite.modulate = Color(3.2, 3.0, 3.0, 1.0)
	await get_tree().create_timer(0.08, false).timeout
	if not is_inside_tree() or _dead or sprite == null:
		return
	sprite.modulate = _slow_tint if _slow_timer > 0.0 else Color.WHITE


func _spawn_sparks(color: Color, count: int) -> void:
	var fx_parent: Node = get_tree().get_first_node_in_group("effects")
	if fx_parent == null:
		fx_parent = get_parent()
	if fx_parent == null:
		return
	var sparks: HitSparks = HIT_SPARKS_SCENE.instantiate() as HitSparks
	fx_parent.add_child(sparks)
	sparks.global_position = global_position + Vector3(0.0, 0.9, 0.0)
	sparks.configure_color(color, count)


func _die() -> void:
	_dead = true
	set_physics_process(false)
	remove_from_group("enemies")
	EventBus.enemy_killed.emit(global_position, gold_reward)
	GameManager.add_food(4)
	AudioManager.play_sfx("sfx_enemy_die", -5.0, 0.12)
	_spawn_sparks(Color(0.58, 0.35, 0.86), 20)
	if is_boss:
		GameManager.add_rune_charge(2)
		var rs: Node = get_tree().get_first_node_in_group("relic_system")
		if rs != null and rs.has_method("offer_relic_choice"):
			rs.call("offer_relic_choice", 3)
	if _scale_tween != null:
		_scale_tween.kill()
	var tw: Tween = create_tween()
	tw.tween_property(self, "scale", Vector3(0.05, 0.05, 0.05), 0.16).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)
