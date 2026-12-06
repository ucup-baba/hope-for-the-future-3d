class_name FishingRig3D
extends Node3D

## Procedural 3D Fishing Rig adapted from wolrd-of-craft (fishing-rig.js):
## Wooden rod + dynamic 12-segment catenary line + red/white bobber + dual water ripples
## + swimming underwater 3D fish shadow + leaping caught 3D fish.

const LINE_SEGS: int = 12

var _rod_pivot: Node3D = null
var _rod_tip: Node3D = null
var _line_mesh: MeshInstance3D = null
var _line_imm: ImmediateMesh = null
var _bobber: Node3D = null
var _ripples: Array[MeshInstance3D] = []
var _shadow_fish: Node3D = null
var _catch_fish: Node3D = null
var _catch_body_mat: StandardMaterial3D = null

var _stand_pos: Vector3 = Vector3.ZERO
var _bobber_base: Vector3 = Vector3.ZERO
var _elapsed: float = 0.0
var _phase: String = "idle"
var _catch_anim_t: float = -1.0


func _ready() -> void:
	_build_rig()
	visible = false


func _build_rig() -> void:
	# 1. Wooden fishing rod angled forward toward water
	_rod_pivot = Node3D.new()
	add_child(_rod_pivot)

	var grip := MeshInstance3D.new()
	var grip_cyl := CylinderMesh.new()
	grip_cyl.top_radius = 0.042
	grip_cyl.bottom_radius = 0.052
	grip_cyl.height = 0.40
	var grip_mat := StandardMaterial3D.new()
	grip_mat.albedo_color = Color(0.28, 0.16, 0.08)
	grip_mat.roughness = 0.90
	grip_cyl.material = grip_mat
	grip.mesh = grip_cyl
	grip.rotation_degrees.x = 90.0
	grip.position = Vector3(0.0, 0.0, 0.18)
	_rod_pivot.add_child(grip)

	var shaft := MeshInstance3D.new()
	var shaft_cyl := CylinderMesh.new()
	shaft_cyl.top_radius = 0.016
	shaft_cyl.bottom_radius = 0.040
	shaft_cyl.height = 2.25
	var shaft_mat := StandardMaterial3D.new()
	shaft_mat.albedo_color = Color(0.56, 0.34, 0.16)
	shaft_mat.roughness = 0.85
	shaft_cyl.material = shaft_mat
	shaft.mesh = shaft_cyl
	shaft.rotation_degrees.x = 76.0
	shaft.position = Vector3(0.0, 0.24, 1.32)
	_rod_pivot.add_child(shaft)

	_rod_tip = Node3D.new()
	_rod_tip.position = Vector3(0.0, 0.50, 2.40)
	_rod_pivot.add_child(_rod_tip)

	# 2. Dynamic catenary line (ImmediateMesh)
	_line_imm = ImmediateMesh.new()
	_line_mesh = MeshInstance3D.new()
	_line_mesh.mesh = _line_imm
	_line_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lmat := StandardMaterial3D.new()
	lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lmat.albedo_color = Color(1.0, 0.98, 0.90, 0.92)
	lmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lmat.no_depth_test = false
	_line_mesh.material_override = lmat
	add_child(_line_mesh)

	# 3. Red-and-white bobber float + white pin
	_bobber = Node3D.new()
	var top_b := MeshInstance3D.new()
	var top_s := SphereMesh.new()
	top_s.radius = 0.14
	top_s.height = 0.14
	top_s.is_hemisphere = true
	var red_m := StandardMaterial3D.new()
	red_m.albedo_color = Color(0.92, 0.22, 0.20)
	red_m.roughness = 0.55
	top_s.material = red_m
	top_b.mesh = top_s
	top_b.position.y = 0.02
	_bobber.add_child(top_b)

	var bot_b := MeshInstance3D.new()
	var bot_s := SphereMesh.new()
	bot_s.radius = 0.14
	bot_s.height = 0.14
	bot_s.is_hemisphere = true
	var white_m := StandardMaterial3D.new()
	white_m.albedo_color = Color(0.98, 0.96, 0.90)
	white_m.roughness = 0.65
	bot_s.material = white_m
	bot_b.mesh = bot_s
	bot_b.rotation_degrees.x = 180.0
	bot_b.position.y = 0.02
	_bobber.add_child(bot_b)

	var pin := MeshInstance3D.new()
	var pin_cyl := CylinderMesh.new()
	pin_cyl.top_radius = 0.022
	pin_cyl.bottom_radius = 0.022
	pin_cyl.height = 0.22
	pin_cyl.material = white_m
	pin.mesh = pin_cyl
	pin.position.y = 0.12
	_bobber.add_child(pin)
	add_child(_bobber)

	# 4. Dual expanding water ripples around bobber
	for i: int in range(2):
		var rp := MeshInstance3D.new()
		rp.mesh = _build_ring_mesh(0.22, 0.31)
		var rmat := StandardMaterial3D.new()
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		rmat.albedo_color = Color(0.90, 0.98, 1.0, 0.60)
		rp.material_override = rmat
		rp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(rp)
		_ripples.append(rp)

	# 5. Underwater dark fish shadow approaching bobber
	_shadow_fish = Node3D.new()
	var sh_mat := StandardMaterial3D.new()
	sh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sh_mat.albedo_color = Color(0.08, 0.22, 0.28, 0.66)
	var sh_body := MeshInstance3D.new()
	var sb := SphereMesh.new()
	sb.radius = 0.24
	sb.height = 0.48
	sb.material = sh_mat
	sh_body.mesh = sb
	sh_body.scale = Vector3(0.55, 0.18, 1.50)
	_shadow_fish.add_child(sh_body)
	var sh_tail := MeshInstance3D.new()
	var st_c := CylinderMesh.new()
	st_c.top_radius = 0.01
	st_c.bottom_radius = 0.18
	st_c.height = 0.34
	st_c.material = sh_mat
	sh_tail.mesh = st_c
	sh_tail.rotation_degrees.x = -90.0
	sh_tail.scale = Vector3(1.0, 1.0, 0.20)
	sh_tail.position = Vector3(0.0, 0.0, -0.44)
	_shadow_fish.add_child(sh_tail)
	add_child(_shadow_fish)

	# 6. Leaping caught 3D fish mesh
	_catch_fish = Node3D.new()
	_catch_fish.visible = false
	_catch_body_mat = StandardMaterial3D.new()
	_catch_body_mat.albedo_color = Color(0.95, 0.58, 0.22)
	_catch_body_mat.roughness = 0.42
	var cb := MeshInstance3D.new()
	var cbm := SphereMesh.new()
	cbm.radius = 0.24
	cbm.height = 0.48
	cbm.material = _catch_body_mat
	cb.mesh = cbm
	cb.scale = Vector3(0.60, 0.78, 1.45)
	_catch_fish.add_child(cb)
	var ct := MeshInstance3D.new()
	var ctm := CylinderMesh.new()
	ctm.top_radius = 0.02
	ctm.bottom_radius = 0.20
	ctm.height = 0.32
	ctm.material = _catch_body_mat
	ct.mesh = ctm
	ct.rotation_degrees.x = -90.0
	ct.position = Vector3(0.0, 0.0, -0.40)
	_catch_fish.add_child(ct)
	add_child(_catch_fish)


