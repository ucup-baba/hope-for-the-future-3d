class_name RTSCommandManager
extends Node3D

## Warcraft III / Age of Empires Hybrid RTS Command Manager:
## - LMB Drag (>12px): Marquee green selection box over friendly Workers, Swordsmen, Archers.
## - LMB Click: Selects clicked friendly unit (double-click selects all of same type) or Building,
##   executes [X] Attack-Move, or triggers Hero LMB attack on open ground / enemies.
## - Smart RMB: Set Rally Point on selected trainable building; otherwise Attack Enemy, Garrison
##   Watchtower, Build/Repair structure, Gather Wood/Stone/Gold/Wheat, Fish at Lake, or Move.
## - Hotkeys: [F2] All Troops, [F3] Idle Worker, [X] Attack-Move, [H] Hold, [G] Follow/Eject,
##   [C] Stop, [Ctrl+1..4] / [1..4] Control Groups, [Esc] Cancel/Deselect.

const HIT_SPARKS_SCENE: PackedScene = preload("res://scenes/vfx/hit_sparks.tscn")

var selected_units: Array[Node3D] = []
var selected_building: BuildPlot = null
var control_groups: Dictionary = {}
var command_mode: String = "" # "" or "attack_move"

var _dragging: bool = false
var _drag_start: Vector2 = Vector2.ZERO
var _drag_end: Vector2 = Vector2.ZERO
var _lmb_down: bool = false
var _lmb_hold_sec: float = 0.0
var _last_click_time: float = -10.0
var _last_clicked_unit: Node3D = null

var _marquee_layer: CanvasLayer = null
var _marquee_rect: ColorRect = null


func _ready() -> void:
	add_to_group("rts_commands")
	_init_marquee_overlay()
	EventBus.run_ended.connect(func(_v: bool, _s: Dictionary) -> void: clear_selection())


func _init_marquee_overlay() -> void:
	_marquee_layer = CanvasLayer.new()
	_marquee_layer.layer = 15
	add_child(_marquee_layer)

	_marquee_rect = ColorRect.new()
	_marquee_rect.visible = false
	_marquee_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marquee_rect.color = Color(0.24, 0.94, 0.46, 0.22)
	var border := ReferenceRect.new()
	border.set_anchors_preset(Control.PRESET_FULL_RECT)
	border.border_color = Color(0.36, 1.0, 0.56, 0.92)
	border.border_width = 2.0
	border.editor_only = false
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marquee_rect.add_child(border)
	_marquee_layer.add_child(_marquee_rect)


func _process(delta: float) -> void:
	var fm: Node = get_tree().get_first_node_in_group("fishing_minigame")
	if GameManager.run_state != "playing" or get_tree().paused or (fm != null and bool(fm.call("is_active"))):
		_cancel_drag()
		return
	_prune_selection()

	if _lmb_down and not _dragging:
		var mpos: Vector2 = get_viewport().get_mouse_position()
		if mpos.distance_to(_drag_start) > 12.0:
			_dragging = true
			_drag_end = mpos
			_update_marquee_visual()
		else:
			_lmb_hold_sec += delta
			if _lmb_hold_sec >= 0.22 and not GameManager.build_mode_active and command_mode == "":
				var over_ui: bool = (get_viewport().gui_get_hovered_control() != null)
				if not over_ui:
					var h: Node = get_tree().get_first_node_in_group("hero")
					if h != null and h.has_method("trigger_basic_attack_from_rts"):
						h.call("trigger_basic_attack_from_rts")


func is_lmb_claimed() -> bool:
	return _dragging or command_mode != "" or _lmb_down


func _unhandled_input(event: InputEvent) -> void:
	var fm: Node = get_tree().get_first_node_in_group("fishing_minigame")
	if GameManager.run_state != "playing" or get_tree().paused or (fm != null and bool(fm.call("is_active"))):
		return
	if (event is InputEventMouseButton or event is InputEventMouseMotion) and event.device == InputEvent.DEVICE_ID_EMULATION and GraphicsManager.is_touch_ui_active():
		return

	if event is InputEventMouseMotion and _lmb_down:
		_drag_end = (event as InputEventMouseMotion).position
		if not _dragging and _drag_end.distance_to(_drag_start) > 12.0:
			_dragging = true
		if _dragging:
			_update_marquee_visual()
			get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if GameManager.build_mode_active:
			return
		var over_ui: bool = (get_viewport().gui_get_hovered_control() != null)
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if over_ui:
					return
				_lmb_down = true
				_lmb_hold_sec = 0.0
				_dragging = false
				_drag_start = mb.position
				_drag_end = mb.position
				get_viewport().set_input_as_handled()
			else:
				if not _lmb_down:
					return
				var was_drag: bool = _dragging or mb.position.distance_to(_drag_start) > 12.0
				var start_p: Vector2 = _drag_start
				var end_p: Vector2 = mb.position
				_cancel_drag()
				if was_drag:
					_select_in_marquee(start_p, end_p)
				else:
					_handle_left_click(end_p)
				get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed and not over_ui:
			_handle_right_click(mb.position)
			get_viewport().set_input_as_handled()
		return

	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if not kev.pressed or kev.echo:
			return
		if _handle_hotkey(kev):
			get_viewport().set_input_as_handled()


