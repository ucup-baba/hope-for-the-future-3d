class_name WorldBuilder
extends Node3D

## Procedurally builds Runehold-accurate HD-2D diorama world:
## organic meadow shader, stone ruins, 15 Hold-E build plots (Fortified Gates, Watchtowers,
## Harvester Huts, Wheat Fields, Guard Posts), Exploration POIs, Ancient Rune Portal,
## camera-aligned chunky grass carpets, pine forest, fireflies, and daytime guardians.

const RESOURCE_NODE_SCENE: PackedScene = preload("res://scenes/world/resource_node.tscn")
const STONE_WALL_GLB: PackedScene = preload("res://assets/models/stone_wall_ruin.glb")
const TORCH_POST_SCENE: PackedScene = preload("res://scenes/buildings/torch_post.tscn")
const BUILD_PLOT_SCENE: PackedScene = preload("res://scenes/buildings/build_plot.tscn")
const FOREST_POI_SCENE: PackedScene = preload("res://scenes/buildings/forest_poi.tscn")
const RUNE_PORTAL_SCENE: PackedScene = preload("res://scenes/buildings/rune_portal.tscn")
const FISH_SPOT_SCENE: PackedScene = preload("res://scenes/world/fish_spot.tscn")
const VILLAGER_SCENE: PackedScene = preload("res://scenes/units/villager_harvester.tscn")
const GUARD_SCENE: PackedScene = preload("res://scenes/units/ally_guard.tscn")
const PINE_TREE_GLB: PackedScene = preload("res://assets/models/pine_tree.glb")
const STONE_RUIN_GLB: PackedScene = preload("res://assets/models/stone_ruin.glb")
const TREE_STUMP_GLB: PackedScene = preload("res://assets/models/tree_stump.glb")

const PLAYABLE_EXTENT: float = 34.0
const LAKE_CENTER: Vector3 = Vector3(13.2, 0.0, 10.8)
const FOLIAGE_CHUNK_GRID: int = 4

const TEX_BROADLEAF: Texture2D = preload("res://assets/textures/tex_broadleaf_olive.png")
const TEX_FERN: Texture2D = preload("res://assets/textures/tex_fern_delicate.png")
const TEX_GRASS_SOFT: Texture2D = preload("res://assets/textures/tex_grass_soft.png")
const TEX_FLOWERS_ORANGE: Texture2D = preload("res://assets/textures/tex_flowers_orange.png")
const TEX_FLOWERS_PINK: Texture2D = preload("res://assets/textures/tex_flowers_pink.png")
const TEX_FLOWERS_BLUE: Texture2D = preload("res://assets/textures/tex_flowers_blue.png")
const TEX_WATER: Texture2D = preload("res://assets/textures/tex_pixel_water.png")

const GROUND_SHADER: Shader = preload("res://assets/shaders/organic_ground.gdshader")
const FOLIAGE_SHADER: Shader = preload("res://assets/shaders/foliage_sway.gdshader")
const WATER_SHADER: Shader = preload("res://assets/shaders/pixel_water.gdshader")
const BORDER_MIST_SHADER: Shader = preload("res://assets/shaders/border_mist.gdshader")

var _blue_flower_mat: ShaderMaterial = null
var _ground_mat: ShaderMaterial = null
var _water_mat: ShaderMaterial = null
var _mist_mats: Array[ShaderMaterial] = []
var _inner_mist_nodes: Array[Node3D] = []
var _foliage_chunks: Array[Dictionary] = []
var _fireflies: GPUParticles3D = null
var _build_plots: Array[BuildPlot] = []
var _exclusion_spots: Array[Vector3] = []
var _tree_spots: Array[Vector3] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("world_builder")
	_rng.seed = 20261205

	_build_ground()
	_build_stronghold_container()
	_build_pond()
	_build_rune_portal()
	_build_exploration_pois()
	_build_pine_forest()
	_build_stone_outcrops()
	_build_gold_veins()
	_build_scenic_props()
	_build_foliage_carpet()
	_build_fireflies()
	_build_border_mist()
	_update_mist_tint(0.28)
	apply_graphics_profile(GraphicsManager.get_current_config())

	EventBus.time_of_day_updated.connect(_on_time_of_day_updated)
	EventBus.graphics_settings_changed.connect(func(_p: String, cfg: Dictionary) -> void: apply_graphics_profile(cfg))
	call_deferred("_spawn_nomad_starters")
	call_deferred("_spawn_day_guards")
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if "--preview-pvp" in args:
		call_deferred("_apply_preview_pvp")
	elif "--preview-rts" in args or "--preview-mobile" in args:
		call_deferred("_apply_preview_rts")
	elif "--preview-fishing" in args:
		call_deferred("_apply_preview_fishing")
	elif "--preview-fire" in args:
		call_deferred("_apply_preview_fire")
	elif "--preview-showcase" in args:
		call_deferred("_apply_preview_showcase")
	elif "--preview-construction" in args:
		call_deferred("_apply_preview_construction")
	elif "--preview-lake" in args:
		call_deferred("_apply_preview_lake")
	elif "--preview-edge" in args:
		call_deferred("_apply_preview_edge")
	else:
		for a: String in args:
			if a.begins_with("--preview-class="):
				call_deferred("_apply_preview_class", a.substr(16))
				break


func _disable_and_free_obstacle(node: Node) -> void:
	for col: Node in node.find_children("*", "CollisionShape3D", true, false):
		(col as CollisionShape3D).disabled = true
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.queue_free()


func prepare_pvp_arena_clearings(centers: Array, clear_radius: float = 8.5) -> void:
	var r2: float = clear_radius * clear_radius
	for rn: Node in get_tree().get_nodes_in_group("resource_nodes").duplicate():
		if rn is Node3D and is_instance_valid(rn):
			var pos: Vector3 = (rn as Node3D).global_position
			for c_var: Variant in centers:
				var c: Vector3 = c_var as Vector3
				if Vector2(pos.x - c.x, pos.z - c.z).length_squared() <= r2:
					rn.remove_from_group("resource_nodes")
					for g: String in ["wood_nodes", "stone_nodes", "gold_nodes"]:
						if rn.is_in_group(g):
							rn.remove_from_group(g)
					_disable_and_free_obstacle(rn)
					break

	for pn: Node in get_tree().get_nodes_in_group("forest_pois").duplicate():
		if pn is Node3D and is_instance_valid(pn):
			var pos: Vector3 = (pn as Node3D).global_position
			for c_var: Variant in centers:
				var c: Vector3 = c_var as Vector3
				if Vector2(pos.x - c.x, pos.z - c.z).length_squared() <= r2:
					pn.remove_from_group("forest_pois")
					_disable_and_free_obstacle(pn)
					break

	var portal: Node3D = get_node_or_null("AncientRunePortal") as Node3D
	if portal != null and is_instance_valid(portal):
		portal.visible = false
		if portal.is_in_group("rune_portal"):
			portal.remove_from_group("rune_portal")
		if portal.is_in_group("interactables"):
			portal.remove_from_group("interactables")
		for col: Node in portal.find_children("*", "CollisionShape3D", true, false):
			(col as CollisionShape3D).disabled = true

	var props_root: Node = get_node_or_null("ScenicProps")
	if props_root != null:
		for ch: Node in props_root.get_children().duplicate():
			if ch is Node3D and is_instance_valid(ch):
				var pos: Vector3 = (ch as Node3D).global_position
				for c_var: Variant in centers:
					var c: Vector3 = c_var as Vector3
					if Vector2(pos.x - c.x, pos.z - c.z).length_squared() <= r2:
						_disable_and_free_obstacle(ch)
						break


