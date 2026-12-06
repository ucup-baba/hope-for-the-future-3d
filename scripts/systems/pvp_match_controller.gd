class_name PvPMatchController
extends Node

## Coordinates PvP Skirmish (vs AI & LAN 1v1 / 2v2 Tim Biru vs Tim Merah):
## - Symmetrical base spawns, Hero/AI/Remote setup, clearing obstacles cleanly
## - Authoritative Host LAN command execution & ~12.5 Hz snapshot synchronization
## - Team Keep + Hero elimination victory checks.

const BLUE_BASE_POS: Vector3 = Vector3(-17.5, 0.0, 12.5)
const RED_BASE_POS: Vector3 = Vector3(17.5, 0.0, -11.5)
const HERO_SCENE: PackedScene = preload("res://scenes/player/hero.tscn")
const HARVESTER_SCENE: PackedScene = preload("res://scenes/units/villager_harvester.tscn")
const GUARD_SCENE: PackedScene = preload("res://scenes/units/ally_guard.tscn")
const SKIRMISH_AI_SCRIPT: Script = preload("res://scripts/systems/skirmish_ai_commander.gd")

var _next_net_id: int = 1
var _ai_commanders: Array[Node] = []
var _snapshot_timer: float = 0.0
var _guest_pose_timer: float = 0.0
var _victory_timer: float = 0.0
var _enemy_count_timer: float = 0.0


func _ready() -> void:
	add_to_group("pvp_controller")
	NetworkManager.match_started_net.connect(_on_net_match_started)
	NetworkManager.network_command_received.connect(_on_network_command_received)
	NetworkManager.snapshot_received.connect(_on_snapshot_received)
	NetworkManager.peer_left_mid_match.connect(_on_peer_left_mid_match)


func start_local_skirmish(
	format: String,
	player_team: int,
	player_class: String,
	start_gold: int = 120,
	difficulty: String = "normal"
) -> void:
	NetworkManager.leave_room()
	var ptid: int = 1 if player_team == 1 else 0
	var slots: Array[Dictionary] = []
	if format == "2v2":
		slots = [
			{"slot_idx": 0, "team_id": ptid, "kind": "human", "peer_id": 1, "name": "Anda", "hero_class": player_class},
			{"slot_idx": 1, "team_id": ptid, "kind": "ai", "peer_id": 0, "name": "Sekutu AI", "hero_class": "hunter" if player_class != "hunter" else "wizard"},
			{"slot_idx": 2, "team_id": 1 - ptid, "kind": "ai", "peer_id": 0, "name": "Lawan AI 1", "hero_class": "wizard" if player_class != "wizard" else "knight"},
			{"slot_idx": 3, "team_id": 1 - ptid, "kind": "ai", "peer_id": 0, "name": "Lawan AI 2", "hero_class": "assassin"},
		]
	else:
		slots = [
			{"slot_idx": 0, "team_id": ptid, "kind": "human", "peer_id": 1, "name": "Anda", "hero_class": player_class},
			{"slot_idx": 1, "team_id": 1 - ptid, "kind": "ai", "peer_id": 0, "name": "Lawan AI", "hero_class": "wizard" if player_class != "wizard" else "knight"},
		]
	var cfg: Dictionary = {
		"mode": "pvp_skirmish",
		"is_lan": false,
		"format": format,
		"starting_gold": start_gold,
		"difficulty": difficulty,
		"slots": slots,
	}
	start_pvp_match(cfg)


func _on_net_match_started(match_cfg: Dictionary) -> void:
	start_pvp_match(match_cfg)


