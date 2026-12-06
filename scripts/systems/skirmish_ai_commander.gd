class_name SkirmishAICommander
extends Node

## Lightweight Strategic AI Commander for PvP Skirmish Teams (Tim Merah / AI Slots).
## Follows the full 3D Tech Tree, trains Workers/Troops, defends home Keep,
## and launches coordinated attack waves toward the opposing base.

var team_id: int = 1
var base_pos: Vector3 = Vector3(17.5, 0.0, -11.5)
var enemy_base_pos: Vector3 = Vector3(-17.5, 0.0, 12.5)
var difficulty: String = "normal" # "normal" or "aggressive"

var _think_timer: float = 0.75
var _attack_timer: float = 16.0
var _rng := RandomNumberGenerator.new()


func setup(p_team_id: int, p_base_pos: Vector3, p_enemy_base_pos: Vector3, p_difficulty: String = "normal") -> void:
	team_id = 1 if p_team_id == 1 else 0
	base_pos = p_base_pos
	enemy_base_pos = p_enemy_base_pos
	difficulty = p_difficulty
	_rng.seed = 9001 + team_id * 77
	_think_timer = 0.65
	_attack_timer = 14.0 if difficulty == "aggressive" else 20.0


func _process(delta: float) -> void:
	if GameManager.run_state != "playing" or not GameManager.is_pvp_mode():
		return
	if not NetworkManager.is_authority():
		return
	_think_timer -= delta
	_attack_timer -= delta
	if _think_timer <= 0.0:
		_think_timer = 0.95 if difficulty == "aggressive" else 1.40
		step_ai_decision()


func step_ai_decision() -> void:
	if get_tree() == null:
		return
	_manage_workers()
	_manage_construction()
	_manage_production()
	_manage_army()


func _get_team_buildings() -> Array[BuildPlot]:
	var out: Array[BuildPlot] = []
	for n: Node in get_tree().get_nodes_in_group("build_plots"):
		if n is BuildPlot and is_instance_valid(n):
			var bp: BuildPlot = n as BuildPlot
			if bp.team_id == team_id and not bp.is_destroyed:
				out.append(bp)
	return out


func _count_building(bldgs: Array[BuildPlot], bid: String) -> int:
	var c: int = 0
	for bp: BuildPlot in bldgs:
		if bp.building_id == bid:
			c += 1
	return c


func _manage_workers() -> void:
	var workers: Array[VillagerHarvester] = []
	for n: Node in get_tree().get_nodes_in_group("workers"):
		if n is VillagerHarvester and is_instance_valid(n):
			var w: VillagerHarvester = n as VillagerHarvester
			if not w._dead and w.team_id == team_id:
				workers.append(w)

	var dmg_site: BuildPlot = null
	var team_wood: int = int(GameManager.get_team_state(team_id).get("wood", 0))
	if team_wood >= 12:
		for bp: BuildPlot in _get_team_buildings():
			if bp.level > 0 and not bp.is_constructing and bp.current_hp < bp.max_hp * 0.72:
				dmg_site = bp
				break

	for i: int in range(workers.size()):
		var w: VillagerHarvester = workers[i]
		if dmg_site != null and i == 0 and w._state != VillagerHarvester.State.REPAIR:
			w.command_build_or_repair(dmg_site)
			continue
		if w.is_idle_worker():
			var grp: String = "wood_nodes"
			if i % 3 == 1:
				grp = "gold_nodes"
			elif i % 3 == 2:
				grp = "stone_nodes"
			var res: Node3D = _find_nearest_resource(grp, base_pos)
			if res == null:
				res = _find_nearest_resource("wood_nodes", base_pos)
			if res != null:
				w.command_gather(res)


func _find_nearest_resource(group_name: String, ref_pos: Vector3) -> Node3D:
	var best: Node3D = null
	var best_d2: float = 1e12
	for n: Node in get_tree().get_nodes_in_group(group_name):
		if n is Node3D and is_instance_valid(n) and n.get("is_depleted") != true:
			var n3: Node3D = n as Node3D
			var d2: float = ref_pos.distance_squared_to(n3.global_position)
			if d2 < best_d2:
				best_d2 = d2
				best = n3
	return best


