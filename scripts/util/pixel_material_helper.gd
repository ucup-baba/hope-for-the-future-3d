class_name PixelMaterialHelper
extends RefCounted

## Recursively forces TEXTURE_FILTER_NEAREST on imported GLB MeshInstance3D materials
## so pixel-art textures stay sharp in 3D space.


static func apply_nearest(root: Node) -> void:
	if root == null:
		return
	if root is MeshInstance3D:
		var mesh_inst: MeshInstance3D = root as MeshInstance3D
		if mesh_inst.mesh != null:
			for surf_idx: int in range(mesh_inst.mesh.get_surface_count()):
				var mat: Material = mesh_inst.get_active_material(surf_idx)
				if mat is BaseMaterial3D:
					var base_mat: BaseMaterial3D = mat.duplicate() as BaseMaterial3D
					base_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
					if base_mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
						base_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
						base_mat.alpha_scissor_threshold = 0.45
						base_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
					mesh_inst.set_surface_override_material(surf_idx, base_mat)
	for child: Node in root.get_children():
		apply_nearest(child)


static func clear_overrides(root: Node) -> void:
	if root == null:
		return
	if root is MeshInstance3D:
		var mesh_inst: MeshInstance3D = root as MeshInstance3D
		if mesh_inst.mesh != null:
			for surf_idx: int in range(mesh_inst.mesh.get_surface_count()):
				mesh_inst.set_surface_override_material(surf_idx, null)
	for child: Node in root.get_children():
		clear_overrides(child)


static func set_hit_flash(root: Node, enabled: bool) -> void:
	if root == null:
		return
	if root is MeshInstance3D:
		var mesh_inst: MeshInstance3D = root as MeshInstance3D
		if mesh_inst.mesh != null:
			for surf_idx: int in range(mesh_inst.mesh.get_surface_count()):
				var mat: Material = mesh_inst.get_active_material(surf_idx)
				if mat is StandardMaterial3D:
					var std: StandardMaterial3D = mat as StandardMaterial3D
					if enabled:
						std.set_meta("prev_emission_enabled", std.emission_enabled)
						std.set_meta("prev_emission", std.emission)
						std.set_meta("prev_emission_energy", std.emission_energy_multiplier)
						std.emission_enabled = true
						std.emission = Color(1.0, 0.96, 0.92)
						std.emission_energy_multiplier = 2.6
					elif std.has_meta("prev_emission_enabled"):
						std.emission_enabled = bool(std.get_meta("prev_emission_enabled"))
						std.emission = std.get_meta("prev_emission") as Color
						std.emission_energy_multiplier = float(std.get_meta("prev_emission_energy"))
	for child: Node in root.get_children():
		set_hit_flash(child, enabled)