func _apply_preview_pvp() -> void:
	var pvp: Node = get_tree().get_first_node_in_group("pvp_controller")
	if pvp != null and pvp.has_method("apply_preview_pvp"):
		pvp.call("apply_preview_pvp")


func _build_ground() -> void:
	var ground_body := StaticBody3D.new()
	ground_body.name = "Ground"
	ground_body.collision_layer = 1
	ground_body.collision_mask = 0
	add_child(ground_body)

	var col_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(140.0, 1.0, 140.0)
	col_shape.shape = box
	col_shape.position = Vector3(0.0, -0.5, 0.0)
	ground_body.add_child(col_shape)

	var grass_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(140.0, 140.0)
	grass_mesh.mesh = plane
	var ground_mat := ShaderMaterial.new()
	ground_mat.shader = GROUND_SHADER
	ground_mat.set_shader_parameter("map_mist_start", PLAYABLE_EXTENT - 2.5)
	ground_mat.set_shader_parameter("map_mist_end", PLAYABLE_EXTENT + 11.0)
	grass_mesh.material_override = ground_mat
	_ground_mat = ground_mat
	ground_body.add_child(grass_mesh)


func _build_stronghold_container() -> void:
	var plots_root := Node3D.new()
	plots_root.name = "StrongholdPlots"
	add_child(plots_root)


func _place_glb_prop(parent: Node3D, scene_res: PackedScene, pos: Vector3, rot_y_deg: float) -> Node3D:
	var inst: Node3D = scene_res.instantiate() as Node3D
	parent.add_child(inst)
	inst.position = pos
	inst.rotation_degrees.y = rot_y_deg
	PixelMaterialHelper.apply_nearest(inst)
	return inst


func _build_pond() -> void:
	_exclusion_spots.append(LAKE_CENTER)

	var pond_mesh := MeshInstance3D.new()
	pond_mesh.name = "ForestPond"
	var plane := PlaneMesh.new()
	plane.size = Vector2(15.0, 15.0)
	pond_mesh.mesh = plane
	pond_mesh.position = Vector3(LAKE_CENTER.x, 0.035, LAKE_CENTER.z)
	pond_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var water_mat := ShaderMaterial.new()
	water_mat.shader = WATER_SHADER
	water_mat.set_shader_parameter("water_tex", TEX_WATER)
	water_mat.set_shader_parameter("lake_center", Vector2(LAKE_CENTER.x, LAKE_CENTER.z))
	_water_mat = water_mat
	pond_mesh.material_override = water_mat
	add_child(pond_mesh)

	# Deep-water collider so Hero & creatures walk along the sandy shore instead of wading into center
	var pond_body := StaticBody3D.new()
	pond_body.name = "ForestPondCollider"
	pond_body.collision_layer = 1
	pond_body.collision_mask = 0
	pond_body.position = LAKE_CENTER
	add_child(pond_body)

	var col_shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 3.75
	cyl.height = 2.0
	col_shape.shape = cyl
	col_shape.position = Vector3(0.0, 1.0, 0.0)
	pond_body.add_child(col_shape)

	# Keep shoreline clear of random trees/rocks so players can freely place Fishing Piers along the shore
	for ang_idx: int in range(8):
		var a: float = (TAU * float(ang_idx)) / 8.0
		_exclusion_spots.append(_find_lake_shore_spot(a))


static func lake_sdf(pt_xz: Vector2) -> float:
	var d := Vector2(pt_xz.x - LAKE_CENTER.x, pt_xz.y - LAKE_CENTER.z)
	var e := Vector2(d.x / 1.18, d.y / 0.94)
	var r: float = e.length()
	var ang: float = atan2(e.y, e.x) if r > 0.0001 else 0.0
	var lobe: float = 0.52 * sin(ang * 2.0 + 0.55) + 0.32 * cos(ang * 3.0 - 0.85) + 0.16 * sin(ang * 5.0 + 1.35)
	return r - (4.25 + lobe)


static func _find_lake_shore_spot(angle_rad: float, target_sdf: float = 0.68) -> Vector3:
	var dir_xz := Vector2(cos(angle_rad), sin(angle_rad))
	for step_i: int in range(25, 95):
		var dist: float = float(step_i) * 0.12
		var p_xz := Vector2(LAKE_CENTER.x, LAKE_CENTER.z) + dir_xz * dist
		if lake_sdf(p_xz) >= target_sdf:
			return Vector3(p_xz.x, 0.0, p_xz.y)
	return Vector3(LAKE_CENTER.x + dir_xz.x * 5.2, 0.0, LAKE_CENTER.z + dir_xz.y * 5.2)


func _build_rune_portal() -> void:
	var ruin_pos := Vector3(15.5, 0.0, -14.5)
	_exclusion_spots.append(ruin_pos)
	var portal: RunePortal = RUNE_PORTAL_SCENE.instantiate() as RunePortal
	portal.name = "AncientRunePortal"
	portal.position = ruin_pos
	portal.rotation_degrees.y = -40.0
	add_child(portal)


func _build_exploration_pois() -> void:
	var poi_root := Node3D.new()
	poi_root.name = "ExplorationPOIs"
	add_child(poi_root)

	var poi_specs: Array[Dictionary] = [
		{"type": "shrine", "pos": Vector3(-16.5, 0.0, -2.0)},
		{"type": "shrine", "pos": Vector3(2.5, 0.0, -17.5)},
		{"type": "shrine", "pos": Vector3(-13.5, 0.0, 12.0)},
		{"type": "shrine", "pos": Vector3(-25.5, 0.0, 23.5)},
		{"type": "chest", "pos": Vector3(-14.0, 0.0, 4.5)},
		{"type": "chest", "pos": Vector3(14.5, 0.0, -5.5)},
		{"type": "chest", "pos": Vector3(-5.5, 0.0, -17.0)},
		{"type": "chest", "pos": Vector3(24.5, 0.0, 24.0)},
		{"type": "chest", "pos": Vector3(-24.0, 0.0, -23.0)},
		{"type": "lost_soul", "pos": Vector3(-10.5, 0.0, -15.5)},
		{"type": "lost_soul", "pos": Vector3(16.0, 0.0, 4.5)},
		{"type": "lost_soul", "pos": Vector3(24.5, 0.0, -23.5)},
	]
	for sp: Dictionary in poi_specs:
		var poi: ForestPOI = FOREST_POI_SCENE.instantiate() as ForestPOI
		var pos: Vector3 = sp["pos"] as Vector3
		poi.setup(str(sp["type"]))
		poi.position = pos
		poi_root.add_child(poi)
		_exclusion_spots.append(pos)