func _manage_construction() -> void:
	var bm: BuildManager = get_tree().get_first_node_in_group("build_manager") as BuildManager
	if bm == null:
		return
	var bldgs: Array[BuildPlot] = _get_team_buildings()
	for bp: BuildPlot in bldgs:
		if bp.is_constructing:
			return # build one at a time cleanly like a human builder

	var ts: Dictionary = GameManager.get_team_state(team_id)
	var sup_headroom: int = int(ts.get("supply_max", 6)) - int(ts.get("supply_used", 0))
	var wanted_bid: String = ""

	if not GameManager.has_team_town_hall(team_id):
		wanted_bid = "town_hall"
	elif _count_building(bldgs, "house") < 1 or (sup_headroom <= 3 and _count_building(bldgs, "house") < 2):
		wanted_bid = "house"
	elif _count_building(bldgs, "lumber_camp") < 1:
		wanted_bid = "lumber_camp"
	elif _count_building(bldgs, "barracks") < 1:
		wanted_bid = "barracks"
	elif _count_building(bldgs, "archery") < 1:
		wanted_bid = "archery"
	elif _count_building(bldgs, "stone_quarry") < 1:
		wanted_bid = "stone_quarry"
	elif _count_building(bldgs, "watchtower") < 2:
		wanted_bid = "watchtower"
	elif _count_building(bldgs, "blacksmith") < 1:
		wanted_bid = "blacksmith"

	if wanted_bid == "":
		return
	var tech: Dictionary = bm.get_tech_status(wanted_bid, team_id)
	if not bool(tech.get("unlocked", false)):
		return
	var costs: Dictionary = BuildPlot.get_level1_costs(wanted_bid)
	if not GameManager.can_team_afford(team_id, int(costs["gold"]), int(costs["wood"]), int(costs["stone"])):
		return

	var to_enemy: Vector3 = (enemy_base_pos - base_pos).normalized()
	var anchor: Vector3 = base_pos + (to_enemy * 5.2 if wanted_bid == "watchtower" else Vector3.ZERO)
	for rad: float in [3.8, 5.2, 6.8, 8.4]:
		for ang_i: int in range(8):
			var ang: float = (TAU * float(ang_i)) / 8.0 + _rng.randf_range(-0.18, 0.18)
			var cand := Vector3(
				roundf(anchor.x + cos(ang) * rad),
				0.0,
				roundf(anchor.z + sin(ang) * rad)
			)
			var chk: Dictionary = bm.can_place_at(cand, wanted_bid, 0.0, team_id)
			if bool(chk.get("ok", false)):
				bm.place_building(cand, wanted_bid, 0.0, false, false, false, team_id)
				return


func _manage_production() -> void:
	var worker_cnt: int = 0
	for n: Node in get_tree().get_nodes_in_group("workers"):
		if n is VillagerHarvester and is_instance_valid(n) and not (n as VillagerHarvester)._dead and (n as VillagerHarvester).team_id == team_id:
			worker_cnt += 1

	for bp: BuildPlot in _get_team_buildings():
		if bp.level <= 0 or bp.is_constructing:
			continue
		if bp.building_id == "town_hall" and worker_cnt < 4 and bp.train_queue.is_empty():
			bp.queue_unit("worker")
		elif bp.building_id == "barracks" and bp.train_queue.size() < 2:
			bp.queue_unit("swordsman")
		elif bp.building_id == "archery" and bp.train_queue.size() < 2:
			bp.queue_unit("archer")


func _manage_army() -> void:
	var army: Array[AllyGuard] = []
	for n: Node in get_tree().get_nodes_in_group("allies"):
		if n is AllyGuard and is_instance_valid(n):
			var ag: AllyGuard = n as AllyGuard
			if not ag._dead and not ag.is_garrisoned() and ag.team_id == team_id:
				army.append(ag)
	if army.is_empty():
		return

	# Priority: Defend home base if enemies encroach
	var threat: Node3D = null
	var best_d2: float = 14.5 * 14.5
	for h: Node3D in GameManager.get_hostile_targets_for(team_id, false):
		var d2: float = base_pos.distance_squared_to(h.global_position)
		if d2 < best_d2:
			best_d2 = d2
			threat = h
	if threat != null:
		for ag: AllyGuard in army:
			if ag._state == AllyGuard.State.IDLE or ag._state == AllyGuard.State.ATTACK_MOVE:
				ag.command_attack_move(threat.global_position)
		return

	if _attack_timer <= 0.0 and army.size() >= (2 if difficulty == "aggressive" else 3):
		_attack_timer = 15.0 if difficulty == "aggressive" else 22.0
		for i: int in range(army.size()):
			var ag: AllyGuard = army[i]
			var off := Vector3(float(i % 3 - 1) * 1.4, 0.0, float(int(i / 3)) * 1.4)
			ag.command_attack_move(enemy_base_pos + off)