func start_pvp_match(match_cfg: Dictionary) -> void:
	_clear_world_entities()
	var wb: Node = get_tree().get_first_node_in_group("world_builder")
	if wb != null and wb.has_method("prepare_pvp_arena_clearings"):
		wb.call("prepare_pvp_arena_clearings", [BLUE_BASE_POS, RED_BASE_POS], 7.4)

	var slots: Array = match_cfg.get("slots", []) as Array
	var is_lan: bool = bool(match_cfg.get("is_lan", false))
	var local_peer: int = NetworkManager.get_local_peer_id() if is_lan else 1
	var local_slot: Dictionary = {}
	for s_var: Variant in slots:
		if not (s_var is Dictionary):
			continue
		var s: Dictionary = s_var as Dictionary
		if is_lan and str(s.get("kind", "")) == "human" and int(s.get("peer_id", 0)) == local_peer:
			local_slot = s
			break
		elif not is_lan and str(s.get("kind", "")) == "human" and local_slot.is_empty():
			local_slot = s

	var local_tid: int = int(local_slot.get("team_id", 0)) if not local_slot.is_empty() else 0
	var start_g: int = int(match_cfg.get("starting_gold", 120))
	GameManager.configure_pvp_match(local_tid, start_g, match_cfg)

	var unit_parent: Node = _get_unit_parent()
	var bm: BuildManager = get_tree().get_first_node_in_group("build_manager") as BuildManager
	if bm != null:
		var blue_keep: BuildPlot = bm.place_building(BLUE_BASE_POS, "town_hall", 0.0, true, true, true, 0) as BuildPlot
		if blue_keep != null:
			blue_keep.net_id = _alloc_net_id()
		var red_keep: BuildPlot = bm.place_building(RED_BASE_POS, "town_hall", 0.0, true, true, true, 1) as BuildPlot
		if red_keep != null:
			red_keep.net_id = _alloc_net_id()

	if unit_parent != null:
		for tid: int in [0, 1]:
			var bpos: Vector3 = BLUE_BASE_POS if tid == 0 else RED_BASE_POS
			for wx: float in [-2.2, 2.2]:
				var w: VillagerHarvester = HARVESTER_SCENE.instantiate() as VillagerHarvester
				w.configure_harvester(bpos, "wood", tid)
				w.net_id = _alloc_net_id()
				unit_parent.add_child(w)
				w.global_position = bpos + Vector3(wx, 0.0, 3.0 if tid == 0 else -3.0)
				w.command_stop()

	# Configure local Main/Hero + spawn extra team/enemy Heroes
	var world_root: Node = get_parent()
	var primary_hero: HeroController = _get_primary_hero()
	var local_done: bool = false
	var team_hero_idx: Array[int] = [0, 0]

	for s_var: Variant in slots:
		if not (s_var is Dictionary):
			continue
		var s: Dictionary = s_var as Dictionary
		var kind: String = str(s.get("kind", "empty"))
		if kind == "empty":
			continue
		var tid: int = 1 if int(s.get("team_id", 0)) == 1 else 0
		var pid: int = int(s.get("peer_id", 0))
		var hname: String = str(s.get("name", GameManager.get_team_name(tid)))
		var hcls: String = str(s.get("hero_class", "knight"))
		var slot_idx: int = team_hero_idx[tid]
		team_hero_idx[tid] += 1
		var bpos: Vector3 = BLUE_BASE_POS if tid == 0 else RED_BASE_POS
		var epos: Vector3 = RED_BASE_POS if tid == 0 else BLUE_BASE_POS
		var hpos: Vector3 = bpos + Vector3((-1.8 if slot_idx > 0 else 0.0), 0.0, 2.8 if tid == 0 else -2.8)
		var is_loc: bool = (is_lan and kind == "human" and pid == local_peer) or (not is_lan and not local_done and kind == "human")
		var is_ai: bool = (kind == "ai") and NetworkManager.is_authority()

		var hnode: HeroController = null
		if is_loc and primary_hero != null:
			hnode = primary_hero
			local_done = true
		else:
			hnode = HERO_SCENE.instantiate() as HeroController
			if world_root != null:
				world_root.add_child(hnode)
			else:
				add_child(hnode)
		if hnode != null:
			hnode.global_position = hpos
			hnode.configure_pvp_hero(tid, pid, hname, hcls, is_loc, is_ai, bpos, epos)
			if is_loc:
				GameManager.selected_hero_class = hcls
				var cam_rig: IsoCamera = world_root.get_node_or_null("CameraRig") as IsoCamera if world_root != null else null
				if cam_rig != null:
					cam_rig.snap_to_target(hnode)

	# Spawn AI economy commanders for AI-only teams on Authority
	if NetworkManager.is_authority():
		var diff: String = str(match_cfg.get("difficulty", "normal"))
		for tid: int in [0, 1]:
			var has_human: bool = false
			var has_ai: bool = false
			for s_var: Variant in slots:
				if s_var is Dictionary and int((s_var as Dictionary).get("team_id", 0)) == tid:
					var skind: String = str((s_var as Dictionary).get("kind", ""))
					if skind == "human":
						has_human = true
					elif skind == "ai":
						has_ai = true
			if has_ai and not has_human:
				var ai: Node = SKIRMISH_AI_SCRIPT.new() as Node
				var bpos: Vector3 = BLUE_BASE_POS if tid == 0 else RED_BASE_POS
				var epos: Vector3 = RED_BASE_POS if tid == 0 else BLUE_BASE_POS
				ai.call("setup", tid, bpos, epos, diff)
				add_child(ai)
				_ai_commanders.append(ai)

	GameManager.recalculate_supply()
	_emit_pvp_enemy_count()
	EventBus.pvp_match_started.emit(match_cfg)
	EventBus.status_banner_requested.emit(
		"PERTEMPURAN DIMULAI! %s (%s)!" % [GameManager.get_team_name(local_tid), str(match_cfg.get("format", "1v1")).to_upper()],
		GameManager.get_team_color(local_tid)
	)


