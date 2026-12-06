class_name HeroController
extends CharacterBody3D

## Playable 4-Class HD-2D Hero (Swordman -> Knight, Mage -> Wizard,
## Thief -> Assassin, Archer -> Hunter) with isometric movement, class-specific
## LMB attacks, 3 unlocked animated active skills (RMB / Q / F), Dash, and Hold-E interaction.

const SLASH_VFX_SCENE: PackedScene = preload("res://scenes/vfx/slash_vfx.tscn")
const HIT_SPARKS_SCENE: PackedScene = preload("res://scenes/vfx/hit_sparks.tscn")
const PROJECTILE_SCENE: PackedScene = preload("res://scenes/vfx/projectile.tscn")

const SHEET_KNIGHT: Texture2D = preload("res://assets/sprites/hero_knight_sheet.png")
const SHEET_WIZARD: Texture2D = preload("res://assets/sprites/hero_wizard_sheet.png")
const SHEET_ASSASSIN: Texture2D = preload("res://assets/sprites/hero_assassin_sheet.png")
const SHEET_HUNTER: Texture2D = preload("res://assets/sprites/hero_hunter_sheet.png")

const ISO_RIGHT: Vector3 = Vector3(0.70710678, 0.0, -0.70710678)
const ISO_FORWARD: Vector3 = Vector3(-0.70710678, 0.0, -0.70710678)

@export var arena_half_extent: float = 34.0
@export var camera_rig_path: NodePath

@onready var visual_pivot: Node3D = $VisualPivot
@onready var sprite: Sprite3D = $VisualPivot/Sprite

var hero_class_id: String = "knight"
var stats: HeroStats = null
var current_hp: float = 150.0
var team_id: int = 0
var peer_id: int = 1
var player_name: String = "Hero"
var is_local_controlled: bool = true
var is_ai_controlled: bool = false
var _dead: bool = false

var _aim_dir: Vector3 = Vector3(0.0, 0.0, -1.0)
var _last_move_dir: Vector3 = Vector3(0.0, 0.0, -1.0)
var _attack_cd: float = 0.0
var _attack_anim_timer: float = 0.0
var _combo_step: int = 0
var _combo_reset_timer: float = 0.0

var _skill_cds: Array[float] = [0.0, 0.0, 0.0]
var _skill_max_cds: Array[float] = [4.2, 6.5, 10.5]

var _dash_cd: float = 0.0
var _dash_duration_cd: float = 0.95
var _dash_active_timer: float = 0.0
var _dash_dir: Vector3 = Vector3.ZERO
var _dash_speed_mult: float = 2.85
var _invuln_timer: float = 0.0
var _temp_armor_bonus: float = 0.0
var _temp_armor_timer: float = 0.0
var _lunge_vel: Vector3 = Vector3.ZERO
var _anim_time: float = 0.0
var _regen_accum: float = 0.0

var _interact_target: Node3D = null
var _hold_progress: float = 0.0
var _hold_duration: float = 0.62
var _hold_tick_accum: float = 0.0
var _prompt_visible: bool = false

var _camera_rig: IsoCamera = null
var _scale_tween: Tween = null
var is_fishing: bool = false
var _fishing_stand_pos: Vector3 = Vector3.ZERO

var _team_ring: MeshInstance3D = null
var _name_label: Label3D = null
var _remote_hp_bar: Node3D = null
var _remote_hp_fill: MeshInstance3D = null
var _net_target_pos: Vector3 = Vector3.ZERO
var _has_net_target: bool = false
var _net_aim_pt_override: Vector3 = Vector3.ZERO
var _has_net_aim_pt: bool = false
var _ai_think_t: float = 0.0
var _ai_target: Node3D = null
var _ai_base_pos: Vector3 = Vector3.ZERO
var _ai_enemy_base_pos: Vector3 = Vector3.ZERO
var _touch_move_vec: Vector2 = Vector2.ZERO
var _touch_attack_held: bool = false
var _touch_interact_held: bool = false
var _touch_interact_just_pressed: bool = false
var _touch_move_target: Vector3 = Vector3.ZERO
var _has_touch_move_target: bool = false


func _ready() -> void:
	add_to_group("heroes")
	if is_local_controlled and not is_in_group("hero"):
		add_to_group("hero")
	if not camera_rig_path.is_empty():
		_camera_rig = get_node_or_null(camera_rig_path) as IsoCamera

	EventBus.hero_stats_changed.connect(_on_hero_stats_changed)
	EventBus.hero_class_selected.connect(_on_hero_class_selected)
	apply_hero_class(GameManager.selected_hero_class)
	_sync_team_visuals()


func configure_pvp_hero(
	p_team_id: int,
	p_peer_id: int,
	p_name: String,
	p_class_id: String,
	p_local: bool,
	p_ai: bool,
	p_base_pos: Vector3 = Vector3.ZERO,
	p_enemy_base_pos: Vector3 = Vector3.ZERO
) -> void:
	team_id = 1 if p_team_id == 1 else 0
	peer_id = p_peer_id
	player_name = p_name if p_name != "" else ("Biru" if team_id == 0 else "Merah")
	is_local_controlled = p_local
	is_ai_controlled = p_ai
	_dead = false
	visible = true
	is_fishing = false
	_has_net_target = false
	_ai_base_pos = p_base_pos
	_ai_enemy_base_pos = p_enemy_base_pos
	if not is_in_group("heroes"):
		add_to_group("heroes")
	if is_local_controlled:
		if not is_in_group("hero"):
			add_to_group("hero")
	elif is_in_group("hero"):
		remove_from_group("hero")
	apply_hero_class(p_class_id)
	_sync_team_visuals()


func set_net_target_pose(pos: Vector3, aim: Vector3, hp_val: float, max_hp_val: float, dead_flag: bool) -> void:
	_net_target_pos = Vector3(pos.x, 0.0, pos.z)
	_has_net_target = true
	if aim.length_squared() > 0.001:
		_aim_dir = aim.normalized()
	_dead = dead_flag
	visible = not dead_flag
	if stats != null and max_hp_val > 1.0:
		stats.max_health = max_hp_val
	current_hp = hp_val
	if is_local_controlled and stats != null:
		EventBus.hero_hp_changed.emit(current_hp, stats.max_health)
	_refresh_remote_hp_bar()


func _sync_team_visuals() -> void:
	var show_pvp: bool = GameManager.is_pvp_mode()
	if _team_ring == null and is_inside_tree():
		var segs: int = 24
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i: int in range(segs):
			var a0: float = (TAU * float(i)) / float(segs)
			var a1: float = (TAU * float(i + 1)) / float(segs)
			var r_in: float = 0.44
			var r_out: float = 0.60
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
		var rmat := StandardMaterial3D.new()
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_team_ring = MeshInstance3D.new()
		_team_ring.mesh = st.commit()
		_team_ring.material_override = rmat
		_team_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_team_ring)

	if _team_ring != null:
		_team_ring.visible = show_pvp and not _dead
		var rmat: StandardMaterial3D = _team_ring.material_override as StandardMaterial3D
		if rmat != null:
			var c: Color = GameManager.get_team_color(team_id)
			c.a = 0.90
			rmat.albedo_color = c

	if show_pvp and not is_local_controlled and is_inside_tree():
		if _name_label == null:
			_name_label = Label3D.new()
			_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			_name_label.no_depth_test = true
			_name_label.font_size = 26
			_name_label.outline_size = 6
			_name_label.pixel_size = 0.011
			_name_label.position = Vector3(0.0, 2.38, 0.0)
			add_child(_name_label)
		_name_label.visible = not _dead
		_name_label.text = "%s (%s)" % [player_name, hero_class_id.capitalize()]
		_name_label.modulate = Color(0.55, 0.85, 1.0) if team_id == 0 else Color(1.0, 0.50, 0.45)

		if _remote_hp_bar == null:
			_remote_hp_bar = Node3D.new()
			_remote_hp_bar.position = Vector3(0.0, 2.08, 0.0)
			var bg := MeshInstance3D.new()
			var bgm := BoxMesh.new()
			bgm.size = Vector3(1.16, 0.13, 0.02)
			var bgmat := StandardMaterial3D.new()
			bgmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			bgmat.albedo_color = Color(0.08, 0.08, 0.10, 0.92)
			bgm.material = bgmat
			bg.mesh = bgm
			bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_remote_hp_bar.add_child(bg)

			_remote_hp_fill = MeshInstance3D.new()
			var fm := BoxMesh.new()
			fm.size = Vector3(1.10, 0.09, 0.03)
			var fmat := StandardMaterial3D.new()
			fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			fmat.albedo_color = GameManager.get_team_color(team_id)
			fm.material = fmat
			_remote_hp_fill.mesh = fm
			_remote_hp_fill.position.z = 0.01
			_remote_hp_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_remote_hp_bar.add_child(_remote_hp_fill)
			add_child(_remote_hp_bar)
	elif _name_label != null:
		_name_label.visible = false
	if _remote_hp_bar != null:
		_remote_hp_bar.visible = show_pvp and not is_local_controlled and not _dead
	if sprite != null:
		sprite.modulate = Color(1.0, 0.84, 0.82, 1.0) if (show_pvp and team_id == 1) else Color.WHITE
	_refresh_remote_hp_bar()


