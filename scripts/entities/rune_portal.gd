class_name RunePortal
extends Node3D

## Ancient Rune Portal: end-of-world win objective with 5 orbiting rune crystals
## and a luminous arcane portal core that opens once 5/5 Runes are charged.

@onready var model_root: Node3D = $Model

var _orbit_root: Node3D = null
var _crystal_mats: Array[StandardMaterial3D] = []
var _portal_beam: MeshInstance3D = null
var _portal_light: OmniLight3D = null


func _ready() -> void:
	add_to_group("interactables")
	add_to_group("rune_portal")
	PixelMaterialHelper.apply_nearest(model_root)
	_build_rune_ring()
	EventBus.portal_charged.connect(_on_portal_charged)
	call_deferred("_refresh_runes", GameManager.rune_charges, GameManager.required_runes)


func _build_rune_ring() -> void:
	_portal_light = OmniLight3D.new()
	_portal_light.position = Vector3(0.0, 2.0, 0.8)
	_portal_light.light_color = Color(0.24, 0.78, 1.0)
	_portal_light.light_energy = 2.6
	_portal_light.omni_range = 10.5
	_portal_light.add_to_group("dynamic_omni_lights")
	add_child(_portal_light)

	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.albedo_color = Color(0.32, 0.88, 1.0, 0.65)
	_portal_beam = MeshInstance3D.new()
	var beam_cyl := CylinderMesh.new()
	beam_cyl.top_radius = 0.65
	beam_cyl.bottom_radius = 0.65
	beam_cyl.height = 2.4
	beam_cyl.radial_segments = 16
	_portal_beam.mesh = beam_cyl
	_portal_beam.material_override = beam_mat
	_portal_beam.position = Vector3(0.0, 1.4, 0.0)
	_portal_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_portal_beam.visible = false
	add_child(_portal_beam)

	_orbit_root = Node3D.new()
	_orbit_root.position = Vector3(0.0, 0.45, 2.3)
	add_child(_orbit_root)

	for i: int in range(5):
		var ang: float = (TAU * float(i)) / 5.0
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.25, 0.30, 0.36)
		_crystal_mats.append(mat)

		var orb := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.28, 0.38, 0.28)
		mesh.material = mat
		orb.mesh = mesh
		orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		orb.position = Vector3(cos(ang) * 2.05, 0.12 * sin(ang * 2.0), sin(ang) * 2.05)
		orb.rotation_degrees = Vector3(20.0, 0.0, 45.0)
		_orbit_root.add_child(orb)


func _process(delta: float) -> void:
	if _orbit_root != null:
		var speed: float = 1.4 if GameManager.rune_charges >= GameManager.required_runes else 0.55
		_orbit_root.rotation.y += delta * speed


func _on_portal_charged(charges: int, required: int) -> void:
	_refresh_runes(charges, required)


func _refresh_runes(charges: int, required: int) -> void:
	for i: int in range(_crystal_mats.size()):
		var mat: StandardMaterial3D = _crystal_mats[i]
		if i < charges:
			mat.albedo_color = Color(0.35, 0.90, 1.0)
		else:
			mat.albedo_color = Color(0.24, 0.30, 0.36)
	var ready: bool = charges >= required
	if _portal_beam != null:
		_portal_beam.visible = ready
	if _portal_light != null:
		_portal_light.light_energy = 5.5 if ready else (2.2 + float(charges) * 0.4)


func can_interact() -> bool:
	return GameManager.run_state == "playing"


func get_interact_info() -> Dictionary:
	var ready: bool = GameManager.rune_charges >= GameManager.required_runes
	return {
		"title": "Ancient Rune Portal (%d/%d Runes)" % [GameManager.rune_charges, GameManager.required_runes],
		"desc": "Activate the Portal to escape this realm!" if ready else "Survive nights or cleanse Forest Shrines to charge all 5 Runes.",
		"cost": 0,
		"level": GameManager.rune_charges,
		"max_level": GameManager.required_runes,
		"can_afford": ready,
	}


func complete_interact() -> bool:
	if GameManager.rune_charges < GameManager.required_runes:
		EventBus.status_banner_requested.emit(
			"Need %d more Rune Charges!" % (GameManager.required_runes - GameManager.rune_charges),
			Color(0.55, 0.85, 1.0)
		)
		return false
	GameManager.trigger_victory()
	return true
