class_name BuildManager
extends Node3D

## Free-Form RTS Build Placement ([B]) across the full natural arena (±30.5m) with:
## - True 3D physics footprint check via PhysicsShapeQueryParameters3D (never overlaps solids!)
## - Dynamic footprint ghost ring & Garrisoned Watchtower range ring preview
## - Rotation ([R]), hotkeys ([1]-[0]), Smart RMB cancel, and atomic resource verification.

const BUILD_PLOT_SCENE: PackedScene = preload("res://scenes/buildings/build_plot.tscn")
const BUILDABLE_ORDER: Array[String] = [
	"town_hall",
	"house",
	"lumber_camp",
	"stone_quarry",
	"windmill",
	"wheat_field",
	"fishing_pier",
	"barracks",
	"archery",
	"watchtower",
	"wooden_wall",
	"blacksmith",
]

var is_build_mode: bool = false
var selected_building_id: String = "town_hall"
var build_yaw_deg: float = 0.0

var _ghost_root: Node3D = null
var _ghost_model_node: Node3D = null
var _ghost_ring: MeshInstance3D = null
var _ghost_range_ring: MeshInstance3D = null
var _ghost_mat: StandardMaterial3D = null
var _ghost_ring_mat: StandardMaterial3D = null
var _ghost_range_mat: StandardMaterial3D = null
var _ghost_pos: Vector3 = Vector3.ZERO
var _ghost_scene_loaded: PackedScene = null
var _ghost_bid_loaded: String = ""
var _use_touch_ghost_pos: bool = false
var _touch_ghost_screen_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	add_to_group("build_manager")
	_init_ghost()
	EventBus.run_ended.connect(func(_v: bool, _s: Dictionary) -> void: set_build_mode(false))
	EventBus.building_destroyed.connect(_on_any_building_destroyed)


func _on_any_building_destroyed(_bid: String, _pos: Vector3) -> void:
	if not GameManager.has_town_hall and is_build_mode and selected_building_id != "town_hall":
		selected_building_id = "town_hall"
		_rebuild_ghost_mesh()
		_update_ghost_preview()
		EventBus.build_mode_changed.emit(is_build_mode, selected_building_id)


func get_tech_status(bid: String, p_team_id: int = -1) -> Dictionary:
	var tid: int = GameManager.local_team_id if p_team_id < 0 else (1 if p_team_id == 1 else 0)
	if bid == "town_hall":
		return {
			"unlocked": true,
			"missing": [],
			"missing_titles": [],
			"reason": "",
		}
	if not GameManager.has_team_town_hall(tid):
		var msg: String = "Keep Hancur — Bangun ulang Town Hall dulu!" if GameManager.ever_team_built_town_hall(tid) else "Bangun Town Hall Keep dulu!"
		return {
			"unlocked": false,
			"missing": ["town_hall"],
			"missing_titles": ["Town Hall Keep"],
			"reason": msg,
		}

	var spec: Dictionary = BuildPlot.get_spec_for(bid)
	var reqs: Array = spec.get("requires", []) as Array
	var built_ids: Dictionary = {}
	if get_tree() != null:
		for n: Node in get_tree().get_nodes_in_group("build_plots"):
			if not (n is BuildPlot) or not is_instance_valid(n):
				continue
			var bp: BuildPlot = n as BuildPlot
			if bp.team_id == tid and bp.level > 0 and not bp.is_destroyed and not bp.is_constructing:
				built_ids[bp.building_id] = true

	var missing: Array[String] = []
	var missing_titles: Array[String] = []
	for req_var: Variant in reqs:
		var req_id: String = str(req_var)
		if not built_ids.has(req_id):
			missing.append(req_id)
			var req_spec: Dictionary = BuildPlot.get_spec_for(req_id)
			missing_titles.append(str(req_spec.get("title", req_id.capitalize())))

	var unlocked: bool = missing.is_empty()
	var reason: String = "" if unlocked else ("Butuh: " + ", ".join(missing_titles))
	return {
		"unlocked": unlocked,
		"missing": missing,
		"missing_titles": missing_titles,
		"reason": reason,
	}