func _handle_hotkey(kev: InputEventKey) -> bool:
	match kev.keycode:
		KEY_F2:
			select_all_combat_troops()
			return true
		KEY_F3:
			select_next_idle_worker()
			return true
		KEY_X:
			if _has_combat_unit_selected():
				command_mode = "" if command_mode == "attack_move" else "attack_move"
				EventBus.command_mode_changed.emit(command_mode)
				EventBus.status_banner_requested.emit(
					"Attack-Move [X]: Click destination" if command_mode == "attack_move" else "Command Cancelled",
					Color(1.0, 0.72, 0.34)
				)
				return true
		KEY_H:
			if not selected_units.is_empty():
				issue_command_card_action("hold")
				return true
		KEY_G:
			if selected_building != null and is_instance_valid(selected_building) and selected_building.building_id == "watchtower":
				issue_command_card_action("eject")
				return true
			if not selected_units.is_empty():
				issue_command_card_action("follow")
				return true
		KEY_C:
			if not selected_units.is_empty():
				issue_command_card_action("stop")
				return true
		KEY_ESCAPE:
			if command_mode != "":
				command_mode = ""
				EventBus.command_mode_changed.emit("")
				return true
			if not selected_units.is_empty() or selected_building != null:
				clear_selection()
				return true

	if not GameManager.build_mode_active:
		var g_idx: int = int(kev.keycode) - int(KEY_1) + 1
		if g_idx >= 1 and g_idx <= 4:
			if kev.ctrl_pressed:
				_save_control_group(g_idx)
			else:
				_recall_control_group(g_idx)
			return true
	return false


func _cancel_drag() -> void:
	_lmb_down = false
	_dragging = false
	_lmb_hold_sec = 0.0
	if _marquee_rect != null:
		_marquee_rect.visible = false


func _update_marquee_visual() -> void:
	if _marquee_rect == null:
		return
	var tl := Vector2(minf(_drag_start.x, _drag_end.x), minf(_drag_start.y, _drag_end.y))
	var sz := Vector2(absf(_drag_end.x - _drag_start.x), absf(_drag_end.y - _drag_start.y))
	_marquee_rect.position = tl
	_marquee_rect.size = sz
	_marquee_rect.visible = true


func _handle_left_click(screen_pos: Vector2) -> void:
	var ground_pt: Vector3 = _screen_to_ground(screen_pos)
	if command_mode == "attack_move":
		command_mode = ""
		EventBus.command_mode_changed.emit("")
		_issue_attack_move(ground_pt)
		return

	var clicked_unit: Node3D = _pick_unit_near_screen(screen_pos, 32.0)
	if clicked_unit != null:
		var now_t: float = float(Time.get_ticks_msec()) * 0.001
		if clicked_unit == _last_clicked_unit and (now_t - _last_click_time) <= 0.36:
			_select_all_matching_type(clicked_unit)
		else:
			select_unit_list([clicked_unit])
		_last_clicked_unit = clicked_unit
		_last_click_time = now_t
		return

	var clicked_bldg: BuildPlot = _pick_building_near_ground(ground_pt, GameManager.local_team_id)
	if clicked_bldg != null:
		select_building(clicked_bldg)
		return

	# Open ground or enemy clicked: clear building highlight & fire Hero basic attack!
	if selected_building != null:
		select_building(null)
	var hero: Node = get_tree().get_first_node_in_group("hero")
	if hero != null and hero.has_method("trigger_basic_attack_from_rts"):
		hero.call("trigger_basic_attack_from_rts")


func touch_update_marquee(active: bool, start_px: Vector2, end_px: Vector2) -> void:
	if not active:
		if _marquee_rect != null:
			_marquee_rect.visible = false
		return
	_drag_start = start_px
	_drag_end = end_px
	_update_marquee_visual()


func touch_select_in_marquee(start_px: Vector2, end_px: Vector2) -> void:
	if _marquee_rect != null:
		_marquee_rect.visible = false
	_select_in_marquee(start_px, end_px)


