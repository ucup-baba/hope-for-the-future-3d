class_name DamageNumber
extends Node3D

## World-space floating combat damage/heal popup with pop overshoot and fade.

@onready var label: Label3D = $Label3D

var _drift: Vector3 = Vector3.ZERO


func setup(amount: int, is_crit: bool, is_heal: bool) -> void:
	if label == null:
		return
	if is_heal:
		label.text = "+%d" % amount
		label.modulate = Color(0.32, 0.96, 0.52, 1.0)
		label.font_size = 38
	elif is_crit:
		label.text = "%d!" % amount
		label.modulate = Color(1.0, 0.86, 0.24, 1.0)
		label.font_size = 54
	else:
		label.text = "%d" % amount
		label.modulate = Color(0.98, 0.98, 0.98, 1.0)
		label.font_size = 40
	label.outline_modulate = Color(0.08, 0.06, 0.10, 0.95)


func setup_text(text: String, color: Color, font_size_val: int = 38) -> void:
	if label == null:
		return
	label.text = text
	label.modulate = color
	label.font_size = font_size_val
	label.outline_modulate = Color(0.08, 0.06, 0.10, 0.95)


func _ready() -> void:
	_drift = Vector3(randf_range(-0.45, 0.45), 1.45, randf_range(-0.45, 0.45))
	scale = Vector3.ONE * 0.45
	var target_scale: Vector3 = Vector3.ONE * 1.15
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "scale", target_scale, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position", position + _drift, 0.72).set_ease(Tween.EASE_OUT)
	if label != null:
		tw.tween_property(label, "modulate:a", 0.0, 0.32).set_delay(0.40)
	tw.chain().tween_callback(queue_free)