func _build_ring_mesh(r_in: float, r_out: float) -> ArrayMesh:
	var segs: int = 24
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(segs):
		var a0: float = (TAU * float(i)) / float(segs)
		var a1: float = (TAU * float(i + 1)) / float(segs)
		var p0 := Vector3(cos(a0) * r_in, 0.0, sin(a0) * r_in)
		var p1 := Vector3(cos(a0) * r_out, 0.0, sin(a0) * r_out)
		var p2 := Vector3(cos(a1) * r_out, 0.0, sin(a1) * r_out)
		var p3 := Vector3(cos(a1) * r_in, 0.0, sin(a1) * r_in)
		st.set_normal(Vector3.UP)
		st.add_vertex(p0)
		st.set_normal(Vector3.UP)
		st.add_vertex(p1)
		st.set_normal(Vector3.UP)
		st.add_vertex(p2)
		st.set_normal(Vector3.UP)
		st.add_vertex(p0)
		st.set_normal(Vector3.UP)
		st.add_vertex(p2)
		st.set_normal(Vector3.UP)
		st.add_vertex(p3)
	return st.commit()


func start_rig(stand_pos: Vector3, bobber_pos: Vector3) -> void:
	_stand_pos = stand_pos
	_bobber_base = Vector3(bobber_pos.x, 0.055, bobber_pos.z)
	_elapsed = 0.0
	_catch_anim_t = -1.0
	_phase = "waiting"
	visible = true
	if _catch_fish != null:
		_catch_fish.visible = false
	if _shadow_fish != null:
		_shadow_fish.visible = true
	if _bobber != null:
		_bobber.visible = true
		_bobber.position = _bobber_base

	var yaw: float = atan2(_bobber_base.x - _stand_pos.x, _bobber_base.z - _stand_pos.z)
	if _rod_pivot != null:
		_rod_pivot.position = _stand_pos + Vector3(0.0, 0.72, 0.0)
		_rod_pivot.rotation = Vector3(-0.18, yaw, 0.0)
	_update_line(0.32)