func touch_smart_tap(screen_pos: Vector2, allow_hero_tap_move: bool) -> void:
	var ground_pt: Vector3 = _screen_to_ground(screen_pos)
	if command_mode == "attack_move":
		command_mode = ""
		EventBus.command_mode_changed.emit("")
		_issue_attack_move(ground_pt)
		return

	var clicked_unit: Node3D = _pick_unit_near_screen(screen_pos, 42.0)
	if clicked_unit != null:
		var now_t: float = float(Time.get_ticks_msec()) * 0.001
		if clicked_unit == _last_clicked_unit and (now_t - _last_click_time) <= 0.38:
			_select_all_matching_type(clicked_unit)
		else:
			select_unit_list([clicked_unit])
		_last_clicked_unit = clicked_unit
		_last_click_time = now_t
		return

	var clicked_bldg: BuildPlot = _pick_building_near_ground(ground_pt, GameManager.local_team_id)
	if clicked_bldg != null and clicked_bldg.level > 0 and not clicked_bldg.is_destroyed and clicked_bldg.current_hp >= clicked_bldg.max_hp - 1.0:
		select_building(clicked_bldg)
		return

	if not selected_units.is_empty():
		_handle_right_click(screen_pos)
		return

	if selected_building != null and is_instance_valid(selected_building) and selected_building.team_id == GameManager.local_team_id and not selected_building.get_trainable_units().is_empty():
		_handle_right_click(screen_pos)
		return

	if clicked_bldg != null:
		select_building(clicked_bldg)
		return

	if selected_building != null:
		select_building(null)

	var hero: Node = get_tree().get_first_node_in_group("hero")
	var enemy: Node3D = _pick_enemy_near_screen(screen_pos, 46.0)
	if enemy != null and hero != null:
		var dir_e: Vector3 = enemy.global_position - (hero as Node3D).global_position
		dir_e.y = 0.0
		if dir_e.length_squared() > 0.01:
			hero.set("_aim_dir", dir_e.normalized())
		if hero.has_method("trigger_basic_attack_preview") and float(hero.get("_attack_cd")) <= 0.0:
			hero.call("_perform_basic_attack")
		return

	if allow_hero_tap_move and hero != null and hero.has_method("set_touch_move_target"):
		hero.call("set_touch_move_target", ground_pt)
		_spawn_ground_ping(ground_pt, Color(0.42, 0.92, 1.0))


