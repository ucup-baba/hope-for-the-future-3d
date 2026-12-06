extends Node

## Coordinates run state, economy (Solo & PvP Team Biru vs Tim Merah), rune charges,
## relic modifiers, unified team combat helpers, win/loss flow, and overlap-safe hit-stop.

const SUPPLY_CAP: int = 50
const BASE_NOMAD_SUPPLY: int = 6

var game_mode: String = "solo" # "solo", "pvp_skirmish"
var local_team_id: int = 0 # 0 = Tim Biru, 1 = Tim Merah
var match_config: Dictionary = {}
var pvp_winner_team: int = -1
var team_states: Dictionary = {}

var gold: int = 80
var wood: int = 80
var stone: int = 25
var food: int = 40
var supply_used: int = 2
var supply_max: int = 6
var total_gold_earned: int = 80
var total_wood_gathered: int = 0
var total_stone_gathered: int = 0
var total_food_gathered: int = 0
var kills_total: int = 0
var buildings_built: int = 0
var current_day: int = 1
var current_phase: String = "day"
var rune_charges: int = 0
var required_runes: int = 5
var run_state: String = "playing" # "playing", "victory", "defeat"
var build_mode_active: bool = false
var has_town_hall: bool = false
var ever_built_town_hall: bool = false
var keep_rebuild_emergency: bool = false
var keep_emergency_grace: float = 0.0
var worker_auto_repair: bool = true
var selected_hero_class: String = "knight"
var hero_selected: bool = false
var dev_no_cooldown: bool = false

var relic_stacks: Dictionary = {}
var gold_multiplier: float = 1.0
var wall_hp_multiplier: float = 1.0
var tower_burn_dps: float = 0.0
var storm_sigil_chance: float = 0.0
var soul_lantern_bonus: float = 0.0
var dash_cd_multiplier: float = 1.0
var blacksmith_damage_bonus: float = 0.0
var blacksmith_armor_bonus: float = 0.0
var blacksmith_ally_damage_bonus: float = 0.0

var _hit_stop_id: int = 0


static func get_team_color(tid: int) -> Color:
	return Color(0.24, 0.58, 1.0) if tid == 0 else Color(0.96, 0.28, 0.24)


static func get_team_name(tid: int) -> String:
	return "TIM BIRU" if tid == 0 else "TIM MERAH"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_init_team_states()
	EventBus.hit_stop_requested.connect(_on_hit_stop_requested)
	EventBus.enemy_killed.connect(_on_enemy_killed)
	EventBus.day_phase_changed.connect(_on_day_phase_changed)


func _make_default_team_dict(start_gold: int = 80, start_wood: int = 80, start_stone: int = 25, start_food: int = 40) -> Dictionary:
	return {
		"gold": start_gold,
		"wood": start_wood,
		"stone": start_stone,
		"food": start_food,
		"supply_used": 2,
		"supply_max": BASE_NOMAD_SUPPLY,
		"total_gold_earned": start_gold,
		"total_wood_gathered": 0,
		"total_stone_gathered": 0,
		"total_food_gathered": 0,
		"buildings_built": 0,
		"has_town_hall": false,
		"ever_built_town_hall": false,
		"keep_rebuild_emergency": false,
		"keep_emergency_grace": 0.0,
		"blacksmith_damage_bonus": 0.0,
		"blacksmith_armor_bonus": 0.0,
		"blacksmith_ally_damage_bonus": 0.0,
	}


func _init_team_states(start_gold: int = 80, start_wood: int = 80, start_stone: int = 25, start_food: int = 40) -> void:
	team_states[0] = _make_default_team_dict(start_gold, start_wood, start_stone, start_food)
	team_states[1] = _make_default_team_dict(start_gold, start_wood, start_stone, start_food)
	_sync_local_from_team()


func is_pvp_mode() -> bool:
	return game_mode == "pvp_skirmish"


func get_team_state(tid: int) -> Dictionary:
	var clean_id: int = 0 if tid != 1 else 1
	if not team_states.has(clean_id):
		team_states[clean_id] = _make_default_team_dict()
	return team_states[clean_id] as Dictionary