func _build_pine_forest() -> void:
	var forest_root := Node3D.new()
	forest_root.name = "PineForest"
	add_child(forest_root)

	var placed: Array[Vector3] = []
	var attempts: int = 0
	var lim: float = PLAYABLE_EXTENT - 0.5
	while placed.size() < 92 and attempts < 1600:
		attempts += 1
		var x: float = _rng.randf_range(-lim, lim)
		var z: float = _rng.randf_range(-lim, lim)
		var candidate := Vector3(x, 0.0, z)
		if absf(x) < 12.2 and absf(z) < 12.2:
			continue
		if (absf(x) < 3.4 and absf(z) < 23.0) or (absf(z) < 3.4 and absf(x) < 23.0):
			continue
		if lake_sdf(Vector2(x, z)) < 2.2:
			continue
		var near_feature: bool = false
		for ep: Vector3 in _exclusion_spots:
			if candidate.distance_to(ep) < 3.8:
				near_feature = true
				break
		if near_feature:
			continue
		var too_close: bool = false
		for p: Vector3 in placed:
			if p.distance_to(candidate) < 3.3:
				too_close = true
				break
		if too_close:
			continue
		placed.append(candidate)
		_tree_spots.append(candidate)

		var tree_node: ResourceNode = RESOURCE_NODE_SCENE.instantiate() as ResourceNode
		var s: float = _rng.randf_range(0.88, 1.24)
		tree_node.setup("wood", s, _rng.randf_range(0.0, 360.0))
		tree_node.position = candidate
		forest_root.add_child(tree_node)


func _build_stone_outcrops() -> void:
	var stone_root := Node3D.new()
	stone_root.name = "StoneOutcrops"
	add_child(stone_root)

	# 3 guaranteed early outcrops near outer courtyard clearing + 23 scattered through outer wilds
	var anchor_spots: Array[Vector3] = [
		Vector3(-11.2, 0.0, 3.8),
		Vector3(11.4, 0.0, -7.8),
		Vector3(3.6, 0.0, 11.8),
	]
	var placed_stones: Array[Vector3] = []
	for pt: Vector3 in anchor_spots:
		placed_stones.append(pt)
		_exclusion_spots.append(pt)
		var node_s: ResourceNode = RESOURCE_NODE_SCENE.instantiate() as ResourceNode
		node_s.setup("stone", _rng.randf_range(0.95, 1.15), _rng.randf_range(0.0, 360.0))
		node_s.position = pt
		stone_root.add_child(node_s)

	var attempts: int = 0
	var max_rad: float = PLAYABLE_EXTENT - 1.5
	while placed_stones.size() < 26 and attempts < 900:
		attempts += 1
		var ang: float = _rng.randf_range(0.0, TAU)
		var rad: float = _rng.randf_range(10.8, max_rad)
		var candidate := Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
		if absf(candidate.x) < 9.8 and absf(candidate.z) < 9.8:
			continue
		if absf(candidate.x) > PLAYABLE_EXTENT - 1.2 or absf(candidate.z) > PLAYABLE_EXTENT - 1.2:
			continue
		if (absf(candidate.x) < 3.0 and absf(candidate.z) < 23.0) or (absf(candidate.z) < 3.0 and absf(candidate.x) < 23.0):
			continue
		if lake_sdf(Vector2(candidate.x, candidate.z)) < 2.2:
			continue
		var blocked: bool = false
		for ep: Vector3 in _exclusion_spots:
			if candidate.distance_to(ep) < 3.4:
				blocked = true
				break
		if blocked:
			continue
		for tp: Vector3 in _tree_spots:
			if candidate.distance_to(tp) < 2.9:
				blocked = true
				break
		if blocked:
			continue
		for sp: Vector3 in placed_stones:
			if candidate.distance_to(sp) < 4.0:
				blocked = true
				break
		if blocked:
			continue
		placed_stones.append(candidate)
		_exclusion_spots.append(candidate)
		var rock_node: ResourceNode = RESOURCE_NODE_SCENE.instantiate() as ResourceNode
		rock_node.setup("stone", _rng.randf_range(0.88, 1.20), _rng.randf_range(0.0, 360.0))
		rock_node.position = candidate
		stone_root.add_child(rock_node)


func _build_gold_veins() -> void:
	var gold_root := Node3D.new()
	gold_root.name = "GoldVeins"
	add_child(gold_root)

	var placed_gold: Array[Vector3] = [
		Vector3(-9.5, 0.0, -8.5),
		Vector3(10.5, 0.0, -10.0),
	]
	for pt: Vector3 in placed_gold:
		_exclusion_spots.append(pt)
		var g_node: ResourceNode = RESOURCE_NODE_SCENE.instantiate() as ResourceNode
		g_node.setup("gold", _rng.randf_range(0.95, 1.15), _rng.randf_range(0.0, 360.0))
		g_node.position = pt
		gold_root.add_child(g_node)

	var attempts: int = 0
	var max_rad: float = PLAYABLE_EXTENT - 2.5
	while placed_gold.size() < 8 and attempts < 450:
		attempts += 1
		var ang: float = _rng.randf_range(0.0, TAU)
		var rad: float = _rng.randf_range(12.5, max_rad)
		var cand := Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
		if absf(cand.x) < 10.0 and absf(cand.z) < 10.0:
			continue
		if absf(cand.x) > PLAYABLE_EXTENT - 1.5 or absf(cand.z) > PLAYABLE_EXTENT - 1.5:
			continue
		if lake_sdf(Vector2(cand.x, cand.z)) < 2.2:
			continue
		var blocked: bool = false
		for ep: Vector3 in _exclusion_spots:
			if cand.distance_to(ep) < 3.5:
				blocked = true
				break
		if not blocked:
			for tp: Vector3 in _tree_spots:
				if cand.distance_to(tp) < 2.9:
					blocked = true
					break
		if blocked:
			continue
		placed_gold.append(cand)
		_exclusion_spots.append(cand)
		var g_node: ResourceNode = RESOURCE_NODE_SCENE.instantiate() as ResourceNode
		g_node.setup("gold", _rng.randf_range(0.90, 1.18), _rng.randf_range(0.0, 360.0))
		g_node.position = cand
		gold_root.add_child(g_node)