func _handle_right_click(screen_pos: Vector2) -> void:
	if command_mode != "":
		command_mode = ""
		EventBus.command_mode_changed.emit("")

	var ground_pt: Vector3 = _screen_to_ground(screen_pos)
	if selected_building != null and is_instance_valid(selected_building):
		if selected_building.team_id == GameManager.local_team_id and not selected_building.get_trainable_units().is_empty():
			if NetworkManager.net_mode == "lan_guest" and selected_building.net_id > 0:
				NetworkManager.send_command({"t": "set_rally", "b_id": selected_building.net_id, "x": ground_pt.x, "z": ground_pt.z})
			selected_building.set_rally_point(ground_pt)
			_spawn_ground_ping(ground_pt, Color(0.36, 0.96, 0.56))
			EventBus.status_banner_requested.emit("Rally Point Set", Color(0.55, 0.96, 0.65))
		return

	if selected_units.is_empty():
		return

	# Priority 1: Enemy target (including opposing team troops, Hero, or Buildings!)
	var enemy: Node3D = _pick_enemy_near_screen(screen_pos, 42.0)
	if enemy != null:
		_issue_attack_target(enemy)
		_spawn_ground_ping(enemy.global_position, Color(1.0, 0.34, 0.28))
		return

	# Priority 2: Friendly Building (Watchtower Garrison OR Repair OR Wheat)
	var bldg: BuildPlot = _pick_building_near_ground(ground_pt, GameManager.local_team_id)
	if bldg != null:
		if bldg.building_id == "watchtower" and not bldg.is_destroyed and not bldg.is_constructing:
			if NetworkManager.net_mode == "lan_guest" and bldg.net_id > 0:
				NetworkManager.send_command({"t": "rts_garrison", "u_ids": _pack_unit_ids(), "b_id": bldg.net_id})
			var sent_garrison: bool = false
			for u: Node3D in selected_units:
				if u is AllyGuard and (u as AllyGuard).unit_role == "archer":
					(u as AllyGuard).command_garrison(bldg)
					sent_garrison = true
			if sent_garrison:
				_spawn_ground_ping(bldg.global_position, Color(0.45, 0.88, 1.0))
				return
		if not bldg.is_constructing and not bldg.is_destroyed and bldg.current_hp < bldg.max_hp - 1.0:
			if NetworkManager.net_mode == "lan_guest" and bldg.net_id > 0:
				NetworkManager.send_command({"t": "rts_repair", "u_ids": _pack_unit_ids(), "b_id": bldg.net_id})
			var sent_work: bool = false
			for u: Node3D in selected_units:
				if u is VillagerHarvester:
					(u as VillagerHarvester).command_build_or_repair(bldg)
					sent_work = true
			if sent_work:
				_spawn_ground_ping(bldg.global_position, Color(1.0, 0.84, 0.34))
				return
		if bldg.building_id == "wheat_field" and not bldg.is_destroyed and not bldg.is_constructing:
			if NetworkManager.net_mode == "lan_guest" and bldg.net_id > 0:
				NetworkManager.send_command({"t": "rts_gather_pos", "u_ids": _pack_unit_ids(), "x": bldg.global_position.x, "z": bldg.global_position.z, "kind": "wheat"})
			var sent_farm: bool = false
			for u: Node3D in selected_units:
				if u is VillagerHarvester:
					(u as VillagerHarvester).command_gather(bldg)
					sent_farm = true
			if sent_farm:
				_spawn_ground_ping(bldg.global_position, Color(1.0, 0.84, 0.34))
				return

	# Priority 3: Friendly Fishing Pier or Lake Edge -> Workers Fish (requires own team Fishing Pier!)
	var pier_target: Node3D = _pick_nearest_in_group("fishing_piers", ground_pt, 3.2, GameManager.local_team_id)
	if pier_target != null or WorldBuilder.lake_sdf(Vector2(ground_pt.x, ground_pt.z)) < 1.35:
		var best_pier: Node3D = pier_target if pier_target != null else _pick_nearest_in_group("fishing_piers", ground_pt, 24.0, GameManager.local_team_id)
		if best_pier != null:
			if NetworkManager.net_mode == "lan_guest":
				NetworkManager.send_command({"t": "rts_fish", "u_ids": _pack_unit_ids(), "b_id": int(best_pier.get("net_id"))})
			var sent_fish: bool = false
			for u: Node3D in selected_units:
				if u is VillagerHarvester:
					(u as VillagerHarvester).command_fish(best_pier)
					sent_fish = true
			if sent_fish:
				_spawn_ground_ping(best_pier.global_position, Color(0.42, 0.94, 1.0))
				EventBus.status_banner_requested.emit("Worker assigned to Fishing Pier!", Color(0.45, 0.94, 1.0))
				return
		else:
			EventBus.status_banner_requested.emit("Build a Fishing Pier at the Lake shore first!", Color(1.0, 0.78, 0.34))
			return

	# Priority 4: Resource Node (Wood / Stone / Gold)
	var res_target: Node3D = _pick_nearest_in_group("resource_nodes", ground_pt, 2.2)
	if res_target != null and res_target.get("is_depleted") != true:
		if NetworkManager.net_mode == "lan_guest":
			NetworkManager.send_command({"t": "rts_gather_pos", "u_ids": _pack_unit_ids(), "x": res_target.global_position.x, "z": res_target.global_position.z, "kind": "any"})
		var sent_gather: bool = false
		for u: Node3D in selected_units:
			if u is VillagerHarvester:
				(u as VillagerHarvester).command_gather(res_target)
				sent_gather = true
		if sent_gather:
			_spawn_ground_ping(res_target.global_position, Color(0.95, 0.82, 0.36))
			return

	# Priority 5: Formation Move on Ground
	_issue_formation_move(ground_pt)
	_spawn_ground_ping(ground_pt, Color(0.32, 0.96, 0.52))


func _pack_unit_ids() -> Array[int]:
	var ids: Array[int] = []
	for u: Node3D in selected_units:
		if is_instance_valid(u):
			var nid: int = int(u.get("net_id"))
			if nid > 0:
				ids.append(nid)
	return ids


func _issue_formation_move(center: Vector3) -> void:
	if NetworkManager.net_mode == "lan_guest":
		NetworkManager.send_command({"t": "rts_move", "u_ids": _pack_unit_ids(), "x": center.x, "z": center.z, "atk": false})
		return
	var count: int = selected_units.size()
	var cols: int = maxi(1, int(ceil(sqrt(float(count)))))
	for i: int in range(count):
		var u: Node3D = selected_units[i]
		if not is_instance_valid(u):
			continue
		var row_i: int = int(i / cols)
		var col_i: int = i % cols
		var offset := Vector3((float(col_i) - float(cols - 1) * 0.5) * 1.45, 0.0, float(row_i) * 1.45)
		var pt: Vector3 = center + offset
		if u.has_method("command_move"):
			u.call("command_move", pt)


