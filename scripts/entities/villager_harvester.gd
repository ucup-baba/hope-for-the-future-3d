class_name VillagerHarvester
extends CharacterBody3D

## Warcraft/AoE Commandable 64x64 Worker (Pawn) NPC supporting:
## - Gathering Wood, Stone, Gold Veins, Wheat Fields (Food), and Lake Fishing
## - Building scaffolds & repairing damaged buildings (with hammer sparks)
## - Automatic camp/Town Hall drop-off (or Nomad camp-hero drop-off before Keep is built)
## - Selection ring, smart RTS commands, health bar, and separation steering.

const ISO_RIGHT: Vector3 = Vector3(0.70710678, 0.0, -0.70710678)
const HIT_SPARKS_SCENE: PackedScene = preload("res://scenes/vfx/hit_sparks.tscn")

enum State { IDLE, MOVE, TO_FIELD, HARVESTING, FISHING, RETURN_HOME, ASSIST_BUILD, REPAIR, SHELTER }

@export var move_speed: float = 3.9
@export var max_hp: float = 85.0
@export var harvest_duration: float = 1.65

@onready var sprite: Sprite3D = $Sprite
@onready var carry_wheat: MeshInstance3D = $CarryWheat
@onready var health_bar_pivot: Node3D = $HealthBar
@onready var health_fill: MeshInstance3D = $HealthBar/Fill

var team_id: int = 0
var net_id: int = 0
var home_pos: Vector3 = Vector3.ZERO
var role: String = "wood" # "wood", "stone", "gold", "wheat", "fish"
var current_hp: float = 85.0
var is_selected: bool = false

var _dead: bool = false
var _state: int = State.TO_FIELD
var _move_target: Vector3 = Vector3.ZERO
var _target_field: Node3D = null
var _fish_spot: Node3D = null
var _build_target: Node3D = null
var _state_timer: float = 0.0
var _spark_timer: float = 0.0
var _carried_amount: int = 0
var _carried_type: String = "wood"
var _anim_time: float = 0.0
var _auto_repair_scan_timer: float = 0.45
var _face_dir: Vector3 = Vector3(0.0, 0.0, 1.0)
var _selection_ring: MeshInstance3D = null
var _team_ring: MeshInstance3D = null


func configure_harvester(p_home: Vector3, p_role: String = "wood", p_team_id: int = 0) -> void:
	team_id = 1 if p_team_id == 1 else 0
	home_pos = p_home
	role = p_role
	_carried_type = "food" if (role == "wheat" or role == "fish") else role
	if is_inside_tree():
		_apply_carry_visual()
		_sync_team_visuals()


func get_unit_type() -> String:
	return "worker"


func is_idle_worker() -> bool:
	return _state == State.IDLE or _state == State.MOVE


func set_selected(selected: bool) -> void:
	is_selected = selected
	if _selection_ring != null:
		_selection_ring.visible = selected and not _dead


func command_move(target_pos: Vector3) -> void:
	if _dead:
		return
	_move_target = Vector3(target_pos.x, 0.0, target_pos.z)
	_target_field = null
	_fish_spot = null
	_build_target = null
	_state = State.MOVE


func command_stop() -> void:
	if _dead:
		return
	_target_field = null
	_fish_spot = null
	_build_target = null
	_state = State.IDLE


func command_gather(target_node: Node3D) -> void:
	if _dead or target_node == null or not is_instance_valid(target_node):
		return
	_fish_spot = null
	_build_target = null
	if target_node.is_in_group("fish_spots"):
		command_fish(target_node)
		return
	if target_node.is_in_group("wood_nodes"):
		role = "wood"
	elif target_node.is_in_group("stone_nodes"):
		role = "stone"
	elif target_node.is_in_group("gold_nodes"):
		role = "gold"
	elif target_node.is_in_group("wheat_fields"):
		role = "wheat"
	_target_field = target_node
	_state = State.TO_FIELD


func command_fish(fish_spot: Node3D) -> void:
	if _dead or fish_spot == null or not is_instance_valid(fish_spot):
		return
	role = "fish"
	_fish_spot = fish_spot
	_target_field = null
	_build_target = null
	_state = State.FISHING
	_state_timer = 0.0


