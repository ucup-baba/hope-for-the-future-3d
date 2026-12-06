class_name EffectsLayer
extends Node3D

## Spawns floating DamageNumber popups via EventBus signals.

const DAMAGE_NUMBER_SCENE: PackedScene = preload("res://scenes/vfx/damage_number.tscn")


func _ready() -> void:
	add_to_group("effects")
	EventBus.damage_dealt.connect(_on_damage_dealt)
	EventBus.resource_popup_requested.connect(_on_resource_popup_requested)


func _on_damage_dealt(world_pos: Vector3, amount: int, is_crit: bool, is_heal: bool) -> void:
	var popup: DamageNumber = DAMAGE_NUMBER_SCENE.instantiate() as DamageNumber
	add_child(popup)
	popup.global_position = world_pos
	popup.setup(amount, is_crit, is_heal)


func _on_resource_popup_requested(world_pos: Vector3, text: String, color: Color) -> void:
	var popup: DamageNumber = DAMAGE_NUMBER_SCENE.instantiate() as DamageNumber
	add_child(popup)
	popup.global_position = world_pos
	popup.setup_text(text, color, 38)
