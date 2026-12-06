class_name IsoCamera
extends Node3D

## Smooth isometric diorama follow camera with mouse-wheel zoom,
## dynamic Tilt-Shift Depth of Field, and trauma^2 screen shake.

@export var target_path: NodePath
@export var base_offset: Vector3 = Vector3(13.5, 16.0, 13.5)
@export var follow_speed: float = 8.5
@export var decay: float = 2.2
@export var max_offset: float = 0.55
@export var dof_enabled: bool = true
@export var dof_blur_amount: float = 0.17

@onready var camera: Camera3D = $Camera3D

var _target: Node3D = null
var _zoom_factor: float = 1.0
var _trauma: float = 0.0
var _shake_time: float = 0.0
var _aim_offset: Vector3 = Vector3.ZERO
var _cam_attrs: CameraAttributesPractical = null


func _ready() -> void:
	if not target_path.is_empty():
		_target = get_node_or_null(target_path) as Node3D
	if _target != null:
		global_position = _target.global_position
	dof_enabled = bool(GraphicsManager.get_current_config().get("dof", dof_enabled))
	if camera != null:
		if camera.attributes is CameraAttributesPractical:
			_cam_attrs = camera.attributes as CameraAttributesPractical
		else:
			_cam_attrs = CameraAttributesPractical.new()
			camera.attributes = _cam_attrs
		_cam_attrs.dof_blur_near_enabled = dof_enabled
		_cam_attrs.dof_blur_far_enabled = dof_enabled
		_cam_attrs.dof_blur_amount = dof_blur_amount
	_apply_camera_offset()
	EventBus.camera_trauma_requested.connect(_on_trauma_requested)
	EventBus.graphics_settings_changed.connect(_on_graphics_settings_changed)


func _on_graphics_settings_changed(_preset: String, cfg: Dictionary) -> void:
	dof_enabled = bool(cfg.get("dof", dof_enabled))
	_apply_camera_offset()


func set_aim_lookahead(world_offset: Vector3) -> void:
	_aim_offset = world_offset


func snap_to_target(target_node: Node3D) -> void:
	_target = target_node
	if _target != null and is_instance_valid(_target):
		global_position = _target.global_position
	_apply_camera_offset()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_factor = clampf(_zoom_factor - 0.08, 0.72, 1.48)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_factor = clampf(_zoom_factor + 0.08, 0.72, 1.48)
	elif event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo and key_ev.keycode == KEY_V:
			GraphicsManager.set_dof(not dof_enabled)
			var state_text: String = "ON" if dof_enabled else "OFF"
			EventBus.status_banner_requested.emit("Distance Blur (DoF) [V]: " + state_text, Color(0.85, 0.90, 1.0))


func _on_trauma_requested(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func _process(delta: float) -> void:
	var real_dt: float = delta / maxf(Engine.time_scale, 0.0001)
	if _target != null and is_instance_valid(_target):
		var goal: Vector3 = _target.global_position + _aim_offset
		var t: float = 1.0 - exp(-follow_speed * real_dt)
		global_position = global_position.lerp(goal, t)

	_apply_camera_offset()
	_update_shake(real_dt)


func _apply_camera_offset() -> void:
	if camera == null:
		return
	var cur_offset: Vector3 = base_offset * _zoom_factor
	camera.global_position = global_position + cur_offset
	var look_target: Vector3 = global_position + Vector3(0.0, 0.75, 0.0)
	camera.look_at(look_target, Vector3.UP)
	if _cam_attrs != null:
		var hero_focus: Vector3 = _target.global_position + Vector3(0.0, 0.75, 0.0) if (_target != null and is_instance_valid(_target)) else look_target
		var focus_dist: float = camera.global_position.distance_to(hero_focus)
		_cam_attrs.dof_blur_near_enabled = dof_enabled
		_cam_attrs.dof_blur_far_enabled = dof_enabled
		_cam_attrs.dof_blur_amount = dof_blur_amount
		_cam_attrs.dof_blur_near_distance = maxf(2.0, focus_dist - 3.6 * _zoom_factor)
		_cam_attrs.dof_blur_near_transition = 5.0 * _zoom_factor
		_cam_attrs.dof_blur_far_distance = focus_dist + 4.8 * _zoom_factor
		_cam_attrs.dof_blur_far_transition = 8.5 * _zoom_factor


func _update_shake(real_dt: float) -> void:
	if camera == null:
		return
	if _trauma <= 0.0:
		camera.h_offset = 0.0
		camera.v_offset = 0.0
		return
	_trauma = maxf(_trauma - decay * real_dt, 0.0)
	var shake: float = _trauma * _trauma
	_shake_time += real_dt * 34.0
	camera.h_offset = max_offset * shake * sin(_shake_time * 1.7)
	camera.v_offset = max_offset * shake * sin(_shake_time * 2.3)
	if _trauma == 0.0:
		camera.h_offset = 0.0
		camera.v_offset = 0.0