func command_build_or_repair(plot: Node3D) -> void:
	if _dead or plot == null or not is_instance_valid(plot):
		return
	if bool(plot.get("is_constructing")):
		return
	_target_field = null
	_fish_spot = null
	_build_target = plot
	_state = State.REPAIR
	_state_timer = 0.0


func _ready() -> void:
	add_to_group("workers")
	add_to_group("harvesters")
	current_hp = max_hp
	if home_pos == Vector3.ZERO:
		home_pos = global_position
	_anim_time = randf_range(0.0, 2.0)
	_build_selection_ring()
	_build_team_ring()
	_sync_team_visuals()
	_apply_carry_visual()
	_refresh_health_bar()
	if GameManager.has_method("recalculate_supply"):
		GameManager.recalculate_supply()


func _build_team_ring() -> void:
	var segs: int = 18
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(segs):
		var a0: float = (TAU * float(i)) / float(segs)
		var a1: float = (TAU * float(i + 1)) / float(segs)
		var r_in: float = 0.25
		var r_out: float = 0.36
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
		_team_ring.visible = GameManager.is_pvp_mode()
		var mat: StandardMaterial3D = _team_ring.material_override as StandardMaterial3D
		if mat != null:
			var c: Color = GameManager.get_team_color(team_id)
			c.a = 0.85
			mat.albedo_color = c
	if sprite != null:
		sprite.modulate = Color(1.0, 0.78, 0.76, 1.0) if (GameManager.is_pvp_mode() and team_id == 1) else Color.WHITE


func _build_selection_ring() -> void:
	var segs: int = 24
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(segs):
		var a0: float = (TAU * float(i)) / float(segs)
		var a1: float = (TAU * float(i + 1)) / float(segs)
		var r_in: float = 0.42
		var r_out: float = 0.56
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
	mat.albedo_color = Color(0.32, 0.96, 0.48, 0.85)

	_selection_ring = MeshInstance3D.new()
	_selection_ring.mesh = st.commit()
	_selection_ring.material_override = mat
	_selection_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_selection_ring.visible = is_selected
	add_child(_selection_ring)


func _apply_carry_visual() -> void:
	if carry_wheat == null:
		return
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	match _carried_type:
		"wood":
			mat.albedo_color = Color(0.58, 0.36, 0.18)
		"stone":
			mat.albedo_color = Color(0.64, 0.68, 0.75)
		"gold":
			mat.albedo_color = Color(0.98, 0.82, 0.24)
		"food":
			mat.albedo_color = Color(0.45, 0.92, 0.98) if role == "fish" else Color(0.96, 0.78, 0.26)
		_:
			mat.albedo_color = Color(0.98, 0.80, 0.25)
	carry_wheat.material_override = mat