func _build_scenic_props() -> void:
	var props_root := Node3D.new()
	props_root.name = "ScenicProps"
	add_child(props_root)

	# 6 outer trail wayfinder torches illuminating outer quadrants
	var torch_spots: Array[Vector3] = [
		Vector3(-21.5, 0.0, 14.5),
		Vector3(-18.5, 0.0, 26.5),
		Vector3(21.5, 0.0, -16.5),
		Vector3(-20.0, 0.0, -19.5),
		Vector3(19.5, 0.0, 22.5),
		Vector3(-27.5, 0.0, 4.5),
	]
	for tpos: Vector3 in torch_spots:
		if lake_sdf(Vector2(tpos.x, tpos.z)) < 1.8:
			continue
		var torch_node: Node3D = TORCH_POST_SCENE.instantiate() as Node3D
		torch_node.position = tpos
		props_root.add_child(torch_node)
		_exclusion_spots.append(tpos)

	# Weathered mossy stone ruins and ancient stumps in outer wilds
	var placed_props: Array[Vector3] = []
	for kind_idx: int in range(2):
		var target_cnt: int = 10
		var cnt: int = 0
		var attempts: int = 0
		var lim: float = PLAYABLE_EXTENT - 2.0
		while cnt < target_cnt and attempts < 360:
			attempts += 1
			var pt := Vector3(_rng.randf_range(-lim, lim), 0.0, _rng.randf_range(-lim, lim))
			if absf(pt.x) < 12.5 and absf(pt.z) < 12.5:
				continue
			if (absf(pt.x) < 3.4 and absf(pt.z) < 23.0) or (absf(pt.z) < 3.4 and absf(pt.x) < 23.0):
				continue
			if lake_sdf(Vector2(pt.x, pt.z)) < 2.2:
				continue
			var blocked: bool = false
			for ep: Vector3 in _exclusion_spots:
				if pt.distance_to(ep) < 3.4:
					blocked = true
					break
			if not blocked:
				for tp: Vector3 in _tree_spots:
					if pt.distance_to(tp) < 3.0:
						blocked = true
						break
			if not blocked:
				for pp: Vector3 in placed_props:
					if pt.distance_to(pp) < 4.5:
						blocked = true
						break
			if blocked:
				continue
			placed_props.append(pt)
			_exclusion_spots.append(pt)
			cnt += 1
			var prop_scene: PackedScene = STONE_RUIN_GLB if kind_idx == 0 else TREE_STUMP_GLB
			var sc: float = _rng.randf_range(0.85, 1.25)
			var prop_node: Node3D = _place_glb_prop(props_root, prop_scene, pt, _rng.randf_range(0.0, 360.0))
			if prop_node != null:
				prop_node.scale = Vector3.ONE * sc


func _make_camera_foliage_mesh(size: Vector2, tilt_back_deg: float = 22.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = size.x * 0.5
	var tilt: float = deg_to_rad(tilt_back_deg)
	var top_y: float = size.y * cos(tilt)
	var top_z: float = -size.y * sin(tilt)
	var p_bl := Vector3(-hw, 0.0, 0.0)
	var p_br := Vector3(hw, 0.0, 0.0)
	var p_tr := Vector3(hw, top_y, top_z)
	var p_tl := Vector3(-hw, top_y, top_z)
	var up := Vector3.UP

	st.set_normal(up)
	st.set_uv(Vector2(0.0, 1.0))
	st.add_vertex(p_bl)
	st.set_normal(up)
	st.set_uv(Vector2(1.0, 1.0))
	st.add_vertex(p_br)
	st.set_normal(up)
	st.set_uv(Vector2(1.0, 0.0))
	st.add_vertex(p_tr)

	st.set_normal(up)
	st.set_uv(Vector2(0.0, 1.0))
	st.add_vertex(p_bl)
	st.set_normal(up)
	st.set_uv(Vector2(1.0, 0.0))
	st.add_vertex(p_tr)
	st.set_normal(up)
	st.set_uv(Vector2(0.0, 0.0))
	st.add_vertex(p_tl)
	return st.commit()


func _meadow_cluster_density(x: float, z: float) -> float:
	var w1: float = sin(x * 0.28 + 0.7) * cos(z * 0.28 - 0.4)
	var w2: float = cos((x + z) * 0.57 - 1.1) * sin((x - z) * 0.57 + 0.9)
	var raw: float = 0.54 + 0.30 * w1 + 0.16 * w2
	return clampf(raw, 0.0, 1.0)


func _is_foliage_blocked(pt: Vector3) -> bool:
	if pt.length() < 1.45:
		return true
	if lake_sdf(Vector2(pt.x, pt.z)) < 1.35:
		return true
	for ep: Vector3 in _exclusion_spots:
		if absf(pt.x - ep.x) < 1.45 and absf(pt.z - ep.z) < 1.45:
			return true
	return false


func _build_foliage_carpet() -> void:
	_scatter_camera_foliage("BroadleafCarpet", TEX_BROADLEAF, 6200, Vector2(1.06, 0.78), 0.78, 1.26, true, false)
	_scatter_camera_foliage("SoftGrassCarpet", TEX_GRASS_SOFT, 3200, Vector2(0.88, 0.58), 0.80, 1.22, true, false)
	_scatter_camera_foliage("DelicateFernCarpet", TEX_FERN, 1450, Vector2(0.96, 0.72), 0.78, 1.18, true, false)

	_blue_flower_mat = _scatter_camera_foliage("BlueWildflowers", TEX_FLOWERS_BLUE, 310, Vector2(0.56, 0.56), 0.82, 1.18, false, true)
	_scatter_camera_foliage("PinkWildflowers", TEX_FLOWERS_PINK, 165, Vector2(0.54, 0.54), 0.80, 1.15, false, false)

	var orange_centers: Array[Vector3] = [
		Vector3(-13.5, 0.0, -3.5),
		Vector3(6.5, 0.0, 11.2),
		Vector3(13.2, 0.0, -9.8),
		Vector3(-23.5, 0.0, 21.0),
		Vector3(22.5, 0.0, 22.0),
		Vector3(-22.5, 0.0, -21.5),
		Vector3(23.0, 0.0, -21.0),
	]
	_scatter_clustered_flowers("OrangeWildflowers", TEX_FLOWERS_ORANGE, orange_centers, 130, Vector2(0.58, 0.58), false)


func _scatter_camera_foliage(
	node_name: String,
	tex: Texture2D,
	count: int,
	card_size: Vector2,
	min_scale: float,
	max_scale: float,
	use_cluster: bool,
	is_blue_glow: bool
) -> ShaderMaterial:
	var layer_root := Node3D.new()
	layer_root.name = node_name
	add_child(layer_root)

	var mesh: ArrayMesh = _make_camera_foliage_mesh(card_size, 22.0)
	var mat := ShaderMaterial.new()
	mat.shader = FOLIAGE_SHADER
	mat.set_shader_parameter("albedo_tex", tex)
	if is_blue_glow:
		mat.set_shader_parameter("blue_glow_mask", 1.0)
		mat.set_shader_parameter("night_glow_strength", 0.0)
	mesh.surface_set_material(0, mat)

	var bucket_count: int = FOLIAGE_CHUNK_GRID * FOLIAGE_CHUNK_GRID
	var chunk_xforms: Array[Array] = []
	var chunk_customs: Array[Array] = []
	for _bi: int in range(bucket_count):
		chunk_xforms.append([])
		chunk_customs.append([])

	var extent: float = (PLAYABLE_EXTENT + 3.5) if use_cluster else (PLAYABLE_EXTENT + 1.0)
	var cam_yaw: float = deg_to_rad(45.0)
	var jitter_yaw: float = deg_to_rad(7.0)
	var placed: int = 0
	var guard: int = 0
	while placed < count and guard < count * 8:
		guard += 1
		var x: float = _rng.randf_range(-extent, extent)
		var z: float = _rng.randf_range(-extent, extent)
		if use_cluster:
			var density: float = _meadow_cluster_density(x, z)
			if _rng.randf() > clampf(density * 1.25, 0.12, 1.0):
				continue
		else:
			var flower_density: float = _meadow_cluster_density(x * 0.7, z * 0.7)
			if _rng.randf() > clampf(flower_density * 1.15, 0.22, 1.0):
				continue
		var pt := Vector3(x, 0.0, z)
		if _is_foliage_blocked(pt):
			continue
		var yaw: float = cam_yaw + _rng.randf_range(-jitter_yaw, jitter_yaw)
		var s: float = _rng.randf_range(min_scale, max_scale)
		var basis := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s)
		var cx: int = clampi(int(((pt.x + extent) / (2.0 * extent)) * float(FOLIAGE_CHUNK_GRID)), 0, FOLIAGE_CHUNK_GRID - 1)
		var cz: int = clampi(int(((pt.z + extent) / (2.0 * extent)) * float(FOLIAGE_CHUNK_GRID)), 0, FOLIAGE_CHUNK_GRID - 1)
		var bidx: int = cz * FOLIAGE_CHUNK_GRID + cx
		chunk_xforms[bidx].append(Transform3D(basis, pt))
		chunk_customs[bidx].append(Color(1.0 if _rng.randf() < 0.5 else 0.0, _rng.randf(), _rng.randf(), 1.0))
		placed += 1

	_commit_foliage_chunks(layer_root, mesh, mat, chunk_xforms, chunk_customs, not use_cluster)
	return mat


