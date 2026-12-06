extends SceneTree

## Comprehensive automated headless end-to-end test suite for Hope for the Future 3D.
## Covers Nomad Start, Physics Building Placement, 10 Buildings, Training Queues,
## Watchtower Balcony Garrisoning, Gold Veins, Lake Fishing, RTS Commands, Combat, Relics,
## 4 Hero Classes + 12 Skills, Assassin Dual-Blade, DayNight continuity & Win/Loss flows.

var _failures: int = 0


func _init() -> void:
	create_timer(30.0).timeout.connect(func() -> void:
		printerr("[TIMEOUT] Test suite exceeded 30s limit.")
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
	var event_bus: Node = root.get_node_or_null("EventBus")
	_assert(game_mgr != null and event_bus != null, "Autoloads EventBus & GameManager loaded")
	if game_mgr == null:
		quit(1)
		return

	game_mgr.call("reset_run", false)
	var main_ps: PackedScene = load("res://scenes/main/main.tscn") as PackedScene
	_assert(main_ps != null, "Loaded res://scenes/main/main.tscn")
	var world: Node = main_ps.instantiate()
	root.add_child(world)
	await _step_frames(6)

	var hero: Node3D = world.get_node_or_null("Hero") as Node3D
	var bonfire: Node3D = world.get_node_or_null("Bonfire") as Node3D
	var relic_sys: Node = world.get_node_or_null("RelicSystem")
	var wave_spawner: Node3D = world.get_node_or_null("WaveSpawner") as Node3D
	var build_mgr: Node = world.get_node_or_null("BuildManager")
	var rts_mgr: Node = world.get_node_or_null("RTSCommandManager")
	var day_sys: Node = world.get_node_or_null("DayNightSystem")
	var fish_mgr: Node = world.get_node_or_null("FishingMinigameManager")
	_assert(
		hero != null and bonfire == null and relic_sys != null and wave_spawner != null
		and build_mgr != null and rts_mgr != null and day_sys != null and fish_mgr != null,
		"Nomad world nodes present (Bonfire removed, FishingMinigameManager, RTS & Build active)"
	)
	if hero == null or relic_sys == null or wave_spawner == null or build_mgr == null or rts_mgr == null:
		quit(1)
		return

	# 1. Nomad Start Economy, Supply & Day 1 Hold
	var start_gold: int = int(game_mgr.get("gold"))
	var start_wood: int = int(game_mgr.get("wood"))
	var start_stone: int = int(game_mgr.get("stone"))
	var start_food: int = int(game_mgr.get("food"))
	var start_sup_used: int = int(game_mgr.get("supply_used"))
	var start_sup_max: int = int(game_mgr.get("supply_max"))
	_assert(
		start_gold == 80 and start_wood == 80 and start_stone == 25 and start_food == 40,
		"Nomad starting economy is 80g / 80w / 25s / 40f (got %dg/%dw/%ds/%df)" % [start_gold, start_wood, start_stone, start_food]
	)
	_assert(start_sup_used == 2 and start_sup_max == 6, "Initial Supply is 2/6 (2 starter Workers, got %d/%d)" % [start_sup_used, start_sup_max])
	_assert(not bool(game_mgr.get("has_town_hall")), "Starts without a Town Hall Keep")
	_assert(get_nodes_in_group("build_plots").size() == 0, "Zero pre-built Stronghold plots at Nomad start")
	_assert(get_nodes_in_group("fish_spots").size() == 0, "Zero free starter Lake Fishing spots before building Pier")
	_assert(get_nodes_in_group("harvesters").size() == 2, "Spawned 2 Nomad starter Workers")
	for bid: String in ["town_hall", "house", "lumber_camp", "stone_quarry", "windmill", "wheat_field", "fishing_pier", "barracks", "archery", "watchtower", "wooden_wall", "blacksmith"]:
		_assert(ResourceLoader.exists("res://assets/icons/buildings/icon_%s.png" % bid), "3D rendered preview icon exists for %s" % bid)
	_assert(not bool(game_mgr.call("spend_all", 10, 5, 999, 0)), "Atomic spend_all rejects partial affordability")
	_assert(
		int(game_mgr.get("gold")) == 80 and int(game_mgr.get("wood")) == 80
		and int(game_mgr.get("stone")) == 25 and int(game_mgr.get("food")) == 40,
		"Failed spend_all leaves all 4 resource balances untouched"
	)

	if day_sys != null:
		day_sys.set("normalized_time", 0.36)
		for _h_i: int in range(10):
			day_sys.call("_process", 2.0)
		_assert(
			int(day_sys.get("day_number")) == 1 and str(day_sys.get("current_phase")) == "day",
			"Day 1 holds gracefully until first Town Hall Keep is placed"
		)

	# 2. Building Tech Tree, Windmill Aura, Fire Severity, Proportional Wood Repair & 12 Structures
	_assert(build_mgr.call("place_building", Vector3(-6.0, 0.0, -5.0), "house", 0.0, false, true) == null, "Tech Tree locks House before Town Hall Keep is built")
	_assert(build_mgr.call("place_building", Vector3(0.0, 0.0, -6.2), "wheat_field", 0.0, false, true) == null, "Tech Tree locks Wheat Field before Town Hall Keep")

	var keep_plot: Node3D = build_mgr.call("place_building", Vector3.ZERO, "town_hall", 0.0, false, true) as Node3D
	await _step_frames(3)
	_assert(keep_plot != null, "Placed first Town Hall Keep in open clearing")
	_assert(bool(game_mgr.get("has_town_hall")) and int(game_mgr.get("supply_max")) == 16, "Town Hall unlocked has_town_hall & Supply Max 16")

	var wheat_locked_chk: Dictionary = build_mgr.call("can_place_at", Vector3(0.0, 0.0, -6.2), "wheat_field") as Dictionary
	var barracks_locked_chk: Dictionary = build_mgr.call("can_place_at", Vector3(6.2, 0.0, -5.0), "barracks") as Dictionary
	var archery_locked_chk: Dictionary = build_mgr.call("can_place_at", Vector3(-6.2, 0.0, 4.8), "archery") as Dictionary
	var tower_locked_chk: Dictionary = build_mgr.call("can_place_at", Vector3(5.6, 0.0, 4.6), "watchtower") as Dictionary
	_assert(
		not bool(wheat_locked_chk.get("tech_ok", true)) and str(wheat_locked_chk.get("reason", "")).contains("Windmill")
		and not bool(barracks_locked_chk.get("tech_ok", true)) and not bool(archery_locked_chk.get("tech_ok", true))
		and not bool(tower_locked_chk.get("tech_ok", true)),
		"Tech Tree blocks Wheat/Barracks/Archery/Watchtower until Windmill/House/Lumber/Quarry are built"
	)

	var overlap_keep: Dictionary = build_mgr.call("can_place_at", Vector3(0.5, 0.0, 0.5), "house") as Dictionary
	_assert(not bool(overlap_keep.get("spatial_ok", true)), "Physics placement rejects overlapping existing Keep")

	var tree_for_overlap: Node3D = get_nodes_in_group("wood_nodes")[0] as Node3D
	var overlap_tree: Dictionary = build_mgr.call("can_place_at", tree_for_overlap.global_position, "house") as Dictionary
	_assert(not bool(overlap_tree.get("spatial_ok", true)), "Physics placement rejects overlapping live Pine Tree")

	var lake_check: Dictionary = build_mgr.call("can_place_at", Vector3(13.2, 0.0, 10.8), "house") as Dictionary
	_assert(not bool(lake_check.get("spatial_ok", true)), "BuildManager blocks building on organic Forest Pond")

	game_mgr.call("add_gold", 2500, false)
	game_mgr.call("add_wood", 2500)
	game_mgr.call("add_stone", 1200)
	game_mgr.call("add_food", 1200)

	var pre_hero_dmg: float = float((hero.get("stats") as Resource).get("attack_damage"))
	# Tier 1 prerequisites first: House, Lumber Camp, Stone Quarry, Windmill, Gate Wall
	var house_plot: Node3D = build_mgr.call("place_building", Vector3(-6.0, 0.0, -5.0), "house", 0.0, false, true) as Node3D
	var lumber_plot: Node3D = build_mgr.call("place_building", Vector3(-8.2, 0.0, 0.0), "lumber_camp", 0.0, false, true) as Node3D
	var quarry_plot: Node3D = build_mgr.call("place_building", Vector3(8.2, 0.0, 0.0), "stone_quarry", 0.0, false, true) as Node3D
	var windmill_plot: Node3D = build_mgr.call("place_building", Vector3(-3.4, 0.0, -6.8), "windmill", 0.0, false, true) as Node3D
	var tested_wall: Node3D = build_mgr.call("place_building", Vector3(0.0, 0.0, 6.2), "wooden_wall", 0.0, false, true) as Node3D
	_assert(windmill_plot != null and windmill_plot.is_in_group("windmills") and windmill_plot.find_child("WindmillBlades", true, false) != null, "Windmill built cleanly with rotating WindmillBlades")

	var smith_locked_chk: Dictionary = build_mgr.call("can_place_at", Vector3(3.8, 0.0, -0.4), "blacksmith") as Dictionary
	_assert(not bool(smith_locked_chk.get("tech_ok", true)), "Tech Tree locks Blacksmith until Barracks is also built")

	# Tier 2 & Fishing Pier shore check
	var pier_inland: Dictionary = build_mgr.call("can_place_at", Vector3(2.0, 0.0, 2.0), "fishing_pier") as Dictionary
	var pier_deep: Dictionary = build_mgr.call("can_place_at", Vector3(13.2, 0.0, 10.8), "fishing_pier") as Dictionary
	_assert(not bool(pier_inland.get("spatial_ok", true)) and not bool(pier_deep.get("spatial_ok", true)), "Fishing Pier requires Lake shoreline (rejects inland & deep water)")

	var wb_node: Node = world.get_node_or_null("WorldBuilder")
	var pier_pos: Vector3 = wb_node.get_script().call("_find_lake_shore_spot", -2.38, 0.68) as Vector3
	var pier_plot: Node3D = build_mgr.call("place_building", pier_pos, "fishing_pier", 0.0, false, true) as Node3D
	_assert(pier_plot != null and pier_plot.is_in_group("fishing_piers"), "Fishing Pier built cleanly on Lake shoreline and auto-oriented")

	var wheat_plot: Node3D = build_mgr.call("place_building", Vector3(0.0, 0.0, -6.2), "wheat_field", 0.0, false, true) as Node3D
	var barracks_plot: Node3D = build_mgr.call("place_building", Vector3(6.2, 0.0, -5.0), "barracks", 0.0, false, true) as Node3D
	var archery_plot: Node3D = build_mgr.call("place_building", Vector3(-6.2, 0.0, 4.8), "archery", 0.0, false, true) as Node3D
	var tested_tower: Node3D = build_mgr.call("place_building", Vector3(5.6, 0.0, 4.6), "watchtower", 0.0, false, true) as Node3D
	# Tier 3 Blacksmith
	var smith_plot: Node3D = build_mgr.call("place_building", Vector3(3.8, 0.0, -0.4), "blacksmith", 0.0, false, true) as Node3D
	await _step_frames(3)

	_assert(
		house_plot != null and barracks_plot != null and archery_plot != null
		and tested_tower != null and tested_wall != null and lumber_plot != null
		and quarry_plot != null and windmill_plot != null and wheat_plot != null
		and smith_plot != null and pier_plot != null,
		"All 12 buildable RTS structures placed & built in valid Tech Tree order"
	)
	_assert(bool(wheat_plot.call("has_nearby_windmill")) and int(wheat_plot.call("get_harvest_value")) >= 10, "Windmill boosts nearby Wheat Field harvest by +25%% (8 -> 10)")
	_assert(int(game_mgr.get("supply_max")) == 22, "House added +6 Supply capacity (total 22)")
	var wall_col: StaticBody3D = tested_wall.get_node("ColliderBody") as StaticBody3D
	_assert(wall_col.collision_layer == 32, "Gate Wall uses Layer 6 EnemyBarriers (32)")
	var post_hero_dmg: float = float((hero.get("stats") as Resource).get("attack_damage"))
	_assert(post_hero_dmg > pre_hero_dmg and float(game_mgr.get("blacksmith_ally_damage_bonus")) > 0.0, "Blacksmith Forge buffs Hero Attack & Allied Troops")

	# 2b. Building Fire Severity & Proportional Wood-Only Worker Repair
	var house_max: float = float(house_plot.get("max_hp"))
	house_plot.call("take_damage", house_max * 0.48, null)
	_assert(int(house_plot.get("fire_severity")) == 1, "Damaged building at ~52%% HP activates Tier 1 light Fire & Smoke")
	house_plot.call("take_damage", house_max * 0.32, null)
	_assert(int(house_plot.get("fire_severity")) == 2, "Critically damaged building at ~20%% HP activates Tier 2 heavy Fire")
	var full_wood_rep: int = int(house_plot.call("get_full_repair_wood_cost"))
	var rem_wood_rep: int = int(house_plot.call("get_remaining_repair_wood_cost"))
	_assert(rem_wood_rep > 0 and rem_wood_rep <= full_wood_rep, "Proportional Wood repair cost scales below initial build Wood (%d/%d)" % [rem_wood_rep, full_wood_rep])
	var gold_pre_rep: int = int(game_mgr.get("gold"))
	var stone_pre_rep: int = int(game_mgr.get("stone"))
	var wood_pre_rep: int = int(game_mgr.get("wood"))
	var rep_worker: Node3D = get_nodes_in_group("harvesters")[0] as Node3D
	rep_worker.global_position = house_plot.global_position + Vector3(1.5, 0.0, 0.0)
	rep_worker.call("command_build_or_repair", house_plot)
	for _rstep: int in range(25):
		await physics_frame
		await process_frame
		rep_worker.set("_state_timer", 0.0)
		if float(house_plot.get("current_hp")) >= house_max - 0.5:
			break
	_assert(
		float(house_plot.get("current_hp")) >= house_max - 1.0
		and int(house_plot.get("fire_severity")) == 0
		and int(game_mgr.get("wood")) < wood_pre_rep
		and int(game_mgr.get("gold")) == gold_pre_rep
		and int(game_mgr.get("stone")) == stone_pre_rep,
		"Worker repairs damaged House proportionally using ONLY Wood and extinguishes fire"
	)

	# 3. Hero-Only Timed Construction (Workers stay idle/gathering, never hammer!) + Training Queue
	var anim_house: Node3D = build_mgr.call("place_building", Vector3(-4.0, 0.0, 8.2), "house", 0.0, false, false) as Node3D
	_assert(anim_house != null and bool(anim_house.get("is_constructing")) and anim_house.is_in_group("under_construction"), "Free-placed building starts timed Hero construction")
	var chk_worker: Node3D = get_nodes_in_group("harvesters")[0] as Node3D
	chk_worker.global_position = anim_house.global_position + Vector3(1.5, 0.0, 0.0)
	await _step_frames(5)
	_assert(int(chk_worker.get("_state")) != 6, "Workers do NOT enter ASSIST_BUILD (Hero-only timed building)")
	if anim_house != null:
		var mid_prog: float = float(anim_house.get("construction_progress"))
		anim_house.call("_process_construction", 1.2)
		_assert(float(anim_house.get("construction_progress")) > mid_prog and int(anim_house.get("level")) == 0, "Timed construction advances smoothly without hammering")
		for _cstep: int in range(18):
			if not bool(anim_house.get("is_constructing")):
				break
			anim_house.call("_process_construction", 0.5)
		_assert(not bool(anim_house.get("is_constructing")) and int(anim_house.get("level")) == 1, "Construction completes at Lv1 cleanly")

	var workers_before: int = get_nodes_in_group("harvesters").size()
	var allies_before: int = get_nodes_in_group("allies").size()
	var sup_before_queue: int = int(game_mgr.get("supply_used"))
	_assert(bool(keep_plot.call("queue_unit", "worker")), "Town Hall queued Worker")
	_assert(bool(barracks_plot.call("queue_unit", "swordsman")), "Barracks queued Swordsman")
	_assert(bool(archery_plot.call("queue_unit", "archer")), "Archery Range queued Archer")
	_assert(int(game_mgr.get("supply_used")) == sup_before_queue + 3, "Training queue immediately reserves Supply (+3)")

	for _qstep: int in range(12):
		keep_plot.call("_process_training_queue", 1.0)
		barracks_plot.call("_process_training_queue", 1.0)
		archery_plot.call("_process_training_queue", 1.0)
	await _step_frames(3)
	_assert(get_nodes_in_group("harvesters").size() == workers_before + 1, "Town Hall spawned trained Worker")
	_assert(get_nodes_in_group("allies").size() == allies_before + 2, "Barracks & Archery Range spawned Swordsman & Archer")

	var spawned_archer: Node3D = null
	var spawned_sword: Node3D = null
	for al: Node in get_nodes_in_group("allies"):
		var role_s: String = str(al.get("unit_role"))
		if role_s == "archer" and spawned_archer == null:
			spawned_archer = al as Node3D
		elif role_s == "swordsman" and spawned_sword == null:
			spawned_sword = al as Node3D
	_assert(spawned_archer != null and spawned_sword != null, "Distinct Swordsman & Archer units active in world")

	# 4. Watchtower Balcony Garrisoning & Multi-Arrow Combat
	for e_node: Node in get_nodes_in_group("enemies").duplicate():
		e_node.queue_free()
	await _step_frames(2)

	var base_tower_range: float = float(tested_tower.call("get_watchtower_effective_range"))
	_assert(bool(tested_tower.call("garrison_archer", spawned_archer)), "Archer garrisoned onto Watchtower balcony")
	_assert((tested_tower.get("garrisoned_archers") as Array).size() == 1, "Watchtower tracks garrisoned Archer count == 1")
	_assert(float(tested_tower.call("get_watchtower_effective_range")) > base_tower_range + 2.0, "Garrisoned Watchtower boosts effective range +35%%")

	var target_enemy: Node3D = wave_spawner.call("spawn_enemy", "raider", tested_tower.global_position + Vector3(3.0, 0.0, 0.0), true, 1.0) as Node3D
	target_enemy.set_physics_process(false)
	var pre_hp: float = float(target_enemy.get("_hp"))
	for _i: int in range(70):
		await physics_frame
	_assert(float(target_enemy.get("_hp")) < pre_hp or bool(target_enemy.get("_dead")), "Garrisoned Watchtower salvo damaged Raider")
	if is_instance_valid(target_enemy):
		target_enemy.queue_free()
	_assert(int(tested_tower.call("eject_all_archers")) == 1 and (tested_tower.get("garrisoned_archers") as Array).is_empty(), "Ejecting Watchtower returns Archer back to ground")
	await _step_frames(2)

	# 5. Gold Veins, Built Fishing Pier Worker Fishing & Hero Mini-Game, Wood & Stone
	var wood_nodes: Array = get_nodes_in_group("wood_nodes")
	var stone_nodes: Array = get_nodes_in_group("stone_nodes")
	var gold_nodes: Array = get_nodes_in_group("gold_nodes")
	var fishing_piers: Array = get_nodes_in_group("fishing_piers")
	_assert(wood_nodes.size() >= 85, "Expanded forest populated >= 85 Pine Trees (got %d)" % wood_nodes.size())
	_assert(stone_nodes.size() >= 22, "Expanded quarry populated >= 22 Stone Outcrops (got %d)" % stone_nodes.size())
	_assert(gold_nodes.size() >= 6, "World spawned >= 6 Gold Veins (got %d)" % gold_nodes.size())
	_assert(fishing_piers.size() >= 1, "Built Fishing Pier registered in fishing_piers (got %d)" % fishing_piers.size())

	var test_tree: Node3D = wood_nodes[0] as Node3D
	var test_rock: Node3D = stone_nodes[0] as Node3D
	var test_gold: Node3D = gold_nodes[0] as Node3D
	var tree_yield: int = int(test_tree.call("hit_by_gatherer", 999.0, Vector3.RIGHT, false))
	var rock_yield: int = int(test_rock.call("hit_by_gatherer", 999.0, Vector3.LEFT, false))
	var gold_yield: int = int(test_gold.call("hit_by_gatherer", 999.0, Vector3.FORWARD, false))
	_assert(tree_yield > 0 and rock_yield > 0 and gold_yield > 0, "Chopping Wood, Mining Stone & Mining Gold Vein all yield resources")
	test_tree.call("_regrow")
	test_rock.call("_regrow")
	test_gold.call("_regrow")
	_assert(not bool(test_gold.get("is_depleted")), "Depleted resource nodes regrow cleanly")

	var wf: int = int(pier_plot.call("harvest_fish_by_worker", 12))
	_assert(wf == 12, "Worker fishing at built Pier yields +12 Food trip")

	# Hero Stardew Fishing Mini-Game lifecycle (early tap miss + waiting->bite->reeling->caught)
	_assert(bool(pier_plot.call("complete_interact")) and bool(fish_mgr.call("is_active")), "Pier interact starts Hero Fishing Mini-Game")
	_assert(str(fish_mgr.get("phase")) == "waiting" and bool(hero.get("is_fishing")), "Fishing starts in waiting phase & locks Hero onto pier")
	fish_mgr.call("tap_action")
	_assert(str(fish_mgr.get("phase")) == "missed", "Tapping too early transitions to missed")
	fish_mgr.call("cancel_fishing")
	_assert(not bool(fish_mgr.call("is_active")) and not bool(hero.get("is_fishing")), "Cancel resets Hero fishing stance cleanly")

	_assert(bool(fish_mgr.call("start_fishing", pier_plot, false)), "Restart Hero fishing minigame cleanly")
	for _wt: int in range(60):
		if str(fish_mgr.get("phase")) == "bite":
			break
		fish_mgr.call("tick_minigame", 0.08)
	_assert(str(fish_mgr.get("phase")) == "bite", "Waiting phase transitions to Bite strike window")
	fish_mgr.call("tap_action")
	_assert(str(fish_mgr.get("phase")) == "reeling", "Tapping in bite window transitions to Stardew Reeling bar")
	var pre_catch_food: int = int(game_mgr.get("food"))
	var pre_catch_wood: int = int(game_mgr.get("wood"))
	var pre_catch_gold: int = int(game_mgr.get("gold"))
	for _rl: int in range(80):
		if str(fish_mgr.get("phase")) != "reeling":
			break
		fish_mgr.set("bar_pos", float(fish_mgr.get("fish_pos")))
		fish_mgr.call("tick_minigame", 0.05)
	_assert(
		str(fish_mgr.get("phase")) == "caught"
		and (int(game_mgr.get("food")) > pre_catch_food or int(game_mgr.get("wood")) > pre_catch_wood or int(game_mgr.get("gold")) > pre_catch_gold),
		"Holding green zone on fish catches reward & grants Food/Gold/Wood"
	)
	fish_mgr.call("cancel_fishing")
	hero.global_position = Vector3(0.0, 0.0, 3.6)

	# 6. RTSCommandManager Selection & Commands
	rts_mgr.call("select_all_combat_troops")
	_assert((rts_mgr.get("selected_units") as Array).size() >= 2, "RTS F2 selects all Swordsmen & Archers")
	rts_mgr.call("issue_command_card_action", "hold")
	_assert(int(spawned_sword.get("_state")) == 4, "RTS Hold command sets combat unit to HOLD")
	rts_mgr.call("issue_command_card_action", "stop")
	_assert(int(spawned_sword.get("_state")) == 0, "RTS Stop command clears order to IDLE")
	rts_mgr.call("select_next_idle_worker")
	_assert((rts_mgr.get("selected_units") as Array).size() == 1, "RTS F3 cycles worker selection")
	rts_mgr.call("select_building", keep_plot)
	_assert(rts_mgr.get("selected_building") == keep_plot, "RTS selects Town Hall Keep")
	rts_mgr.call("clear_selection")
	_assert(rts_mgr.get("selected_building") == null and (rts_mgr.get("selected_units") as Array).is_empty(), "RTS clear_selection returns to Hero Mode")

	# 7. All 5 Enemy Archetypes, Burn DoT, Wall Destruction & Relics
	var archetypes: Array[String] = ["swarmer", "raider", "brute", "archer", "warden"]
	var spawned_hp: Dictionary = {}
	for atype: String in archetypes:
		var en: Node3D = wave_spawner.call("spawn_enemy", atype, Vector3(0.0, 0.0, 14.0), false, 1.0) as Node3D
		spawned_hp[atype] = float(en.get("max_hp"))
		if atype == "warden":
			_assert(bool(en.get("is_boss")), "Night Warden has is_boss = true")
		elif atype == "archer":
			_assert(bool(en.get("is_ranged")), "Cursed Archer has is_ranged = true")
		elif atype == "brute":
			_assert(float(en.get("siege_multiplier")) >= 2.0, "Siege Brute has heavy wall siege multiplier")
			var bhp0: float = float(en.get("_hp"))
			en.call("apply_burn", 24.0, 2.0)
			for _b: int in range(35):
				await physics_frame
			_assert(float(en.get("_hp")) < bhp0, "Burn DoT ticked down enemy HP")
		en.queue_free()
	_assert(
		float(spawned_hp["warden"]) > float(spawned_hp["brute"])
		and float(spawned_hp["brute"]) > float(spawned_hp["raider"])
		and float(spawned_hp["raider"]) > float(spawned_hp["swarmer"]),
		"All 5 enemy classes have distinct escalating HP tiers"
	)
	await _step_frames(2)

	tested_wall.call("take_damage", float(tested_wall.get("current_hp")) + 50.0, null)
	_assert(bool(tested_wall.get("is_destroyed")) and not tested_wall.is_in_group("destructible_buildings"), "Fortified Gate transitions cleanly to destroyed rubble at 0 HP")

	var all_relic_ids: Array[String] = [
		"vampiric_fang", "storm_sigil", "haste_charm", "ironbark_resin", "merchants_pouch",
		"executioners_edge", "ember_heart", "windstride_boots", "guardian_plate", "soul_lantern",
	]
	for rid: String in all_relic_ids:
		relic_sys.call("grant_relic", rid)
	_assert(int(relic_sys.call("grant_relic", "vampiric_fang")) == 2, "Relics stack cleanly (Vampiric Fang x2)")
	var hstats: Resource = hero.get("stats") as Resource
	_assert(is_equal_approx(float(hstats.get("lifesteal")), 0.24), "HeroStats synced with Vampiric Fang x2 (24%%)")
	_assert((relic_sys.call("offer_relic_choice", 3) as Array).size() == 3, "Relic choice offers 3 distinct relics")

	# 8. Forest Exploration POIs (Shrine, Chest, Lost Soul)
	var shrines_done: int = 0
	var chests_done: int = 0
	var souls_done: int = 0
	var gold_before_chest: int = int(game_mgr.get("gold"))
	var runes_before_shrine: int = int(game_mgr.get("rune_charges"))
	var allies_before_rescue: int = get_nodes_in_group("allies").size()
	for poi_node: Node in get_nodes_in_group("forest_pois"):
		var ptype: String = str(poi_node.get("poi_type"))
		if ptype == "shrine" and shrines_done == 0:
			poi_node.call("complete_interact")
			shrines_done += 1
		elif ptype == "chest" and chests_done == 0:
			poi_node.call("complete_interact")
			chests_done += 1
		elif ptype == "lost_soul" and souls_done == 0:
			poi_node.call("complete_interact")
			souls_done += 1
	await _step_frames(2)
	_assert(int(game_mgr.get("rune_charges")) == runes_before_shrine + 1, "Forest Shrine grants +1 Rune Charge")
	_assert(int(game_mgr.get("gold")) > gold_before_chest, "Treasure Chest grants Gold with Merchant bonus")
	_assert(get_nodes_in_group("allies").size() == allies_before_rescue + 1, "Lost Soul camp rescues permanent combat troop")

	# 9. Night WaveSpawner & DayNight Continuity
	wave_spawner.call("start_night_wave", 1)
	_assert(bool(wave_spawner.call("is_wave_active")), "WaveSpawner activates for Night 1")
	var queue: Array = wave_spawner.get("_spawn_queue") as Array
	for item: Dictionary in queue:
		item["delay"] = 0.0
	wave_spawner.set("_spawn_timer", 0.0)
	await _step_frames(8)
	var alive_list: Array = get_nodes_in_group("enemies").duplicate()
	_assert(alive_list.size() >= 5, "WaveSpawner spawned Night 1 enemy squad (%d enemies)" % alive_list.size())
	var runes_before_clear: int = int(game_mgr.get("rune_charges"))
	for e_node: Node in alive_list:
		if is_instance_valid(e_node):
			e_node.call("take_damage", 9999.0, Vector3.FORWARD, true)
	await _step_frames(15)
	_assert(not bool(wave_spawner.call("is_wave_active")), "WaveSpawner cleared Night 1 wave")
	_assert(int(game_mgr.get("rune_charges")) == runes_before_clear + 1, "Clearing Night Wave awards +1 Rune Charge")
	_assert(float(tested_wall.get("current_hp")) > 0.0 and not bool(tested_wall.get("is_destroyed")), "Clearing Night Wave rebuilds destroyed Gate Wall at 50%% HP")

	if day_sys != null:
		var prev_sat: Dictionary = day_sys.get_script().call("sample_atmosphere", 0.0) as Dictionary
		var max_sun_jump: float = 0.0
		for step_i: int in range(1, 101):
			var cur_sat: Dictionary = day_sys.get_script().call("sample_atmosphere", float(step_i) * 0.01) as Dictionary
			max_sun_jump = maxf(max_sun_jump, absf(float(cur_sat["sun_energy"]) - float(prev_sat["sun_energy"])))
			prev_sat = cur_sat
		_assert(max_sun_jump < 0.18, "Atmosphere transitions continuously without abrupt snaps (sun=%.3f)" % max_sun_jump)
		day_sys.set("normalized_time", 0.78)
		day_sys.set("current_phase", "night")
		day_sys.set("day_number", 1)
		day_sys.call("_on_night_wave_cleared", 1)
		for _tstep: int in range(8):
			day_sys.call("_process", 0.5)
		_assert(int(day_sys.get("day_number")) == 2 and str(day_sys.get("current_phase")) == "day", "Night clear glides smoothly into Day 2 Morning")

	# 10. BorderMist, 4 Hero Classes & 12 Skills, Ranged LMB, Assassin Dual-Blade, No-CD
	var world_builder: Node = world.get_node_or_null("WorldBuilder")
	if world_builder != null:
		var mist_node: Node = world_builder.get_node_or_null("BorderMist")
		_assert(mist_node != null and mist_node.get_child_count() >= 20, "BorderMist curtains & silhouette pines generated")

	var hero_orig_pos: Vector3 = hero.global_position
	for cid: String in ["knight", "wizard", "assassin", "hunter"]:
		game_mgr.call("select_hero_class", cid)
		await _step_frames(2)
		_assert(str(hero.get("hero_class_id")) == cid, "Hero class switched cleanly to %s" % cid)
		Engine.time_scale = 1.0
		hero.global_position = Vector3(-1.5, 0.0, 9.6)
		hero.set("_last_move_dir", Vector3.FORWARD)
		hero.set("_aim_dir", Vector3.FORWARD)
		hero.set("_lunge_vel", Vector3.ZERO)
		var dummy: Node3D = wave_spawner.call("spawn_enemy", "brute", Vector3(-1.5, 0.0, 7.8), false, 2.5) as Node3D
		if dummy != null:
			dummy.set_physics_process(false)
			var pre_d_hp: float = float(dummy.get("_hp"))
			for slot_i: int in range(3):
				_assert(bool(hero.call("cast_skill", slot_i)), "Class %s cast skill %d [Q/E/R]" % [cid, slot_i])
				await _step_frames(4)
			await _step_frames(18)
			var post_d_hp: float = float(dummy.get("_hp")) if is_instance_valid(dummy) else 0.0
			_assert(post_d_hp < pre_d_hp or not is_instance_valid(dummy), "Class %s skills dealt damage (%.0f -> %.0f)" % [cid, pre_d_hp, post_d_hp])
			if is_instance_valid(dummy):
				dummy.queue_free()
		await _step_frames(2)

	for rcid: String in ["wizard", "hunter"]:
		game_mgr.call("select_hero_class", rcid)
		await _step_frames(2)
		var r_tree: Node3D = get_nodes_in_group("wood_nodes")[0] as Node3D
		var pre_tree_hp: float = float(r_tree.get("current_hp"))
		Engine.time_scale = 1.0
		hero.global_position = r_tree.global_position + Vector3(0.0, 0.0, 2.2)
		hero.set("_last_move_dir", Vector3.FORWARD)
		hero.set("_aim_dir", Vector3.FORWARD)
		hero.set("_lunge_vel", Vector3.ZERO)
		hero.set("_attack_cd", 0.0)
		hero.call("_perform_basic_attack")
		for _rf: int in range(18):
			await physics_frame
		_assert(float(r_tree.get("current_hp")) < pre_tree_hp or bool(r_tree.get("is_depleted")), "Ranged LMB (%s) hits Wood ResourceNode" % rcid)
		r_tree.call("_regrow")

	game_mgr.call("select_hero_class", "assassin")
	await _step_frames(2)
	var a_dummy: Node3D = wave_spawner.call("spawn_enemy", "brute", Vector3(-1.5, 0.0, 7.9), false, 2.5) as Node3D
	if a_dummy != null:
		a_dummy.set_physics_process(false)
		Engine.time_scale = 1.0
		hero.global_position = Vector3(-1.5, 0.0, 9.2)
		hero.set("_last_move_dir", Vector3.FORWARD)
		hero.set("_aim_dir", Vector3.FORWARD)
		hero.set("_lunge_vel", Vector3.ZERO)
		hero.set("_attack_cd", 0.0)
		hero.set("_combo_step", 0)
		var pre_a_hp: float = float(a_dummy.get("_hp"))
		hero.call("_perform_basic_attack")
		await create_timer(0.18).timeout
		await _step_frames(3)
		var post_a_hp: float = float(a_dummy.get("_hp")) if is_instance_valid(a_dummy) else 0.0
		var h_stats: HeroStats = hero.get("stats") as HeroStats
		var single_dmg: float = h_stats.attack_damage * 0.60 if h_stats != null else 20.0
		_assert((pre_a_hp - post_a_hp) > single_dmg, "Assassin LMB dealt rapid dual-blade damage (dealt %.1f > %.1f)" % [pre_a_hp - post_a_hp, single_dmg])
		if is_instance_valid(a_dummy):
			a_dummy.queue_free()

	game_mgr.set("dev_no_cooldown", true)
	_assert(bool(hero.call("cast_skill", 0)) and bool(hero.call("cast_skill", 0)), "Dev No-Cooldown allows immediate repeat skill cast")
	hero.global_position = hero_orig_pos
	game_mgr.call("select_hero_class", "knight")
	await _step_frames(2)

	# 10b. Mobile Optimization: 4x4 Foliage Chunking, Light Culling & GraphicsManager Presets
	var gfx_mgr: Node = root.get_node_or_null("GraphicsManager")
	var cam_rig: Node = world.get_node_or_null("CameraRig")
	var wb_perf: Node = world.get_node_or_null("WorldBuilder")
	_assert(gfx_mgr != null and cam_rig != null and wb_perf != null, "GraphicsManager, CameraRig & WorldBuilder ready for Mobile perf test")
	if gfx_mgr != null and cam_rig != null and wb_perf != null:
		var f_init: Dictionary = wb_perf.call("get_foliage_stats") as Dictionary
		_assert(int(f_init.get("chunks", 0)) >= 48, "Foliage scattered into >= 48 spatial 4x4 culling chunks (got %d)" % int(f_init.get("chunks", 0)))

		gfx_mgr.call("apply_preset", "low", false)
		await _step_frames(2)
		var f_low: Dictionary = wb_perf.call("get_foliage_stats") as Dictionary
		_assert(
			not bool(cam_rig.get("dof_enabled"))
			and int(gfx_mgr.get("active_omni_count")) <= 3,
			"Low preset disables DoF & caps dynamic OmniLights <= 3 (got %d)" % int(gfx_mgr.get("active_omni_count"))
		)

		gfx_mgr.call("apply_preset", "medium", false)
		await _step_frames(2)
		var f_med: Dictionary = wb_perf.call("get_foliage_stats") as Dictionary
		_assert(
			not bool(cam_rig.get("dof_enabled"))
			and int(gfx_mgr.get("active_omni_count")) <= 6,
			"Medium HD preset disables DoF & caps dynamic OmniLights <= 6 (got %d)" % int(gfx_mgr.get("active_omni_count"))
		)

		gfx_mgr.call("apply_preset", "high", false)
		await _step_frames(2)
		var f_high: Dictionary = wb_perf.call("get_foliage_stats") as Dictionary
		_assert(
			bool(cam_rig.get("dof_enabled"))
			and int(f_low.get("visible_cards", 0)) < int(f_med.get("visible_cards", 0))
			and int(f_med.get("visible_cards", 0)) < int(f_high.get("visible_cards", 0)),
			"Foliage scaling adapts smoothly across Low/Med/High (%d < %d < %d)" % [
				int(f_low.get("visible_cards", 0)),
				int(f_med.get("visible_cards", 0)),
				int(f_high.get("visible_cards", 0)),
			]
		)

	# 11. Victory via RunePortal, Town Hall Defeat & Reset
	var portal: Node3D = get_first_node_in_group("rune_portal") as Node3D
	_assert(portal != null, "AncientRunePortal present in world")
	game_mgr.call("add_rune_charge", 5)
	_assert(bool(portal.call("complete_interact")) and str(game_mgr.get("run_state")) == "victory", "Activating 5/5 RunePortal triggers victory")

	game_mgr.call("reset_run", false)
	_assert(
		str(game_mgr.get("run_state")) == "playing"
		and int(game_mgr.get("gold")) == 80
		and int(game_mgr.get("wood")) == 80
		and int(game_mgr.get("stone")) == 25
		and int(game_mgr.get("food")) == 40
		and not bool(game_mgr.get("has_town_hall"))
		and is_zero_approx(float(game_mgr.get("blacksmith_damage_bonus")))
		and not bool(game_mgr.get("dev_no_cooldown"))
		and int(game_mgr.get("rune_charges")) == 0,
		"GameManager.reset_run cleanly restores Nomad defaults"
	)

	# Also verify Keep-Destroyed Emergency Mode (locks other buildings until rebuilt; Hero death w/o Keep = Defeat)
	game_mgr.call("add_gold", 500, false)
	game_mgr.call("add_wood", 500)
	game_mgr.call("recalculate_supply")
	keep_plot.call("take_damage", 99999.0, null)
	await _step_frames(2)
	_assert(
		str(game_mgr.get("run_state")) == "playing"
		and bool(game_mgr.get("keep_rebuild_emergency"))
		and not bool(game_mgr.get("has_town_hall")),
		"Destroying Town Hall enters Emergency Rebuild Mode without instant defeat"
	)
	_assert(
		build_mgr.call("place_building", Vector3(-4.5, 0.0, 1.5), "house", 0.0, false, true) == null,
		"Emergency Mode locks non-Keep buildings until Town Hall Keep is rebuilt"
	)
	var rebuilt_keep: Node3D = build_mgr.call("place_building", Vector3(-2.8, 0.0, 3.8), "town_hall", 0.0, false, true) as Node3D
	await _step_frames(2)
	_assert(
		rebuilt_keep != null
		and bool(game_mgr.get("has_town_hall"))
		and not bool(game_mgr.get("keep_rebuild_emergency")),
		"Rebuilding Town Hall Keep clears Emergency Mode and restores base"
	)
	rebuilt_keep.call("take_damage", 99999.0, null)
	await _step_frames(2)
	hero.set("_invuln_timer", 0.0)
	hero.call("take_damage", 99999.0, Vector3.ZERO)
	await _step_frames(2)
	_assert(str(game_mgr.get("run_state")) == "defeat", "Hero falling while Keep is destroyed triggers defeat state")

	game_mgr.call("reset_run", false)
	world.queue_free()

	if _failures > 0:
		printerr("TEST SUITE FAILED: %d failure(s)." % _failures)
		quit(1)
	else:
		print("=== ALL INTEGRATION TESTS PASSED ===")
		quit(0)
