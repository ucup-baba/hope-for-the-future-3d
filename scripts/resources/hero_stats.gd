class_name HeroStats
extends Resource

## RPG combat and mobility stats for the Hero (shown in HUD bottom-left panel).

@export var max_health: float = 120.0
@export var move_speed: float = 6.8
@export var attack_speed: float = 1.4
@export var attack_damage: float = 24.0
@export_range(0.0, 1.0, 0.01) var crit_chance: float = 0.22
@export var crit_damage: float = 1.75
@export var armor: float = 6.0
@export_range(0.0, 1.0, 0.01) var lifesteal: float = 0.08
