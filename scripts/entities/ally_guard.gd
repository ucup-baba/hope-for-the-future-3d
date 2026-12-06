class_name AllyGuard
extends CharacterBody3D

## Warcraft/AoE Commandable Combat NPC supporting two crisp 64x64 unit archetypes:
## - "swordsman": Heavy Frontline Kingdom Footman (melee slash + knockback + high HP)
## - "archer": Precision Ranger Marksman (ranged arrows + Watchtower balcony Garrisoning)

const PROJECTILE_SCENE: PackedScene = preload("res://scenes/vfx/projectile.tscn")
const SLASH_VFX_SCENE: PackedScene = preload("res://scenes/vfx/slash_vfx.tscn")
const SHEET_SWORDSMAN: Texture2D = preload("res://assets/sprites/npc_swordsman_sheet.png")
const SHEET_ARCHER: Texture2D = preload("res://assets/sprites/npc_archer_sheet.png")
const ISO_RIGHT: Vector3 = Vector3(0.70710678, 0.0, -0.70710678)

enum State { IDLE, MOVE, ATTACK_MOVE, ATTACK_TARGET, HOLD, FOLLOW_HERO, TO_GARRISON, GARRISONED }

@export var unit_role: String = "archer" # "swordsman" or "archer"
@export var move_speed: float = 4.3
@export var max_hp: float = 95.0
@export var attack_range: float = 10.8
@export var base_damage: float = 17.0
@export var attack_interval: float = 1.12

@onready var col_shape: CollisionShape3D = $CollisionShape3D
@onready var sprite: Sprite3D = $Sprite
@onready var health_bar_pivot: Node3D = $HealthBar
@onready var health_fill: MeshInstance3D = $HealthBar/Fill

var team_id: int = 0
var net_id: int = 0
var home_pos: Vector3 = Vector3.ZERO
var current_hp: float = 95.0
var is_selected: bool = false
var garrison_tower: Node3D = null
var garrison_slot_idx: int = -1

var _dead: bool = false
var _post_level: int = 1
var _state: int = State.IDLE
var _order_pos: Vector3 = Vector3.ZERO
var _explicit_target: Node3D = null
var _attack_cd: float = 0.0
var _attack_anim: float = 0.0
var _patrol_target: Vector3 = Vector3.ZERO
var _patrol_timer: float = 0.0
var _anim_time: float = 0.0
var _face_dir: Vector3 = Vector3(0.0, 0.0, 1.0)
var _selection_ring: MeshInstance3D = null
var _team_ring: MeshInstance3D = null


func configure_unit(p_role: String, p_home: Vector3, p_level: int = 1, p_team_id: int = 0) -> void:
	team_id = 1 if p_team_id == 1 else 0
	unit_role = "swordsman" if p_role == "swordsman" else "archer"
	home_pos = p_home
	_post_level = maxi(1, p_level)
	if unit_role == "swordsman":
		max_hp = 155.0 + float(_post_level - 1) * 45.0
		base_damage = 22.0 + float(_post_level - 1) * 6.0
		attack_range = 1.95
		attack_interval = 0.85
		move_speed = 4.6
	else:
		max_hp = 95.0 + float(_post_level - 1) * 30.0
		base_damage = 17.0 + float(_post_level - 1) * 5.0
		attack_range = 10.8
		attack_interval = 1.10
		move_speed = 4.3
	current_hp = max_hp
	if is_inside_tree():
		_apply_role_visuals()
		_sync_team_visuals()
		_refresh_health_bar()


func configure_guard(p_home: Vector3, p_level: int = 1) -> void:
	configure_unit("archer", p_home, p_level, 0)


func get_unit_type() -> String:
	return unit_role


func is_garrisoned() -> bool:
	return _state == State.GARRISONED and garrison_tower != null and is_instance_valid(garrison_tower)


func set_selected(selected: bool) -> void:
	is_selected = selected
	if _selection_ring != null:
		_selection_ring.visible = selected and not _dead and _state != State.GARRISONED


func command_move(target_pos: Vector3) -> void:
	if _dead:
		return
	if _state == State.GARRISONED:
		_eject_from_tower()
	_order_pos = Vector3(target_pos.x, 0.0, target_pos.z)
	home_pos = _order_pos
	_explicit_target = null
	_state = State.MOVE