func _refresh_remote_hp_bar() -> void:
	if _remote_hp_bar == null or _remote_hp_fill == null or stats == null:
		return
	var ratio: float = clampf(current_hp / maxf(stats.max_health, 1.0), 0.0, 1.0)
	_remote_hp_fill.scale.x = maxf(0.02, ratio)
	_remote_hp_fill.position.x = -0.55 * (1.0 - ratio)


func _on_hero_class_selected(class_id: String) -> void:
	if not is_local_controlled:
		return
	apply_hero_class(class_id)


func apply_hero_class(class_id: String) -> void:
	var cdef: Dictionary = HeroClassCatalog.get_class_def(class_id)
	hero_class_id = str(cdef.get("id", "knight"))
	if sprite != null:
		match hero_class_id:
			"wizard":
				sprite.texture = SHEET_WIZARD
			"assassin":
				sprite.texture = SHEET_ASSASSIN
			"hunter":
				sprite.texture = SHEET_HUNTER
			_:
				sprite.texture = SHEET_KNIGHT

	stats = HeroClassCatalog.create_base_stats(hero_class_id)
	current_hp = stats.max_health
	_skill_cds = [0.0, 0.0, 0.0]
	var skills: Array = cdef.get("skills", []) as Array
	for i: int in range(mini(3, skills.size())):
		_skill_max_cds[i] = float((skills[i] as Dictionary).get("cd", 5.0))

	if is_local_controlled:
		EventBus.hero_stats_changed.emit(stats)
		EventBus.hero_hp_changed.emit(current_hp, stats.max_health)
		EventBus.hero_skills_configured.emit(hero_class_id, skills)
		EventBus.hero_skill_cooldown.emit("dash", 0.0, _dash_duration_cd)
		EventBus.hero_skill_cooldown.emit("skill_1", 0.0, _skill_max_cds[0])
		EventBus.hero_skill_cooldown.emit("skill_2", 0.0, _skill_max_cds[1])
		EventBus.hero_skill_cooldown.emit("skill_3", 0.0, _skill_max_cds[2])
		EventBus.hero_skill_cooldown.emit("cleave", 0.0, _skill_max_cds[0])
	_refresh_remote_hp_bar()


func _on_hero_stats_changed(new_stats: HeroStats) -> void:
	if not is_local_controlled:
		return
	if new_stats == null or new_stats == stats:
		return
	var old_max: float = maxf(stats.max_health, 1.0) if stats != null else new_stats.max_health
	var hp_ratio: float = clampf(current_hp / old_max, 0.0, 1.0)
	stats = new_stats
	current_hp = clampf(stats.max_health * hp_ratio, 1.0, stats.max_health)
	EventBus.hero_hp_changed.emit(current_hp, stats.max_health)


func _physics_process(delta: float) -> void:
	if _dead or GameManager.run_state != "playing":
		return
	_update_timers(delta)
	if is_fishing and is_local_controlled:
		velocity = Vector3.ZERO
		global_position = _fishing_stand_pos
		_update_sprite_anim(delta, Vector3.ZERO)
		_update_bonfire_regen(delta)
		if _prompt_visible:
			_prompt_visible = false
			EventBus.interact_prompt_updated.emit(false, "", "", 0, 0, 0, 0.0, false, Vector3.ZERO, "")
		return

	var move_vec: Vector3 = Vector3.ZERO
	if not is_local_controlled and is_ai_controlled:
		move_vec = _process_ai_hero(delta)
	elif not is_local_controlled:
		if _has_net_target:
			var diff_n: Vector3 = _net_target_pos - global_position
			diff_n.y = 0.0
			if diff_n.length() > 0.08:
				var next_p: Vector3 = global_position.lerp(_net_target_pos, clampf(delta * 16.0, 0.0, 1.0))
				move_vec = (next_p - global_position) / maxf(delta, 0.001)
				global_position = Vector3(next_p.x, 0.0, next_p.z)
				_last_move_dir = diff_n.normalized()
		if _remote_hp_bar != null and _remote_hp_bar.visible:
			var cam_r: Camera3D = get_viewport().get_camera_3d()
			if cam_r != null:
				_remote_hp_bar.global_basis = cam_r.global_basis
		_update_sprite_anim(delta, move_vec)
		_update_bonfire_regen(delta)
		return
	else:
		_update_aim()
		_handle_actions()
		_update_interaction(delta)

		if _dash_active_timer > 0.0:
			move_vec = _dash_dir * (stats.move_speed * _dash_speed_mult)
		else:
			var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
			var mag: float = 1.0
			if input_dir.length_squared() > 0.01:
				_has_touch_move_target = false
			elif _touch_move_vec.length_squared() > 0.01:
				input_dir = _touch_move_vec
				mag = clampf(_touch_move_vec.length(), 0.0, 1.0)
				_has_touch_move_target = false
				if _camera_rig != null:
					_camera_rig.decay_pan_toward_hero(delta)
			var world_dir: Vector3 = Vector3.ZERO
			if input_dir.length_squared() > 0.001:
				world_dir = ((ISO_RIGHT * input_dir.x) + (ISO_FORWARD * -input_dir.y)).normalized()
			elif _has_touch_move_target:
				var to_tgt: Vector3 = _touch_move_target - global_position
				to_tgt.y = 0.0
				if to_tgt.length() <= 0.45:
					_has_touch_move_target = false
				else:
					world_dir = to_tgt.normalized()
					mag = 1.0
			if world_dir.length_squared() > 0.001:
				_last_move_dir = world_dir
				move_vec = world_dir * (stats.move_speed * mag)

	_lunge_vel = _lunge_vel.move_toward(Vector3.ZERO, 28.0 * delta)
	velocity = Vector3(move_vec.x + _lunge_vel.x, 0.0, move_vec.z + _lunge_vel.z)
	move_and_slide()

	global_position.x = clampf(global_position.x, -arena_half_extent, arena_half_extent)
	global_position.z = clampf(global_position.z, -arena_half_extent, arena_half_extent)
	global_position.y = 0.0

	if _remote_hp_bar != null and _remote_hp_bar.visible:
		var cam_l: Camera3D = get_viewport().get_camera_3d()
		if cam_l != null:
			_remote_hp_bar.global_basis = cam_l.global_basis
	_update_sprite_anim(delta, move_vec)
	_update_bonfire_regen(delta)


func _process_ai_hero(delta: float) -> Vector3:
	_ai_think_t -= delta
	if _ai_think_t <= 0.0 or _ai_target == null or not is_instance_valid(_ai_target) or _ai_target.get("_dead") == true:
		_ai_think_t = 0.45
		_ai_target = _find_nearest_hostile_ai(18.0)
	var desired: Vector3 = Vector3.ZERO
	var pref_range: float = 8.5 if hero_class_id in ["wizard", "hunter"] else 2.25
	if _ai_target != null and is_instance_valid(_ai_target):
		var diff: Vector3 = _ai_target.global_position - global_position
		diff.y = 0.0
		var d: float = diff.length()
		if d > 0.05:
			_aim_dir = diff.normalized()
			_last_move_dir = _aim_dir
		if d <= pref_range + (0.65 if _ai_target is BuildPlot else 0.0):
			if _skill_cds[0] <= 0.0 and not (_ai_target is VillagerHarvester):
				cast_skill(0)
			elif _attack_cd <= 0.0:
				_perform_basic_attack()
		else:
			desired = _aim_dir * (stats.move_speed * 0.88)
	else:
		var rally_pt: Vector3 = _ai_base_pos + Vector3(0.0, 0.0, 2.8)
		var to_r: Vector3 = rally_pt - global_position
		to_r.y = 0.0
		if to_r.length() > 2.4:
			_aim_dir = to_r.normalized()
			_last_move_dir = _aim_dir
			desired = _aim_dir * (stats.move_speed * 0.72)
	return desired