func _clear_world_entities() -> void:
	_next_net_id = 1
	for ai: Node in _ai_commanders:
		if is_instance_valid(ai):
			ai.queue_free()
	_ai_commanders.clear()

	for grp: String in ["build_plots", "under_construction", "workers", "allies", "enemies", "hunter_traps"]:
		for n: Node in get_tree().get_nodes_in_group(grp).duplicate():
			if is_instance_valid(n):
				n.remove_from_group(grp)
				n.queue_free()

	var primary: HeroController = _get_primary_hero()
	for n: Node in get_tree().get_nodes_in_group("heroes").duplicate():
		if n != primary and is_instance_valid(n):
			n.remove_from_group("heroes")
			n.queue_free()


func _get_primary_hero() -> HeroController:
	var p: Node = get_parent()
	if p != null:
		var h: HeroController = p.get_node_or_null("Hero") as HeroController
		if h != null:
			return h
	return get_tree().get_first_node_in_group("hero") as HeroController


func _get_unit_parent() -> Node:
	var p: Node = get_parent()
	if p != null:
		var plots: Node = p.get_node_or_null("WorldBuilder/StrongholdPlots")
		if plots != null:
			return plots
		var wb: Node = p.get_node_or_null("WorldBuilder")
		if wb != null:
			return wb
	return p if p != null else self


func _alloc_net_id() -> int:
	var val: int = _next_net_id
	_next_net_id += 1
	return val


func _process(delta: float) -> void:
	if GameManager.run_state != "playing" or not GameManager.is_pvp_mode():
		return

	_enemy_count_timer -= delta
	if _enemy_count_timer <= 0.0:
		_enemy_count_timer = 0.40
		_emit_pvp_enemy_count()

	if NetworkManager.is_authority():
		_victory_timer -= delta
		if _victory_timer <= 0.0:
			_victory_timer = 0.40
			check_pvp_victory()

	if not NetworkManager.is_lan_active():
		return

	if NetworkManager.net_mode == "lan_host":
		_assign_missing_net_ids()
		_snapshot_timer -= delta
		if _snapshot_timer <= 0.0:
			_snapshot_timer = 0.08
			var snap: Dictionary = _build_host_snapshot()
			NetworkManager.rpc_apply_snapshot.rpc(snap)
	elif NetworkManager.net_mode == "lan_guest":
		_guest_pose_timer -= delta
		if _guest_pose_timer <= 0.0:
			_guest_pose_timer = 0.06
			var hero: HeroController = get_tree().get_first_node_in_group("hero") as HeroController
			if hero != null and not hero._dead:
				NetworkManager.send_command({
					"t": "hero_pose",
					"x": hero.global_position.x,
					"z": hero.global_position.z,
					"ax": hero._aim_dir.x,
					"az": hero._aim_dir.z,
				})


func check_pvp_victory() -> void:
	if GameManager.run_state != "playing" or not GameManager.is_pvp_mode() or not NetworkManager.is_authority():
		return
	for tid: int in [0, 1]:
		var keep_alive: bool = GameManager.has_team_town_hall(tid)
		var hero_alive: bool = false
		for n: Node in get_tree().get_nodes_in_group("heroes"):
			if is_instance_valid(n) and n.get("_dead") != true and int(n.get("team_id")) == tid:
				hero_alive = true
				break
		if not keep_alive and not hero_alive:
			var winner: int = 1 - tid
			var loser_name: String = GameManager.get_team_name(tid)
			var winner_name: String = GameManager.get_team_name(winner)
			var reason: String = "%s menghancurkan Keep & mengalahkan Hero %s!" % [winner_name, loser_name]
			if NetworkManager.is_lan_active():
				NetworkManager.rpc_match_ended.rpc(winner, reason, GameManager.build_run_summary(reason))
			else:
				GameManager.trigger_pvp_result(winner, reason)
			return