func _sync_local_from_team() -> void:
	var ts: Dictionary = get_team_state(local_team_id)
	gold = int(ts.get("gold", gold))
	wood = int(ts.get("wood", wood))
	stone = int(ts.get("stone", stone))
	food = int(ts.get("food", food))
	supply_used = int(ts.get("supply_used", supply_used))
	supply_max = int(ts.get("supply_max", supply_max))
	total_gold_earned = int(ts.get("total_gold_earned", total_gold_earned))
	total_wood_gathered = int(ts.get("total_wood_gathered", total_wood_gathered))
	total_stone_gathered = int(ts.get("total_stone_gathered", total_stone_gathered))
	total_food_gathered = int(ts.get("total_food_gathered", total_food_gathered))
	buildings_built = int(ts.get("buildings_built", buildings_built))
	has_town_hall = bool(ts.get("has_town_hall", false))
	ever_built_town_hall = bool(ts.get("ever_built_town_hall", false))
	keep_rebuild_emergency = bool(ts.get("keep_rebuild_emergency", false))
	keep_emergency_grace = float(ts.get("keep_emergency_grace", 0.0))
	blacksmith_damage_bonus = float(ts.get("blacksmith_damage_bonus", 0.0))
	blacksmith_armor_bonus = float(ts.get("blacksmith_armor_bonus", 0.0))
	blacksmith_ally_damage_bonus = float(ts.get("blacksmith_ally_damage_bonus", 0.0))


func configure_pvp_match(p_local_team_id: int, start_gold: int, cfg: Dictionary) -> void:
	Engine.time_scale = 1.0
	if get_tree() != null:
		get_tree().paused = false
	game_mode = "pvp_skirmish"
	local_team_id = 1 if p_local_team_id == 1 else 0
	match_config = cfg.duplicate(true)
	run_state = "playing"
	pvp_winner_team = -1
	build_mode_active = false
	hero_selected = true
	kills_total = 0
	current_day = 1
	current_phase = "day"
	rune_charges = 0
	_init_team_states(start_gold, 120, 40, 60)
	_emit_economy()
	EventBus.game_mode_changed.emit(game_mode, local_team_id)
	EventBus.town_hall_status_changed.emit(has_town_hall, 0.0, 0.0, 1)
	EventBus.blacksmith_bonus_changed.emit(blacksmith_damage_bonus, blacksmith_armor_bonus, blacksmith_ally_damage_bonus)


func apply_remote_team_snapshot(team_snaps: Dictionary) -> void:
	for tid: int in [0, 1]:
		var key_str: String = str(tid)
		var raw_val: Variant = team_snaps.get(tid, team_snaps.get(key_str, null))
		if raw_val is Dictionary:
			var src: Dictionary = raw_val as Dictionary
			var dst: Dictionary = get_team_state(tid)
			for k: Variant in src.keys():
				dst[k] = src[k]
			team_states[tid] = dst
			EventBus.team_economy_updated.emit(tid, dst)
	_sync_local_from_team()
	_emit_economy()
	EventBus.blacksmith_bonus_changed.emit(blacksmith_damage_bonus, blacksmith_armor_bonus, blacksmith_ally_damage_bonus)


func _on_hit_stop_requested(duration: float, slow_scale: float) -> void:
	if duration <= 0.0 or run_state != "playing" or NetworkManager.is_lan_active():
		return
	_hit_stop_id += 1
	var my_id: int = _hit_stop_id
	Engine.time_scale = clampf(slow_scale, 0.02, 1.0)
	await get_tree().create_timer(duration, true, false, true).timeout
	if not is_inside_tree():
		return
	if my_id == _hit_stop_id and run_state == "playing":
		Engine.time_scale = 1.0


func _on_enemy_killed(_pos: Vector3, reward: int) -> void:
	kills_total += 1
	add_gold(reward, true)


func _on_day_phase_changed(phase: String, day_number: int) -> void:
	current_phase = phase
	current_day = day_number


func _emit_economy() -> void:
	EventBus.resources_changed.emit(gold, wood, stone)
	EventBus.economy_updated.emit(gold, wood, stone, food, supply_used, supply_max)


