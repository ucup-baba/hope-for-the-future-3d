class_name HitSparks
extends GPUParticles3D

## One-shot pixel spark burst on combat impacts and enemy defeats.


func configure_color(color: Color, particle_count: int = 12) -> void:
	amount = particle_count
	if process_material is ParticleProcessMaterial:
		var mat: ParticleProcessMaterial = process_material.duplicate() as ParticleProcessMaterial
		mat.color = color
		process_material = mat


func _ready() -> void:
	emitting = true
	await get_tree().create_timer(0.65, false).timeout
	if is_inside_tree():
		queue_free()