# --- HOST AUTHORITATIVE COMMAND HANDLER & SNAPSHOT SYNC ---
func _assign_missing_net_ids() -> void:
	for grp: String in ["build_plots", "workers", "allies"]:
		for n: Node in get_tree().get_nodes_in_group(grp):
			if is_instance_valid(n) and int(n.get("net_id")) <= 0:
				n.set("net_id", _alloc_net_id())


func _find_hero_by_peer(pid: int) -> HeroController:
	for n: Node in get_tree().get_nodes_in_group("heroes"):
		if n is HeroController and is_instance_valid(n) and (n as HeroController).peer_id == pid:
			return n as HeroController
	return null


func _find_building_by_id(bid_net: int) -> BuildPlot:
	for n: Node in get_tree().get_nodes_in_group("build_plots"):
		if n is BuildPlot and is_instance_valid(n) and (n as BuildPlot).net_id == bid_net:
			return n as BuildPlot
	return null


func _find_unit_by_id(u_net: int) -> Node3D:
	for grp: String in ["workers", "allies"]:
		for n: Node in get_tree().get_nodes_in_group(grp):
			if n is Node3D and is_instance_valid(n) and int(n.get("net_id")) == u_net:
				return n as Node3D
	return null


func _on_peer_left_mid_match(peer_id: int, slot: Dictionary) -> void:
	var h: HeroController = _find_hero_by_peer(peer_id)
	if h != null:
		h.peer_id = 0
		h.is_ai_controlled = true
		h.player_name = str(slot.get("name", "AI")) + " (AI)"
		h._sync_team_visuals()