func can_team_afford(tid: int, gold_cost: int, wood_cost: int = 0, stone_cost: int = 0, food_cost: int = 0) -> bool:
	var ts: Dictionary = get_team_state(tid)
	return (
		int(ts.get("gold", 0)) >= maxi(0, gold_cost)
		and int(ts.get("wood", 0)) >= maxi(0, wood_cost)
		and int(ts.get("stone", 0)) >= maxi(0, stone_cost)
		and int(ts.get("food", 0)) >= maxi(0, food_cost)
	)


func spend_team_all(tid: int, gold_cost: int, wood_cost: int = 0, stone_cost: int = 0, food_cost: int = 0) -> bool:
	var g_req: int = maxi(0, gold_cost)
	var w_req: int = maxi(0, wood_cost)
	var s_req: int = maxi(0, stone_cost)
	var f_req: int = maxi(0, food_cost)
	if not can_team_afford(tid, g_req, w_req, s_req, f_req):
		return false
	var ts: Dictionary = get_team_state(tid)
	ts["gold"] = int(ts.get("gold", 0)) - g_req
	ts["wood"] = int(ts.get("wood", 0)) - w_req
	ts["stone"] = int(ts.get("stone", 0)) - s_req
	ts["food"] = int(ts.get("food", 0)) - f_req
	team_states[0 if tid != 1 else 1] = ts
	EventBus.team_economy_updated.emit(tid, ts)
	if tid == local_team_id:
		_sync_local_from_team()
		if g_req > 0:
			EventBus.gold_changed.emit(gold)
		_emit_economy()
	return true


func add_team_resource(tid: int, kind: String, amount: int, apply_bonus: bool = false) -> int:
	if amount <= 0:
		return 0
	var clean_id: int = 0 if tid != 1 else 1
	var ts: Dictionary = get_team_state(clean_id)
	var final_amt: int = amount
	if kind == "gold" and apply_bonus:
		final_amt = maxi(1, int(round(float(amount) * gold_multiplier)))
	match kind:
		"gold":
			ts["gold"] = maxi(0, int(ts.get("gold", 0)) + final_amt)
			ts["total_gold_earned"] = int(ts.get("total_gold_earned", 0)) + final_amt
		"wood":
			ts["wood"] = maxi(0, int(ts.get("wood", 0)) + final_amt)
			ts["total_wood_gathered"] = int(ts.get("total_wood_gathered", 0)) + final_amt
		"stone":
			ts["stone"] = maxi(0, int(ts.get("stone", 0)) + final_amt)
			ts["total_stone_gathered"] = int(ts.get("total_stone_gathered", 0)) + final_amt
		"food":
			ts["food"] = maxi(0, int(ts.get("food", 0)) + final_amt)
			ts["total_food_gathered"] = int(ts.get("total_food_gathered", 0)) + final_amt
	team_states[clean_id] = ts
	EventBus.team_economy_updated.emit(clean_id, ts)
	if clean_id == local_team_id:
		_sync_local_from_team()
		if kind == "gold":
			EventBus.gold_changed.emit(gold)
		_emit_economy()
	return final_amt


func has_team_supply_for(tid: int, pop: int = 1) -> bool:
	var ts: Dictionary = get_team_state(tid)
	return (int(ts.get("supply_used", 0)) + maxi(0, pop)) <= int(ts.get("supply_max", BASE_NOMAD_SUPPLY))


func has_team_town_hall(tid: int) -> bool:
	return bool(get_team_state(tid).get("has_town_hall", false))


func ever_team_built_town_hall(tid: int) -> bool:
	return bool(get_team_state(tid).get("ever_built_town_hall", false))


func is_team_keep_emergency(tid: int) -> bool:
	return bool(get_team_state(tid).get("keep_rebuild_emergency", false))


func get_team_blacksmith_damage_bonus(tid: int) -> float:
	return float(get_team_state(tid).get("blacksmith_damage_bonus", 0.0))


func get_team_blacksmith_armor_bonus(tid: int) -> float:
	return float(get_team_state(tid).get("blacksmith_armor_bonus", 0.0))


func get_team_blacksmith_ally_damage_bonus(tid: int) -> float:
	return float(get_team_state(tid).get("blacksmith_ally_damage_bonus", 0.0))


