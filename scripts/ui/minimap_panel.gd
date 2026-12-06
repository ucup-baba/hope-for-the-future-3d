class_name MinimapPanel
extends Control

## Live Tactical Warcraft/AoE Minimap drawing terrain, Runehold Lake, forests, Gold Veins,
## Stone outcrops, Buildings, Hero, Workers, Army units, Enemies, and camera viewport frame.
## Right-click sends selected units / sets rally point cleanly.

const MAP_EXTENT: float = 36.0

var _accum: float = 0.0
var _pointer_dragging: bool = false
var _drag_started_pt: Vector2 = Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group("minimap_panel")


func _process(delta: float) -> void:
	_accum += delta
	var interval: float = 0.22 if (GraphicsManager.current_preset in ["ultra_low", "low"]) else 0.10
	if _accum >= interval:
		_accum = 0.0
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		GraphicsManager.notify_touch_seen()
		if st.pressed:
			_pointer_dragging = true
			_drag_started_pt = st.position
			_pan_camera_to_px(st.position)
			accept_event()
		else:
			if _pointer_dragging and st.position.distance_to(_drag_started_pt) <= 12.0:
				var wpos: Vector3 = _px_to_world(st.position)
				var rts: Node = get_tree().get_first_node_in_group("rts_commands")
				if rts != null and rts.has_method("issue_minimap_command"):
					var has_order: bool = not rts.get("selected_units").is_empty() or (rts.get("selected_building") != null)
					rts.call("issue_minimap_command", wpos, has_order)
			_pointer_dragging = false
			accept_event()
		return
	elif event is InputEventScreenDrag:
		if _pointer_dragging:
			_pan_camera_to_px((event as InputEventScreenDrag).position)
			accept_event()
		return
	elif event is InputEventMouseMotion:
		if _pointer_dragging and (event as InputEventMouseMotion).device != InputEvent.DEVICE_ID_EMULATION:
			_pan_camera_to_px((event as InputEventMouseMotion).position)
			accept_event()
		return
	if not (event is InputEventMouseButton):
		return
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb.device == InputEvent.DEVICE_ID_EMULATION and GraphicsManager.is_touch_ui_active():
		return
	if not mb.pressed:
		_pointer_dragging = false
		return
	if mb.button_index == MOUSE_BUTTON_LEFT:
		_pointer_dragging = true
		_drag_started_pt = mb.position
	var wpos_m: Vector3 = _px_to_world(mb.position)
	var rts_m: Node = get_tree().get_first_node_in_group("rts_commands")
	if rts_m != null and rts_m.has_method("issue_minimap_command"):
		rts_m.call("issue_minimap_command", wpos_m, mb.button_index == MOUSE_BUTTON_RIGHT)
		accept_event()


func _pan_camera_to_px(px: Vector2) -> void:
	var wpos: Vector3 = _px_to_world(px)
	var cam_rig: IsoCamera = get_viewport().get_camera_3d().get_parent() as IsoCamera if (get_viewport() != null and get_viewport().get_camera_3d() != null) else null
	if cam_rig != null and cam_rig.has_method("pan_to_world"):
		cam_rig.pan_to_world(wpos)


func _world_to_px(wpos: Vector3) -> Vector2:
	var u: float = clampf((wpos.x + MAP_EXTENT) / (2.0 * MAP_EXTENT), 0.0, 1.0)
	var v: float = clampf((wpos.z + MAP_EXTENT) / (2.0 * MAP_EXTENT), 0.0, 1.0)
	return Vector2(u * size.x, v * size.y)


func _px_to_world(px: Vector2) -> Vector3:
	var u: float = clampf(px.x / maxf(1.0, size.x), 0.0, 1.0)
	var v: float = clampf(px.y / maxf(1.0, size.y), 0.0, 1.0)
	return Vector3((u * 2.0 - 1.0) * MAP_EXTENT, 0.0, (v * 2.0 - 1.0) * MAP_EXTENT)


