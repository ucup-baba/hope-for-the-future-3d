class_name HeroClassCatalog
extends Object

## Catalog of the 4 playable Hero Classes (Swordman -> Knight, Mage -> Wizard,
## Thief -> Assassin, Archer -> Hunter), their Ragnarok-inspired stats, sprite sheets,
## and 3 unlocked active skills each.

const CLASS_ORDER: Array[String] = ["knight", "wizard", "assassin", "hunter"]

const CLASSES: Dictionary = {
	"knight": {
		"id": "knight",
		"first_class": "Swordman",
		"second_class": "Knight",
		"display_name": "Swordman · Knight",
		"role": "Vanguard Bruiser · Heavy Armor",
		"accent_color": Color(0.32, 0.64, 0.98),
		"sprite_path": "res://assets/sprites/hero_knight_sheet.png",
		"emblem_path": "res://assets/sprites/skills/class_knight.png",
		"attack_style": "melee_sword",
		"stats": {
			"max_health": 150.0,
			"attack_damage": 26.0,
			"attack_speed": 1.25,
			"move_speed": 6.4,
			"armor": 10.0,
			"crit_chance": 0.16,
			"crit_damage": 1.80,
			"lifesteal": 0.08,
		},
		"skills": [
			{
				"id": "magnum_break",
				"name": "Magnum Break",
				"hotkey": "Q",
				"cd": 4.2,
				"icon": "res://assets/sprites/skills/magnum_break.png",
				"color": Color(1.0, 0.56, 0.20),
				"desc": "360° fiery ring slash dealing AoE damage, Burn & knockback.",
			},
			{
				"id": "shield_charge",
				"name": "Shield Charge",
				"hotkey": "E",
				"cd": 6.5,
				"icon": "res://assets/sprites/skills/shield_charge.png",
				"color": Color(0.45, 0.78, 1.0),
				"desc": "Surge forward bashing enemies back & gaining +20 Armor for 3.5s.",
			},
			{
				"id": "bowling_bash",
				"name": "Bowling Bash",
				"hotkey": "R",
				"cd": 10.5,
				"icon": "res://assets/sprites/skills/bowling_bash.png",
				"color": Color(1.0, 0.86, 0.34),
				"desc": "Leap-slam creating twin golden X-slashes with guaranteed Crit.",
			},
		],
	},
	"wizard": {
		"id": "wizard",
		"first_class": "Mage",
		"second_class": "Wizard",
		"display_name": "Mage · Wizard",
		"role": "Arcane Elemental · AoE Nuker",
		"accent_color": Color(0.32, 0.88, 1.0),
		"sprite_path": "res://assets/sprites/hero_wizard_sheet.png",
		"emblem_path": "res://assets/sprites/skills/class_wizard.png",
		"attack_style": "ranged_bolt",
		"stats": {
			"max_health": 100.0,
			"attack_damage": 22.0,
			"attack_speed": 1.45,
			"move_speed": 6.5,
			"armor": 4.0,
			"crit_chance": 0.18,
			"crit_damage": 1.85,
			"lifesteal": 0.05,
		},
		"skills": [
			{
				"id": "fireball",
				"name": "Fireball",
				"hotkey": "Q",
				"cd": 3.8,
				"icon": "res://assets/sprites/skills/fireball.png",
				"color": Color(1.0, 0.44, 0.16),
				"desc": "Hurls an explosive magma orb igniting nearby foes.",
			},
			{
				"id": "frost_nova",
				"name": "Frost Nova",
				"hotkey": "E",
				"cd": 7.0,
				"icon": "res://assets/sprites/skills/frost_nova.png",
				"color": Color(0.48, 0.94, 1.0),
				"desc": "Erupts jagged ice crystal pillars that chill & slow enemies 55%.",
			},
			{
				"id": "meteor_storm",
				"name": "Meteor Storm",
				"hotkey": "R",
				"cd": 12.0,
				"icon": "res://assets/sprites/skills/meteor_storm.png",
				"color": Color(1.0, 0.62, 0.22),
				"desc": "Summons 4 blazing meteors from the sky onto the target zone.",
			},
		],
	},
	"assassin": {
		"id": "assassin",
		"first_class": "Thief",
		"second_class": "Assassin",
		"display_name": "Thief · Assassin",
		"role": "Shadow Striker · High Crit & Poison",
		"accent_color": Color(0.72, 0.44, 0.98),
		"sprite_path": "res://assets/sprites/hero_assassin_sheet.png",
		"emblem_path": "res://assets/sprites/skills/class_assassin.png",
		"attack_style": "melee_dagger",
		"stats": {
			"max_health": 115.0,
			"attack_damage": 20.0,
			"attack_speed": 1.95,
			"move_speed": 7.5,
			"armor": 5.0,
			"crit_chance": 0.34,
			"crit_damage": 2.15,
			"lifesteal": 0.08,
		},
		"skills": [
			{
				"id": "sonic_blow",
				"name": "Sonic Blow",
				"hotkey": "Q",
				"cd": 3.6,
				"icon": "res://assets/sprites/skills/sonic_blow.png",
				"color": Color(0.78, 0.50, 1.0),
				"desc": "Dashes forward unleashing 5 rapid criss-cross shadow slashes.",
			},
			{
				"id": "venom_mist",
				"name": "Venom Mist",
				"hotkey": "E",
				"cd": 6.8,
				"icon": "res://assets/sprites/skills/venom_mist.png",
				"color": Color(0.36, 0.92, 0.44),
				"desc": "Shatters a toxic vial creating a 4.2s poison & slow cloud.",
			},
			{
				"id": "shadow_cross",
				"name": "Shadow Cross",
				"hotkey": "R",
				"cd": 10.0,
				"icon": "res://assets/sprites/skills/shadow_cross.png",
				"color": Color(0.84, 0.62, 1.0),
				"desc": "Vanishes through enemies leaving afterimages, then detonates an X-Cross Crit.",
			},
		],
	},
	"hunter": {
		"id": "hunter",
		"first_class": "Archer",
		"second_class": "Hunter",
		"display_name": "Archer · Hunter",
		"role": "Precision Marksman · Traps & Falcon",
		"accent_color": Color(0.95, 0.72, 0.28),
		"sprite_path": "res://assets/sprites/hero_hunter_sheet.png",
		"emblem_path": "res://assets/sprites/skills/class_hunter.png",
		"attack_style": "ranged_bow",
		"stats": {
			"max_health": 110.0,
			"attack_damage": 23.0,
			"attack_speed": 1.65,
			"move_speed": 7.1,
			"armor": 5.0,
			"crit_chance": 0.26,
			"crit_damage": 1.95,
			"lifesteal": 0.06,
		},
		"skills": [
			{
				"id": "fan_of_arrows",
				"name": "Fan of Arrows",
				"hotkey": "Q",
				"cd": 3.8,
				"icon": "res://assets/sprites/skills/fan_of_arrows.png",
				"color": Color(1.0, 0.84, 0.34),
				"desc": "Fires a 5-arrow piercing fan volley tearing through waves.",
			},
			{
				"id": "blast_trap",
				"name": "Blast Trap",
				"hotkey": "E",
				"cd": 6.2,
				"icon": "res://assets/sprites/skills/blast_trap.png",
				"color": Color(0.96, 0.56, 0.24),
				"desc": "Deploys an armed snare trap that blasts & slows foes by 65%.",
			},
			{
				"id": "arrow_shower",
				"name": "Falcon & Arrow Storm",
				"hotkey": "R",
				"cd": 11.0,
				"icon": "res://assets/sprites/skills/arrow_shower.png",
				"color": Color(0.45, 0.90, 1.0),
				"desc": "Rains 18 glowing sky arrows followed by a Golden Falcon dive burst.",
			},
		],
	},
}


static func get_class_def(class_id: String) -> Dictionary:
	var cid: String = class_id if CLASSES.has(class_id) else "knight"
	return CLASSES[cid] as Dictionary


static func create_base_stats(class_id: String) -> HeroStats:
	var cdef: Dictionary = get_class_def(class_id)
	var sdict: Dictionary = cdef.get("stats", {}) as Dictionary
	var hs := HeroStats.new()
	hs.max_health = float(sdict.get("max_health", 120.0))
	hs.attack_damage = float(sdict.get("attack_damage", 24.0))
	hs.attack_speed = float(sdict.get("attack_speed", 1.4))
	hs.move_speed = float(sdict.get("move_speed", 6.8))
	hs.armor = float(sdict.get("armor", 6.0))
	hs.crit_chance = float(sdict.get("crit_chance", 0.16))
	hs.crit_damage = float(sdict.get("crit_damage", 1.75))
	hs.lifesteal = float(sdict.get("lifesteal", 0.08))
	return hs