func register_team_building_built(tid: int) -> void:
	var clean_id: int = 0 if tid != 1 else 1
	var ts: Dictionary = get_team_state(clean_id)
	ts["buildings_built"] = int(ts.get("buildings_built", 0)) + 1
	team_states[clean_id] = ts
	if clean_id == local_team_id:
		buildings_built = int(ts["buildings_built"])


func spend_gold(amount: int) -> bool:
	return spend_all(amount, 0, 0, 0)


func add_gold(amount: int, apply_bonus: bool = false) -> int:
	return add_team_resource(local_team_id, "gold", amount, apply_bonus)


func can_afford_all(gold_cost: int, wood_cost: int = 0, stone_cost: int = 0, food_cost: int = 0) -> bool:
	return can_team_afford(local_team_id, gold_cost, wood_cost, stone_cost, food_cost)


func can_afford_resources(gold_cost: int, wood_cost: int = 0, stone_cost: int = 0) -> bool:
	return can_team_afford(local_team_id, gold_cost, wood_cost, stone_cost, 0)


func spend_all(gold_cost: int, wood_cost: int = 0, stone_cost: int = 0, food_cost: int = 0) -> bool:
	return spend_team_all(local_team_id, gold_cost, wood_cost, stone_cost, food_cost)


func spend_resources(gold_cost: int, wood_cost: int = 0, stone_cost: int = 0) -> bool:
	return spend_team_all(local_team_id, gold_cost, wood_cost, stone_cost, 0)


func add_wood(amount: int) -> int:
	return add_team_resource(local_team_id, "wood", amount, false)


func add_stone(amount: int) -> int:
	return add_team_resource(local_team_id, "stone", amount, false)


func add_food(amount: int) -> int:
	return add_team_resource(local_team_id, "food", amount, false)


func has_supply_for(pop: int = 1) -> bool:
	return has_team_supply_for(local_team_id, pop)


# --- UNIFIED TEAM COMBAT TARGETING ---
func is_hostile_to(target: Node3D, my_team_id: int) -> bool:
	if target == null or not is_instance_valid(target):
		return false
	if target.get("_dead") == true:
		return false
	if target.is_in_group("enemies"):
		return true
	if not is_pvp_mode():
		return false
	if target.has_method("is_garrisoned") and bool(target.call("is_garrisoned")):
		return false
	if target is BuildPlot:
		var bp: BuildPlot = target as BuildPlot
		return bp.level > 0 and not bp.is_destroyed and bp.team_id != my_team_id
	var t_val: Variant = target.get("team_id")
	if t_val != null:
		return int(t_val) != my_team_id
	return false


func get_hostile_targets_for(my_team_id: int, include_buildings: bool = true) -> Array[Node3D]:
	var out: Array[Node3D] = []
	if get_tree() == null:
		return out
	if not is_pvp_mode():
		for n: Node in get_tree().get_nodes_in_group("enemies"):
			if n is Node3D and is_instance_valid(n) and n.get("_dead") != true:
				out.append(n as Node3D)
		return out

	for grp: String in ["enemies", "heroes", "allies", "workers"]:
		for n: Node in get_tree().get_nodes_in_group(grp):
			if not (n is Node3D) or not is_instance_valid(n):
				continue
			var n3: Node3D = n as Node3D
			if is_hostile_to(n3, my_team_id) and not out.has(n3):
				out.append(n3)
	if include_buildings:
		for n: Node in get_tree().get_nodes_in_group("destructible_buildings"):
			if n is BuildPlot and is_instance_valid(n):
				var bp: BuildPlot = n as BuildPlot
				if is_hostile_to(bp, my_team_id) and not out.has(bp):
					out.append(bp)
	return out


func apply_combat_damage(target: Node3D, amount: float, attacker: Node3D, knock_dir: Vector3 = Vector3.ZERO, is_crit: bool = false) -> bool:
	if NetworkManager.net_mode == "lan_guest":
		return false
	if target == null or not is_instance_valid(target) or amount <= 0.0:
		return false
	if target.get("_dead") == true:
		return false
	if target is BuildPlot:
		(target as BuildPlot).take_damage(amount, attacker)
		return true
	if target.is_in_group("enemies"):
		if target.has_method("take_damage"):
			target.call("take_damage", amount, knock_dir, is_crit)
			return true
		return false
	if target.has_method("take_damage"):
		var from_pos: Vector3 = attacker.global_position if (attacker != null and is_instance_valid(attacker)) else (target.global_position - knock_dir)
		target.call("take_damage", amount, from_pos)
		return true
	return false


