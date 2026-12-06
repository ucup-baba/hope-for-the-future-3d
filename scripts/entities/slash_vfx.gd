class_name SlashVFX
extends Node3D

## Animated glowing crescent slash arc spawned on Hero melee and Arcane Cleave attacks.

@onready var mesh_instance: MeshInstance3D = $MeshInstance3D

var _mat: ShaderMaterial = null
var _duration: float = 0.16


func setup(
	core_color: Color,
	edge_color: Color,
	radius: float,
	arc_radians: float,
	flipped: bool,
	duration: float = 0.16
) -> void:
	_duration = duration
	scale = Vector3(radius, 1.0, radius)
	if mesh_instance == null:
		return
	var base_mat: Material = mesh_instance.get_active_material(0)
	if base_mat is ShaderMaterial:
		_mat = base_mat.duplicate() as ShaderMaterial
		mesh_instance.set_surface_override_material(0, _mat)
		_mat.set_shader_parameter("core_color", core_color)
		_mat.set_shader_parameter("edge_color", edge_color)
		_mat.set_shader_parameter("arc_span", arc_radians)
		_mat.set_shader_parameter("flipped", 1.0 if flipped else 0.0)
		_mat.set_shader_parameter("progress", 0.0)


func _ready() -> void:
	if _mat == null and mesh_instance != null:
		var base_mat: Material = mesh_instance.get_active_material(0)
		if base_mat is ShaderMaterial:
			_mat = base_mat.duplicate() as ShaderMaterial
			mesh_instance.set_surface_override_material(0, _mat)
	var tw: Tween = create_tween()
	if _mat != null:
		tw.tween_method(_set_progress, 0.0, 1.0, _duration).set_ease(Tween.EASE_OUT)
	tw.tween_callback(queue_free)


func _set_progress(val: float) -> void:
	if _mat != null:
		_mat.set_shader_parameter("progress", val)