func set_phase(phase_name: String, item_id: String = "ikan_kecil") -> void:
	_phase = phase_name
	if phase_name == "caught" and _catch_fish != null:
		_catch_anim_t = 0.0
		_catch_fish.visible = true
		if _shadow_fish != null:
			_shadow_fish.visible = false
		if _catch_body_mat != null:
			match item_id:
				"ikan_kecil":
					_catch_body_mat.albedo_color = Color(0.32, 0.72, 0.88)
					_catch_fish.scale = Vector3.ONE * 0.78
				"ikan_sedang":
					_catch_body_mat.albedo_color = Color(0.95, 0.58, 0.22)
					_catch_fish.scale = Vector3.ONE * 1.02
				"ikan_besar":
					_catch_body_mat.albedo_color = Color(0.98, 0.80, 0.24)
					_catch_fish.scale = Vector3.ONE * 1.28
				_:
					_catch_body_mat.albedo_color = Color(0.45, 0.30, 0.18)
					_catch_fish.scale = Vector3.ONE * 0.90


func stop_rig() -> void:
	visible = false
	_phase = "idle"
	_catch_anim_t = -1.0


func _process(delta: float) -> void:
	if not visible:
		return
	_elapsed += delta
	var yaw: float = atan2(_bobber_base.x - _stand_pos.x, _bobber_base.z - _stand_pos.z)

	if _rod_pivot != null:
		var pitch: float = -0.18
		if _phase == "bite":
			pitch = -0.34 + 0.08 * sin(_elapsed * 18.0)
		elif _phase == "reeling":
			pitch = -0.44 + 0.10 * sin(_elapsed * 14.0)
		elif _phase == "caught":
			pitch = -0.55
		_rod_pivot.rotation = Vector3(pitch, yaw, 0.0)

	if _bobber != null:
		if _phase == "bite":
			_bobber.position = _bobber_base + Vector3(sin(_elapsed * 26.0) * 0.09, -0.09 + sin(_elapsed * 18.0) * 0.04, cos(_elapsed * 22.0) * 0.09)
		elif _phase == "reeling":
			_bobber.position = _bobber_base + Vector3(sin(_elapsed * 10.0) * 0.28, -0.04, cos(_elapsed * 13.0) * 0.22)
		else:
			_bobber.position = _bobber_base + Vector3(0.0, sin(_elapsed * 3.0) * 0.03, 0.0)

	var ripple_speed: float = 1.85 if (_phase == "bite" or _phase == "reeling") else 0.72
	for i: int in range(_ripples.size()):
		var rp: MeshInstance3D = _ripples[i]
		var p: float = fmod(_elapsed * ripple_speed + float(i) * 0.5, 1.0)
		rp.position = Vector3(_bobber.position.x, 0.048, _bobber.position.z)
		var max_sc: float = 3.2 if (_phase == "bite" or _phase == "reeling") else 1.9
		rp.scale = Vector3.ONE * (0.6 + p * max_sc)
		var rmat: StandardMaterial3D = rp.material_override as StandardMaterial3D
		if rmat != null:
			rmat.albedo_color.a = (1.0 - p) * (0.76 if (_phase == "bite" or _phase == "reeling") else 0.45)

	if _shadow_fish != null and _shadow_fish.visible:
		var orbit_r: float = lerpf(1.4, 0.38, minf(1.0, _elapsed * 0.35)) if _phase == "waiting" else 0.42
		var ang: float = _elapsed * (2.6 if _phase == "reeling" else 1.1)
		_shadow_fish.position = _bobber_base + Vector3(cos(ang) * orbit_r, -0.025, sin(ang) * orbit_r)
		_shadow_fish.rotation.y = -ang

	if _catch_fish != null and _catch_fish.visible and _catch_anim_t >= 0.0:
		_catch_anim_t += delta
		var u: float = clampf(_catch_anim_t / 0.85, 0.0, 1.0)
		var pos_arc: Vector3 = _bobber_base.lerp(_stand_pos + Vector3(0.0, 0.9, 0.0), u)
		pos_arc.y += sin(u * PI) * 2.15
		_catch_fish.position = pos_arc
		_catch_fish.rotation = Vector3(u * 4.2, yaw, sin(u * 10.0) * 0.3)

	var sag: float = 0.05 if (_phase == "reeling" or _phase == "bite") else 0.32
	_update_line(sag)


func _update_line(sag: float) -> void:
	if _line_imm == null or _rod_tip == null or _bobber == null:
		return
	var p_start: Vector3 = _rod_tip.global_position
	var p_end: Vector3 = _bobber.global_position + Vector3(0.0, 0.16, 0.0)
	_line_imm.clear_surfaces()
	_line_imm.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i: int in range(LINE_SEGS + 1):
		var t: float = float(i) / float(LINE_SEGS)
		var pt: Vector3 = p_start.lerp(p_end, t)
		pt.y -= sin(t * PI) * sag
		_line_imm.surface_add_vertex(pt)
	_line_imm.surface_end()