func _find_nearest_hostile_ai(max_r: float) -> Node3D:
	var best_u: Node3D = null
	var best_u_d2: float = max_r * max_r
	var best_b: Node3D = null
	var best_b_d2: float = max_r * max_r
	for n: Node3D in GameManager.get_hostile_targets_for(team_id, true):
		var d2: float = global_position.distance_squared_to(n.global_position)
		if n is BuildPlot:
			if d2 < best_b_d2:
				best_b_d2 = d2
				best_b = n
		else:
			if d2 < best_u_d2:
				best_u_d2 = d2
				best_u = n
	return best_u if best_u != null else best_b


func _update_timers(delta: float) -> void:
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_attack_anim_timer = maxf(0.0, _attack_anim_timer - delta)
	_combo_reset_timer = maxf(0.0, _combo_reset_timer - delta)
	if _combo_reset_timer <= 0.0:
		_combo_step = 0

	var slot_ids: Array[String] = ["skill_1", "skill_2", "skill_3"]
	for i: int in range(3):
		if _skill_cds[i] > 0.0:
			_skill_cds[i] = maxf(0.0, _skill_cds[i] - delta)
			if is_local_controlled:
				EventBus.hero_skill_cooldown.emit(slot_ids[i], _skill_cds[i], _skill_max_cds[i])
				if i == 0:
					EventBus.hero_skill_cooldown.emit("cleave", _skill_cds[0], _skill_max_cds[0])

	if _dash_cd > 0.0:
		_dash_cd = maxf(0.0, _dash_cd - delta)
		if is_local_controlled:
			EventBus.hero_skill_cooldown.emit("dash", _dash_cd, _dash_duration_cd * GameManager.dash_cd_multiplier)

	_dash_active_timer = maxf(0.0, _dash_active_timer - delta)
	_invuln_timer = maxf(0.0, _invuln_timer - delta)
	if _temp_armor_timer > 0.0:
		_temp_armor_timer -= delta
		if _temp_armor_timer <= 0.0:
			_temp_armor_bonus = 0.0


func _update_aim() -> void:
	if GraphicsManager.is_touch_ui_active() and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_aim_dir = _last_move_dir
		if _camera_rig != null:
			_camera_rig.set_aim_lookahead(_aim_dir * 0.45)
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		_aim_dir = _last_move_dir
		return
	var mouse_pos: Vector2 = get_viewport().get_mouse_position()
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	if mouse_pos.x <= 0.0 or mouse_pos.y <= 0.0 or mouse_pos.x >= vp_size.x or mouse_pos.y >= vp_size.y:
		_aim_dir = _last_move_dir
		return

	var origin: Vector3 = cam.project_ray_origin(mouse_pos)
	var ray_dir: Vector3 = cam.project_ray_normal(mouse_pos)
	var hit_plane := Plane(Vector3.UP, global_position.y + 0.65)
	var hit: Variant = hit_plane.intersects_ray(origin, ray_dir)
	if hit is Vector3:
		var delta_pos: Vector3 = (hit as Vector3) - global_position
		delta_pos.y = 0.0
		if delta_pos.length_squared() > 0.04:
			_aim_dir = delta_pos.normalized()
	if _camera_rig != null:
		_camera_rig.set_aim_lookahead(_aim_dir * 0.9)


func _get_aim_point(max_range: float, default_dist: float = 4.5) -> Vector3:
	if _has_net_aim_pt:
		return _net_aim_pt_override
	if not is_local_controlled:
		if _ai_target != null and is_instance_valid(_ai_target):
			return _ai_target.global_position
		var dir_ai: Vector3 = _aim_dir.normalized() if _aim_dir.length_squared() > 0.01 else Vector3.FORWARD
		return global_position + dir_ai * minf(default_dist, max_range)
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null:
		var mouse_pos: Vector2 = get_viewport().get_mouse_position()
		var vp_size: Vector2 = get_viewport().get_visible_rect().size
		if mouse_pos.x > 0.0 and mouse_pos.y > 0.0 and mouse_pos.x < vp_size.x and mouse_pos.y < vp_size.y:
			var origin: Vector3 = cam.project_ray_origin(mouse_pos)
			var ray_dir: Vector3 = cam.project_ray_normal(mouse_pos)
			var ground := Plane(Vector3.UP, 0.0)
			var hit: Variant = ground.intersects_ray(origin, ray_dir)
			if hit is Vector3:
				var delta_v: Vector3 = (hit as Vector3) - global_position
				delta_v.y = 0.0
				var dist: float = clampf(delta_v.length(), 1.2, max_range)
				var dir: Vector3 = delta_v.normalized() if delta_v.length_squared() > 0.01 else _aim_dir
				return global_position + dir * dist
	var dir_fb: Vector3 = _aim_dir.normalized() if _aim_dir.length_squared() > 0.01 else Vector3.FORWARD
	return global_position + dir_fb * minf(default_dist, max_range)


func _handle_actions() -> void:
	if Input.is_action_just_pressed("dash") and _dash_cd <= 0.0:
		_perform_dash()
	elif GameManager.build_mode_active:
		return
	elif Input.is_action_just_pressed("skill_1") and _skill_cds[0] <= 0.0:
		cast_skill(0)
	elif Input.is_action_just_pressed("skill_2") and _skill_cds[1] <= 0.0:
		cast_skill(1)
	elif Input.is_action_just_pressed("skill_3") and _skill_cds[2] <= 0.0:
		cast_skill(2)
	else:
		var rts: Node = get_tree().get_first_node_in_group("rts_commands")
		var key_attack: bool = Input.is_key_pressed(KEY_J)
		if key_attack and _attack_cd <= 0.0:
			_perform_basic_attack()
		elif _touch_attack_held and _attack_cd <= 0.0:
			aim_toward_nearest_enemy_or_facing()
			_perform_basic_attack()
		elif rts == null and Input.is_action_pressed("attack") and _attack_cd <= 0.0:
			_perform_basic_attack()


func set_touch_move_vector(vec: Vector2) -> void:
	_touch_move_vec = vec.limit_length(1.0)
	if _touch_move_vec.length_squared() > 0.0025:
		_has_touch_move_target = false


func set_touch_attack_held(held: bool) -> void:
	_touch_attack_held = held


func set_touch_interact_held(held: bool) -> void:
	if held and not _touch_interact_held:
		_touch_interact_just_pressed = true
	_touch_interact_held = held


func set_touch_move_target(world_pos: Vector3) -> void:
	_touch_move_target = Vector3(world_pos.x, 0.0, world_pos.z)
	_has_touch_move_target = true


func clear_touch_move_target() -> void:
	_has_touch_move_target = false


func trigger_touch_dash() -> void:
	if not is_fishing and not _dead and GameManager.run_state == "playing" and _dash_cd <= 0.0:
		_perform_dash()


func trigger_touch_skill(slot_idx: int) -> bool:
	if is_fishing or _dead or GameManager.run_state != "playing":
		return false
	aim_toward_nearest_enemy_or_facing()
	return cast_skill(slot_idx)


func start_fishing_stance(stand_pos: Vector3, look_pos: Vector3) -> void:
	is_fishing = true
	_fishing_stand_pos = stand_pos
	global_position = stand_pos
	var d: Vector3 = look_pos - stand_pos
	d.y = 0.0
	if d.length_squared() > 0.001:
		_aim_dir = d.normalized()
		_last_move_dir = _aim_dir