func _scatter_clustered_flowers(
	node_name: String,
	tex: Texture2D,
	centers: Array[Vector3],
	count: int,
	card_size: Vector2,
	is_blue_glow: bool
) -> ShaderMaterial:
	var layer_root := Node3D.new()
	layer_root.name = node_name
	add_child(layer_root)

	var mesh: ArrayMesh = _make_camera_foliage_mesh(card_size, 22.0)
	var mat := ShaderMaterial.new()
	mat.shader = FOLIAGE_SHADER
	mat.set_shader_parameter("albedo_tex", tex)
	if is_blue_glow:
		mat.set_shader_parameter("blue_glow_mask", 1.0)
		mat.set_shader_parameter("night_glow_strength", 0.0)
	mesh.surface_set_material(0, mat)

	var bucket_count: int = FOLIAGE_CHUNK_GRID * FOLIAGE_CHUNK_GRID
	var chunk_xforms: Array[Array] = []
	var chunk_customs: Array[Array] = []
	for _bi: int in range(bucket_count):
		chunk_xforms.append([])
		chunk_customs.append([])

	var extent: float = PLAYABLE_EXTENT + 2.0
	var cam_yaw: float = deg_to_rad(45.0)
	var jitter_yaw: float = deg_to_rad(7.0)
	var placed: int = 0
	var guard: int = 0
	while placed < count and guard < count * 8:
		guard += 1
		var center: Vector3 = centers[_rng.randi_range(0, centers.size() - 1)]
		var ang: float = _rng.randf_range(0.0, TAU)
		var dist: float = _rng.randf_range(0.0, 3.2) * _rng.randf_range(0.4, 1.0)
		var pt := Vector3(center.x + cos(ang) * dist, 0.0, center.z + sin(ang) * dist)
		if _is_foliage_blocked(pt):
			continue
		var yaw: float = cam_yaw + _rng.randf_range(-jitter_yaw, jitter_yaw)
		var s: float = _rng.randf_range(0.85, 1.20)
		var basis := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s)
		var cx: int = clampi(int(((pt.x + extent) / (2.0 * extent)) * float(FOLIAGE_CHUNK_GRID)), 0, FOLIAGE_CHUNK_GRID - 1)
		var cz: int = clampi(int(((pt.z + extent) / (2.0 * extent)) * float(FOLIAGE_CHUNK_GRID)), 0, FOLIAGE_CHUNK_GRID - 1)
		var bidx: int = cz * FOLIAGE_CHUNK_GRID + cx
		chunk_xforms[bidx].append(Transform3D(basis, pt))
		chunk_customs[bidx].append(Color(1.0 if _rng.randf() < 0.5 else 0.0, _rng.randf(), _rng.randf(), 1.0))
		placed += 1

	_commit_foliage_chunks(layer_root, mesh, mat, chunk_xforms, chunk_customs, true)
	return mat


func _commit_foliage_chunks(
	layer_root: Node3D,
	mesh: ArrayMesh,
	mat: ShaderMaterial,
	chunk_xforms: Array[Array],
	chunk_customs: Array[Array],
	is_flower: bool
) -> void:
	for bidx: int in range(chunk_xforms.size()):
		var xforms: Array = chunk_xforms[bidx]
		var customs: Array = chunk_customs[bidx]
		if xforms.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = xforms.size()
		for i: int in range(xforms.size()):
			mm.set_instance_transform(i, xforms[i] as Transform3D)
			mm.set_instance_custom_data(i, customs[i] as Color)
		mm.visible_instance_count = xforms.size()

		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Chunk_%d" % bidx
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.multimesh = mm
		layer_root.add_child(mmi)

		_foliage_chunks.append({
			"mm": mm,
			"mmi": mmi,
			"full_count": xforms.size(),
			"mat": mat,
			"is_flower": is_flower,
		})