func _issue_attack_move(center: Vector3) -> void:
	_spawn_ground_ping(center, Color(1.0, 0.36, 0.30))
	if NetworkManager.net_mode == "lan_guest":
		NetworkManager.send_command({"t": "rts_move", "u_ids": _pack_unit_ids(), "x": center.x, "z": center.z, "atk": true})
		return
	var count: int = selected_units.size()
	var cols: int = maxi(1, int(ceil(sqrt(float(count)))))
	for i: int in range(count):
		var u: Node3D = selected_units[i]
		if not is_instance_valid(u):
			continue
		var row_i: int = int(i / cols)
		var col_i: int = i % cols
		var offset := Vector3((float(col_i) - float(cols - 1) * 0.5) * 1.45, 0.0, float(row_i) * 1.45)
		if u.has_method("command_attack_move"):
			u.call("command_attack_move", center + offset)
		elif u.has_method("command_move"):
			u.call("command_move", center + offset)


func _issue_attack_target(enemy: Node3D) -> void:
	if NetworkManager.net_mode == "lan_guest":
		NetworkManager.send_command({
			"t": "rts_atk_pos",
			"u_ids": _pack_unit_ids(),
			"x": enemy.global_position.x,
			"z": enemy.global_position.z,
		})
		return
	for u: Node3D in selected_units:
		if not is_instance_valid(u):
			continue
		if u.has_method("command_attack_target"):
			u.call("command_attack_target", enemy)


func select_unit_list(units: Array[Node3D]) -> void:
	if selected_building != null and is_instance_valid(selected_building):
		selected_building.set_selected(false)
	selected_building = null
	for old_u: Node3D in selected_units:
		if is_instance_valid(old_u) and old_u.has_method("set_selected"):
			old_u.call("set_selected", false)
	selected_units.clear()
	for u: Node3D in units:
		if u != null and is_instance_valid(u) and u.get("_dead") != true:
			if u.has_method("is_garrisoned") and bool(u.call("is_garrisoned")):
				continue
			if not selected_units.has(u):
				selected_units.append(u)
				if u.has_method("set_selected"):
					u.call("set_selected", true)
	EventBus.selection_changed.emit(selected_units.duplicate(), null)


func select_building(bldg: BuildPlot) -> void:
	for old_u: Node3D in selected_units:
		if is_instance_valid(old_u) and old_u.has_method("set_selected"):
			old_u.call("set_selected", false)
	selected_units.clear()
	if selected_building != null and is_instance_valid(selected_building):
		selected_building.set_selected(false)
	selected_building = bldg
	if selected_building != null and is_instance_valid(selected_building):
		selected_building.set_selected(true)
	EventBus.selection_changed.emit([], selected_building)


func clear_selection() -> void:
	command_mode = ""
	EventBus.command_mode_changed.emit("")
	select_building(null)


func select_all_combat_troops() -> void:
	var list: Array[Node3D] = []
	for n: Node in get_tree().get_nodes_in_group("allies"):
		if n is Node3D and is_instance_valid(n) and n.get("_dead") != true and int(n.get("team_id")) == GameManager.local_team_id:
			if n.has_method("is_garrisoned") and bool(n.call("is_garrisoned")):
				continue
			list.append(n as Node3D)
	select_unit_list(list)


func select_next_idle_worker() -> void:
	var all_w: Array = get_tree().get_nodes_in_group("workers")
	var pick: Node3D = null
	for n: Node in all_w:
		if n is VillagerHarvester and is_instance_valid(n) and not (n as VillagerHarvester)._dead and (n as VillagerHarvester).team_id == GameManager.local_team_id:
			if (n as VillagerHarvester).is_idle_worker():
				pick = n as Node3D
				break
	if pick == null and not all_w.is_empty():
		for n: Node in all_w:
			if n is VillagerHarvester and is_instance_valid(n) and not (n as VillagerHarvester)._dead and (n as VillagerHarvester).team_id == GameManager.local_team_id:
				pick = n as Node3D
				break
	if pick != null:
		select_unit_list([pick])


func select_by_filter(filter_id: String) -> void:
	_prune_selection()
	if filter_id == "all" or filter_id == "semua":
		EventBus.selection_changed.emit(selected_units.duplicate(), selected_building)
		return
	var filtered: Array[Node3D] = []
	for u: Node3D in selected_units:
		if u.has_method("get_unit_type") and str(u.call("get_unit_type")) == filter_id:
			filtered.append(u)
	if not filtered.is_empty():
		select_unit_list(filtered)