func _on_network_command_received(from_peer: int, cmd: Dictionary) -> void:
	if not NetworkManager.is_host() or GameManager.run_state != "playing":
		return
	var sender_team: int = NetworkManager.get_team_for_peer(from_peer)
	if sender_team < 0:
		return
	var ctype: String = str(cmd.get("t", ""))
	var hero: HeroController = _find_hero_by_peer(from_peer)

	match ctype:
		"hero_pose":
			if hero != null and not hero._dead:
				hero.global_position = Vector3(float(cmd.get("x", 0.0)), 0.0, float(cmd.get("z", 0.0)))
				var aim := Vector3(float(cmd.get("ax", 0.0)), 0.0, float(cmd.get("az", -1.0)))
				if aim.length_squared() > 0.001:
					hero._aim_dir = aim.normalized()
		"hero_attack":
			if hero != null and not hero._dead:
				var aim := Vector3(float(cmd.get("aim_x", 0.0)), 0.0, float(cmd.get("aim_z", -1.0)))
				if aim.length_squared() > 0.001:
					hero._aim_dir = aim.normalized()
				hero.trigger_basic_attack_preview()
		"hero_skill":
			if hero != null and not hero._dead:
				var aim := Vector3(float(cmd.get("aim_x", 0.0)), 0.0, float(cmd.get("aim_z", -1.0)))
				if aim.length_squared() > 0.001:
					hero._aim_dir = aim.normalized()
				hero._net_aim_pt_override = Vector3(float(cmd.get("pt_x", 0.0)), 0.0, float(cmd.get("pt_z", 0.0)))
				hero._has_net_aim_pt = true
				hero.cast_skill(int(cmd.get("slot", 0)))
				hero._has_net_aim_pt = false
		"place_building":
			var bm: BuildManager = get_tree().get_first_node_in_group("build_manager") as BuildManager
			if bm != null:
				var pos := Vector3(float(cmd.get("x", 0.0)), 0.0, float(cmd.get("z", 0.0)))
				var plot: BuildPlot = bm.place_building(pos, str(cmd.get("bid", "house")), float(cmd.get("yaw", 0.0)), false, false, false, sender_team) as BuildPlot
				if plot != null:
					plot.net_id = _alloc_net_id()
		"queue_unit":
			var bp: BuildPlot = _find_building_by_id(int(cmd.get("b_id", 0)))
			if bp != null and bp.team_id == sender_team:
				bp.queue_unit(str(cmd.get("unit_id", "worker")))
		"cancel_queue":
			var bp: BuildPlot = _find_building_by_id(int(cmd.get("b_id", 0)))
			if bp != null and bp.team_id == sender_team:
				bp.cancel_queue_at(int(cmd.get("idx", 0)))
		"set_rally":
			var bp: BuildPlot = _find_building_by_id(int(cmd.get("b_id", 0)))
			if bp != null and bp.team_id == sender_team:
				bp.set_rally_point(Vector3(float(cmd.get("x", 0.0)), 0.0, float(cmd.get("z", 0.0))))
		"rts_move":
			var pt := Vector3(float(cmd.get("x", 0.0)), 0.0, float(cmd.get("z", 0.0)))
			var atk_m: bool = bool(cmd.get("atk", false))
			var uids: Array = cmd.get("u_ids", []) as Array
			var cols: int = maxi(1, int(ceil(sqrt(float(uids.size())))))
			for i: int in range(uids.size()):
				var u: Node3D = _find_unit_by_id(int(uids[i]))
				if u == null or int(u.get("team_id")) != sender_team:
					continue
				var off := Vector3((float(i % cols) - float(cols - 1) * 0.5) * 1.45, 0.0, float(int(i / cols)) * 1.45)
				if atk_m and u.has_method("command_attack_move"):
					u.call("command_attack_move", pt + off)
				elif u.has_method("command_move"):
					u.call("command_move", pt + off)
		"rts_atk_pos":
			var tpos := Vector3(float(cmd.get("x", 0.0)), 0.0, float(cmd.get("z", 0.0)))
			var best_t: Node3D = null
			var best_d2: float = 9.0
			for h: Node3D in GameManager.get_hostile_targets_for(sender_team, true):
				var d2: float = tpos.distance_squared_to(h.global_position)
				if d2 < best_d2:
					best_d2 = d2
					best_t = h
			if best_t != null:
				for uid_v: Variant in cmd.get("u_ids", []) as Array:
					var u: Node3D = _find_unit_by_id(int(uid_v))
					if u != null and int(u.get("team_id")) == sender_team and u.has_method("command_attack_target"):
						u.call("command_attack_target", best_t)
		"rts_garrison":
			var bp: BuildPlot = _find_building_by_id(int(cmd.get("b_id", 0)))
			if bp != null and bp.team_id == sender_team:
				for uid_v: Variant in cmd.get("u_ids", []) as Array:
					var u: Node3D = _find_unit_by_id(int(uid_v))
					if u is AllyGuard and (u as AllyGuard).team_id == sender_team:
						(u as AllyGuard).command_garrison(bp)
		"rts_repair":
			var bp: BuildPlot = _find_building_by_id(int(cmd.get("b_id", 0)))
			if bp != null and bp.team_id == sender_team:
				for uid_v: Variant in cmd.get("u_ids", []) as Array:
					var u: Node3D = _find_unit_by_id(int(uid_v))
					if u is VillagerHarvester and (u as VillagerHarvester).team_id == sender_team:
						(u as VillagerHarvester).command_build_or_repair(bp)
		"rts_fish":
			var bp: BuildPlot = _find_building_by_id(int(cmd.get("b_id", 0)))
			if bp != null and bp.team_id == sender_team:
				for uid_v: Variant in cmd.get("u_ids", []) as Array:
					var u: Node3D = _find_unit_by_id(int(uid_v))
					if u is VillagerHarvester and (u as VillagerHarvester).team_id == sender_team:
						(u as VillagerHarvester).command_fish(bp)
		"rts_gather_pos":
			var gpos := Vector3(float(cmd.get("x", 0.0)), 0.0, float(cmd.get("z", 0.0)))
			var best_r: Node3D = null
			var best_d2: float = 16.0
			for grp_r: String in ["resource_nodes", "wheat_fields"]:
				for rn: Node in get_tree().get_nodes_in_group(grp_r):
					if rn is Node3D and is_instance_valid(rn) and rn.get("is_depleted") != true:
						var d2: float = gpos.distance_squared_to((rn as Node3D).global_position)
						if d2 < best_d2:
							best_d2 = d2
							best_r = rn as Node3D
			if best_r != null:
				for uid_v: Variant in cmd.get("u_ids", []) as Array:
					var u: Node3D = _find_unit_by_id(int(uid_v))
					if u is VillagerHarvester and (u as VillagerHarvester).team_id == sender_team:
						(u as VillagerHarvester).command_gather(best_r)
		"rts_card":
			var act: String = str(cmd.get("act", ""))
			var bp: BuildPlot = _find_building_by_id(int(cmd.get("b_id", 0)))
			if act in ["upgrade", "repair", "eject", "demolish"] and bp != null and bp.team_id == sender_team:
				if act == "upgrade": bp.build_or_upgrade(false, false)
				elif act == "repair": bp.repair_building(bp.max_hp, -1)
				elif act == "eject": bp.eject_all_archers()
				elif act == "demolish": bp.demolish()
				return
			for uid_v: Variant in cmd.get("u_ids", []) as Array:
				var u: Node3D = _find_unit_by_id(int(uid_v))
				if u == null or int(u.get("team_id")) != sender_team:
					continue
				if act == "hold" and u.has_method("command_hold"): u.call("command_hold")
				elif act == "follow" and u.has_method("command_follow_hero"): u.call("command_follow_hero")
				elif act == "stop" and u.has_method("command_stop"): u.call("command_stop")