func end_fishing_stance() -> void:
	if not is_fishing:
		return
	is_fishing = false
	global_position.y = 0.0


func trigger_basic_attack_from_rts() -> void:
	if is_fishing or GameManager.run_state != "playing" or GameManager.build_mode_active:
		return
	_update_aim()
	if _attack_cd <= 0.0:
		_perform_basic_attack()


func cast_skill(slot_idx: int) -> bool:
	if is_fishing or _dead or slot_idx < 0 or slot_idx > 2:
		return false
	if (not GameManager.dev_no_cooldown and _skill_cds[slot_idx] > 0.0) or GameManager.run_state != "playing":
		return false

	_skill_cds[slot_idx] = 0.05 if GameManager.dev_no_cooldown else _skill_max_cds[slot_idx]
	var slot_ids: Array[String] = ["skill_1", "skill_2", "skill_3"]
	if is_local_controlled:
		EventBus.hero_skill_cooldown.emit(slot_ids[slot_idx], _skill_cds[slot_idx], _skill_max_cds[slot_idx])
		if NetworkManager.net_mode == "lan_guest":
			var pt: Vector3 = _get_aim_point(10.5, 4.5)
			NetworkManager.send_command({
				"t": "hero_skill",
				"slot": slot_idx,
				"aim_x": _aim_dir.x,
				"aim_z": _aim_dir.z,
				"pt_x": pt.x,
				"pt_z": pt.z,
			})
	_attack_anim_timer = 0.28

	match hero_class_id:
		"wizard":
			match slot_idx:
				0: _cast_wizard_fireball()
				1: _cast_wizard_frost_nova()
				2: _cast_wizard_meteor_storm()
		"assassin":
			match slot_idx:
				0: _cast_assassin_sonic_blow()
				1: _cast_assassin_venom_mist()
				2: _cast_assassin_shadow_cross()
		"hunter":
			match slot_idx:
				0: _cast_hunter_fan_of_arrows()
				1: _cast_hunter_blast_trap()
				2: _cast_hunter_arrow_shower()
		_:
			match slot_idx:
				0: _cast_knight_magnum_break()
				1: _cast_knight_shield_charge()
				2: _cast_knight_bowling_bash()
	return true


func trigger_basic_attack_preview() -> void:
	if GameManager.run_state != "playing":
		return
	_attack_cd = 0.0
	_perform_basic_attack()


func reset_all_cooldowns() -> void:
	_attack_cd = 0.0
	_dash_cd = 0.0
	_skill_cds = [0.0, 0.0, 0.0]
	EventBus.hero_skill_cooldown.emit("dash", 0.0, _dash_duration_cd)
	var slot_ids: Array[String] = ["skill_1", "skill_2", "skill_3"]
	for i: int in range(3):
		EventBus.hero_skill_cooldown.emit(slot_ids[i], 0.0, _skill_max_cds[i])
	EventBus.hero_skill_cooldown.emit("cleave", 0.0, _skill_max_cds[0])


func aim_toward_nearest_enemy_or_facing() -> void:
	var best_sq: float = 256.0
	var best_dir: Vector3 = _last_move_dir if _last_move_dir.length_squared() > 0.01 else Vector3(1.0, 0.0, 0.0)
	if get_tree() != null:
		for enemy: Node3D in GameManager.get_hostile_targets_for(team_id, true):
			var delta_v: Vector3 = enemy.global_position - global_position
			delta_v.y = 0.0
			var d_sq: float = delta_v.length_squared()
			if d_sq > 0.04 and d_sq < best_sq:
				best_sq = d_sq
				best_dir = delta_v.normalized()
	_aim_dir = best_dir.normalized()


func _perform_basic_attack() -> void:
	if is_local_controlled and NetworkManager.net_mode == "lan_guest":
		NetworkManager.send_command({
			"t": "hero_attack",
			"aim_x": _aim_dir.x,
			"aim_z": _aim_dir.z,
		})
	match hero_class_id:
		"wizard":
			_perform_ranged_basic(Color(0.38, 0.92, 1.0), 23.0, 1.05, 1.0)
			AudioManager.play_sfx("sfx_arrow", -4.5, 0.14)
		"hunter":
			_perform_ranged_basic(Color(1.0, 0.86, 0.36), 27.0, 0.95, 1.0)
			AudioManager.play_sfx("sfx_arrow", -4.0, 0.09)
		"assassin":
			_perform_assassin_twin_slash()
		_:
			_perform_melee_slash(false)


func _perform_ranged_basic(color: Color, speed: float, proj_scale: float, dmg_mult: float) -> void:
	var interval: float = 0.44 / maxf(stats.attack_speed, 0.25)
	_attack_cd = interval
	_attack_anim_timer = 0.22
	_pop_visual_scale(Vector3(1.10, 0.92, 1.0))

	var dir: Vector3 = _aim_dir
	var is_crit: bool = randf() < stats.crit_chance
	var dmg: float = stats.attack_damage * dmg_mult * (stats.crit_damage if is_crit else 1.0)
	_spawn_hero_projectile(dir, speed, dmg, color, 0.0, 0, 0.0, true, proj_scale, is_crit)
	_spawn_sparks(global_position + dir * 0.7 + Vector3(0.0, 0.85, 0.0), color, 4)


func _spawn_hero_projectile(
	dir: Vector3,
	speed: float,
	p_dmg: float,
	col: Color,
	burn: float = 0.0,
	pierce: int = 0,
	aoe_rad: float = 0.0,
	hit_res: bool = true,
	p_scale: float = 1.0,
	f_crit: bool = false,
	slow_pct: float = 0.0,
	slow_dur: float = 0.0,
	origin_offset: Vector3 = Vector3.ZERO
) -> GameProjectile:
	var fx_parent: Node = _get_effects_parent()
	if fx_parent == null:
		return null
	var proj: GameProjectile = PROJECTILE_SCENE.instantiate() as GameProjectile
	fx_parent.add_child(proj)
	var d_norm: Vector3 = dir.normalized() if dir.length_squared() > 0.001 else Vector3.FORWARD
	proj.global_position = global_position + Vector3(0.0, 0.88, 0.0) + d_norm * 0.65 + origin_offset
	proj.setup(d_norm, speed, p_dmg, true, col, burn, team_id, self)
	proj.configure_special(pierce, aoe_rad, hit_res, p_scale, f_crit, slow_pct, slow_dur)
	return proj


func _perform_melee_slash(is_dagger: bool) -> void:
	var is_finisher: bool = (_combo_step == 2)
	var interval: float = (0.36 if is_dagger else 0.46) / maxf(stats.attack_speed, 0.25)
	_attack_cd = interval * (1.12 if is_finisher else 1.0)
	_attack_anim_timer = 0.22 if is_dagger else 0.24
	_combo_reset_timer = interval * 2.3

	var flip: bool = (_combo_step % 2 == 1)
	_combo_step = (_combo_step + 1) % 3

	var dir: Vector3 = _aim_dir
	_lunge_vel = dir * ((6.5 if is_finisher else 4.6) if is_dagger else (5.8 if is_finisher else 3.8))
	_pop_visual_scale(Vector3(1.14, 0.92, 1.0))
	AudioManager.play_sfx("sfx_slash", -4.5, 0.14)

	var radius: float = (2.75 if is_finisher else 2.40) if is_dagger else (3.25 if is_finisher else 2.75)
	var arc_rad: float = deg_to_rad((150.0 if is_finisher else 125.0) if is_dagger else (175.0 if is_finisher else 148.0))
	var core_col: Color = Color(0.92, 0.82, 1.0) if is_dagger else (Color(1.0, 0.92, 0.62) if is_finisher else Color(1.0, 0.97, 0.90))
	var edge_col: Color = Color(0.66, 0.34, 1.0) if is_dagger else (Color(1.0, 0.44, 0.12) if is_finisher else Color(1.0, 0.65, 0.22))
	_spawn_slash_vfx(dir, core_col, edge_col, radius, arc_rad, flip, 0.14 if is_dagger else 0.17)

	var hits: int = _deal_cone_damage(
		dir,
		radius,
		cos(arc_rad * 0.55),
		stats.attack_damage * (1.35 if is_finisher else 1.0)
	)
	if hits > 0:
		EventBus.camera_trauma_requested.emit(0.28 if is_finisher else 0.16)
		EventBus.hit_stop_requested.emit(0.044 if is_finisher else 0.028, 0.08)