func _physics_process(delta: float) -> void:
	if _dead or GameManager.run_state != "playing":
		return
	_anim_time += delta
	_spark_timer = maxf(0.0, _spark_timer - delta)

	var is_night: bool = (GameManager.current_phase == "night") and not GameManager.is_pvp_mode()
	if is_night and GameManager.has_team_town_hall(team_id):
		_state = State.SHELTER
		_build_target = null
	elif _state == State.SHELTER and not is_night:
		if _carried_amount > 0:
			_state = State.RETURN_HOME
		elif role == "fish" and _fish_spot != null:
			_state = State.FISHING
		else:
			_state = State.TO_FIELD

	var desired_vel: Vector3 = Vector3.ZERO
	var lantern_boost: float = _get_hero_lantern_multiplier()
	var team_wood: int = int(GameManager.get_team_state(team_id).get("wood", 0))

	match _state:
		State.IDLE:
			if GameManager.worker_auto_repair and not is_night and team_wood >= 1:
				_auto_repair_scan_timer -= delta
				if _auto_repair_scan_timer <= 0.0:
					_auto_repair_scan_timer = 0.65
					var dmg_site: Node3D = _find_nearest_damaged_building(24.0)
					if dmg_site != null:
						_build_target = dmg_site
						_state = State.REPAIR
						_state_timer = 0.25

		State.MOVE:
			var diff_m: Vector3 = _move_target - global_position
			diff_m.y = 0.0
			if diff_m.length() > 0.35:
				_face_dir = diff_m.normalized()
				desired_vel = _face_dir * (move_speed * lantern_boost)
			else:
				_state = State.IDLE
				_auto_repair_scan_timer = 0.10

		State.SHELTER:
			var shelter_pt: Vector3 = _get_best_dropoff_pos()
			var diff_s: Vector3 = shelter_pt - global_position
			diff_s.y = 0.0
			if diff_s.length() > 2.2:
				_face_dir = diff_s.normalized()
				desired_vel = _face_dir * (move_speed * 1.15)

		State.ASSIST_BUILD:
			_build_target = null
			_state = State.IDLE

		State.REPAIR:
			if _build_target == null or not is_instance_valid(_build_target) or bool(_build_target.get("is_destroyed")) or bool(_build_target.get("is_constructing")):
				_build_target = null
				_state = State.IDLE
			else:
				var hp_now: float = float(_build_target.get("current_hp"))
				var hp_max: float = float(_build_target.get("max_hp"))
				if hp_now >= hp_max - 0.5:
					_build_target = null
					if GameManager.worker_auto_repair and not is_night and int(GameManager.get_team_state(team_id).get("wood", 0)) >= 1:
						var next_dmg: Node3D = _find_nearest_damaged_building(24.0)
						if next_dmg != null:
							_build_target = next_dmg
							_state_timer = 0.25
						else:
							_state = State.IDLE
					else:
						_state = State.IDLE
				else:
					var diff_rep: Vector3 = _build_target.global_position - global_position
					diff_rep.y = 0.0
					if diff_rep.length() > 2.45:
						_face_dir = diff_rep.normalized()
						desired_vel = _face_dir * (move_speed * 1.1)
					else:
						if diff_rep.length_squared() > 0.001:
							_face_dir = diff_rep.normalized()
						_state_timer -= delta
						if _state_timer <= 0.0:
							_state_timer = 0.48
							if _build_target.has_method("repair_tick_by_worker"):
								var res: Dictionary = _build_target.call("repair_tick_by_worker") as Dictionary
								if bool(res.get("out_of_wood", false)):
									EventBus.status_banner_requested.emit("Kayu habis untuk memperbaiki bangunan!", Color(1.0, 0.50, 0.36))
									_build_target = null
									_state = State.IDLE
								elif bool(res.get("done", false)):
									_build_target = null
									_state = State.IDLE
									_auto_repair_scan_timer = 0.15
							elif _build_target.has_method("repair_building"):
								var ok: bool = bool(_build_target.call("repair_building", 24.0))
								if not ok:
									_build_target = null
									_state = State.IDLE

		State.FISHING:
			if _fish_spot == null or not is_instance_valid(_fish_spot) or not _fish_spot.is_in_group("fishing_piers"):
				_fish_spot = _find_nearest_node_in_group("fishing_piers")
			if _fish_spot == null:
				_state = State.IDLE
			else:
				var stand_p: Vector3 = _fish_spot.call("get_fishing_stand_pos") as Vector3 if _fish_spot.has_method("get_fishing_stand_pos") else (_fish_spot.get("stand_pos") as Vector3)
				var diff_fs: Vector3 = stand_p - global_position
				diff_fs.y = 0.0
				if diff_fs.length() > 0.65:
					_face_dir = diff_fs.normalized()
					desired_vel = _face_dir * (move_speed * lantern_boost)
					_state_timer = 2.2 / lantern_boost
				else:
					global_position.y = lerpf(global_position.y, stand_p.y, clampf(delta * 10.0, 0.0, 1.0))
					var wdir: Vector3 = Vector3.FORWARD
					if _fish_spot.has_method("get_fishing_bobber_pos"):
						var bob_p: Vector3 = _fish_spot.call("get_fishing_bobber_pos") as Vector3
						wdir = bob_p - stand_p
					else:
						wdir = _fish_spot.get("water_dir") as Vector3
					wdir.y = 0.0
					if wdir.length_squared() > 0.01:
						_face_dir = wdir.normalized()
					_state_timer -= delta
					if _state_timer <= 0.0:
						var caught: int = 12
						if _fish_spot.has_method("harvest_fish_by_worker"):
							caught = int(_fish_spot.call("harvest_fish_by_worker", 12))
						_carried_amount = caught
						_carried_type = "food"
						_apply_carry_visual()
						if carry_wheat != null:
							carry_wheat.visible = true
						_state = State.RETURN_HOME

		State.TO_FIELD:
			if _target_field == null or not is_instance_valid(_target_field) or not _target_field.is_in_group(_get_target_group()):
				_target_field = _find_nearest_node_in_group(_get_target_group())
			if _target_field == null:
				var diff_h: Vector3 = home_pos - global_position
				diff_h.y = 0.0
				if diff_h.length() > 2.0:
					_face_dir = diff_h.normalized()
					desired_vel = _face_dir * (move_speed * 0.7)
			else:
				var diff_f: Vector3 = _target_field.global_position - global_position
				diff_f.y = 0.0
				var reach_dist: float = 1.75 if role != "wheat" else 1.45
				if diff_f.length() > reach_dist:
					_face_dir = diff_f.normalized()
					desired_vel = _face_dir * move_speed * lantern_boost
				else:
					_state = State.HARVESTING
					_state_timer = (1.85 if role != "wheat" else harvest_duration) / lantern_boost

		State.HARVESTING:
			_state_timer -= delta
			var required_group: String = _get_target_group()
			if _target_field == null or not is_instance_valid(_target_field) or not _target_field.is_in_group(required_group):
				_state = State.TO_FIELD
			else:
				var tf_dir: Vector3 = _target_field.global_position - global_position
				tf_dir.y = 0.0
				if tf_dir.length_squared() > 0.01:
					_face_dir = tf_dir.normalized()
				if _state_timer <= 0.0:
					var yield_val: int = 0
					if role == "wheat":
						yield_val = 8
						if _target_field.has_method("get_harvest_value"):
							yield_val = maxi(6, int(_target_field.call("get_harvest_value")))
						_carried_type = "food"
					elif _target_field.has_method("hit_by_gatherer"):
						var gather_dmg: float = 24.0 if role == "wood" else 28.0
						yield_val = int(_target_field.call("hit_by_gatherer", gather_dmg, _face_dir, false))
						_carried_type = role
					if yield_val <= 0:
						_state = State.TO_FIELD
					else:
						_carried_amount = yield_val
						_apply_carry_visual()
						if carry_wheat != null:
							carry_wheat.visible = true
						_state = State.RETURN_HOME

		State.RETURN_HOME:
			var drop_pos: Vector3 = _get_best_dropoff_pos()
			var diff_r: Vector3 = drop_pos - global_position
			diff_r.y = 0.0
			if diff_r.length() > 1.85:
				_face_dir = diff_r.normalized()
				desired_vel = _face_dir * move_speed * lantern_boost
			else:
				_deposit_carried()
				if carry_wheat != null:
					carry_wheat.visible = false
				_state = State.FISHING if role == "fish" else State.TO_FIELD

	var keep_y: float = global_position.y
	desired_vel += _compute_separation() * 1.4
	velocity = Vector3(desired_vel.x, 0.0, desired_vel.z)
	move_and_slide()
	if _state == State.FISHING:
		global_position.y = keep_y
	else:
		global_position.y = move_toward(keep_y, 0.0, delta * 3.5)

	_update_sprite_anim(desired_vel.length())
	_orient_health_bar()