func issue_minimap_command(world_pos: Vector3, is_right_click: bool) -> void:
	if is_right_click:
		if selected_building != null and is_instance_valid(selected_building) and not selected_building.get_trainable_units().is_empty():
			selected_building.set_rally_point(world_pos)
			_spawn_ground_ping(world_pos, Color(0.36, 0.96, 0.56))
		elif not selected_units.is_empty():
			_issue_attack_move(world_pos)
	else:
		var cam: Camera3D = get_viewport().get_camera_3d()
		var cam_rig: IsoCamera = cam.get_parent() as IsoCamera if cam != null else null
		if cam_rig != null and cam_rig.has_method("pan_to_world"):
			cam_rig.pan_to_world(world_pos)
		_spawn_ground_ping(world_pos, Color(0.96, 0.88, 0.42))


func issue_command_card_action(action_id: String) -> void:
	_prune_selection()
	if NetworkManager.net_mode == "lan_guest" and action_id != "attack_move":
		var b_net: int = selected_building.net_id if (selected_building != null and is_instance_valid(selected_building)) else 0
		NetworkManager.send_command({"t": "rts_card", "act": action_id, "u_ids": _pack_unit_ids(), "b_id": b_net})
	match action_id:
		"attack_move":
			command_mode = "attack_move"
			EventBus.command_mode_changed.emit("attack_move")
		"hold":
			for u: Node3D in selected_units:
				if u.has_method("command_hold"): u.call("command_hold")
		"follow":
			for u: Node3D in selected_units:
				if u.has_method("command_follow_hero"): u.call("command_follow_hero")
		"stop":
			for u: Node3D in selected_units:
				if u.has_method("command_stop"): u.call("command_stop")
		"garrison_nearest":
			var best_tower: BuildPlot = null
			var hero: Node3D = get_tree().get_first_node_in_group("hero") as Node3D
			var ref_p: Vector3 = hero.global_position if hero != null else Vector3.ZERO
			var best_d2: float = 1e12
			for t: Node in get_tree().get_nodes_in_group("watchtowers"):
				if t is BuildPlot and is_instance_valid(t):
					var bp: BuildPlot = t as BuildPlot
					if bp.team_id == GameManager.local_team_id and bp.garrisoned_archers.size() < bp.get_garrison_capacity():
						var d2: float = ref_p.distance_squared_to(bp.global_position)
						if d2 < best_d2:
							best_d2 = d2
							best_tower = bp
			if best_tower != null:
				for u: Node3D in selected_units:
					if u is AllyGuard and (u as AllyGuard).unit_role == "archer":
						(u as AllyGuard).command_garrison(best_tower)
		"auto_wood":
			var ref_p: Vector3 = _get_first_worker_pos()
			var tree_node: Node3D = _pick_nearest_in_group("wood_nodes", ref_p, 80.0)
			if tree_node != null:
				for u: Node3D in selected_units:
					if u is VillagerHarvester: (u as VillagerHarvester).command_gather(tree_node)
		"auto_stone":
			var ref_s: Vector3 = _get_first_worker_pos()
			var stone_node: Node3D = _pick_nearest_in_group("stone_nodes", ref_s, 80.0)
			if stone_node != null:
				for u: Node3D in selected_units:
					if u is VillagerHarvester: (u as VillagerHarvester).command_gather(stone_node)
		"auto_gold":
			var ref_g: Vector3 = _get_first_worker_pos()
			var gold_node: Node3D = _pick_nearest_in_group("gold_nodes", ref_g, 80.0)
			if gold_node != null:
				for u: Node3D in selected_units:
					if u is VillagerHarvester: (u as VillagerHarvester).command_gather(gold_node)
		"auto_fish":
			var ref_f: Vector3 = _get_first_worker_pos()
			var spot: Node3D = _pick_nearest_in_group("fishing_piers", ref_f, 80.0, GameManager.local_team_id)
			if spot != null:
				for u: Node3D in selected_units:
					if u is VillagerHarvester: (u as VillagerHarvester).command_fish(spot)
			else:
				EventBus.status_banner_requested.emit("Build a Fishing Pier at the Lake shore first!", Color(1.0, 0.78, 0.34))
		"auto_repair":
			var ref_r: Vector3 = _get_first_worker_pos()
			var dmg_bldg: BuildPlot = null
			var best_d2: float = 1e12
			for n: Node in get_tree().get_nodes_in_group("destructible_buildings"):
				if not (n is BuildPlot) or not is_instance_valid(n):
					continue
				var bp: BuildPlot = n as BuildPlot
				if bp.team_id != GameManager.local_team_id or bp.level <= 0 or bp.is_destroyed or bp.is_constructing or bp.current_hp >= bp.max_hp - 0.5:
					continue
				var d2: float = ref_r.distance_squared_to(bp.global_position)
				if d2 < best_d2:
					best_d2 = d2
					dmg_bldg = bp
			if dmg_bldg != null:
				for u: Node3D in selected_units:
					if u is VillagerHarvester: (u as VillagerHarvester).command_build_or_repair(dmg_bldg)
				_spawn_ground_ping(dmg_bldg.global_position, Color(0.55, 0.94, 0.72))
			else:
				EventBus.status_banner_requested.emit("Semua bangunan dalam kondisi baik!", Color(0.65, 0.96, 0.68))
		"eject":
			if selected_building != null and is_instance_valid(selected_building):
				selected_building.eject_all_archers()
		"upgrade":
			if selected_building != null and is_instance_valid(selected_building) and NetworkManager.is_authority():
				selected_building.build_or_upgrade(false, false)
		"repair":
			if selected_building != null and is_instance_valid(selected_building) and NetworkManager.is_authority():
				if not selected_building.repair_building(selected_building.max_hp, -1):
					EventBus.status_banner_requested.emit("Butuh %dw (Kayu) untuk memperbaiki!" % selected_building.get_remaining_repair_wood_cost(), Color(1.0, 0.48, 0.40))
		"demolish":
			if selected_building != null and is_instance_valid(selected_building) and NetworkManager.is_authority():
				var to_del: BuildPlot = selected_building
				clear_selection()
				to_del.demolish()