func _init_ghost() -> void:
	_ghost_root = Node3D.new()
	_ghost_root.name = "BuildGhostPreview"
	_ghost_root.visible = false
	add_child(_ghost_root)

	_ghost_mat = StandardMaterial3D.new()
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ghost_mat.albedo_color = Color(0.24, 0.94, 0.56, 0.48)

	_ghost_ring_mat = StandardMaterial3D.new()
	_ghost_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ghost_ring_mat.albedo_color = Color(0.28, 0.96, 0.58, 0.72)

	_ghost_ring = MeshInstance3D.new()
	_ghost_ring.mesh = _make_ring_mesh(1.12, 1.30)
	_ghost_ring.material_override = _ghost_ring_mat
	_ghost_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost_root.add_child(_ghost_ring)

	_ghost_range_mat = StandardMaterial3D.new()
	_ghost_range_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_range_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_range_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ghost_range_mat.albedo_color = Color(0.35, 0.85, 1.0, 0.28)

	_ghost_range_ring = MeshInstance3D.new()
	_ghost_range_ring.mesh = _make_ring_mesh(11.35, 11.55)
	_ghost_range_ring.material_override = _ghost_range_mat
	_ghost_range_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost_range_ring.visible = false
	_ghost_root.add_child(_ghost_range_ring)


func _make_ring_mesh(inner_r: float, outer_r: float) -> ArrayMesh:
	var segs: int = 36
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(segs):
		var a0: float = (TAU * float(i)) / float(segs)
		var a1: float = (TAU * float(i + 1)) / float(segs)
		var p_in0 := Vector3(cos(a0) * inner_r, 0.05, sin(a0) * inner_r)
		var p_out0 := Vector3(cos(a0) * outer_r, 0.05, sin(a0) * outer_r)
		var p_out1 := Vector3(cos(a1) * outer_r, 0.05, sin(a1) * outer_r)
		var p_in1 := Vector3(cos(a1) * inner_r, 0.05, sin(a1) * inner_r)
		st.set_normal(Vector3.UP)
		st.add_vertex(p_in0)
		st.set_normal(Vector3.UP)
		st.add_vertex(p_out0)
		st.set_normal(Vector3.UP)
		st.add_vertex(p_out1)
		st.set_normal(Vector3.UP)
		st.add_vertex(p_in0)
		st.set_normal(Vector3.UP)
		st.add_vertex(p_out1)
		st.set_normal(Vector3.UP)
		st.add_vertex(p_in1)
	return st.commit()


func toggle_build_mode() -> void:
	set_build_mode(not is_build_mode)


func set_build_mode(active: bool) -> void:
	if active and GameManager.run_state != "playing":
		active = false
	is_build_mode = active
	GameManager.build_mode_active = active
	if _ghost_root != null:
		_ghost_root.visible = active
	if active:
		if not GameManager.has_town_hall and selected_building_id != "town_hall":
			selected_building_id = "town_hall"
		if GraphicsManager.is_touch_ui_active():
			_use_touch_ghost_pos = true
			_touch_ghost_screen_pos = Vector2.ZERO
			var hero: HeroController = get_tree().get_first_node_in_group("hero") as HeroController
			if hero != null and is_instance_valid(hero):
				var fdir: Vector3 = hero._aim_dir.normalized() if hero._aim_dir.length_squared() > 0.01 else Vector3.FORWARD
				var p: Vector3 = hero.global_position + fdir * 3.2
				_ghost_pos = Vector3(roundf(p.x), 0.0, roundf(p.z))
		_rebuild_ghost_mesh()
		_update_ghost_preview()
	else:
		_use_touch_ghost_pos = false
		_touch_ghost_screen_pos = Vector2.ZERO
	EventBus.build_mode_changed.emit(is_build_mode, selected_building_id)