func apply_graphics_profile(cfg: Dictionary) -> void:
	var density: float = clampf(float(cfg.get("foliage_density", 1.0)), 0.15, 1.0)
	var scale_boost: float = clampf(float(cfg.get("foliage_scale_boost", 1.0)), 0.8, 1.5)
	var particles_ok: bool = bool(cfg.get("particles", true))
	var updated_mats: Dictionary = {}

	for ch: Dictionary in _foliage_chunks:
		var mm: MultiMesh = ch["mm"] as MultiMesh
		var full_cnt: int = int(ch["full_count"])
		var is_flw: bool = bool(ch["is_flower"])
		var eff_density: float = minf(1.0, density * 1.25) if is_flw else density
		if mm != null:
			mm.visible_instance_count = maxi(1, int(round(float(full_cnt) * eff_density)))
		var mat: ShaderMaterial = ch["mat"] as ShaderMaterial
		if mat != null and not updated_mats.has(mat):
			updated_mats[mat] = true
			mat.set_shader_parameter("card_scale", scale_boost)

	if _fireflies != null and is_instance_valid(_fireflies):
		_fireflies.visible = particles_ok
		_fireflies.amount_ratio = 1.0 if density >= 0.9 else 0.45
		if not particles_ok:
			_fireflies.emitting = false

	if _water_mat != null:
		_water_mat.set_shader_parameter("fast_water", 1.0 if bool(cfg.get("fast_water", false)) else 0.0)

	var show_inner_mist: bool = bool(cfg.get("inner_mist", true))
	for mn: Node3D in _inner_mist_nodes:
		if mn != null and is_instance_valid(mn):
			mn.visible = show_inner_mist


func get_foliage_stats() -> Dictionary:
	var vis_sum: int = 0
	var tot_sum: int = 0
	for ch: Dictionary in _foliage_chunks:
		var mm: MultiMesh = ch["mm"] as MultiMesh
		if mm != null:
			vis_sum += mm.visible_instance_count
		tot_sum += int(ch["full_count"])
	return {
		"chunks": _foliage_chunks.size(),
		"visible_cards": vis_sum,
		"total_cards": tot_sum,
	}


func _build_fireflies() -> void:
	_fireflies = GPUParticles3D.new()
	_fireflies.name = "NightFireflies"
	_fireflies.position = Vector3(0.0, 1.2, 0.0)
	_fireflies.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fireflies.amount = 65
	_fireflies.lifetime = 4.2
	_fireflies.emitting = false

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(22.0, 0.9, 22.0)
	pm.direction = Vector3(0.0, 0.4, 0.0)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.15
	pm.initial_velocity_max = 0.45
	pm.gravity = Vector3(0.0, 0.04, 0.0)
	pm.color = Color(1.0, 0.88, 0.45)
	_fireflies.process_material = pm

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.88, 0.42)
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.075, 0.075, 0.075)
	mesh.material = mat
	_fireflies.draw_pass_1 = mesh
	add_child(_fireflies)


func _spawn_nomad_starters() -> void:
	var plots_root: Node = get_node_or_null("StrongholdPlots")
	var unit_parent: Node = plots_root if plots_root != null else self
	for offset: Vector3 in [Vector3(-2.1, 0.0, 3.8), Vector3(2.1, 0.0, 3.8)]:
		var w: VillagerHarvester = VILLAGER_SCENE.instantiate() as VillagerHarvester
		w.configure_harvester(Vector3(0.0, 0.0, 3.0), "wood")
		unit_parent.add_child(w)
		w.global_position = offset
		w.command_stop()
	GameManager.recalculate_supply()


func _spawn_day_guards() -> void:
	var ws: WaveSpawner = get_tree().get_first_node_in_group("wave_spawner") as WaveSpawner
	if ws == null:
		return
	var spots: Array[Dictionary] = [
		{"type": "swarmer", "pos": Vector3(-16.5, 0.0, -4.5)},
		{"type": "raider", "pos": Vector3(4.5, 0.0, -17.5)},
		{"type": "raider", "pos": Vector3(-13.5, 0.0, 14.5)},
	]
	for sp: Dictionary in spots:
		ws.spawn_enemy(str(sp["type"]), sp["pos"] as Vector3, false, 1.0)


func _apply_preview_rts() -> void:
	GameManager.hero_selected = true
	var bm: BuildManager = get_tree().get_first_node_in_group("build_manager") as BuildManager
	if bm == null:
		return
	var keep: BuildPlot = bm.place_building(Vector3(-1.0, 0.0, -2.5), "town_hall", 0.0, true, true) as BuildPlot
	bm.place_building(Vector3(-5.2, 0.0, -2.0), "house", 0.0, true, true)
	bm.place_building(Vector3(3.6, 0.0, -8.0), "lumber_camp", 0.0, true, true)
	bm.place_building(Vector3(8.2, 0.0, -7.2), "stone_quarry", 0.0, true, true)
	bm.place_building(Vector3(-8.0, 0.0, -6.2), "windmill", 0.0, true, true)
	bm.place_building(Vector3(-8.2, 0.0, 1.4), "wheat_field", 0.0, true, true)
	bm.place_building(Vector3(-4.8, 0.0, 2.5), "barracks", 0.0, true, true)
	bm.place_building(Vector3(4.2, 0.0, -3.5), "archery", 0.0, true, true)
	var tower: BuildPlot = bm.place_building(Vector3(4.6, 0.0, 1.8), "watchtower", 0.0, true, true) as BuildPlot
	if tower != null:
		tower.build_or_upgrade(true, true)

	var plots_root: Node = get_node_or_null("StrongholdPlots")
	var unit_parent: Node = plots_root if plots_root != null else self
	if tower != null:
		for _gi: int in range(2):
			var ga: AllyGuard = GUARD_SCENE.instantiate() as AllyGuard
			ga.configure_unit("archer", tower.global_position, 2)
			unit_parent.add_child(ga)
			ga.global_position = tower.global_position + Vector3(0.0, 0.0, 1.6)
			tower.garrison_archer(ga)

	var sword_positions: Array[Vector3] = [Vector3(-2.6, 0.0, 5.2), Vector3(0.6, 0.0, 5.4)]
	var spawned_select: Array[Node3D] = []
	for sp_pos: Vector3 in sword_positions:
		var sw: AllyGuard = GUARD_SCENE.instantiate() as AllyGuard
		sw.configure_unit("swordsman", sp_pos, 1)
		unit_parent.add_child(sw)
		sw.global_position = sp_pos
		spawned_select.append(sw)

	var arch: AllyGuard = GUARD_SCENE.instantiate() as AllyGuard
	arch.configure_unit("archer", Vector3(2.6, 0.0, 4.8), 1)
	unit_parent.add_child(arch)
	arch.global_position = Vector3(2.6, 0.0, 4.8)
	spawned_select.append(arch)

	# Build a NW Lake Fishing Pier and send starter Worker 0 to fish on it
	var pier_pos: Vector3 = _find_lake_shore_spot(-2.38, 0.72)
	var pier: BuildPlot = bm.place_building(pier_pos, "fishing_pier", 0.0, true, true) as BuildPlot
	var workers: Array = get_tree().get_nodes_in_group("workers")
	if pier != null and not workers.is_empty():
		var first_w: VillagerHarvester = workers[0] as VillagerHarvester
		if first_w != null:
			first_w.global_position = pier.get_fishing_stand_pos()
			first_w.command_fish(pier)

	var hero: Node3D = get_tree().get_first_node_in_group("hero") as Node3D
	if hero != null:
		hero.global_position = Vector3(3.0, 0.0, 5.4)
	if keep != null and tower != null:
		var rts: Node = get_tree().get_first_node_in_group("rts_commands")
		if rts != null and rts.has_method("select_unit_list"):
			rts.call("select_unit_list", spawned_select)
	GameManager.recalculate_supply()