func command_attack_move(target_pos: Vector3) -> void:
	if _dead:
		return
	if _state == State.GARRISONED:
		_eject_from_tower()
	_order_pos = Vector3(target_pos.x, 0.0, target_pos.z)
	home_pos = _order_pos
	_explicit_target = null
	_state = State.ATTACK_MOVE


func command_attack_target(enemy: Node3D) -> void:
	if _dead or enemy == null or not is_instance_valid(enemy):
		return
	if _state == State.GARRISONED:
		_eject_from_tower()
	_explicit_target = enemy
	_state = State.ATTACK_TARGET


func command_hold() -> void:
	if _dead or _state == State.GARRISONED:
		return
	_order_pos = global_position
	_explicit_target = null
	_state = State.HOLD


func command_follow_hero() -> void:
	if _dead:
		return
	if _state == State.GARRISONED:
		_eject_from_tower()
	_explicit_target = null
	_state = State.FOLLOW_HERO


func command_stop() -> void:
	if _dead or _state == State.GARRISONED:
		return
	_explicit_target = null
	_state = State.IDLE


func command_garrison(tower: Node3D) -> void:
	if _dead or unit_role != "archer" or tower == null or not is_instance_valid(tower):
		return
	if _state == State.GARRISONED:
		if garrison_tower == tower:
			return
		_eject_from_tower()
	garrison_tower = tower
	_explicit_target = null
	_state = State.TO_GARRISON


func enter_garrison(tower: Node3D, slot_idx: int) -> void:
	garrison_tower = tower
	garrison_slot_idx = slot_idx
	_state = State.GARRISONED
	velocity = Vector3.ZERO
	set_selected(false)
	if col_shape != null:
		col_shape.disabled = true
	if sprite != null:
		sprite.position.y = 0.86
		sprite.pixel_size = 0.028
	if health_bar_pivot != null:
		health_bar_pivot.visible = false
	_sync_garrison_pose()


func leave_garrison(drop_pos: Vector3) -> void:
	garrison_tower = null
	garrison_slot_idx = -1
	_state = State.IDLE
	global_position = Vector3(drop_pos.x, 0.0, drop_pos.z)
	if col_shape != null:
		col_shape.disabled = false
	if sprite != null:
		sprite.position.y = 0.96
		sprite.pixel_size = 0.032
	_refresh_health_bar()


func play_garrison_shot_anim(target_pos: Vector3) -> void:
	var d: Vector3 = target_pos - global_position
	d.y = 0.0
	if d.length_squared() > 0.01:
		_face_dir = d.normalized()
	_attack_anim = 0.28


func _eject_from_tower() -> void:
	if garrison_tower != null and is_instance_valid(garrison_tower) and garrison_tower.has_method("remove_garrisoned_archer"):
		garrison_tower.call("remove_garrisoned_archer", self)
	else:
		leave_garrison(global_position)


func _ready() -> void:
	add_to_group("allies")
	_apply_role_visuals()
	current_hp = max_hp
	if home_pos == Vector3.ZERO:
		home_pos = global_position
	_patrol_target = home_pos
	_anim_time = randf_range(0.0, 2.0)
	_build_selection_ring()
	_build_team_ring()
	_sync_team_visuals()
	_refresh_health_bar()
	if GameManager.has_method("recalculate_supply"):
		GameManager.recalculate_supply()


func _apply_role_visuals() -> void:
	if sprite != null:
		sprite.texture = SHEET_SWORDSMAN if unit_role == "swordsman" else SHEET_ARCHER
		sprite.modulate = _get_base_sprite_tint()


func _get_base_sprite_tint() -> Color:
	if GameManager.is_pvp_mode() and team_id == 1:
		return Color(1.0, 0.76, 0.74, 1.0)
	return Color.WHITE


func _build_team_ring() -> void:
	var segs: int = 18
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(segs):
		var a0: float = (TAU * float(i)) / float(segs)
		var a1: float = (TAU * float(i + 1)) / float(segs)
		var r_in: float = 0.28
		var r_out: float = 0.40
		var p0 := Vector3(cos(a0) * r_in, 0.03, sin(a0) * r_in)
		var p1 := Vector3(cos(a0) * r_out, 0.03, sin(a0) * r_out)
		var p2 := Vector3(cos(a1) * r_out, 0.03, sin(a1) * r_out)
		var p3 := Vector3(cos(a1) * r_in, 0.03, sin(a1) * r_in)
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
	mat.albedo_color = GameManager.get_team_color(team_id)
	_team_ring = MeshInstance3D.new()
	_team_ring.mesh = st.commit()
	_team_ring.material_override = mat
	_team_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_team_ring)