func recalculate_supply() -> void:
	for tid: int in [0, 1]:
		var ts: Dictionary = get_team_state(tid)
		ts["supply_max"] = BASE_NOMAD_SUPPLY
		ts["supply_used"] = 0
		ts["has_town_hall"] = false
		team_states[tid] = ts

	var caps: Array[int] = [BASE_NOMAD_SUPPLY, BASE_NOMAD_SUPPLY]
	var used: Array[int] = [0, 0]
	var th_hp: Array[float] = [0.0, 0.0]
	var th_max: Array[float] = [0.0, 0.0]
	var th_lv: Array[int] = [0, 0]
	var th_cnt: Array[int] = [0, 0]

	if get_tree() != null:
		for n: Node in get_tree().get_nodes_in_group("town_halls"):
			if not is_instance_valid(n) or bool(n.get("is_destroyed")):
				continue
			var lv: int = int(n.get("level"))
			if lv <= 0:
				continue
			var tid: int = clampi(int(n.get("team_id")), 0, 1)
			th_cnt[tid] += 1
			var ts_th: Dictionary = get_team_state(tid)
			ts_th["ever_built_town_hall"] = true
			caps[tid] += 10 + (lv - 1) * 4
			th_hp[tid] += float(n.get("current_hp"))
			th_max[tid] += float(n.get("max_hp"))
			th_lv[tid] = maxi(th_lv[tid], lv)

		for h_node: Node in get_tree().get_nodes_in_group("houses"):
			if not is_instance_valid(h_node) or bool(h_node.get("is_destroyed")):
				continue
			var h_lv: int = int(h_node.get("level"))
			if h_lv > 0:
				var tid_h: int = clampi(int(h_node.get("team_id")), 0, 1)
				caps[tid_h] += 6 + (h_lv - 1) * 2

		for w_node: Node in get_tree().get_nodes_in_group("workers"):
			if is_instance_valid(w_node) and w_node.get("_dead") != true:
				var tid_w: int = clampi(int(w_node.get("team_id")), 0, 1)
				used[tid_w] += 1

		for a_node: Node in get_tree().get_nodes_in_group("allies"):
			if is_instance_valid(a_node) and a_node.get("_dead") != true:
				var tid_a: int = clampi(int(a_node.get("team_id")), 0, 1)
				used[tid_a] += 1

		for bp: Node in get_tree().get_nodes_in_group("build_plots"):
			if is_instance_valid(bp) and bp.has_method("get_queued_supply"):
				var tid_b: int = clampi(int(bp.get("team_id")), 0, 1)
				used[tid_b] += int(bp.call("get_queued_supply"))

	for tid: int in [0, 1]:
		var ts: Dictionary = get_team_state(tid)
		var has_keep_t: bool = (th_cnt[tid] > 0)
		ts["has_town_hall"] = has_keep_t
		if has_keep_t:
			ts["keep_rebuild_emergency"] = false
			ts["keep_emergency_grace"] = 0.0
		ts["supply_max"] = clampi(caps[tid], BASE_NOMAD_SUPPLY, SUPPLY_CAP)
		ts["supply_used"] = maxi(0, used[tid])
		team_states[tid] = ts
		EventBus.team_economy_updated.emit(tid, ts)

	_sync_local_from_team()
	_emit_economy()
	var l_tid: int = clampi(local_team_id, 0, 1)
	EventBus.town_hall_status_changed.emit(has_town_hall, th_hp[l_tid], th_max[l_tid], th_lv[l_tid])