func _has_team_group(group_name: String) -> bool:
	for n: Node in get_tree().get_nodes_in_group(group_name):
		if is_instance_valid(n) and int(n.get("team_id")) == team_id and not bool(n.get("is_destroyed")):
			return true
	return false


func _deposit_carried() -> void:
	if _carried_amount <= 0:
		return
	var bonus_mult: float = 1.0
	if _carried_type == "wood" and _has_team_group("lumber_camps"):
		bonus_mult = 1.25
	elif _carried_type == "stone" and _has_team_group("stone_quarries"):
		bonus_mult = 1.25
	var final_amt: int = maxi(1, int(round(float(_carried_amount) * bonus_mult)))
	var is_local_team: bool = (team_id == GameManager.local_team_id)

	match _carried_type:
		"wood":
			var gained_w: int = GameManager.add_team_resource(team_id, "wood", final_amt, false)
			if is_local_team:
				AudioManager.play_sfx("sfx_pickup", -8.0, 0.12)
				EventBus.resource_popup_requested.emit(global_position + Vector3(0.0, 1.95, 0.0), "+%d Wood" % gained_w, Color(0.90, 0.68, 0.36))
		"stone":
			var gained_s: int = GameManager.add_team_resource(team_id, "stone", final_amt, false)
			if is_local_team:
				AudioManager.play_sfx("sfx_pickup", -8.0, 0.10)
				EventBus.resource_popup_requested.emit(global_position + Vector3(0.0, 1.95, 0.0), "+%d Stone" % gained_s, Color(0.76, 0.86, 0.96))
		"food":
			var gained_f: int = GameManager.add_team_resource(team_id, "food", final_amt, false)
			if is_local_team:
				AudioManager.play_sfx("sfx_pickup", -8.0, 0.12)
				EventBus.resource_popup_requested.emit(global_position + Vector3(0.0, 1.95, 0.0), "+%d Food" % gained_f, Color(0.45, 0.94, 1.0) if role == "fish" else Color(0.98, 0.68, 0.38))
		_:
			var earned: int = GameManager.add_team_resource(team_id, "gold", final_amt, true)
			if is_local_team:
				AudioManager.play_sfx("sfx_coin", -7.0, 0.1)
				EventBus.damage_dealt.emit(global_position + Vector3(0.0, 1.95, 0.0), earned, false, true)
	_carried_amount = 0