func _sync_team_visuals() -> void:
	if _team_ring != null:
		_team_ring.visible = GameManager.is_pvp_mode() and _state != State.GARRISONED
		var mat: StandardMaterial3D = _team_ring.material_override as StandardMaterial3D
		if mat != null:
			var c: Color = GameManager.get_team_color(team_id)
			c.a = 0.85
			mat.albedo_color = c
	if sprite != null:
		sprite.modulate = _get_base_sprite_tint()


func _build_selection_ring() -> void:
	var segs: int = 24
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(segs):
		var a0: float = (TAU * float(i)) / float(segs)
		var a1: float = (TAU * float(i + 1)) / float(segs)
		var r_in: float = 0.44
		var r_out: float = 0.58
		var p0 := Vector3(cos(a0) * r_in, 0.04, sin(a0) * r_in)
		var p1 := Vector3(cos(a0) * r_out, 0.04, sin(a0) * r_out)
		var p2 := Vector3(cos(a1) * r_out, 0.04, sin(a1) * r_out)
		var p3 := Vector3(cos(a1) * r_in, 0.04, sin(a1) * r_in)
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
	mat.albedo_color = Color(0.32, 0.96, 0.48, 0.88)

	_selection_ring = MeshInstance3D.new()
	_selection_ring.mesh = st.commit()
	_selection_ring.material_override = mat
	_selection_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_selection_ring.visible = is_selected
	add_child(_selection_ring)


func _physics_process(delta: float) -> void:
	if _dead or GameManager.run_state != "playing":
		return
	_anim_time += delta
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_attack_anim = maxf(0.0, _attack_anim - delta)

	if _state == State.GARRISONED:
		if _team_ring != null:
			_team_ring.visible = false
		_sync_garrison_pose()
		_update_anim(0.0)
		return
	if _team_ring != null:
		_team_ring.visible = GameManager.is_pvp_mode()

	var desired_vel: Vector3 = Vector3.ZERO
	if _state == State.TO_GARRISON:
		if garrison_tower == null or not is_instance_valid(garrison_tower) or bool(garrison_tower.get("is_destroyed")):
			garrison_tower = null
			_state = State.IDLE
		else:
			var diff_t: Vector3 = garrison_tower.global_position - global_position
			diff_t.y = 0.0
			if diff_t.length() <= 2.75:
				if garrison_tower.has_method("garrison_archer") and bool(garrison_tower.call("garrison_archer", self)):
					return
				else:
					garrison_tower = null
					_state = State.IDLE
			else:
				_face_dir = diff_t.normalized()
				desired_vel = _face_dir * (move_speed * 1.15)
	elif _state == State.MOVE:
		var diff_m: Vector3 = _order_pos - global_position
		diff_m.y = 0.0
		if diff_m.length() > 0.45:
			_face_dir = diff_m.normalized()
			desired_vel = _face_dir * move_speed
		else:
			_state = State.IDLE
	else:
		var target: Node3D = null
		if _state == State.ATTACK_TARGET:
			if _explicit_target != null and is_instance_valid(_explicit_target) and _explicit_target.get("_dead") != true:
				target = _explicit_target
			else:
				_explicit_target = null
				_state = State.ATTACK_MOVE
		if target == null:
			target = _find_nearest_enemy()

		if target != null:
			var diff: Vector3 = target.global_position - global_position
			diff.y = 0.0
			var dist: float = diff.length()
			if dist > 0.05:
				_face_dir = diff.normalized()
			if dist <= attack_range + (0.65 if target is BuildPlot else 0.0):
				if _attack_cd <= 0.0:
					_perform_attack(target)
			elif _state != State.HOLD:
				if dist <= 16.0 or _state == State.ATTACK_TARGET or _state == State.ATTACK_MOVE:
					desired_vel = _face_dir * move_speed
		else:
			if _state == State.FOLLOW_HERO:
				var hero: Node3D = _find_team_hero()
				if hero != null and is_instance_valid(hero):
					var diff_h: Vector3 = hero.global_position - global_position
					diff_h.y = 0.0
					if diff_h.length() > 3.2:
						_face_dir = diff_h.normalized()
						desired_vel = _face_dir * (move_speed * 1.05)
			elif _state == State.ATTACK_MOVE:
				var diff_am: Vector3 = _order_pos - global_position
				diff_am.y = 0.0
				if diff_am.length() > 0.65:
					_face_dir = diff_am.normalized()
					desired_vel = _face_dir * move_speed
				else:
					_state = State.IDLE
			elif _state == State.IDLE:
				_patrol_timer -= delta
				if _patrol_timer <= 0.0:
					_patrol_timer = randf_range(2.6, 4.8)
					var ang: float = randf_range(0.0, TAU)
					var r: float = randf_range(0.6, 2.2)
					_patrol_target = home_pos + Vector3(cos(ang) * r, 0.0, sin(ang) * r)
				var to_p: Vector3 = _patrol_target - global_position
				to_p.y = 0.0
				if to_p.length() > 0.4:
					_face_dir = to_p.normalized()
					desired_vel = _face_dir * (move_speed * 0.45)

	desired_vel += _compute_separation() * 1.5
	velocity = Vector3(desired_vel.x, 0.0, desired_vel.z)
	move_and_slide()
	global_position.y = 0.0

	_update_anim(desired_vel.length())
	if health_bar_pivot != null and health_bar_pivot.visible:
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam != null:
			health_bar_pivot.global_basis = cam.global_basis


