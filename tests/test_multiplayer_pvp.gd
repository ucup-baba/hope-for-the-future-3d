extends SceneTree

## Headless integration tests for Tahap 3: NetworkManager ENet LAN Host/Client loopback,
## 1v1 & 2v2 Tim Biru vs Tim Merah Skirmish isolation, Blue vs Red combat,
## Skirmish AI Tech Tree construction/training, and PvP Keep+Hero Victory condition.

var _failures: int = 0


func _init() -> void:
	create_timer(25.0).timeout.connect(func() -> void:
		printerr("[TIMEOUT] PvP/Multiplayer test exceeded 25s limit.")
		quit(2)
	)
	call_deferred("_run_all")


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		push_error("[FAIL] " + msg)
		printerr("[FAIL] " + msg)
	else:
		print("[PASS] " + msg)


func _step_frames(frames: int) -> void:
	for _i: int in range(frames):
		await physics_frame
		await process_frame


func _run_all() -> void:
	var game_mgr: Node = root.get_node_or_null("GameManager")
	var net_mgr: Node = root.get_node_or_null("NetworkManager")
	var event_bus: Node = root.get_node_or_null("EventBus")
	_assert(game_mgr != null and net_mgr != null and event_bus != null, "Autoloads EventBus, GameManager & NetworkManager loaded")
	if game_mgr == null or net_mgr == null:
		quit(1)
		return

	# 1. NetworkManager Room Code, LAN IP Detection & Real ENet Loopback
	var code: String = str(net_mgr.call("generate_room_code"))
	var ips: Array = net_mgr.call("get_local_lan_ips") as Array
	_assert(code.length() == 4 and not ips.is_empty(), "Room code 4 chars (%s) & local LAN IP detected (%s)" % [code, str(ips[0])])

	var test_port: int = 17779
	var host_err: Error = net_mgr.call("host_lan_room", "HostTester", "knight", "1v1", test_port, 150) as Error
	_assert(
		host_err == OK
		and str(net_mgr.get("net_mode")) == "lan_host"
		and str(net_mgr.get("room_code")).length() == 4
		and (net_mgr.get("lobby_slots") as Array).size() == 2,
		"NetworkManager creates ENet Host server on port %d with 1v1 lobby slots" % test_port
	)

	net_mgr.call("set_match_format", "2v2")
	_assert((net_mgr.get("lobby_slots") as Array).size() == 4, "Host switched LAN match format to 2v2 (4 slots)")
	net_mgr.call("toggle_slot_kind", 1)
	_assert(str(((net_mgr.get("lobby_slots") as Array)[1] as Dictionary).get("kind", "")) == "empty", "Host toggled AI slot to empty cleanly")
	net_mgr.call("toggle_slot_kind", 1)
	var ready_chk: Dictionary = net_mgr.call("can_start_lan_match") as Dictionary
	_assert(bool(ready_chk.get("ok", false)), "Balanced 2v2 LAN room passes readiness check")

	# Spin up real secondary ENet client on a separate branch SceneMultiplayer
	var client_branch := Node.new()
	client_branch.name = "LoopbackClientBranch"
	root.add_child(client_branch)
	var client_mp := SceneMultiplayer.new()
	client_mp.root_path = client_branch.get_path()
	set_multiplayer(client_mp, client_branch.get_path())
	var client_enet := ENetMultiplayerPeer.new()
	var cerr: Error = client_enet.create_client("127.0.0.1", test_port)
	_assert(cerr == OK, "Created secondary ENet loopback client peer")
	client_mp.multiplayer_peer = client_enet

	var connected: bool = false
	for _tick: int in range(60):
		await physics_frame
		await process_frame
		if client_enet.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			connected = true
			break
	_assert(connected, "ENet loopback Client connected cleanly to NetworkManager Host")

	client_mp.multiplayer_peer = null
	client_enet.close()
	set_multiplayer(null, client_branch.get_path())
	client_branch.queue_free()
	await _step_frames(3)
	net_mgr.call("leave_room")
	_assert(str(net_mgr.get("net_mode")) == "offline" and not bool(net_mgr.call("is_lan_active")), "NetworkManager.leave_room closes server cleanly")

	# 2. PvP Skirmish Arena Setup & Team Isolation (Tim Biru vs Tim Merah)
	game_mgr.call("reset_run", false)
	var main_ps: PackedScene = load("res://scenes/main/main.tscn") as PackedScene
	var world: Node = main_ps.instantiate()
	root.add_child(world)
	await _step_frames(6)

	var pvp_ctrl: Node = world.get_node_or_null("PvPMatchController")
	var build_mgr: Node = world.get_node_or_null("BuildManager")
	var wave_spawner: Node = world.get_node_or_null("WaveSpawner")
	_assert(pvp_ctrl != null and build_mgr != null and wave_spawner != null, "PvPMatchController, BuildManager & WaveSpawner present")
	if pvp_ctrl == null:
		quit(1)
		return

	pvp_ctrl.call("start_local_skirmish", "1v1", 0, "knight", 180, "aggressive")
	await _step_frames(5)
	_assert(bool(game_mgr.call("is_pvp_mode")) and int(game_mgr.get("local_team_id")) == 0, "Configured PvP Skirmish (Tim Biru local)")

	var blue_keeps: int = 0
	var red_keeps: int = 0
	var red_keep_ref: Node3D = null
	for n: Node in get_nodes_in_group("town_halls"):
		if is_instance_valid(n) and not bool(n.get("is_destroyed")):
			if int(n.get("team_id")) == 0:
				blue_keeps += 1
			else:
				red_keeps += 1
				red_keep_ref = n as Node3D

	var blue_workers: int = 0
	var red_workers: int = 0
	for w: Node in get_nodes_in_group("workers"):
		if is_instance_valid(w) and w.get("_dead") != true:
			if int(w.get("team_id")) == 0: blue_workers += 1
			else: red_workers += 1

	var blue_hero: Node3D = null
	var red_hero: Node3D = null
	for hn: Node in get_nodes_in_group("heroes"):
		if hn is Node3D and is_instance_valid(hn) and hn.get("_dead") != true:
			if int(hn.get("team_id")) == 0: blue_hero = hn as Node3D
			else: red_hero = hn as Node3D

	_assert(
		blue_keeps == 1 and red_keeps == 1
		and blue_workers == 2 and red_workers == 2
		and blue_hero != null and red_hero != null
		and get_nodes_in_group("hero").size() == 1,
		"Spawned symmetrical Tim Biru & Tim Merah Keeps (%d/%d), Workers (%d/%d), and Heroes (hero grp %d)" % [blue_keeps, red_keeps, blue_workers, red_workers, get_nodes_in_group("hero").size()]
	)

	# Verify per-team economy & Tech Tree isolation
	var g0_pre: int = int(game_mgr.get("gold"))
	_assert(bool(game_mgr.call("spend_team_all", 1, 50, 0, 0, 0)), "Team 1 spent 50 gold from Tim Merah balance")
	_assert(int(game_mgr.get("gold")) == g0_pre, "Spending Team 1 gold leaves Tim Biru gold untouched")

	var enemy_count_pre: int = get_nodes_in_group("enemies").size()
	event_bus.emit_signal("day_phase_changed", "night", 1)
	await _step_frames(4)
	_assert(not bool(wave_spawner.call("is_wave_active")) and get_nodes_in_group("enemies").size() == enemy_count_pre, "WaveSpawner skips Solo monster waves during PvP Skirmish")

	# 3. Blue vs Red Combat (Swordsman + Watchtower vs Red Archer)
	var guard_ps: PackedScene = load("res://scenes/units/ally_guard.tscn") as PackedScene
	var unit_parent: Node = world.get_node_or_null("WorldBuilder/StrongholdPlots")
	var blue_sword: Node3D = guard_ps.instantiate() as Node3D
	blue_sword.call("configure_unit", "swordsman", Vector3(-1.0, 0.0, 0.0), 1, 0)
	unit_parent.add_child(blue_sword)
	blue_sword.global_position = Vector3(-1.0, 0.0, 0.0)

	var red_arch: Node3D = guard_ps.instantiate() as Node3D
	red_arch.call("configure_unit", "archer", Vector3(0.6, 0.0, 0.0), 1, 1)
	unit_parent.add_child(red_arch)
	red_arch.global_position = Vector3(0.6, 0.0, 0.0)

	var red_hp0: float = float(red_arch.get("current_hp"))
	var blue_hp0: float = float(blue_sword.get("current_hp"))
	for _c: int in range(90):
		await physics_frame
		await process_frame
		if not is_instance_valid(red_arch) or red_arch.get("_dead") == true:
			break
	var dmg_occurred: bool = (not is_instance_valid(red_arch)) or (red_arch.get("_dead") == true) or (float(red_arch.get("current_hp")) < red_hp0) or (float(blue_sword.get("current_hp")) < blue_hp0)
	_assert(dmg_occurred, "Blue and Red troops target and damage each other cleanly")
	if is_instance_valid(blue_sword): blue_sword.queue_free()
	if is_instance_valid(red_arch): red_arch.queue_free()
	await _step_frames(2)

	# 4. Skirmish AI Commander Build & Train Verification
	game_mgr.call("add_team_resource", 1, "gold", 300, false)
	game_mgr.call("add_team_resource", 1, "wood", 300, false)
	game_mgr.call("add_team_resource", 1, "stone", 120, false)
	game_mgr.call("add_team_resource", 1, "food", 120, false)
	for n: Node in get_nodes_in_group("build_plots"):
		if is_instance_valid(n) and int(n.get("team_id")) == 1 and bool(n.get("is_constructing")):
			n.call("_finish_construction")

	var red_bldgs_before: int = 0
	for n: Node in get_nodes_in_group("build_plots"):
		if is_instance_valid(n) and int(n.get("team_id")) == 1:
			red_bldgs_before += 1

	for node: Node in pvp_ctrl.get_children():
		if node.has_method("step_ai_decision"):
			node.call("step_ai_decision")
			break
	await _step_frames(3)
	var red_bldgs_after: int = 0
	for n: Node in get_nodes_in_group("build_plots"):
		if is_instance_valid(n) and int(n.get("team_id")) == 1:
			red_bldgs_after += 1
	_assert(red_bldgs_after > red_bldgs_before, "Skirmish AI Commander placed structure adhering to Team 1 Tech Tree (%d -> %d)" % [red_bldgs_before, red_bldgs_after])

	# 5. PvP Keep + Hero Elimination Victory Check
	if red_keep_ref != null and is_instance_valid(red_keep_ref):
		red_keep_ref.call("take_damage", 99999.0, blue_hero)
	if red_hero != null and is_instance_valid(red_hero):
		red_hero.set("_invuln_timer", 0.0)
		red_hero.call("take_damage", 99999.0, blue_hero.global_position if blue_hero != null else Vector3.ZERO)
	await _step_frames(3)
	pvp_ctrl.call("check_pvp_victory")
	_assert(
		str(game_mgr.get("run_state")) == "victory" and int(game_mgr.get("pvp_winner_team")) == 0,
		"Eliminating Tim Merah Keep + Red Hero triggers Tim Biru Victory"
	)

	game_mgr.call("reset_run", false)
	world.queue_free()
	await _step_frames(2)

	if _failures > 0:
		printerr("[SUMMARY] %d PvP/Multiplayer test assertion(s) failed!" % _failures)
		quit(1)
	else:
		print("=== ALL MULTIPLAYER & PVP SKIRMISH TESTS PASSED ===")
		quit(0)