func _apply_preview_fishing() -> void:
	GameManager.hero_selected = true
	var bm: BuildManager = get_tree().get_first_node_in_group("build_manager") as BuildManager
	if bm == null:
		return
	bm.place_building(Vector3(-1.5, 0.0, -2.5), "town_hall", 0.0, true, true)
	bm.place_building(Vector3(3.6, 0.0, -7.8), "lumber_camp", 0.0, true, true)
	var pier_pos: Vector3 = _find_lake_shore_spot(-2.38, 0.68)
	var pier: BuildPlot = bm.place_building(pier_pos, "fishing_pier", 0.0, true, true) as BuildPlot
	var hero: Node3D = get_tree().get_first_node_in_group("hero") as Node3D
	if pier != null and hero != null:
		hero.global_position = pier.get_fishing_stand_pos()
		var fm: Node = get_tree().get_first_node_in_group("fishing_minigame")
		if fm != null and fm.has_method("start_fishing"):
			fm.call("start_fishing", pier, true)
	GameManager.recalculate_supply()


func _apply_preview_fire() -> void:
	GameManager.hero_selected = true
	GameManager.worker_auto_repair = false
	var bm: BuildManager = get_tree().get_first_node_in_group("build_manager") as BuildManager
	if bm == null:
		return
	bm.place_building(Vector3(-0.5, 0.0, -2.5), "town_hall", 0.0, true, true)
	var dmg_house: BuildPlot = bm.place_building(Vector3(-4.6, 0.0, -0.2), "house", 0.0, true, true) as BuildPlot
	bm.place_building(Vector3(4.2, 0.0, -6.5), "lumber_camp", 0.0, true, true)
	bm.place_building(Vector3(7.8, 0.0, -5.2), "stone_quarry", 0.0, true, true)
	bm.place_building(Vector3(-5.8, 0.0, -5.4), "windmill", 0.0, true, true)
	bm.place_building(Vector3(-8.2, 0.0, -1.6), "wheat_field", 0.0, true, true)
	var dmg_barracks: BuildPlot = bm.place_building(Vector3(3.4, 0.0, 1.4), "barracks", 0.0, true, true) as BuildPlot

	if dmg_house != null:
		dmg_house.take_damage(dmg_house.max_hp * 0.52)
	if dmg_barracks != null:
		dmg_barracks.take_damage(dmg_barracks.max_hp * 0.78)

	var workers: Array = get_tree().get_nodes_in_group("workers")
	if dmg_house != null and not workers.is_empty():
		var w0: VillagerHarvester = workers[0] as VillagerHarvester
		if w0 != null:
			w0.global_position = dmg_house.global_position + Vector3(1.65, 0.0, 1.35)
			w0.command_build_or_repair(dmg_house)
	var hero: Node3D = get_tree().get_first_node_in_group("hero") as Node3D
	if hero != null:
		hero.global_position = Vector3(-0.6, 0.0, 2.2)
	GameManager.recalculate_supply()


func _apply_preview_showcase() -> void:
	_apply_preview_rts()
	var rs: RelicSystem = get_tree().get_first_node_in_group("relic_system") as RelicSystem
	if rs != null:
		rs.grant_relic("vampiric_fang")
		rs.grant_relic("storm_sigil")
		rs.grant_relic("ember_heart")
		rs.grant_relic("merchants_pouch")
	GameManager.add_rune_charge(3)

	if "--preview-night" in OS.get_cmdline_user_args():
		var ws: WaveSpawner = get_tree().get_first_node_in_group("wave_spawner") as WaveSpawner
		if ws != null:
			ws.spawn_enemy("warden", Vector3(0.0, 0.0, -11.5), true, 1.0)
			ws.spawn_enemy("brute", Vector3(-11.0, 0.0, 0.5), true, 1.0)
			ws.spawn_enemy("archer", Vector3(2.8, 0.0, -12.8), true, 1.0)
			ws.spawn_enemy("swarmer", Vector3(-3.0, 0.0, 11.2), true, 1.0)
	else:
		var hero: Node3D = get_tree().get_first_node_in_group("hero") as Node3D
		if hero != null:
			hero.global_position = Vector3(0.0, 0.0, 2.55)


func _apply_preview_construction() -> void:
	var bm: Node = get_tree().get_first_node_in_group("build_manager")
	if bm != null and bm.has_method("place_building"):
		bm.call("place_building", Vector3(-1.0, 0.0, -2.5), "town_hall", 0.0, true, true, true)
		var wt: BuildPlot = bm.call("place_building", Vector3(4.5, 0.0, -3.0), "watchtower", 0.0, true, true, true) as BuildPlot
		if wt != null:
			wt.set_construction_preview(0.62)
		bm.call("place_building", Vector3(-3.6, 0.0, 2.8), "lumber_camp", 0.0, true, true, true)
		bm.call("place_building", Vector3(-8.8, 0.0, 1.8), "stone_quarry", 0.0, true, true, true)
		if "--preview-buildmode" in OS.get_cmdline_user_args():
			bm.call("set_build_mode", true)

	for wnode: Node in get_tree().get_nodes_in_group("wood_nodes").duplicate():
		if wnode is Node3D and (wnode as Node3D).global_position.length() < 18.5:
			wnode.call("hit_by_gatherer", 999.0, Vector3.RIGHT, false)
			break

	var rs: RelicSystem = get_tree().get_first_node_in_group("relic_system") as RelicSystem
	if rs != null:
		rs.grant_relic("vampiric_fang")
		rs.grant_relic("ember_heart")
	var hero: Node3D = get_tree().get_first_node_in_group("hero") as Node3D
	if hero != null:
		hero.global_position = Vector3(0.0, 0.0, 2.55)


func _apply_preview_lake() -> void:
	GameManager.hero_selected = true
	var hero: Node3D = get_tree().get_first_node_in_group("hero") as Node3D
	if hero != null:
		hero.global_position = LAKE_CENTER + Vector3(-4.4, 0.0, -2.5)


func _apply_preview_class(class_id: String) -> void:
	GameManager.select_hero_class(class_id)
	var bm: Node = get_tree().get_first_node_in_group("build_manager")
	if bm != null and bm.has_method("place_building"):
		bm.call("place_building", Vector3(-1.0, 0.0, -2.5), "town_hall", 0.0, true, true, true)
		bm.call("place_building", Vector3(4.5, 0.0, -3.5), "watchtower", 0.0, true, true, true)

	var hero: Node3D = get_tree().get_first_node_in_group("hero") as Node3D
	if hero != null:
		hero.global_position = Vector3(0.0, 0.0, 2.2)

	var ws: WaveSpawner = get_tree().get_first_node_in_group("wave_spawner") as WaveSpawner
	if ws != null:
		for offset: Vector3 in [Vector3(-1.4, 0.0, -2.6), Vector3(0.2, 0.0, -3.0), Vector3(1.5, 0.0, -2.4), Vector3(-0.3, 0.0, -1.6)]:
			ws.spawn_enemy("raider", offset, true, 1.0)

	if hero != null and hero.has_method("cast_skill"):
		hero.call("cast_skill", 1)
		hero.call("cast_skill", 2)