func _get_best_dropoff_pos() -> Vector3:
	var best_pt: Vector3 = home_pos
	var best_d2: float = 1e12
	var found: bool = false

	var search_groups: Array[String] = ["town_halls"]
	if _carried_type == "wood":
		search_groups.append("lumber_camps")
	elif _carried_type == "stone":
		search_groups.append("stone_quarries")

	for grp: String in search_groups:
		for n: Node in get_tree().get_nodes_in_group(grp):
			if not (n is Node3D) or not is_instance_valid(n) or bool(n.get("is_destroyed")):
				continue
			if int(n.get("team_id")) != team_id:
				continue
			var pos: Vector3 = (n as Node3D).global_position
			var d2: float = global_position.distance_squared_to(pos)
			if d2 < best_d2:
				best_d2 = d2
				best_pt = pos
				found = true

	if not found:
		for hn: Node in get_tree().get_nodes_in_group("heroes"):
			if hn is Node3D and is_instance_valid(hn) and hn.get("_dead") != true and int(hn.get("team_id")) == team_id:
				return (hn as Node3D).global_position
	return best_pt


func _update_sprite_anim(move_spd: float) -> void:
	if sprite == null:
		return
	var screen_x: float = ISO_RIGHT.dot(_face_dir)
	if absf(screen_x) > 0.05:
		sprite.flip_h = screen_x < 0.0

	var row: int = 0
	var fps: float = 4.0
	if _state == State.FISHING and move_spd < 0.25:
		row = 4
		fps = 4.5
		sprite.scale = Vector3.ONE
	elif _state in [State.HARVESTING, State.ASSIST_BUILD, State.REPAIR] and move_spd < 0.25:
		row = 2
		fps = 9.0 if _state == State.REPAIR else 7.5
		if _state == State.REPAIR:
			var beat: float = absf(sin(_anim_time * 12.0))
			sprite.scale = Vector3(1.0 + 0.14 * (1.0 - beat), 0.90 + 0.16 * beat, 1.0)
		else:
			sprite.scale = Vector3.ONE
	elif _carried_amount > 0:
		row = 3
		fps = 8.0 if move_spd > 0.2 else 3.5
		sprite.scale = Vector3.ONE
	elif move_spd > 0.2:
		row = 1
		fps = 8.5
		sprite.scale = Vector3.ONE
	else:
		row = 0
		fps = 4.0
		sprite.scale = Vector3.ONE
	sprite.frame = row * 4 + (int(_anim_time * fps) % 4)