func _select_in_marquee(p0: Vector2, p1: Vector2) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var rect := Rect2(Vector2(minf(p0.x, p1.x), minf(p0.y, p1.y)), Vector2(absf(p1.x - p0.x), absf(p1.y - p0.y)))
	var picked: Array[Node3D] = []
	for grp: String in ["allies", "workers"]:
		for n: Node in get_tree().get_nodes_in_group(grp):
			if not (n is Node3D) or not is_instance_valid(n) or n.get("_dead") == true or int(n.get("team_id")) != GameManager.local_team_id:
				continue
			if n.has_method("is_garrisoned") and bool(n.call("is_garrisoned")):
				continue
			var n3: Node3D = n as Node3D
			var wpos: Vector3 = n3.global_position + Vector3(0.0, 0.85, 0.0)
			if cam.is_position_behind(wpos):
				continue
			var sp: Vector2 = cam.unproject_position(wpos)
			if rect.has_point(sp):
				picked.append(n3)
	if not picked.is_empty():
		select_unit_list(picked)


func _select_all_matching_type(sample: Node3D) -> void:
	var target_type: String = str(sample.call("get_unit_type")) if sample.has_method("get_unit_type") else ""
	var matched: Array[Node3D] = []
	for grp: String in ["allies", "workers"]:
		for n: Node in get_tree().get_nodes_in_group(grp):
			if n is Node3D and is_instance_valid(n) and n.get("_dead") != true and int(n.get("team_id")) == GameManager.local_team_id:
				if n.has_method("is_garrisoned") and bool(n.call("is_garrisoned")):
					continue
				if n.has_method("get_unit_type") and str(n.call("get_unit_type")) == target_type:
					matched.append(n as Node3D)
	select_unit_list(matched)


func _save_control_group(group_idx: int) -> void:
	_prune_selection()
	control_groups[group_idx] = selected_units.duplicate()
	EventBus.status_banner_requested.emit("Group [%d] Saved (%d)" % [group_idx, selected_units.size()], Color(0.75, 0.90, 1.0))


func _recall_control_group(group_idx: int) -> void:
	var arr: Array = control_groups.get(group_idx, []) as Array
	var alive: Array[Node3D] = []
	for item: Variant in arr:
		if item is Node3D and is_instance_valid(item) and (item as Node).get("_dead") != true:
			alive.append(item as Node3D)
	select_unit_list(alive)


func _prune_selection() -> void:
	var changed: bool = false
	for i: int in range(selected_units.size() - 1, -1, -1):
		var u: Node3D = selected_units[i]
		if u == null or not is_instance_valid(u) or u.get("_dead") == true:
			selected_units.remove_at(i)
			changed = true
	if selected_building != null and not is_instance_valid(selected_building):
		selected_building = null
		changed = true
	if changed:
		EventBus.selection_changed.emit(selected_units.duplicate(), selected_building)


func _has_combat_unit_selected() -> bool:
	for u: Node3D in selected_units:
		if u is AllyGuard:
			return true
	return false