func check_town_hall_defeat(tid: int = -1) -> void:
	recalculate_supply()
	var check_tid: int = local_team_id if tid < 0 else (1 if tid == 1 else 0)
	var ts: Dictionary = get_team_state(check_tid)
	if bool(ts.get("ever_built_town_hall", false)) and not bool(ts.get("has_town_hall", false)) and run_state == "playing":
		if not bool(ts.get("keep_rebuild_emergency", false)):
			ts["keep_rebuild_emergency"] = true
			ts["keep_emergency_grace"] = 45.0
			team_states[check_tid] = ts
			if check_tid == local_team_id:
				_sync_local_from_team()
				EventBus.status_banner_requested.emit(
					"TOWN HALL HANCUR! Bangun ulang Town Hall Keep — bangunan lain terkunci!",
					Color(1.0, 0.34, 0.24)
				)


func _process(delta: float) -> void:
	if run_state != "playing" or is_pvp_mode():
		return
	if not keep_rebuild_emergency:
		return
	if has_town_hall:
		keep_rebuild_emergency = false
		keep_emergency_grace = 0.0
		team_states[local_team_id]["keep_rebuild_emergency"] = false
		return
	var has_workers: bool = get_tree() != null and get_tree().get_nodes_in_group("workers").size() > 0
	if can_afford_resources(40, 60, 0) or has_workers:
		keep_emergency_grace = 45.0
		return
	keep_emergency_grace -= delta
	if keep_emergency_grace <= 0.0:
		trigger_defeat("All Town Halls destroyed with no Workers or resources to rebuild!")


func recalculate_blacksmith_bonuses() -> void:
	var best_lvs: Array[int] = [0, 0]
	var act_counts: Array[int] = [0, 0]
	if get_tree() != null:
		for n: Node in get_tree().get_nodes_in_group("blacksmiths"):
			if not is_instance_valid(n):
				continue
			if bool(n.get("is_destroyed")) or bool(n.get("is_constructing")):
				continue
			var lv: int = int(n.get("level"))
			if lv <= 0:
				continue
			var tid: int = clampi(int(n.get("team_id")), 0, 1)
			act_counts[tid] += 1
			best_lvs[tid] = maxi(best_lvs[tid], lv)

	for tid: int in [0, 1]:
		var dmg: float = 0.0
		var arm: float = 0.0
		var ally_dmg: float = 0.0
		var blv: int = best_lvs[tid]
		if blv == 1:
			dmg = 5.0
			arm = 3.0
			ally_dmg = 0.15
		elif blv == 2:
			dmg = 10.0
			arm = 6.0
			ally_dmg = 0.30
		elif blv >= 3:
			dmg = 16.0
			arm = 10.0
			ally_dmg = 0.45
		if act_counts[tid] > 1:
			var extra: float = float(act_counts[tid] - 1)
			dmg += extra * 2.0
			arm += extra * 1.0
			ally_dmg += extra * 0.05
		var ts: Dictionary = get_team_state(tid)
		ts["blacksmith_damage_bonus"] = dmg
		ts["blacksmith_armor_bonus"] = arm
		ts["blacksmith_ally_damage_bonus"] = ally_dmg
		team_states[tid] = ts

	_sync_local_from_team()
	EventBus.blacksmith_bonus_changed.emit(blacksmith_damage_bonus, blacksmith_armor_bonus, blacksmith_ally_damage_bonus)


func select_hero_class(class_id: String) -> void:
	var cdef: Dictionary = HeroClassCatalog.get_class_def(class_id)
	selected_hero_class = str(cdef.get("id", "knight"))
	hero_selected = true
	EventBus.hero_class_selected.emit(selected_hero_class)


func add_rune_charge(amount: int = 1) -> void:
	if amount <= 0:
		return
	var prev: int = rune_charges
	rune_charges = clampi(rune_charges + amount, 0, required_runes)
	if rune_charges != prev or rune_charges == required_runes:
		EventBus.portal_charged.emit(rune_charges, required_runes)
		AudioManager.play_sfx("sfx_portal_charge", -3.0, 0.04)
		if prev < required_runes and rune_charges >= required_runes:
			EventBus.status_banner_requested.emit(
				"All 5 Runes Charged! Interact with the Ancient Rune Portal to escape!",
				Color(0.35, 0.90, 1.0)
			)


func get_relic_count(relic_id: String) -> int:
	var val: Variant = relic_stacks.get(relic_id, 0)
	return int(val)