func _perform_assassin_twin_slash() -> void:
	var is_finisher: bool = (_combo_step == 2)
	var interval: float = 0.30 / maxf(stats.attack_speed, 0.25)
	_attack_cd = interval * (1.08 if is_finisher else 1.0)
	_attack_anim_timer = 0.28
	_combo_reset_timer = interval * 2.5
	_combo_step = (_combo_step + 1) % 3

	var dir: Vector3 = _aim_dir
	_lunge_vel = dir * (7.2 if is_finisher else 5.2)
	_pop_visual_scale(Vector3(1.16, 0.90, 1.0))
	AudioManager.play_sfx("sfx_slash", -4.5, 0.14)

	# Hit 1: Right Dagger swift slash
	var rad_r: float = 2.85 if is_finisher else 2.55
	var arc_r: float = deg_to_rad(148.0 if is_finisher else 132.0)
	_spawn_slash_vfx(dir, Color(0.95, 0.85, 1.0), Color(0.68, 0.30, 1.0), rad_r, arc_r, false, 0.13)
	var hits_r: int = _deal_cone_damage(dir, rad_r, cos(arc_r * 0.56), stats.attack_damage * (0.72 if is_finisher else 0.58))
	if hits_r > 0:
		EventBus.camera_trauma_requested.emit(0.14)

	# Hit 2: Left Dagger rapid reverse strike (or simultaneous X-Cross finisher)
	if is_finisher:
		_spawn_slash_vfx(dir, Color(0.66, 1.0, 0.82), Color(0.24, 0.88, 0.52), 2.95, deg_to_rad(156.0), true, 0.16)
		_spawn_sparks(global_position + dir * 1.4 + Vector3(0.0, 0.85, 0.0), Color(0.75, 0.42, 1.0), 8)
		var hits_x: int = _deal_cone_damage(dir, 2.95, cos(deg_to_rad(156.0) * 0.56), stats.attack_damage * 0.82)
		if hits_r + hits_x > 0:
			EventBus.camera_trauma_requested.emit(0.28)
			EventBus.hit_stop_requested.emit(0.040, 0.08)
		return

	await get_tree().create_timer(0.085).timeout
	if not is_inside_tree() or GameManager.run_state != "playing" or hero_class_id != "assassin":
		return
	var dir_l: Vector3 = _aim_dir
	_pop_visual_scale(Vector3(1.10, 0.93, 1.0))
	AudioManager.play_sfx("sfx_slash", -5.2, 0.22)
	_spawn_slash_vfx(dir_l, Color(0.70, 1.0, 0.86), Color(0.26, 0.86, 0.54), 2.60, deg_to_rad(138.0), true, 0.13)
	var hits_l: int = _deal_cone_damage(dir_l, 2.60, cos(deg_to_rad(138.0) * 0.56), stats.attack_damage * 0.58)
	if hits_l > 0:
		EventBus.camera_trauma_requested.emit(0.16)
		EventBus.hit_stop_requested.emit(0.024, 0.10)


# --- KNIGHT 3 SKILLS ---
func _cast_knight_magnum_break() -> void:
	var dir: Vector3 = _aim_dir
	_pop_visual_scale(Vector3(1.28, 0.78, 1.0))
	_spawn_slash_vfx(dir, Color(1.0, 0.95, 0.62), Color(1.0, 0.38, 0.10), 4.1, TAU, false, 0.28)
	SkillVFXFactory.spawn_shockwave_ring(_get_effects_parent(), global_position, Color(1.0, 0.52, 0.14), 0.5, 4.3, 0.34)
	_spawn_sparks(global_position + Vector3(0.0, 0.7, 0.0), Color(1.0, 0.58, 0.18), 20)
	AudioManager.play_sfx("sfx_fireball", -3.0, 0.06)
	var hits: int = _deal_cone_damage(dir, 4.2, -1.0, stats.attack_damage * 1.65, false, 12.0, 3.0)
	EventBus.camera_trauma_requested.emit(0.38 if hits > 0 else 0.22)
	if hits > 0:
		EventBus.hit_stop_requested.emit(0.055, 0.07)


func _cast_knight_shield_charge() -> void:
	var dir: Vector3 = _aim_dir.normalized() if _aim_dir.length_squared() > 0.01 else _last_move_dir
	_dash_dir = dir
	_dash_speed_mult = 3.25
	_dash_active_timer = 0.24
	_invuln_timer = 0.34
	_temp_armor_bonus = 20.0
	_temp_armor_timer = 3.5
	SkillVFXFactory.spawn_shield_aura(self, 3.5)
	SkillVFXFactory.spawn_shockwave_ring(_get_effects_parent(), global_position, Color(0.45, 0.80, 1.0), 0.35, 3.2, 0.28)
	AudioManager.play_sfx("sfx_shield_bash", -2.5, 0.08)
	_pop_visual_scale(Vector3(1.22, 0.82, 1.0))
	var hits: int = _deal_cone_damage(dir, 3.6, 0.25, stats.attack_damage * 1.45, false)
	EventBus.camera_trauma_requested.emit(0.32 if hits > 0 else 0.16)