func set_touch_ghost_screen_pos(screen_pos: Vector2) -> void:
	_use_touch_ghost_pos = true
	_touch_ghost_screen_pos = screen_pos
	_update_ghost_preview()


func confirm_touch_place() -> bool:
	if not is_build_mode:
		return false
	_update_ghost_preview()
	if NetworkManager.net_mode == "lan_guest":
		var check_g: Dictionary = can_place_at(_ghost_pos, selected_building_id, build_yaw_deg, GameManager.local_team_id)
		if bool(check_g.get("ok", false)):
			NetworkManager.send_command({
				"t": "place_building",
				"bid": selected_building_id,
				"x": _ghost_pos.x,
				"z": _ghost_pos.z,
				"yaw": build_yaw_deg,
			})
			return true
		EventBus.status_banner_requested.emit(str(check_g.get("reason", "Cannot build here!")), Color(1.0, 0.44, 0.36))
		return false
	var placed: Node3D = place_building(_ghost_pos, selected_building_id, build_yaw_deg, false, false, false, GameManager.local_team_id)
	if placed == null:
		var check: Dictionary = can_place_at(_ghost_pos, selected_building_id, build_yaw_deg, GameManager.local_team_id)
		EventBus.status_banner_requested.emit(str(check.get("reason", "Cannot build here!")), Color(1.0, 0.44, 0.36))
		return false
	return true


func select_building(bid: String) -> void:
	if not (bid in BUILDABLE_ORDER):
		return
	var tech: Dictionary = get_tech_status(bid)
	if not bool(tech.get("unlocked", true)):
		EventBus.status_banner_requested.emit(str(tech.get("reason", "Locked!")), Color(1.0, 0.44, 0.36))
		return
	selected_building_id = bid
	if is_build_mode:
		_rebuild_ghost_mesh()
		_update_ghost_preview()
	EventBus.build_mode_changed.emit(is_build_mode, selected_building_id)


func rotate_ghost() -> void:
	build_yaw_deg = fmod(build_yaw_deg + 90.0, 360.0)
	if is_build_mode:
		_update_ghost_preview()


func _rebuild_ghost_mesh() -> void:
	var target_scene: PackedScene = BuildPlot.get_scene_for(selected_building_id, 1)
	if _ghost_scene_loaded == target_scene and _ghost_bid_loaded == selected_building_id and _ghost_model_node != null and is_instance_valid(_ghost_model_node):
		return
	if _ghost_model_node != null and is_instance_valid(_ghost_model_node):
		_clear_material_overrides(_ghost_model_node)
		_ghost_root.remove_child(_ghost_model_node)
		_ghost_model_node.queue_free()
		_ghost_model_node = null

	if target_scene != null and _ghost_root != null:
		var inst: Node3D = target_scene.instantiate() as Node3D
		_ghost_root.add_child(inst)
		if selected_building_id == "wooden_wall":
			inst.scale = Vector3(1.15, 1.0, 1.0)
		_apply_ghost_material_recursive(inst)
		_ghost_model_node = inst
		_ghost_scene_loaded = target_scene
		_ghost_bid_loaded = selected_building_id

	if _ghost_ring != null:
		var fp: Vector2 = BuildPlot.get_footprint_for(selected_building_id)
		var ring_r: float = maxf(fp.x, fp.y) * 0.50
		_ghost_ring.scale = Vector3.ONE * (ring_r / 1.2)
	if _ghost_range_ring != null:
		_ghost_range_ring.visible = (selected_building_id == "watchtower")


func _apply_ghost_material_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		mi.material_override = _ghost_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ch: Node in node.get_children():
		_apply_ghost_material_recursive(ch)


func _clear_material_overrides(node: Node) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = null
	for ch: Node in node.get_children():
		_clear_material_overrides(ch)