func _sync_garrison_pose() -> void:
	if garrison_tower == null or not is_instance_valid(garrison_tower) or bool(garrison_tower.get("is_destroyed")):
		leave_garrison(global_position)
		return
	if garrison_tower.has_method("get_garrison_slot_world_pos"):
		global_position = garrison_tower.call("get_garrison_slot_world_pos", garrison_slot_idx) as Vector3


func _perform_attack(target: Node3D) -> void:
	var rate_bonus: float = 1.0 + _get_attack_speed_bonus()
	_attack_cd = attack_interval / maxf(rate_bonus, 0.25)
	_attack_anim = 0.26

	var dir: Vector3 = target.global_position - global_position
	dir.y = 0.0
	dir = dir.normalized() if dir.length_squared() > 0.001 else Vector3.FORWARD
	var final_dmg: float = base_damage * (1.0 + GameManager.get_team_blacksmith_ally_damage_bonus(team_id))

	if unit_role == "swordsman":
		_spawn_slash_arc(dir)
		AudioManager.play_sfx("sfx_slash", -6.0, 0.14)
		if GameManager.apply_combat_damage(target, final_dmg, self, dir, false):
			EventBus.damage_dealt.emit(target.global_position + Vector3(0.0, 1.4, 0.0), int(round(final_dmg)), false, false)
	else:
		var fx_parent: Node = get_tree().get_first_node_in_group("effects")
		if fx_parent == null:
			fx_parent = get_parent()
		if fx_parent == null:
			return
		var arrow: GameProjectile = PROJECTILE_SCENE.instantiate() as GameProjectile
		fx_parent.add_child(arrow)
		arrow.global_position = global_position + Vector3(0.0, 0.95, 0.0)
		var arr_col: Color = Color(1.0, 0.44, 0.34) if (GameManager.is_pvp_mode() and team_id == 1) else Color(0.55, 0.95, 0.65)
		arrow.setup(dir, 20.0, final_dmg, true, arr_col, 0.0, team_id, self)
		AudioManager.play_sfx("sfx_arrow", -6.5, 0.1)


func _spawn_slash_arc(dir: Vector3) -> void:
	var fx_parent: Node = get_tree().get_first_node_in_group("effects")
	if fx_parent == null:
		fx_parent = get_parent()
	if fx_parent == null:
		return
	var vfx: SlashVFX = SLASH_VFX_SCENE.instantiate() as SlashVFX
	fx_parent.add_child(vfx)
	var yaw: float = atan2(dir.x, -dir.z)
	vfx.global_position = global_position + Vector3(0.0, 0.9, 0.0) + dir * 0.6
	vfx.rotation = Vector3(0.0, -yaw, 0.0)
	var edge_c: Color = Color(1.0, 0.34, 0.28) if (GameManager.is_pvp_mode() and team_id == 1) else Color(0.28, 0.64, 1.0)
	vfx.setup(Color(0.95, 0.95, 1.0), edge_c, 1.9, deg_to_rad(115.0), false, 0.14)