func _build_host_snapshot() -> Dictionary:
	var h_list: Array = []
	for n: Node in get_tree().get_nodes_in_group("heroes"):
		if n is HeroController and is_instance_valid(n):
			var h: HeroController = n as HeroController
			h_list.append({
				"p": h.peer_id, "t": h.team_id, "n": h.player_name, "c": h.hero_class_id,
				"x": snappedf(h.global_position.x, 0.05), "z": snappedf(h.global_position.z, 0.05),
				"ax": snappedf(h._aim_dir.x, 0.05), "az": snappedf(h._aim_dir.z, 0.05),
				"hp": roundf(h.current_hp), "mhp": roundf(h.stats.max_health if h.stats != null else 150.0),
				"d": h._dead,
			})

	var b_list: Array = []
	for n: Node in get_tree().get_nodes_in_group("build_plots"):
		if n is BuildPlot and is_instance_valid(n):
			var bp: BuildPlot = n as BuildPlot
			b_list.append({
				"id": bp.net_id, "bid": bp.building_id, "t": bp.team_id,
				"x": snappedf(bp.global_position.x, 0.05), "z": snappedf(bp.global_position.z, 0.05),
				"yaw": roundf(bp.model_yaw_deg), "lv": bp.level,
				"hp": roundf(bp.current_hp), "mhp": roundf(bp.max_hp),
				"d": bp.is_destroyed, "c": bp.is_constructing, "pr": snappedf(bp.construction_progress, 0.02),
			})

	var u_list: Array = []
	for w_n: Node in get_tree().get_nodes_in_group("workers"):
		if w_n is VillagerHarvester and is_instance_valid(w_n):
			var w: VillagerHarvester = w_n as VillagerHarvester
			if w._dead: continue
			u_list.append({
				"id": w.net_id, "k": "w", "r": w.role, "t": w.team_id,
				"x": snappedf(w.global_position.x, 0.05), "z": snappedf(w.global_position.z, 0.05),
				"hp": roundf(w.current_hp), "mhp": roundf(w.max_hp),
			})
	for a_n: Node in get_tree().get_nodes_in_group("allies"):
		if a_n is AllyGuard and is_instance_valid(a_n):
			var ag: AllyGuard = a_n as AllyGuard
			if ag._dead: continue
			u_list.append({
				"id": ag.net_id, "k": "a", "r": ag.unit_role, "t": ag.team_id,
				"x": snappedf(ag.global_position.x, 0.05), "z": snappedf(ag.global_position.z, 0.05),
				"hp": roundf(ag.current_hp), "mhp": roundf(ag.max_hp),
			})

	return {
		"teams": {
			0: GameManager.get_team_state(0).duplicate(),
			1: GameManager.get_team_state(1).duplicate(),
		},
		"heroes": h_list,
		"buildings": b_list,
		"units": u_list,
	}