func _compute_separation() -> Vector3:
	var sep := Vector3.ZERO
	for grp: String in ["workers", "allies"]:
		for n: Node in get_tree().get_nodes_in_group(grp):
			if n == self or not (n is Node3D) or not is_instance_valid(n):
				continue
			var diff: Vector3 = global_position - (n as Node3D).global_position
			diff.y = 0.0
			var d2: float = diff.length_squared()
			if d2 > 0.0001 and d2 < 0.85:
				sep += diff.normalized() * (1.0 - sqrt(d2) / 0.92)
	return sep


func _get_target_group() -> String:
	match role:
		"stone": return "stone_nodes"
		"gold": return "gold_nodes"
		"wheat": return "wheat_fields"
		_: return "wood_nodes"


func _find_nearest_node_in_group(group_name: String) -> Node3D:
	var best: Node3D = null
	var best_d2: float = 1e9
	for n: Node in get_tree().get_nodes_in_group(group_name):
		if not (n is Node3D) or not is_instance_valid(n):
			continue
		var target: Node3D = n as Node3D
		var d2: float = global_position.distance_squared_to(target.global_position)
		if d2 < best_d2:
			best_d2 = d2
			best = target
	return best


func _find_nearest_construction_site(max_range: float) -> Node3D:
	var best: Node3D = null
	var best_d2: float = max_range * max_range
	for n: Node in get_tree().get_nodes_in_group("under_construction"):
		if not (n is Node3D) or not is_instance_valid(n):
			continue
		if int(n.get("team_id")) != team_id:
			continue
		var site: Node3D = n as Node3D
		var d2: float = global_position.distance_squared_to(site.global_position)
		if d2 < best_d2:
			best_d2 = d2
			best = site
	return best


func _find_nearest_damaged_building(max_range: float) -> Node3D:
	var best: Node3D = null
	var best_d2: float = max_range * max_range
	for n: Node in get_tree().get_nodes_in_group("destructible_buildings"):
		if not (n is BuildPlot) or not is_instance_valid(n):
			continue
		var bp: BuildPlot = n as BuildPlot
		if bp.team_id != team_id or bp.level <= 0 or bp.is_destroyed or bp.is_constructing or bp.current_hp >= bp.max_hp - 0.5:
			continue
		var d2: float = global_position.distance_squared_to(bp.global_position)
		if d2 < best_d2:
			best_d2 = d2
			best = bp
	return best


func _get_hero_lantern_multiplier() -> float:
	if GameManager.soul_lantern_bonus <= 0.0:
		return 1.0
	for hn: Node in get_tree().get_nodes_in_group("heroes"):
		if hn is Node3D and is_instance_valid(hn) and hn.get("_dead") != true and int(hn.get("team_id")) == team_id:
			if global_position.distance_to((hn as Node3D).global_position) <= 8.5:
				return 1.0 + GameManager.soul_lantern_bonus
	return 1.0


func take_damage(amount: float, _from_pos: Vector3) -> void:
	if _dead or amount <= 0.0:
		return
	current_hp = maxf(0.0, current_hp - amount)
	_refresh_health_bar()
	if current_hp <= 0.0:
		_dead = true
		visible = false
		remove_from_group("workers")
		remove_from_group("harvesters")
		set_selected(false)
		GameManager.recalculate_supply()
		queue_free()


func _refresh_health_bar() -> void:
	if health_bar_pivot == null or health_fill == null:
		return
	health_bar_pivot.visible = (current_hp > 0.0 and current_hp < max_hp)
	var ratio: float = clampf(current_hp / maxf(max_hp, 1.0), 0.0, 1.0)
	health_fill.scale.x = maxf(0.01, ratio)
	health_fill.position.x = -0.43 * (1.0 - ratio)


func _orient_health_bar() -> void:
	if health_bar_pivot != null and health_bar_pivot.visible:
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam != null:
			health_bar_pivot.global_basis = cam.global_basis


func _spawn_sparks(pos: Vector3, col: Color, cnt: int) -> void:
	var fx_parent: Node = get_tree().get_first_node_in_group("effects")
	if fx_parent == null:
		fx_parent = get_parent()
	if fx_parent == null:
		return
	var sp: HitSparks = HIT_SPARKS_SCENE.instantiate() as HitSparks
	fx_parent.add_child(sp)
	sp.global_position = pos
	sp.configure_color(col, cnt)