func _screen_to_ground(screen_pos: Vector2) -> Vector3:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return Vector3.ZERO
	var origin: Vector3 = cam.project_ray_origin(screen_pos)
	var ray_dir: Vector3 = cam.project_ray_normal(screen_pos)
	var plane := Plane(Vector3.UP, 0.0)
	var hit: Variant = plane.intersects_ray(origin, ray_dir)
	return (hit as Vector3) if (hit is Vector3) else Vector3.ZERO


func _pick_unit_near_screen(screen_pos: Vector2, max_px: float) -> Node3D:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return null
	var best: Node3D = null
	var best_d2: float = max_px * max_px
	for grp: String in ["allies", "workers"]:
		for n: Node in get_tree().get_nodes_in_group(grp):
			if not (n is Node3D) or not is_instance_valid(n) or n.get("_dead") == true or int(n.get("team_id")) != GameManager.local_team_id:
				continue
			if n.has_method("is_garrisoned") and bool(n.call("is_garrisoned")):
				continue
			var n3: Node3D = n as Node3D
			var wpos: Vector3 = n3.global_position + Vector3(0.0, 0.9, 0.0)
			if cam.is_position_behind(wpos):
				continue
			var d2: float = screen_pos.distance_squared_to(cam.unproject_position(wpos))
			if d2 < best_d2:
				best_d2 = d2
				best = n3
	return best


func _pick_enemy_near_screen(screen_pos: Vector2, max_px: float) -> Node3D:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return null
	var best: Node3D = null
	var best_d2: float = max_px * max_px
	for enemy: Node3D in GameManager.get_hostile_targets_for(GameManager.local_team_id, true):
		var y_off: float = 1.2 if enemy is BuildPlot else 0.85
		var wpos: Vector3 = enemy.global_position + Vector3(0.0, y_off, 0.0)
		if cam.is_position_behind(wpos):
			continue
		var d2: float = screen_pos.distance_squared_to(cam.unproject_position(wpos))
		var eff_d2: float = best_d2 if not (enemy is BuildPlot) else maxf(best_d2, (max_px + 14.0) * (max_px + 14.0))
		if d2 < eff_d2 and d2 < best_d2 * (1.45 if enemy is BuildPlot else 1.0):
			best_d2 = d2
			best = enemy
	return best


func _pick_building_near_ground(ground_pt: Vector3, req_team_id: int = -1) -> BuildPlot:
	var best: BuildPlot = null
	var best_d2: float = 1e9
	for n: Node in get_tree().get_nodes_in_group("build_plots"):
		if not (n is BuildPlot) or not is_instance_valid(n):
			continue
		var bp: BuildPlot = n as BuildPlot
		if req_team_id >= 0 and bp.team_id != req_team_id:
			continue
		var fp: Vector2 = BuildPlot.get_footprint_for(bp.building_id)
		var r: float = maxf(fp.x, fp.y) * 0.58 + 0.35
		var d2: float = Vector2(ground_pt.x, ground_pt.z).distance_squared_to(Vector2(bp.global_position.x, bp.global_position.z))
		if d2 <= r * r and d2 < best_d2:
			best_d2 = d2
			best = bp
	return best


func _pick_nearest_in_group(group_name: String, ref_pos: Vector3, max_dist: float, req_team_id: int = -1) -> Node3D:
	var best: Node3D = null
	var best_d2: float = max_dist * max_dist
	for n: Node in get_tree().get_nodes_in_group(group_name):
		if not (n is Node3D) or not is_instance_valid(n):
			continue
		if n.get("is_depleted") == true:
			continue
		if req_team_id >= 0 and int(n.get("team_id")) != req_team_id:
			continue
		var n3: Node3D = n as Node3D
		var d2: float = ref_pos.distance_squared_to(n3.global_position)
		if d2 < best_d2:
			best_d2 = d2
			best = n3
	return best


func _get_first_worker_pos() -> Vector3:
	for u: Node3D in selected_units:
		if u is VillagerHarvester and is_instance_valid(u):
			return u.global_position
	var hero: Node3D = get_tree().get_first_node_in_group("hero") as Node3D
	return hero.global_position if hero != null else Vector3.ZERO


func _spawn_ground_ping(pos: Vector3, col: Color) -> void:
	var fx_parent: Node = get_tree().get_first_node_in_group("effects")
	if fx_parent == null:
		fx_parent = get_parent()
	if fx_parent == null:
		return
	var sp: HitSparks = HIT_SPARKS_SCENE.instantiate() as HitSparks
	fx_parent.add_child(sp)
	sp.global_position = Vector3(pos.x, 0.25, pos.z)
	sp.configure_color(col, 6)