func _on_snapshot_received(snap: Dictionary) -> void:
	if NetworkManager.net_mode != "lan_guest" or not GameManager.is_pvp_mode():
		return
	var teams_raw: Variant = snap.get("teams", null)
	if teams_raw is Dictionary:
		GameManager.apply_remote_team_snapshot(teams_raw as Dictionary)

	# 1. Sync Heroes
	for hd_var: Variant in snap.get("heroes", []) as Array:
		if not (hd_var is Dictionary): continue
		var hd: Dictionary = hd_var as Dictionary
		var pid: int = int(hd.get("p", 0))
		var tid: int = int(hd.get("t", 0))
		var hnode: HeroController = _find_hero_by_peer(pid) if pid > 0 else null
		if hnode == null:
			for hn: Node in get_tree().get_nodes_in_group("heroes"):
				if hn is HeroController and int(hn.get("team_id")) == tid and str(hn.get("player_name")) == str(hd.get("n", "")):
					hnode = hn as HeroController
					break
		if hnode != null:
			var spos := Vector3(float(hd.get("x", 0.0)), 0.0, float(hd.get("z", 0.0)))
			var saim := Vector3(float(hd.get("ax", 0.0)), 0.0, float(hd.get("az", -1.0)))
			if hnode.is_local_controlled:
				hnode.current_hp = float(hd.get("hp", hnode.current_hp))
				hnode._dead = bool(hd.get("d", false))
				hnode.visible = not hnode._dead
				if hnode.global_position.distance_to(spos) > 5.0:
					hnode.global_position = spos
				EventBus.hero_hp_changed.emit(hnode.current_hp, hnode.stats.max_health if hnode.stats != null else 150.0)
			else:
				hnode.set_net_target_pose(spos, saim, float(hd.get("hp", 100.0)), float(hd.get("mhp", 100.0)), bool(hd.get("d", false)))

	# 2. Reconcile Buildings
	var plots_parent: Node = _get_unit_parent()
	var seen_bids: Dictionary = {}
	for bd_var: Variant in snap.get("buildings", []) as Array:
		if not (bd_var is Dictionary): continue
		var bd: Dictionary = bd_var as Dictionary
		var bid_net: int = int(bd.get("id", 0))
		seen_bids[bid_net] = true
		var bp: BuildPlot = _find_building_by_id(bid_net)
		if bp == null:
			bp = BuildManager.BUILD_PLOT_SCENE.instantiate() as BuildPlot
			bp.net_id = bid_net
			bp.setup(str(bd.get("bid", "house")), int(bd.get("lv", 1)), float(bd.get("yaw", 0.0)), int(bd.get("t", 0)))
			bp.position = Vector3(float(bd.get("x", 0.0)), 0.0, float(bd.get("z", 0.0)))
			plots_parent.add_child(bp)
		var old_cons: bool = bp.is_constructing
		var new_cons: bool = bool(bd.get("c", false))
		bp.is_constructing = new_cons
		bp.construction_progress = float(bd.get("pr", 1.0))
		bp.level = int(bd.get("lv", bp.level))
		bp.max_hp = float(bd.get("mhp", bp.max_hp))
		bp.current_hp = float(bd.get("hp", bp.current_hp))
		var new_dead: bool = bool(bd.get("d", false))
		if bp.is_destroyed != new_dead or (old_cons and not new_cons):
			bp.is_destroyed = new_dead
			bp._rebuild_visuals()
			bp._sync_groups_and_collider()
		bp._refresh_health_bar()
		bp._update_damage_fire_visuals()

	# 3. Reconcile Units
	var seen_uids: Dictionary = {}
	for ud_var: Variant in snap.get("units", []) as Array:
		if not (ud_var is Dictionary): continue
		var ud: Dictionary = ud_var as Dictionary
		var u_net: int = int(ud.get("id", 0))
		seen_uids[u_net] = true
		var u: Node3D = _find_unit_by_id(u_net)
		var spos := Vector3(float(ud.get("x", 0.0)), 0.0, float(ud.get("z", 0.0)))
		if u == null:
			var kind_u: String = str(ud.get("k", "a"))
			var role_u: String = str(ud.get("r", "swordsman"))
			var tid_u: int = int(ud.get("t", 0))
			if kind_u == "w":
				var nw: VillagerHarvester = HARVESTER_SCENE.instantiate() as VillagerHarvester
				nw.net_id = u_net
				nw.configure_harvester(spos, role_u, tid_u)
				plots_parent.add_child(nw)
				nw.global_position = spos
				u = nw
			else:
				var na: AllyGuard = GUARD_SCENE.instantiate() as AllyGuard
				na.net_id = u_net
				na.configure_unit(role_u, spos, 1, tid_u)
				plots_parent.add_child(na)
				na.global_position = spos
				u = na
		else:
			u.global_position = u.global_position.lerp(spos, 0.45)
		u.set("current_hp", float(ud.get("hp", 80.0)))
		u.set("max_hp", float(ud.get("mhp", 80.0)))
		if u.has_method("_refresh_health_bar"):
			u.call("_refresh_health_bar")

	for grp_u: String in ["workers", "allies"]:
		for n: Node in get_tree().get_nodes_in_group(grp_u).duplicate():
			if is_instance_valid(n) and int(n.get("net_id")) > 0 and not seen_uids.has(int(n.get("net_id"))):
				n.remove_from_group(grp_u)
				n.queue_free()