func _find_team_hero() -> Node3D:
	if get_tree() == null:
		return null
	for n: Node in get_tree().get_nodes_in_group("heroes"):
		if n is Node3D and is_instance_valid(n) and n.get("_dead") != true and int(n.get("team_id")) == team_id:
			return n as Node3D
	return get_tree().get_first_node_in_group("hero") as Node3D


func _get_attack_speed_bonus() -> float:
	var bonus: float = 0.0
	var keep: Node = null
	if get_tree() != null:
		for n: Node in get_tree().get_nodes_in_group("town_halls"):
			if is_instance_valid(n) and int(n.get("team_id")) == team_id and not bool(n.get("is_destroyed")):
				keep = n
				break
	if keep == null and team_id == 0:
		keep = get_tree().get_first_node_in_group("bonfire")
	if keep != null and keep.has_method("get_ally_attack_bonus"):
		bonus += float(keep.call("get_ally_attack_bonus"))
	if GameManager.soul_lantern_bonus > 0.0:
		var hero: Node3D = _find_team_hero()
		if hero != null and is_instance_valid(hero) and global_position.distance_to(hero.global_position) <= 8.5:
			bonus += GameManager.soul_lantern_bonus
	return bonus


func _find_nearest_enemy() -> Node3D:
	var best_unit: Node3D = null
	var best_unit_d2: float = 16.0 * 16.0
	var best_bldg: Node3D = null
	var best_bldg_d2: float = 16.0 * 16.0
	for enemy: Node3D in GameManager.get_hostile_targets_for(team_id, true):
		var d2: float = global_position.distance_squared_to(enemy.global_position)
		if enemy is BuildPlot:
			if d2 < best_bldg_d2:
				best_bldg_d2 = d2
				best_bldg = enemy
		else:
			if d2 < best_unit_d2:
				best_unit_d2 = d2
				best_unit = enemy
	if best_unit != null:
		return best_unit
	return best_bldg


func _compute_separation() -> Vector3:
	var sep := Vector3.ZERO
	for n: Node in get_tree().get_nodes_in_group("allies"):
		if n == self or not (n is Node3D) or not is_instance_valid(n):
			continue
		if n.get("_state") == State.GARRISONED:
			continue
		var diff: Vector3 = global_position - (n as Node3D).global_position
		diff.y = 0.0
		var d2: float = diff.length_squared()
		if d2 > 0.0001 and d2 < 0.90:
			sep += diff.normalized() * (1.0 - sqrt(d2) / 0.95)
	return sep


func take_damage(amount: float, _from_pos: Vector3) -> void:
	if _dead or _state == State.GARRISONED or amount <= 0.0:
		return
	var arm: float = (6.0 if unit_role == "swordsman" else 2.0) + GameManager.get_team_blacksmith_armor_bonus(team_id) * 0.5
	var dmg_after: float = maxf(1.0, amount - arm)
	current_hp = maxf(0.0, current_hp - dmg_after)
	_refresh_health_bar()
	_flash_hit()
	if current_hp <= 0.0:
		_dead = true
		visible = false
		remove_from_group("allies")
		set_selected(false)
		GameManager.recalculate_supply()
		queue_free()


func _flash_hit() -> void:
	if sprite == null:
		return
	sprite.modulate = Color(2.8, 2.0, 2.0, 1.0)
	await get_tree().create_timer(0.08, false).timeout
	if not is_inside_tree() or sprite == null:
		return
	sprite.modulate = _get_base_sprite_tint()


func _update_anim(speed: float) -> void:
	if sprite == null:
		return
	var screen_x: float = ISO_RIGHT.dot(_face_dir)
	if absf(screen_x) > 0.05:
		sprite.flip_h = screen_x < 0.0
	if _attack_anim > 0.0:
		var p: float = clampf(1.0 - (_attack_anim / 0.26), 0.0, 0.99)
		sprite.frame = 8 + int(p * 4.0)
	elif speed > 0.2:
		sprite.frame = 4 + (int(_anim_time * 8.0) % 4)
	else:
		sprite.frame = int(_anim_time * 4.0) % 4


func _refresh_health_bar() -> void:
	if health_bar_pivot == null or health_fill == null:
		return
	health_bar_pivot.visible = (_state != State.GARRISONED and current_hp > 0.0 and current_hp < max_hp)
	var ratio: float = clampf(current_hp / maxf(max_hp, 1.0), 0.0, 1.0)
	health_fill.scale.x = maxf(0.01, ratio)
	health_fill.position.x = -0.44 * (1.0 - ratio)