func _draw() -> void:
	# Background forest meadow + subtle border frame
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.14, 0.25, 0.14, 0.96), true)

	# Lake body
	var lake_px: Vector2 = _world_to_px(WorldBuilder.LAKE_CENTER)
	var lake_rad: float = (4.8 / (2.0 * MAP_EXTENT)) * minf(size.x, size.y)
	draw_circle(lake_px, lake_rad, Color(0.18, 0.48, 0.56, 0.95))

	# Pine trees (dark forest green dots)
	for n: Node in get_tree().get_nodes_in_group("wood_nodes"):
		if n is Node3D and is_instance_valid(n):
			draw_rect(Rect2(_world_to_px((n as Node3D).global_position) - Vector2(1, 1), Vector2(2, 2)), Color(0.08, 0.36, 0.14, 0.85))

	# Stone & Gold veins
	for n: Node in get_tree().get_nodes_in_group("stone_nodes"):
		if n is Node3D and is_instance_valid(n):
			draw_rect(Rect2(_world_to_px((n as Node3D).global_position) - Vector2(1.5, 1.5), Vector2(3, 3)), Color(0.62, 0.68, 0.74, 0.90))
	for n: Node in get_tree().get_nodes_in_group("gold_nodes"):
		if n is Node3D and is_instance_valid(n):
			draw_rect(Rect2(_world_to_px((n as Node3D).global_position) - Vector2(1.5, 1.5), Vector2(3.5, 3.5)), Color(1.0, 0.84, 0.24, 0.95))

	# Buildings (Team Biru vs Tim Merah in PvP, Sanctuary Keep/Structures in Solo)
	for n: Node in get_tree().get_nodes_in_group("build_plots"):
		if not (n is BuildPlot) or not is_instance_valid(n) or (n as BuildPlot).is_destroyed:
			continue
		var bp: BuildPlot = n as BuildPlot
		var p: Vector2 = _world_to_px(bp.global_position)
		var is_keep: bool = (bp.building_id == "town_hall")
		var sz: float = 7.0 if is_keep else 4.5
		var col: Color = Color(1.0, 0.86, 0.28) if is_keep else Color(0.32, 0.74, 0.98)
		if GameManager.is_pvp_mode():
			if bp.team_id == 0:
				col = Color(0.45, 0.90, 1.0) if is_keep else Color(0.24, 0.58, 1.0)
			else:
				col = Color(1.0, 0.45, 0.26) if is_keep else Color(0.96, 0.26, 0.24)
		draw_rect(Rect2(p - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)), col, true)
		if bp.fire_severity >= 2:
			draw_rect(Rect2(p - Vector2(sz * 0.5 + 2.0, sz * 0.5 + 2.0), Vector2(sz + 4.0, sz + 4.0)), Color(1.0, 0.24, 0.16), false, 1.6)
		elif bp.fire_severity == 1:
			draw_rect(Rect2(p - Vector2(sz * 0.5 + 1.5, sz * 0.5 + 1.5), Vector2(sz + 3.0, sz + 3.0)), Color(1.0, 0.60, 0.18), false, 1.3)

	# Workers & Combat Troops
	for n: Node in get_tree().get_nodes_in_group("workers"):
		if n is Node3D and is_instance_valid(n) and n.get("_dead") != true:
			var wcol: Color = Color(0.96, 0.72, 0.26)
			if GameManager.is_pvp_mode():
				wcol = Color(0.45, 0.74, 1.0) if int(n.get("team_id")) == 0 else Color(1.0, 0.48, 0.36)
			draw_circle(_world_to_px((n as Node3D).global_position), 2.2, wcol)
	for n: Node in get_tree().get_nodes_in_group("allies"):
		if n is Node3D and is_instance_valid(n) and n.get("_dead") != true:
			var is_arch: bool = (str(n.get("unit_role")) == "archer")
			var acol: Color = Color(0.36, 0.96, 0.56) if is_arch else Color(0.36, 0.68, 1.0)
			if GameManager.is_pvp_mode():
				acol = Color(0.28, 0.68, 1.0) if int(n.get("team_id")) == 0 else Color(1.0, 0.30, 0.28)
			draw_circle(_world_to_px((n as Node3D).global_position), 2.4, acol)

	# Enemies (Red)
	for n: Node in get_tree().get_nodes_in_group("enemies"):
		if n is Node3D and is_instance_valid(n) and n.get("_dead") != true:
			draw_circle(_world_to_px((n as Node3D).global_position), 2.6, Color(1.0, 0.28, 0.28))

	# Heroes
	var heroes: Array = get_tree().get_nodes_in_group("heroes")
	if not heroes.is_empty():
		for hn: Node in heroes:
			if hn is Node3D and is_instance_valid(hn) and hn.get("_dead") != true:
				var hp: Vector2 = _world_to_px((hn as Node3D).global_position)
				var is_loc: bool = bool(hn.get("is_local_controlled"))
				var htid: int = int(hn.get("team_id"))
				var ring_c: Color = GameManager.get_team_color(htid) if GameManager.is_pvp_mode() else Color.WHITE
				draw_circle(hp, 4.2 if is_loc else 3.6, ring_c)
				if is_loc:
					draw_circle(hp, 2.5, Color(1.0, 1.0, 1.0))
	else:
		var hero: Node3D = get_tree().get_first_node_in_group("hero") as Node3D
		if hero != null and is_instance_valid(hero):
			draw_circle(_world_to_px(hero.global_position), 3.4, Color(1.0, 1.0, 1.0))

	# Camera focus frame
	var cam_rig: Node3D = get_tree().get_first_node_in_group("hero") as Node3D
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null and cam_rig != null:
		var cp: Vector2 = _world_to_px(cam_rig.global_position)
		draw_rect(Rect2(cp - Vector2(18, 14), Vector2(36, 28)), Color(1.0, 1.0, 1.0, 0.45), false, 1.0)