func _cast_knight_bowling_bash() -> void:
	var dir: Vector3 = _aim_dir
	AudioManager.play_sfx("sfx_cleave", -2.0, 0.04)
	if visual_pivot != null:
		var tw: Tween = create_tween()
		tw.tween_property(visual_pivot, "position:y", 0.85, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(visual_pivot, "position:y", 0.0, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void:
			if not is_inside_tree():
				return
			_pop_visual_scale(Vector3(1.34, 0.72, 1.0))
			_spawn_slash_vfx(dir, Color(1.0, 0.98, 0.75), Color(1.0, 0.68, 0.16), 4.35, deg_to_rad(190.0), false, 0.24)
			_spawn_slash_vfx(-dir, Color(1.0, 0.98, 0.75), Color(1.0, 0.68, 0.16), 4.35, deg_to_rad(190.0), true, 0.24)
			SkillVFXFactory.spawn_shockwave_ring(_get_effects_parent(), global_position, Color(1.0, 0.84, 0.28), 0.5, 4.6, 0.38)
			_spawn_sparks(global_position + Vector3(0.0, 0.6, 0.0), Color(1.0, 0.84, 0.30), 26)
			AudioManager.play_sfx("sfx_boss_slam", -4.0, 0.06)
			var hits: int = _deal_cone_damage(dir, 4.45, -1.0, stats.attack_damage * 2.45, true)
			EventBus.camera_trauma_requested.emit(0.52)
			if hits > 0:
				EventBus.hit_stop_requested.emit(0.072, 0.05)
		)
	else:
		_deal_cone_damage(dir, 4.45, -1.0, stats.attack_damage * 2.45, true)


# --- WIZARD 3 SKILLS ---
func _cast_wizard_fireball() -> void:
	var dir: Vector3 = _aim_dir
	_pop_visual_scale(Vector3(1.18, 0.88, 1.0))
	AudioManager.play_sfx("sfx_fireball", -3.0, 0.08)
	_spawn_hero_projectile(dir, 17.5, stats.attack_damage * 1.75, Color(1.0, 0.45, 0.14), 14.0, 0, 3.6, true, 1.9, false)


func _cast_wizard_frost_nova() -> void:
	var target: Vector3 = _get_aim_point(5.5, 0.0)
	if _get_aim_point(5.5, 0.0).distance_to(global_position) < 2.2:
		target = global_position
	_pop_visual_scale(Vector3(1.20, 0.86, 1.0))
	AudioManager.play_sfx("sfx_frost_nova", -2.5, 0.06)
	SkillVFXFactory.spawn_frost_nova(_get_effects_parent(), target, 4.4)
	_apply_aoe_from_hero(target, 4.5, stats.attack_damage * 1.45, false, 0.55, 3.2, Color(0.55, 0.90, 1.25))
	EventBus.camera_trauma_requested.emit(0.24)


func _cast_wizard_meteor_storm() -> void:
	var center: Vector3 = _get_aim_point(10.0, 5.5)
	_pop_visual_scale(Vector3(1.22, 0.84, 1.0))
	var offsets: Array[Vector3] = [
		Vector3.ZERO,
		Vector3(2.1, 0.0, 1.2),
		Vector3(-2.0, 0.0, 1.5),
		Vector3(0.4, 0.0, -2.2),
	]
	for i: int in range(offsets.size()):
		if not is_inside_tree():
			return
		var drop_pos: Vector3 = center + offsets[i]
		SkillVFXFactory.spawn_meteor_strike(_get_effects_parent(), drop_pos, stats.attack_damage * 1.45, 14.0, 3.2, team_id)
		if i < offsets.size() - 1:
			await get_tree().create_timer(0.22, false).timeout
			if not is_inside_tree() or GameManager.run_state != "playing":
				return


# --- ASSASSIN 3 SKILLS ---
func _cast_assassin_sonic_blow() -> void:
	var dir: Vector3 = _aim_dir.normalized() if _aim_dir.length_squared() > 0.01 else _last_move_dir
	_lunge_vel = dir * 9.5
	AudioManager.play_sfx("sfx_shadow_dash", -3.5, 0.10)
	SkillVFXFactory.spawn_afterimage(_get_effects_parent(), sprite.texture if sprite != null else null, sprite.frame if sprite != null else 8, sprite.flip_h if sprite != null else false, sprite.pixel_size if sprite != null else 0.036, global_position)

	for i: int in range(5):
		if not is_inside_tree() or GameManager.run_state != "playing":
			return
		var flip: bool = (i % 2 == 1)
		_spawn_slash_vfx(dir, Color(0.92, 0.78, 1.0), Color(0.62, 0.28, 1.0), 3.3, deg_to_rad(135.0), flip, 0.14)
		_deal_cone_damage(dir, 3.35, 0.15, stats.attack_damage * 0.52, (i == 4))
		AudioManager.play_sfx("sfx_slash", -5.5, 0.18)
		if i < 4:
			await get_tree().create_timer(0.065, false).timeout


func _cast_assassin_venom_mist() -> void:
	var drop_pos: Vector3 = _get_aim_point(8.5, 4.5)
	_pop_visual_scale(Vector3(1.15, 0.88, 1.0))
	AudioManager.play_sfx("sfx_poison", -3.0, 0.08)
	var fx_parent: Node = _get_effects_parent()
	if fx_parent == null:
		return
	var hazard := SkillHazard.new()
	hazard.setup_venom_mist(3.8, 4.2, maxf(6.0, stats.attack_damage * 0.45), team_id, self)
	fx_parent.add_child(hazard)
	hazard.global_position = drop_pos
	SkillVFXFactory.spawn_shockwave_ring(fx_parent, drop_pos, Color(0.36, 0.94, 0.44), 0.3, 3.8, 0.32)
	_spawn_sparks(drop_pos + Vector3(0.0, 0.4, 0.0), Color(0.40, 0.96, 0.48), 16)


func _cast_assassin_shadow_cross() -> void:
	var dir: Vector3 = _aim_dir.normalized() if _aim_dir.length_squared() > 0.01 else _last_move_dir
	var fx_parent: Node = _get_effects_parent()
	AudioManager.play_sfx("sfx_shadow_dash", -2.5, 0.06)
	_invuln_timer = 0.42
	if sprite != null:
		sprite.modulate = Color(0.70, 0.45, 1.0, 0.55)
		for step_i: int in range(3):
			var p: Vector3 = global_position + dir * (float(step_i) * 1.4)
			SkillVFXFactory.spawn_afterimage(fx_parent, sprite.texture, 8, sprite.flip_h, sprite.pixel_size, p)

	var dest: Vector3 = global_position + dir * 4.8
	dest.x = clampf(dest.x, -arena_half_extent, arena_half_extent)
	dest.z = clampf(dest.z, -arena_half_extent, arena_half_extent)
	global_position = Vector3(dest.x, 0.0, dest.z)

	await get_tree().create_timer(0.10, false).timeout
	if not is_inside_tree():
		return
	if sprite != null:
		sprite.modulate = Color.WHITE
	SkillVFXFactory.spawn_shadow_cross(fx_parent, global_position, 4.2)
	AudioManager.play_sfx("sfx_crit", -2.5, 0.06)
	var hits: int = _deal_cone_damage(dir, 4.3, -1.0, stats.attack_damage * 2.40, true)
	EventBus.camera_trauma_requested.emit(0.45)
	if hits > 0:
		EventBus.hit_stop_requested.emit(0.065, 0.06)


# --- HUNTER 3 SKILLS ---
func _cast_hunter_fan_of_arrows() -> void:
	var base_dir: Vector3 = _aim_dir.normalized() if _aim_dir.length_squared() > 0.01 else _last_move_dir
	_pop_visual_scale(Vector3(1.16, 0.90, 1.0))
	AudioManager.play_sfx("sfx_arrow", -3.0, 0.06)
	var angles: Array[float] = [-22.0, -11.0, 0.0, 11.0, 22.0]
	for ang_deg: float in angles:
		var spread_dir: Vector3 = base_dir.rotated(Vector3.UP, deg_to_rad(ang_deg))
		_spawn_hero_projectile(spread_dir, 26.0, stats.attack_damage * 0.85, Color(1.0, 0.86, 0.34), 0.0, 2, 0.0, true, 1.15, false)


func _cast_hunter_blast_trap() -> void:
	var drop_pos: Vector3 = _get_aim_point(8.0, 3.8)
	_pop_visual_scale(Vector3(1.12, 0.92, 1.0))
	AudioManager.play_sfx("sfx_build_tick", -3.5, 0.10)
	var fx_parent: Node = _get_effects_parent()
	if fx_parent == null:
		return
	var trap := SkillHazard.new()
	trap.setup_blast_trap(3.5, stats.attack_damage * 1.90, team_id, self)
	fx_parent.add_child(trap)
	trap.global_position = drop_pos
	_spawn_sparks(drop_pos + Vector3(0.0, 0.25, 0.0), Color(1.0, 0.72, 0.24), 10)


func _cast_hunter_arrow_shower() -> void:
	var target_pos: Vector3 = _get_aim_point(10.5, 5.5)
	_pop_visual_scale(Vector3(1.20, 0.86, 1.0))
	AudioManager.play_sfx("sfx_arrow", -3.5, 0.05)
	SkillVFXFactory.spawn_arrow_shower_and_falcon(
		_get_effects_parent(),
		target_pos,
		stats.attack_damage * 0.75,
		stats.attack_damage * 2.15,
		4.2,
		team_id
	)


func _apply_aoe_from_hero(
	center: Vector3,
	radius: float,
	dmg: float,
	force_crit: bool,
	slow_pct: float = 0.0,
	slow_dur: float = 0.0,
	slow_tint: Color = Color(0.65, 0.88, 1.15)
) -> int:
	var hit_count: int = 0
	var r2: float = radius * radius
	for enemy: Node3D in GameManager.get_hostile_targets_for(team_id, true):
		var diff: Vector3 = enemy.global_position - center
		diff.y = 0.0
		if diff.length_squared() <= r2:
			var is_crit: bool = force_crit or (randf() < stats.crit_chance)
			var final_dmg: float = dmg * (stats.crit_damage if is_crit else 1.0)
			var push: Vector3 = diff.normalized() if diff.length_squared() > 0.01 else _aim_dir
			GameManager.apply_combat_damage(enemy, final_dmg, self, push, is_crit)
			if slow_pct > 0.0 and enemy.has_method("apply_slow"):
				enemy.call("apply_slow", slow_pct, slow_dur, slow_tint)
			EventBus.damage_dealt.emit(enemy.global_position + Vector3(0.0, 1.55, 0.0), int(round(final_dmg)), is_crit, false)
			hit_count += 1
	return hit_count


func _get_effects_parent() -> Node:
	var fx_parent: Node = get_tree().get_first_node_in_group("effects")
	if fx_parent == null:
		fx_parent = get_parent()
	return fx_parent


func _update_interaction(delta: float) -> void:
	var nearest: Node3D = _find_nearest_interactable()
	if nearest != _interact_target:
		if _interact_target != null and is_instance_valid(_interact_target) and _interact_target.has_method("set_highlighted"):
			_interact_target.call("set_highlighted", false)
		_interact_target = nearest
		_hold_progress = 0.0
		_hold_tick_accum = 0.0
		if _interact_target != null and _interact_target.has_method("set_highlighted"):
			_interact_target.call("set_highlighted", true)

	if _interact_target == null:
		_touch_interact_just_pressed = false
		if _prompt_visible:
			_prompt_visible = false
			EventBus.interact_prompt_updated.emit(false, "", "", 0, 0, 0, 0.0, false, Vector3.ZERO, "")
		return

	var info: Dictionary = _interact_target.call("get_interact_info") as Dictionary
	var can_afford: bool = bool(info.get("can_afford", false))
	var cost: int = int(info.get("cost", 0))
	var cost_text: String = str(info.get("cost_text", ("%d g" % cost) if cost > 0 else ""))
	var is_constructing: bool = bool(info.get("is_constructing", false))
	var interact_just: bool = Input.is_action_just_pressed("interact") or _touch_interact_just_pressed
	var interact_down: bool = Input.is_action_pressed("interact") or _touch_interact_held
	_touch_interact_just_pressed = false

	if is_constructing:
		_hold_progress = clampf(float(info.get("construction_progress", 0.0)), 0.0, 1.0)
		_hold_tick_accum = 0.0
	elif _interact_target.is_in_group("fishing_piers"):
		_hold_progress = 0.0
		_hold_tick_accum = 0.0
		if interact_just:
			_interact_target.call("complete_interact")
	elif interact_down:
		if not can_afford:
			if interact_just:
				var need_str: String = cost_text if cost_text != "" else ("%d gold" % cost)
				EventBus.status_banner_requested.emit("Need %s!" % need_str, Color(1.0, 0.45, 0.35))
			_hold_progress = 0.0
		else:
			_hold_progress = minf(1.0, _hold_progress + delta / _hold_duration)
			_hold_tick_accum += delta
			if _hold_tick_accum >= 0.18:
				_hold_tick_accum = 0.0
				AudioManager.play_sfx("sfx_build_tick", -8.0, 0.1)
			if _hold_progress >= 1.0:
				var ok: bool = bool(_interact_target.call("complete_interact"))
				_hold_progress = 0.0
				_hold_tick_accum = 0.0
				if ok:
					AudioManager.play_sfx("sfx_build_complete", -4.0, 0.04)
					_pop_visual_scale(Vector3(1.16, 0.88, 1.0))
					info = _interact_target.call("get_interact_info") as Dictionary
					cost = int(info.get("cost", 0))
					cost_text = str(info.get("cost_text", ("%d g" % cost) if cost > 0 else ""))
	else:
		_hold_progress = maxf(0.0, _hold_progress - delta * 2.5)
		_hold_tick_accum = 0.0

	_prompt_visible = true
	EventBus.interact_prompt_updated.emit(
		true,
		str(info.get("title", "")),
		str(info.get("desc", "")),
		cost,
		int(info.get("level", 0)),
		int(info.get("max_level", 3)),
		_hold_progress,
		bool(info.get("can_afford", false)),
		_interact_target.global_position + Vector3(0.0, 1.85, 0.0),
		cost_text
	)


func _find_nearest_interactable() -> Node3D:
	var best: Node3D = null
	var best_d2: float = 3.35 * 3.35
	for n: Node in get_tree().get_nodes_in_group("interactables"):
		if not (n is Node3D) or not is_instance_valid(n):
			continue
		if n.has_method("can_interact") and not bool(n.call("can_interact")):
			continue
		var node3d: Node3D = n as Node3D
		var d2: float = global_position.distance_squared_to(node3d.global_position)
		if d2 < best_d2:
			best_d2 = d2
			best = node3d
	return best


func _perform_dash() -> void:
	var input_dir: Vector2 = _touch_move_vec if _touch_move_vec.length_squared() > 0.01 else Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var move_dir: Vector3 = (ISO_RIGHT * input_dir.x) + (ISO_FORWARD * -input_dir.y)
	_dash_dir = move_dir.normalized() if move_dir.length_squared() > 0.01 else _aim_dir
	_dash_speed_mult = 2.85
	_dash_active_timer = 0.17
	_invuln_timer = 0.24
	var eff_cd: float = _dash_duration_cd * GameManager.dash_cd_multiplier
	_dash_cd = eff_cd
	EventBus.hero_skill_cooldown.emit("dash", _dash_cd, eff_cd)
	AudioManager.play_sfx("sfx_dash", -5.0, 0.1)
	_pop_visual_scale(Vector3(1.18, 0.84, 1.0))
	if hero_class_id == "assassin" and sprite != null:
		SkillVFXFactory.spawn_afterimage(_get_effects_parent(), sprite.texture, sprite.frame, sprite.flip_h, sprite.pixel_size, global_position)
	_spawn_sparks(global_position + Vector3(0.0, 0.25, 0.0), Color(0.85, 0.92, 1.0), 8)


func _deal_cone_damage(
	dir: Vector3,
	radius: float,
	min_dot: float,
	base_dmg: float,
	force_crit: bool = false,
	burn_dps: float = 0.0,
	burn_dur: float = 3.0
) -> int:
	var hit_count: int = 0
	var any_crit: bool = false
	var total_heal: float = 0.0
	var first_enemy: Node3D = null

	for enemy: Node3D in GameManager.get_hostile_targets_for(team_id, true):
		var to_enemy: Vector3 = enemy.global_position - global_position
		to_enemy.y = 0.0
		var dist: float = to_enemy.length()
		var eff_radius: float = radius + (0.65 if enemy is BuildPlot else 0.0)
		if dist > eff_radius:
			continue
		var dir_to: Vector3 = to_enemy.normalized() if dist > 0.01 else dir
		if min_dot > -0.99 and dir.dot(dir_to) < min_dot and dist > 0.85:
			continue

		var is_crit: bool = force_crit or (randf() < stats.crit_chance)
		var dmg: float = base_dmg * (stats.crit_damage if is_crit else 1.0)
		var final_dmg: int = maxi(1, int(round(dmg)))
		GameManager.apply_combat_damage(enemy, float(final_dmg), self, dir_to, is_crit)
		if burn_dps > 0.0 and enemy.has_method("apply_burn"):
			enemy.call("apply_burn", burn_dps, burn_dur)
		EventBus.damage_dealt.emit(enemy.global_position + Vector3(0.0, 1.55, 0.0), final_dmg, is_crit, false)
		hit_count += 1
		if first_enemy == null:
			first_enemy = enemy
		any_crit = any_crit or is_crit
		total_heal += float(final_dmg) * stats.lifesteal

	if hit_count > 0:
		AudioManager.play_sfx("sfx_crit" if any_crit else "sfx_hit", -3.0, 0.09)
		if first_enemy != null and GameManager.storm_sigil_chance > 0.0 and randf() < GameManager.storm_sigil_chance:
			_trigger_storm_sigil(first_enemy)
		if total_heal >= 1.0 and current_hp < stats.max_health:
			var heal_int: int = maxi(1, int(round(total_heal)))
			current_hp = minf(stats.max_health, current_hp + float(heal_int))
			if is_local_controlled:
				EventBus.hero_hp_changed.emit(current_hp, stats.max_health)
			_refresh_remote_hp_bar()
			EventBus.damage_dealt.emit(global_position + Vector3(0.0, 1.9, 0.0), heal_int, false, true)

	var res_hits: int = 0
	for rnode_raw: Node in get_tree().get_nodes_in_group("resource_nodes"):
		if not (rnode_raw is Node3D) or not is_instance_valid(rnode_raw):
			continue
		if not rnode_raw.has_method("hit_by_gatherer"):
			continue
		if rnode_raw.get("is_depleted") == true:
			continue
		var rnode: Node3D = rnode_raw as Node3D
		var to_res: Vector3 = rnode.global_position - global_position
		to_res.y = 0.0
		var dist_r: float = to_res.length()
		if dist_r > radius + 0.35:
			continue
		var dir_r: Vector3 = to_res.normalized() if dist_r > 0.01 else dir
		if min_dot > -0.99 and dir.dot(dir_r) < min_dot and dist_r > 1.1:
			continue
		var yielded: int = int(rnode.call("hit_by_gatherer", base_dmg, dir_r, true))
		if yielded > 0:
			res_hits += 1

	if res_hits > 0 and hit_count == 0:
		EventBus.camera_trauma_requested.emit(0.11)
	return hit_count


func _trigger_storm_sigil(origin_enemy: Node3D) -> void:
	var bolts_left: int = 3
	var storm_dmg: int = maxi(8, int(round(stats.attack_damage * 0.75)))
	AudioManager.play_sfx("sfx_lightning", -4.0, 0.1)
	for enemy: Node3D in GameManager.get_hostile_targets_for(team_id, true):
		if bolts_left <= 0:
			break
		if enemy.global_position.distance_to(origin_enemy.global_position) <= 5.5:
			var push: Vector3 = (enemy.global_position - global_position).normalized()
			GameManager.apply_combat_damage(enemy, float(storm_dmg), self, push, true)
			_spawn_sparks(enemy.global_position + Vector3(0.0, 1.0, 0.0), Color(0.32, 0.88, 1.0), 12)
			EventBus.damage_dealt.emit(enemy.global_position + Vector3(0.0, 1.8, 0.0), storm_dmg, true, false)
			bolts_left -= 1


func _spawn_slash_vfx(
	dir: Vector3,
	core_color: Color,
	edge_color: Color,
	radius: float,
	arc_radians: float,
	flipped: bool,
	duration: float
) -> void:
	var fx_parent: Node = _get_effects_parent()
	if fx_parent == null:
		return
	var slash: SlashVFX = SLASH_VFX_SCENE.instantiate() as SlashVFX
	fx_parent.add_child(slash)
	slash.global_position = global_position + Vector3(0.0, 0.78, 0.0)
	slash.rotation.y = atan2(-dir.x, -dir.z)
	slash.setup(core_color, edge_color, radius, arc_radians, flipped, duration)


func _spawn_sparks(pos: Vector3, color: Color, count: int) -> void:
	var fx_parent: Node = _get_effects_parent()
	if fx_parent == null:
		return
	var sparks: HitSparks = HIT_SPARKS_SCENE.instantiate() as HitSparks
	fx_parent.add_child(sparks)
	sparks.global_position = pos
	sparks.configure_color(color, count)


func _update_sprite_anim(delta: float, move_vec: Vector3) -> void:
	if sprite == null:
		return
	_anim_time += delta
	var face_dir: Vector3 = _aim_dir if (_attack_anim_timer > 0.0 or move_vec.length_squared() < 0.04) else move_vec.normalized()
	var screen_x: float = ISO_RIGHT.dot(face_dir)
	if absf(screen_x) > 0.05:
		sprite.flip_h = screen_x < 0.0

	if _attack_anim_timer > 0.0:
		var prog: float = clampf(1.0 - (_attack_anim_timer / 0.24), 0.0, 0.99)
		sprite.frame = 8 + int(prog * 4.0)
	elif move_vec.length() > 0.35:
		sprite.frame = 4 + (int(_anim_time * 10.0) % 4)
	else:
		sprite.frame = int(_anim_time * 4.5) % 4


func heal(amount: float) -> void:
	if _dead or amount <= 0.0 or GameManager.run_state != "playing":
		return
	var prev: float = current_hp
	current_hp = minf(stats.max_health, current_hp + amount)
	if current_hp > prev:
		if is_local_controlled:
			EventBus.hero_hp_changed.emit(current_hp, stats.max_health)
		_refresh_remote_hp_bar()


func _find_team_keep() -> Node3D:
	if get_tree() == null:
		return null
	for n: Node in get_tree().get_nodes_in_group("town_halls"):
		if n is Node3D and is_instance_valid(n) and not bool(n.get("is_destroyed")) and int(n.get("team_id")) == team_id:
			return n as Node3D
	return null


func _update_bonfire_regen(delta: float) -> void:
	if _dead or current_hp >= stats.max_health or (GameManager.current_phase == "night" and not GameManager.is_pvp_mode()):
		return
	var keep: Node3D = _find_team_keep()
	if keep == null and team_id == 0:
		keep = get_tree().get_first_node_in_group("bonfire") as Node3D
	if keep == null:
		return
	if global_position.distance_to(keep.global_position) <= 6.5:
		var heal_rate: float = 5.0
		_regen_accum += heal_rate * delta
		if _regen_accum >= 1.0:
			var amt: int = int(floor(_regen_accum))
			_regen_accum -= float(amt)
			heal(float(amt))


func take_damage(amount: float, from_pos: Vector3) -> void:
	if _dead or _invuln_timer > 0.0 or GameManager.run_state != "playing":
		return
	var eff_armor: float = stats.armor + _temp_armor_bonus
	var reduced: float = maxf(2.0, amount - eff_armor * 0.5)
	var dmg_int: int = maxi(1, int(round(reduced)))
	current_hp = maxf(0.0, current_hp - float(dmg_int))
	if is_local_controlled:
		EventBus.hero_hp_changed.emit(current_hp, stats.max_health)
		EventBus.camera_trauma_requested.emit(0.28)
	_refresh_remote_hp_bar()
	EventBus.damage_dealt.emit(global_position + Vector3(0.0, 1.8, 0.0), dmg_int, false, false)
	AudioManager.play_sfx("sfx_hit", -3.5, 0.1)

	var push_dir: Vector3 = global_position - from_pos
	push_dir.y = 0.0
	if push_dir.length_squared() > 0.01:
		_lunge_vel = push_dir.normalized() * 6.5

	_pop_visual_scale(Vector3(1.18, 0.82, 1.0))
	_flash_hit()

	if current_hp <= 0.0:
		_revive_at_bonfire()


func _revive_at_bonfire() -> void:
	var keep: Node3D = _find_team_keep()
	if GameManager.is_pvp_mode():
		if keep == null:
			_dead = true
			visible = false
			_sync_team_visuals()
			var pvp: Node = get_tree().get_first_node_in_group("pvp_controller")
			if pvp != null and pvp.has_method("check_pvp_victory"):
				pvp.call("check_pvp_victory")
			return
		var revive_pvp: Vector3 = keep.global_position + Vector3(0.0, 0.0, 2.8)
		current_hp = stats.max_health * 0.75
		_invuln_timer = 1.8
		global_position = revive_pvp
		if is_local_controlled:
			EventBus.hero_hp_changed.emit(current_hp, stats.max_health)
			EventBus.status_banner_requested.emit("Hero Bangkit di Keep %s!" % GameManager.get_team_name(team_id), GameManager.get_team_color(team_id))
		_refresh_remote_hp_bar()
		return

	if GameManager.ever_built_town_hall and not GameManager.has_town_hall:
		GameManager.trigger_defeat("Hero fell while no Town Hall Keep stood!")
		return
	var revive_pos: Vector3 = Vector3(0.0, 0.0, 3.6)
	if keep != null and is_instance_valid(keep) and not bool(keep.get("is_destroyed")):
		revive_pos = keep.global_position + Vector3(0.0, 0.0, 2.8)
	if GameManager.run_state != "playing":
		return
	current_hp = stats.max_health * 0.75
	_invuln_timer = 1.6
	global_position = revive_pos
	EventBus.hero_hp_changed.emit(current_hp, stats.max_health)
	EventBus.status_banner_requested.emit("Hero Revived at Camp!", Color(1.0, 0.78, 0.34))


func _pop_visual_scale(start_scale: Vector3) -> void:
	if visual_pivot == null:
		return
	if _scale_tween != null:
		_scale_tween.kill()
	visual_pivot.scale = start_scale
	_scale_tween = create_tween()
	_scale_tween.tween_property(visual_pivot, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _flash_hit() -> void:
	if sprite == null:
		return
	sprite.modulate = Color(3.0, 2.8, 2.8, 1.0)
	await get_tree().create_timer(0.09, false).timeout
	if not is_inside_tree() or sprite == null:
		return
	sprite.modulate = Color(1.0, 0.84, 0.82, 1.0) if (GameManager.is_pvp_mode() and team_id == 1) else Color.WHITE