func _process(_delta: float) -> void:
	if is_build_mode and GameManager.run_state == "playing":
		_update_ghost_preview()


func _update_ghost_preview() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null and (not _use_touch_ghost_pos or _touch_ghost_screen_pos != Vector2.ZERO):
		var query_pos: Vector2 = _touch_ghost_screen_pos if (_use_touch_ghost_pos and _touch_ghost_screen_pos != Vector2.ZERO) else get_viewport().get_mouse_position()
		var origin: Vector3 = cam.project_ray_origin(query_pos)
		var ray_dir: Vector3 = cam.project_ray_normal(query_pos)
		var ground_plane := Plane(Vector3.UP, 0.0)
		var hit: Variant = ground_plane.intersects_ray(origin, ray_dir)
		if hit is Vector3:
			var pt: Vector3 = hit as Vector3
			_ghost_pos = Vector3(roundf(pt.x), 0.0, roundf(pt.z))

	var display_yaw: float = _resolve_yaw_for(selected_building_id, _ghost_pos, build_yaw_deg)
	if _ghost_root != null:
		_ghost_root.global_position = _ghost_pos
		_ghost_root.rotation_degrees.y = display_yaw

	var status: Dictionary = can_place_at(_ghost_pos, selected_building_id, display_yaw)
	var valid: bool = bool(status.get("ok", false))
	var fill_col: Color = Color(0.24, 0.94, 0.56, 0.48) if valid else Color(0.96, 0.28, 0.25, 0.48)
	var ring_col: Color = Color(0.28, 0.96, 0.58, 0.78) if valid else Color(0.96, 0.28, 0.25, 0.78)
	if _ghost_mat != null:
		_ghost_mat.albedo_color = fill_col
	if _ghost_ring_mat != null:
		_ghost_ring_mat.albedo_color = ring_col


func _unhandled_input(event: InputEvent) -> void:
	if GameManager.run_state != "playing" or get_tree().paused:
		return

	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if not kev.pressed or kev.echo:
			return
		if kev.keycode == KEY_B:
			toggle_build_mode()
			get_viewport().set_input_as_handled()
			return
		if not is_build_mode:
			return
		if kev.keycode == KEY_R:
			rotate_ghost()
			get_viewport().set_input_as_handled()
		elif kev.keycode == KEY_ESCAPE:
			set_build_mode(false)
			get_viewport().set_input_as_handled()
		elif not kev.ctrl_pressed:
			var idx: int = int(kev.keycode) - int(KEY_1)
			if kev.keycode == KEY_0:
				idx = 9
			elif kev.keycode == KEY_MINUS:
				idx = 10
			elif kev.keycode == KEY_EQUAL:
				idx = 11
			if idx >= 0 and idx < BUILDABLE_ORDER.size():
				select_building(BUILDABLE_ORDER[idx])
				get_viewport().set_input_as_handled()
	elif is_build_mode and event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION and GraphicsManager.is_touch_ui_active():
			return
		if not mb.pressed:
			return
		if get_viewport().gui_get_hovered_control() != null:
			return
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			set_build_mode(false)
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			_update_ghost_preview()
			if NetworkManager.net_mode == "lan_guest":
				var check_g: Dictionary = can_place_at(_ghost_pos, selected_building_id, build_yaw_deg, GameManager.local_team_id)
				if bool(check_g.get("ok", false)):
					NetworkManager.send_command({
						"t": "place_building",
						"bid": selected_building_id,
						"x": _ghost_pos.x,
						"z": _ghost_pos.z,
						"yaw": build_yaw_deg,
					})
				else:
					EventBus.status_banner_requested.emit(str(check_g.get("reason", "Cannot build here!")), Color(1.0, 0.44, 0.36))
				get_viewport().set_input_as_handled()
				return
			var placed: Node3D = place_building(_ghost_pos, selected_building_id, build_yaw_deg, false, false, false, GameManager.local_team_id)
			if placed == null:
				var check: Dictionary = can_place_at(_ghost_pos, selected_building_id, build_yaw_deg, GameManager.local_team_id)
				var reason: String = str(check.get("reason", "Cannot build here!"))
				EventBus.status_banner_requested.emit(reason, Color(1.0, 0.44, 0.36))
			get_viewport().set_input_as_handled()