func _apply_preview_edge() -> void:
	GameManager.hero_selected = true
	var hero: Node3D = get_tree().get_first_node_in_group("hero") as Node3D
	if hero != null:
		hero.global_position = Vector3(-30.0, 0.0, 29.0)


func _build_border_mist() -> void:
	var mist_root := Node3D.new()
	mist_root.name = "BorderMist"
	add_child(mist_root)
	_mist_mats.clear()
	_inner_mist_nodes.clear()

	# Inner soft mist veil + outer thick misty woodland horizon walls
	var wall_rings: Array[Dictionary] = [
		{"dist": PLAYABLE_EXTENT + 2.2, "len": 88.0, "height": 7.5, "y": 3.4, "op": 0.42},
		{"dist": PLAYABLE_EXTENT + 8.5, "len": 110.0, "height": 12.0, "y": 5.4, "op": 0.80},
	]
	for ring_idx: int in range(wall_rings.size()):
		var ring: Dictionary = wall_rings[ring_idx]
		var d: float = float(ring["dist"])
		var mat := ShaderMaterial.new()
		mat.shader = BORDER_MIST_SHADER
		mat.set_shader_parameter("mist_opacity", float(ring["op"]))
		mat.set_shader_parameter("is_ground_sheet", 0.0)
		_mist_mats.append(mat)
		var quad := QuadMesh.new()
		quad.size = Vector2(float(ring["len"]), float(ring["height"]))
		quad.material = mat
		var sides: Array[Dictionary] = [
			{"pos": Vector3(0.0, float(ring["y"]), d), "rot_y": 0.0},
			{"pos": Vector3(0.0, float(ring["y"]), -d), "rot_y": 180.0},
			{"pos": Vector3(d, float(ring["y"]), 0.0), "rot_y": 90.0},
			{"pos": Vector3(-d, float(ring["y"]), 0.0), "rot_y": -90.0},
		]
		for sdef: Dictionary in sides:
			var mi := MeshInstance3D.new()
			mi.mesh = quad
			mi.position = sdef["pos"] as Vector3
			mi.rotation_degrees.y = float(sdef["rot_y"])
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mist_root.add_child(mi)
			if ring_idx == 0:
				_inner_mist_nodes.append(mi)

	# Ground-hugging perimeter rolling mist sheets (UV.y = 0 faces inward toward grass)
	var sheet_mat := ShaderMaterial.new()
	sheet_mat.shader = BORDER_MIST_SHADER
	sheet_mat.set_shader_parameter("mist_opacity", 0.68)
	sheet_mat.set_shader_parameter("is_ground_sheet", 1.0)
	sheet_mat.set_shader_parameter("noise_scale", 2.4)
	_mist_mats.append(sheet_mat)
	var sheet_mesh := PlaneMesh.new()
	sheet_mesh.size = Vector2(118.0, 26.0)
	sheet_mesh.material = sheet_mat
	var sd_off: float = PLAYABLE_EXTENT + 12.0
	var sheet_sides: Array[Dictionary] = [
		{"pos": Vector3(0.0, 0.55, sd_off), "rot_y": 0.0},
		{"pos": Vector3(0.0, 0.55, -sd_off), "rot_y": 180.0},
		{"pos": Vector3(sd_off, 0.55, 0.0), "rot_y": 90.0},
		{"pos": Vector3(-sd_off, 0.55, 0.0), "rot_y": -90.0},
	]
	for ss: Dictionary in sheet_sides:
		var smi := MeshInstance3D.new()
		smi.mesh = sheet_mesh
		smi.position = ss["pos"] as Vector3
		smi.rotation_degrees.y = float(ss["rot_y"])
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mist_root.add_child(smi)

	# ~72 non-harvestable silhouette pines peeking softly out of the border mist
	var outer_spots: Array[Vector3] = []
	var attempts: int = 0
	var inner_lim: float = PLAYABLE_EXTENT + 1.4
	var outer_lim: float = PLAYABLE_EXTENT + 17.5
	while outer_spots.size() < 72 and attempts < 900:
		attempts += 1
		var ox: float = _rng.randf_range(-outer_lim, outer_lim)
		var oz: float = _rng.randf_range(-outer_lim, outer_lim)
		if absf(ox) < inner_lim and absf(oz) < inner_lim:
			continue
		var cand := Vector3(ox, 0.0, oz)
		var too_close: bool = false
		for p: Vector3 in outer_spots:
			if p.distance_to(cand) < 4.4:
				too_close = true
				break
		if too_close:
			continue
		outer_spots.append(cand)
		var pine_vis: Node3D = PINE_TREE_GLB.instantiate() as Node3D
		var sc: float = _rng.randf_range(1.05, 1.55)
		pine_vis.position = cand
		pine_vis.rotation_degrees.y = _rng.randf_range(0.0, 360.0)
		pine_vis.scale = Vector3.ONE * sc
		mist_root.add_child(pine_vis)


func _update_mist_tint(normalized_time: float) -> void:
	var sat: Dictionary = DayNightSystem.sample_atmosphere(normalized_time)
	var fog_col: Color = sat["fog_col"] as Color
	var nf: float = DayNightSystem.compute_night_factor(normalized_time)
	var day_mist := Color(0.80, 0.89, 0.85, 1.0)
	var night_mist := Color(0.22, 0.28, 0.44, 1.0)
	var base_mist: Color = day_mist.lerp(night_mist, nf)
	var mist_col: Color = base_mist.lerp(fog_col, 0.55)
	mist_col.a = 1.0
	if _ground_mat != null:
		_ground_mat.set_shader_parameter("mist_color", mist_col)
	for m: ShaderMaterial in _mist_mats:
		if m != null:
			m.set_shader_parameter("mist_color", mist_col)


func _on_time_of_day_updated(normalized_time: float, _phase: String, _day_number: int) -> void:
	var nf: float = DayNightSystem.compute_night_factor(normalized_time)
	var glow_u: float = clampf((nf - 0.38) / 0.57, 0.0, 1.0)
	var blue_glow: float = 1.15 * glow_u * glow_u * (3.0 - 2.0 * glow_u)
	if _blue_flower_mat != null:
		_blue_flower_mat.set_shader_parameter("night_glow_strength", blue_glow)
	if _fireflies != null:
		var particles_ok: bool = bool(GraphicsManager.get_current_config().get("particles", true))
		_fireflies.visible = particles_ok
		_fireflies.emitting = (particles_ok and nf > 0.42)
	_update_mist_tint(normalized_time)