func build_run_summary(end_reason: String = "") -> Dictionary:
	var total_relics: int = 0
	for k: Variant in relic_stacks.keys():
		total_relics += int(relic_stacks.get(k, 0))
	return {
		"game_mode": game_mode,
		"local_team_id": local_team_id,
		"pvp_winner_team": pvp_winner_team,
		"days_survived": current_day,
		"kills_total": kills_total,
		"buildings_built": buildings_built,
		"relics_collected": total_relics,
		"total_gold_earned": total_gold_earned,
		"total_wood_gathered": total_wood_gathered,
		"total_stone_gathered": total_stone_gathered,
		"total_food_gathered": total_food_gathered,
		"rune_charges": rune_charges,
		"required_runes": required_runes,
		"reason": end_reason,
	}


func trigger_pvp_result(winner_team: int, reason: String) -> void:
	if run_state != "playing":
		return
	pvp_winner_team = 1 if winner_team == 1 else 0
	var won: bool = (pvp_winner_team == local_team_id)
	run_state = "victory" if won else "defeat"
	Engine.time_scale = 1.0
	AudioManager.play_sfx("sfx_victory" if won else "sfx_defeat", -2.0, 0.0)
	var summary: Dictionary = build_run_summary(reason)
	EventBus.run_ended.emit(won, summary)
	if DisplayServer.get_name() != "headless" and not NetworkManager.is_lan_active():
		get_tree().paused = true


func trigger_victory() -> void:
	if run_state != "playing":
		return
	run_state = "victory"
	Engine.time_scale = 1.0
	AudioManager.play_sfx("sfx_victory", -2.0, 0.0)
	var summary: Dictionary = build_run_summary("Ancient Rune Portal Activated")
	EventBus.run_ended.emit(true, summary)
	if DisplayServer.get_name() != "headless" and not NetworkManager.is_lan_active():
		get_tree().paused = true


func trigger_defeat(reason: String) -> void:
	if run_state != "playing":
		return
	run_state = "defeat"
	Engine.time_scale = 1.0
	AudioManager.play_sfx("sfx_defeat", -2.0, 0.0)
	var summary: Dictionary = build_run_summary(reason)
	EventBus.run_ended.emit(false, summary)
	if DisplayServer.get_name() != "headless" and not NetworkManager.is_lan_active():
		get_tree().paused = true


func reset_run(reload_scene: bool = true) -> void:
	Engine.time_scale = 1.0
	if get_tree() != null:
		get_tree().paused = false
	if reload_scene:
		NetworkManager.leave_room()
	game_mode = "solo"
	local_team_id = 0
	match_config.clear()
	pvp_winner_team = -1
	gold = 80
	wood = 80
	stone = 25
	food = 40
	supply_used = 2
	supply_max = 6
	total_gold_earned = 80
	total_wood_gathered = 0
	total_stone_gathered = 0
	total_food_gathered = 0
	kills_total = 0
	buildings_built = 0
	current_day = 1
	current_phase = "day"
	rune_charges = 0
	run_state = "playing"
	build_mode_active = false
	has_town_hall = false
	ever_built_town_hall = false
	keep_rebuild_emergency = false
	keep_emergency_grace = 0.0
	worker_auto_repair = true
	selected_hero_class = "knight"
	hero_selected = false
	dev_no_cooldown = false
	relic_stacks.clear()
	gold_multiplier = 1.0
	wall_hp_multiplier = 1.0
	tower_burn_dps = 0.0
	storm_sigil_chance = 0.0
	soul_lantern_bonus = 0.0
	dash_cd_multiplier = 1.0
	blacksmith_damage_bonus = 0.0
	blacksmith_armor_bonus = 0.0
	blacksmith_ally_damage_bonus = 0.0
	_init_team_states(80, 80, 25, 40)
	EventBus.game_mode_changed.emit(game_mode, local_team_id)
	EventBus.gold_changed.emit(gold)
	_emit_economy()
	EventBus.town_hall_status_changed.emit(false, 0.0, 0.0, 0)
	EventBus.blacksmith_bonus_changed.emit(0.0, 0.0, 0.0)
	EventBus.build_mode_changed.emit(false, "")
	EventBus.portal_charged.emit(rune_charges, required_runes)
	if reload_scene and get_tree() != null:
		get_tree().reload_current_scene()
