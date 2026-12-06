class_name TorchPost
extends StaticBody3D

## Perimeter timber torch post whose warm glow & embers awaken staggered across dusk
## and gently dim back at sunrise.

@onready var model_root: Node3D = $Model
@onready var torch_light: OmniLight3D = $TorchLight
@onready var embers: GPUParticles3D = $Embers

var _base_energy: float = 0.35
var _target_energy: float = 0.35
var _phase_offset: float = 0.0
var _stagger: float = 0.0
var _has_synced_time: bool = false
var _last_nf: float = 0.0


func _ready() -> void:
	_phase_offset = randf_range(0.0, TAU)
	_stagger = randf_range(-0.08, 0.08)
	PixelMaterialHelper.apply_nearest(model_root)
	if torch_light != null:
		torch_light.add_to_group("dynamic_omni_lights")
	EventBus.time_of_day_updated.connect(_on_time_of_day_updated)
	EventBus.graphics_settings_changed.connect(func(_p: String, _c: Dictionary) -> void: _apply_night_factor(_last_nf, true))
	_apply_night_factor(0.0, true)


func _on_time_of_day_updated(normalized_time: float, _phase: String, _day_number: int) -> void:
	var nf: float = clampf(DayNightSystem.compute_night_factor(normalized_time) + _stagger, 0.0, 1.0)
	_last_nf = nf
	_apply_night_factor(nf, not _has_synced_time)
	_has_synced_time = true


func _apply_night_factor(nf: float, snap: bool = false) -> void:
	_target_energy = lerpf(0.35, 3.2, nf)
	if snap:
		_base_energy = _target_energy
	if embers != null:
		var particles_ok: bool = bool(GraphicsManager.get_current_config().get("particles", true))
		embers.visible = particles_ok
		embers.emitting = (particles_ok and nf > 0.28)


func _process(delta: float) -> void:
	var damp: float = 1.0 - exp(-3.8 * delta)
	_base_energy = lerpf(_base_energy, _target_energy, damp)
	_phase_offset += delta * 9.0
	if torch_light != null:
		torch_light.light_energy = _base_energy * (0.9 + 0.1 * sin(_phase_offset))