func apply_preview_pvp() -> void:
	start_local_skirmish("1v1", 0, "knight", 260, "normal")
	var bm: BuildManager = get_tree().get_first_node_in_group("build_manager") as BuildManager
	if bm != null:
		# Forward Blue vs Red outposts visible around the center clash + both Keeps on Minimap
		bm.place_building(Vector3(-8.2, 0.0, 6.2), "house", 0.0, true, true, true, 0)
		bm.place_building(Vector3(-7.6, 0.0, 2.2), "barracks", 0.0, true, true, true, 0)
		bm.place_building(Vector3(-7.2, 0.0, 5.8), "watchtower", 0.0, true, true, true, 0)
		bm.place_building(Vector3(8.2, 0.0, -5.8), "house", 0.0, true, true, true, 1)
		bm.place_building(Vector3(7.6, 0.0, -2.2), "archery", 0.0, true, true, true, 1)
		bm.place_building(Vector3(7.2, 0.0, -4.6), "watchtower", 0.0, true, true, true, 1)

	var uparent: Node = _get_unit_parent()
	if uparent != null:
		for i: int in range(3):
			var bs: AllyGuard = GUARD_SCENE.instantiate() as AllyGuard
			bs.configure_unit("swordsman", Vector3(-1.4, 0.0, 0.6), 1, 0)
			uparent.add_child(bs)
			bs.global_position = Vector3(-2.6 + float(i) * 0.75, 0.0, 1.3 - float(i) * 0.65)
		var ba: AllyGuard = GUARD_SCENE.instantiate() as AllyGuard
		ba.configure_unit("archer", Vector3(-4.2, 0.0, 2.5), 1, 0)
		uparent.add_child(ba)
		ba.global_position = Vector3(-4.2, 0.0, 2.6)

		for j: int in range(3):
			var rs: AllyGuard = GUARD_SCENE.instantiate() as AllyGuard
			rs.configure_unit("swordsman", Vector3(1.4, 0.0, -0.6), 1, 1)
			uparent.add_child(rs)
			rs.global_position = Vector3(1.2 + float(j) * 0.75, 0.0, -0.8 + float(j) * 0.55)
		var ra: AllyGuard = GUARD_SCENE.instantiate() as AllyGuard
		ra.configure_unit("archer", Vector3(4.0, 0.0, -2.4), 1, 1)
		uparent.add_child(ra)
		ra.global_position = Vector3(4.0, 0.0, -2.5)

	var world_root: Node = get_parent()
	for hn: Node in get_tree().get_nodes_in_group("heroes"):
		if hn is HeroController and is_instance_valid(hn):
			var hc: HeroController = hn as HeroController
			if hc.team_id == 0:
				hc.global_position = Vector3(-2.2, 0.0, 2.2)
				hc._aim_dir = Vector3(1.0, 0.0, -1.0).normalized()
				var cam_rig: IsoCamera = world_root.get_node_or_null("CameraRig") as IsoCamera if world_root != null else null
				if cam_rig != null:
					cam_rig.snap_to_target(hc)
			else:
				hc.global_position = Vector3(3.0, 0.0, -2.2)
				hc._aim_dir = Vector3(-1.0, 0.0, 1.0).normalized()
	GameManager.recalculate_supply()
	_emit_pvp_enemy_count()


func _emit_pvp_enemy_count() -> void:
	if not GameManager.is_pvp_mode():
		return
	var local_tid: int = GameManager.local_team_id
	var cnt: int = 0
	for n: Node in get_tree().get_nodes_in_group("heroes"):
		if is_instance_valid(n) and not n.is_queued_for_deletion() and n.get("_dead") != true and int(n.get("team_id")) != local_tid:
			cnt += 1
	for n: Node in get_tree().get_nodes_in_group("allies"):
		if is_instance_valid(n) and not n.is_queued_for_deletion() and int(n.get("team_id")) != local_tid:
			cnt += 1
	EventBus.enemies_count_changed.emit(cnt)