func can_place_at(world_pos: Vector3, bid: String, yaw_deg: float = -1.0, p_team_id: int = -1) -> Dictionary:
	var tid: int = GameManager.local_team_id if p_team_id < 0 else (1 if p_team_id == 1 else 0)
	var tech: Dictionary = get_tech_status(bid, tid)
	var tech_ok: bool = bool(tech.get("unlocked", true))
	var spatial_ok: bool = true
	var reason: String = "" if tech_ok else str(tech.get("reason", "Locked!"))
	var use_yaw: float = build_yaw_deg if yaw_deg < 0.0 else yaw_deg
	var fp: Vector2 = BuildPlot.get_footprint_for(bid)
	var half_rad: float = maxf(fp.x, fp.y) * 0.5

	var max_bound: float = WorldBuilder.PLAYABLE_EXTENT - 3.5
	if absf(world_pos.x) > max_bound or absf(world_pos.z) > max_bound:
		spatial_ok = false
		if tech_ok:
			reason = "Outside buildable realm border!"
	elif bid == "fishing_pier":
		var sdf: float = WorldBuilder.lake_sdf(Vector2(world_pos.x, world_pos.z))
		if sdf > 1.65:
			spatial_ok = false
			if tech_ok:
				reason = "Place Fishing Pier on the Lake shoreline!"
		elif sdf < -0.55:
			spatial_ok = false
			if tech_ok:
				reason = "Too deep in water — place at Lake shore!"
	elif WorldBuilder.lake_sdf(Vector2(world_pos.x, world_pos.z)) < 1.90:
		spatial_ok = false
		if tech_ok:
			reason = "Cannot build over the Forest Lake!"

	use_yaw = _resolve_yaw_for(bid, world_pos, use_yaw)

	if spatial_ok:
		var portal: Node3D = get_tree().get_first_node_in_group("rune_portal") as Node3D
		if portal != null and world_pos.distance_to(portal.global_position) < 3.6 + half_rad:
			spatial_ok = false
			if tech_ok:
				reason = "Too close to Ancient Rune Portal!"

	if spatial_ok:
		for fs_node: Node in get_tree().get_nodes_in_group("fish_spots"):
			if fs_node is Node3D and is_instance_valid(fs_node):
				if world_pos.distance_to((fs_node as Node3D).global_position) < 2.2:
					spatial_ok = false
					if tech_ok:
						reason = "Keep shore clear for Lake Fishing!"
					break

	if spatial_ok:
		for p_node: Node in get_tree().get_nodes_in_group("forest_pois"):
			if p_node is Node3D and is_instance_valid(p_node):
				if world_pos.distance_to((p_node as Node3D).global_position) < 2.4 + half_rad * 0.5:
					spatial_ok = false
					if tech_ok:
						reason = "Too close to a forest landmark!"
					break

	if spatial_ok:
		for bp_node: Node in get_tree().get_nodes_in_group("build_plots"):
			if bp_node is Node3D and is_instance_valid(bp_node):
				var other_bid: String = str(bp_node.get("building_id"))
				var other_fp: Vector2 = BuildPlot.get_footprint_for(other_bid)
				var other_rad: float = maxf(other_fp.x, other_fp.y) * 0.48
				if world_pos.distance_to((bp_node as Node3D).global_position) < (half_rad * 0.92 + other_rad + 0.35):
					spatial_ok = false
					if tech_ok:
						reason = "Blocked by existing building!"
					break

	if spatial_ok:
		for r_node: Node in get_tree().get_nodes_in_group("resource_nodes"):
			if r_node is Node3D and is_instance_valid(r_node):
				if r_node.get("is_depleted") == true:
					continue
				if world_pos.distance_to((r_node as Node3D).global_position) < (1.05 + half_rad * 0.72):
					spatial_ok = false
					if tech_ok:
						reason = "Clear nearby tree or boulder first!"
					break

	if spatial_ok:
		spatial_ok = _check_physics_footprint_clear(world_pos, fp, use_yaw, bid)
		if not spatial_ok and tech_ok:
			reason = "Collides with a solid world obstacle!"

	var costs: Dictionary = BuildPlot.get_level1_costs(bid)
	var can_afford: bool = GameManager.can_team_afford(tid, int(costs["gold"]), int(costs["wood"]), int(costs["stone"]))
	if tech_ok and spatial_ok and not can_afford:
		reason = "Need %s!" % BuildPlot.format_costs(costs)

	return {
		"ok": tech_ok and spatial_ok and can_afford,
		"tech_ok": tech_ok,
		"spatial_ok": spatial_ok,
		"can_afford": can_afford,
		"reason": reason,
	}


