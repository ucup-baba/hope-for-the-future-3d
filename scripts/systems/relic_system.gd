class_name RelicSystem
extends Node

## Manages all 10 stackable PRD Relics, HeroStats recalculation, global modifiers,
## and 3-card Relic Choice offers from Night Wave Clears & Forest Shrines.

const DEFAULT_HERO_STATS: HeroStats = preload("res://data/resources/default_hero_stats.tres")

var _catalog: Array[RelicData] = []
var _by_id: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("relic_system")
	_rng.seed = 20261207
	_build_catalog()
	EventBus.blacksmith_bonus_changed.connect(func(_d: float, _a: float, _ad: float) -> void: recalculate_all_modifiers())
	EventBus.hero_class_selected.connect(func(_cid: String) -> void: recalculate_all_modifiers())


func _build_catalog() -> void:
	var specs: Array[Dictionary] = [
		{"id": "vampiric_fang", "name": "Vampiric Fang", "desc": "+8% Lifesteal on melee hits.", "col": Color(0.92, 0.24, 0.34)},
		{"id": "storm_sigil", "name": "Storm Sigil", "desc": "20% chance for Chain Lightning on melee hit.", "col": Color(0.32, 0.85, 1.0)},
		{"id": "haste_charm", "name": "Haste Charm", "desc": "+20% Attack Speed.", "col": Color(0.35, 0.92, 0.75)},
		{"id": "ironbark_resin", "name": "Ironbark Resin", "desc": "+35% Max HP for all Fortified Gates.", "col": Color(0.92, 0.62, 0.22)},
		{"id": "merchants_pouch", "name": "Merchant's Pouch", "desc": "+25% Gold from harvests and slain enemies.", "col": Color(1.0, 0.84, 0.30)},
		{"id": "executioners_edge", "name": "Executioner's Edge", "desc": "+15% Crit Chance and +40% Crit Damage.", "col": Color(0.96, 0.35, 0.35)},
		{"id": "ember_heart", "name": "Ember Heart", "desc": "Watchtower arrows ignite enemies (10 Burn DPS).", "col": Color(1.0, 0.45, 0.16)},
		{"id": "windstride_boots", "name": "Windstride Boots", "desc": "+18% Move Speed and -15% Dash cooldown.", "col": Color(0.55, 0.88, 1.0)},
		{"id": "guardian_plate", "name": "Guardian Plate", "desc": "+15 Armor and +20 Max Health.", "col": Color(0.75, 0.82, 0.92)},
		{"id": "soul_lantern", "name": "Soul Lantern", "desc": "Allies near the Hero gain +20% Attack & Harvest speed.", "col": Color(0.45, 0.95, 1.0)},
	]
	for sp: Dictionary in specs:
		var rd := RelicData.new()
		rd.id = str(sp["id"])
		rd.display_name = str(sp["name"])
		rd.description = str(sp["desc"])
		rd.icon_path = "res://assets/sprites/relics/%s.png" % rd.id
		rd.accent_color = sp["col"] as Color
		_catalog.append(rd)
		_by_id[rd.id] = rd


func get_catalog() -> Array[RelicData]:
	return _catalog


func get_relic_data(relic_id: String) -> RelicData:
	var val: Variant = _by_id.get(relic_id, null)
	return val as RelicData


func grant_relic(relic_id: String) -> int:
	if not _by_id.has(relic_id):
		return 0
	var prev: int = GameManager.get_relic_count(relic_id)
	var new_count: int = prev + 1
	GameManager.relic_stacks[relic_id] = new_count
	recalculate_all_modifiers()
	var rd: RelicData = get_relic_data(relic_id)
	AudioManager.play_sfx("sfx_relic_pickup", -3.0, 0.04)
	EventBus.relic_acquired.emit(relic_id, new_count)
	if rd != null:
		EventBus.status_banner_requested.emit(
			"Relic Acquired: %s (x%d)" % [rd.display_name, new_count],
			rd.accent_color
		)
	return new_count


func recalculate_all_modifiers() -> void:
	var stats: HeroStats = HeroClassCatalog.create_base_stats(GameManager.selected_hero_class)

	var c_vamp: int = GameManager.get_relic_count("vampiric_fang")
	var c_storm: int = GameManager.get_relic_count("storm_sigil")
	var c_haste: int = GameManager.get_relic_count("haste_charm")
	var c_iron: int = GameManager.get_relic_count("ironbark_resin")
	var c_merch: int = GameManager.get_relic_count("merchants_pouch")
	var c_exec: int = GameManager.get_relic_count("executioners_edge")
	var c_ember: int = GameManager.get_relic_count("ember_heart")
	var c_wind: int = GameManager.get_relic_count("windstride_boots")
	var c_plate: int = GameManager.get_relic_count("guardian_plate")
	var c_lantern: int = GameManager.get_relic_count("soul_lantern")

	stats.lifesteal = minf(0.80, stats.lifesteal + float(c_vamp) * 0.08)
	stats.attack_speed *= (1.0 + float(c_haste) * 0.20)
	stats.crit_chance = minf(0.95, stats.crit_chance + float(c_exec) * 0.15)
	stats.crit_damage += float(c_exec) * 0.40
	stats.move_speed *= (1.0 + float(c_wind) * 0.18)
	stats.armor += float(c_plate) * 15.0 + GameManager.blacksmith_armor_bonus
	stats.attack_damage += GameManager.blacksmith_damage_bonus
	stats.max_health += float(c_plate) * 20.0

	GameManager.storm_sigil_chance = minf(0.65, float(c_storm) * 0.20)
	GameManager.wall_hp_multiplier = 1.0 + float(c_iron) * 0.35
	GameManager.gold_multiplier = 1.0 + float(c_merch) * 0.25
	GameManager.tower_burn_dps = float(c_ember) * 10.0
	GameManager.dash_cd_multiplier = maxf(0.45, pow(0.85, float(c_wind)))
	GameManager.soul_lantern_bonus = float(c_lantern) * 0.20

	EventBus.hero_stats_changed.emit(stats)


func offer_relic_choice(count: int = 3) -> Array:
	var pool: Array[RelicData] = _catalog.duplicate()
	var choices: Array = []
	var take: int = mini(count, pool.size())
	for _i: int in range(take):
		var idx: int = _rng.randi_range(0, pool.size() - 1)
		var rd: RelicData = pool[idx]
		pool.remove_at(idx)
		choices.append(rd)
	EventBus.relic_choice_requested.emit(choices)
	return choices