func _resolve_yaw_for(bid: String, world_pos: Vector3, fallback_yaw: float) -> float:
	if bid == "fishing_pier":
		var to_lake: Vector3 = WorldBuilder.LAKE_CENTER - world_pos
		to_lake.y = 0.0
		if to_lake.length_squared() > 0.01:
			return rad_to_deg(atan2(to_lake.x, to_lake.z))
	return fallback_yaw


func _check_physics_footprint_clear(world_pos: Vector3, fp: Vector2, yaw_deg: float, bid: String = "") -> bool:
	var w3d: World3D = get_world_3d()
	if w3d == null or w3d.direct_space_state == null:
		return true
	var params := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(maxf(0.6, fp.x - 0.15), 1.8, maxf(0.6, fp.y - 0.15))
	params.shape = box
	params.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), Vector3(world_pos.x, 1.15, world_pos.z))
	params.collision_mask = 1 | 4 | 32
	params.collide_with_areas = false

	var hits: Array[Dictionary] = w3d.direct_space_state.intersect_shape(params, 8)
	for hit: Dictionary in hits:
		var col: Variant = hit.get("collider")
		if col is Node and is_instance_valid(col):
			var node: Node = col as Node
			if node.name == "Ground":
				continue
			if bid == "fishing_pier" and node.name == "ForestPondCollider":
				continue
			return false
	return true


func place_building(
	world_pos: Vector3,
	bid: String,
	yaw_deg: float = 0.0,
	free_cost: bool = false,
	instant: bool = false,
	ignore_tech: bool = false,
	p_team_id: int = -1
) -> Node3D:
	var tid: int = GameManager.local_team_id if p_team_id < 0 else (1 if p_team_id == 1 else 0)
	var final_yaw: float = _resolve_yaw_for(bid, world_pos, yaw_deg)
	var check: Dictionary = can_place_at(world_pos, bid, final_yaw, tid)
	if not ignore_tech and not bool(check.get("tech_ok", false)):
		return null
	if not bool(check.get("spatial_ok", false)):
		return null
	if not free_cost and not bool(check.get("can_afford", false)):
		return null

	var parent_node: Node = null
	var world_root: Node = get_parent()
	if world_root != null:
		parent_node = world_root.get_node_or_null("WorldBuilder/StrongholdPlots")
		if parent_node == null:
			parent_node = world_root.get_node_or_null("WorldBuilder")
	if parent_node == null:
		parent_node = self

	var plot: BuildPlot = BUILD_PLOT_SCENE.instantiate() as BuildPlot
	plot.setup(bid, 0, final_yaw, tid)
	plot.position = Vector3(world_pos.x, 0.0, world_pos.z)
	parent_node.add_child(plot)
	if not plot.build_or_upgrade(free_cost, instant):
		plot.queue_free()
		return null
	return plot
