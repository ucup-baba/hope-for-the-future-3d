class_name BuildingFireFX
extends Node3D

## Lightweight mobile-friendly animated 3D fire, rising smoke puffs, and embers
## for damaged buildings (Tier 1: 35%-64% HP, Tier 2: <35% HP).
## Uses zero OmniLight3D or GPUParticles3D so many burning buildings stay smooth on phones.

var _severity: int = 0
var _time: float = 0.0
var _configured: bool = false

var _flame_anchors: Array[Vector3] = []
var _flame_clusters: Array[Node3D] = []
var _flame_outers: Array[MeshInstance3D] = []
var _flame_cores: Array[MeshInstance3D] = []

var _smoke_puffs: Array[MeshInstance3D] = []
var _smoke_mat: StandardMaterial3D = null
var _smoke_phases: Array[float] = []
var _smoke_anchor_idx: Array[int] = []
var _smoke_drift: Array[Vector2] = []

var _ember_nodes: Array[MeshInstance3D] = []
var _ember_phases: Array[float] = []
var _ember_anchor_idx: Array[int] = []


func _ready() -> void:
	visible = false
	set_process(false)


func configure_footprint(fp: Vector2, roof_height: float) -> void:
	if _configured:
		return
	_configured = true
	var hx: float = clampf(fp.x * 0.30, 0.35, 0.95)
	var hz: float = clampf(fp.y * 0.30, 0.35, 0.95)
	var y_roof: float = clampf(roof_height * 0.72, 1.15, 3.10)
	var y_mid: float = clampf(roof_height * 0.44, 0.72, 2.05)

	_flame_anchors = [
		Vector3(hx * 0.55, y_roof, hz * 0.45),
		Vector3(-hx * 0.65, y_mid, -hz * 0.30),
		Vector3(-hx * 0.35, y_roof * 0.96, hz * 0.65),
		Vector3(hx * 0.72, y_mid * 0.88, -hz * 0.55),
	]

	var outer_mesh: ArrayMesh = _make_crossed_flame_mesh(0.56, 1.05)
	var outer_mat := StandardMaterial3D.new()
	outer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outer_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	outer_mat.albedo_color = Color(1.0, 0.42, 0.10, 0.94)
	outer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	outer_mat.emission_enabled = true
	outer_mat.emission = Color(1.0, 0.38, 0.08)
	outer_mat.emission_energy_multiplier = 1.6

	var core_mesh: ArrayMesh = _make_crossed_flame_mesh(0.32, 0.68)
	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	core_mat.albedo_color = Color(1.0, 0.92, 0.42, 0.98)
	core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	core_mat.emission_enabled = true
	core_mat.emission = Color(1.0, 0.88, 0.32)
	core_mat.emission_energy_multiplier = 2.0

	for i: int in range(_flame_anchors.size()):
		var cl := Node3D.new()
		cl.position = _flame_anchors[i]
		add_child(cl)

		var out_mi := MeshInstance3D.new()
		out_mi.mesh = outer_mesh
		out_mi.material_override = outer_mat
		out_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cl.add_child(out_mi)

		var core_mi := MeshInstance3D.new()
		core_mi.mesh = core_mesh
		core_mi.material_override = core_mat
		core_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cl.add_child(core_mi)

		_flame_clusters.append(cl)
		_flame_outers.append(out_mi)
		_flame_cores.append(core_mi)

	_smoke_mat = StandardMaterial3D.new()
	_smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_smoke_mat.albedo_color = Color(0.54, 0.56, 0.60, 0.52)

	var puff_mesh := BoxMesh.new()
	puff_mesh.size = Vector3(0.42, 0.38, 0.42)
	for j: int in range(8):
		var sm := MeshInstance3D.new()
		sm.mesh = puff_mesh
		sm.material_override = _smoke_mat
		sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(sm)
		_smoke_puffs.append(sm)
		_smoke_phases.append(float(j) / 8.0)
		_smoke_anchor_idx.append(j % 2)
		var ang: float = float(j) * 1.37
		_smoke_drift.append(Vector2(cos(ang) * 0.42, sin(ang) * 0.42))

	var ember_mat := StandardMaterial3D.new()
	ember_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ember_mat.albedo_color = Color(1.0, 0.72, 0.22)
	ember_mat.emission_enabled = true
	ember_mat.emission = Color(1.0, 0.62, 0.14)
	ember_mat.emission_energy_multiplier = 2.2
	var ember_mesh := BoxMesh.new()
	ember_mesh.size = Vector3(0.11, 0.14, 0.11)
	for k: int in range(6):
		var em := MeshInstance3D.new()
		em.mesh = ember_mesh
		em.material_override = ember_mat
		em.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(em)
		_ember_nodes.append(em)
		_ember_phases.append(float(k) / 6.0)
		_ember_anchor_idx.append(k % 4)


func set_severity(sev: int) -> void:
	_severity = clampi(sev, 0, 2)
	if _severity <= 0:
		visible = false
		set_process(false)
		return

	visible = true
	set_process(true)
	var active_flames: int = 2 if _severity == 1 else 4
	for i: int in range(_flame_clusters.size()):
		_flame_clusters[i].visible = (i < active_flames)

	if _smoke_mat != null:
		if _severity == 1:
			_smoke_mat.albedo_color = Color(0.62, 0.64, 0.68, 0.44)
		else:
			_smoke_mat.albedo_color = Color(0.20, 0.20, 0.22, 0.68)

	var active_smoke: int = 4 if _severity == 1 else 8
	for j: int in range(_smoke_puffs.size()):
		_smoke_puffs[j].visible = (j < active_smoke)
		_smoke_anchor_idx[j] = (j % active_flames)

	for k: int in range(_ember_nodes.size()):
		_ember_nodes[k].visible = (_severity >= 2)


func get_severity() -> int:
	return _severity


func _process(delta: float) -> void:
	if _severity <= 0 or not _configured:
		return
	_time += delta
	var fierce: bool = (_severity >= 2)
	var active_flames: int = 4 if fierce else 2
	var base_scale: float = 1.24 if fierce else 0.82

	for i: int in range(active_flames):
		var cl: Node3D = _flame_clusters[i]
		var wave_a: float = sin(_time * 13.5 + float(i) * 2.1)
		var wave_b: float = cos(_time * 19.0 + float(i) * 1.4)
		var sc_y: float = base_scale * (0.92 + 0.24 * wave_a)
		var sc_xz: float = base_scale * (0.88 + 0.16 * wave_b)
		cl.scale = Vector3(sc_xz, sc_y, sc_xz)
		cl.rotation.y = _time * (1.8 if (i % 2) == 0 else -1.5)
		_flame_cores[i].scale = Vector3.ONE * (0.85 + 0.20 * wave_b)

	var active_smoke: int = 8 if fierce else 4
	var smoke_speed: float = 0.62 if fierce else 0.42
	var max_rise: float = 2.65 if fierce else 1.75
	for j: int in range(active_smoke):
		var p: float = fposmod(_smoke_phases[j] + _time * smoke_speed, 1.0)
		var origin: Vector3 = _flame_anchors[_smoke_anchor_idx[j]]
		var drift: Vector2 = _smoke_drift[j]
		var sm: MeshInstance3D = _smoke_puffs[j]
		sm.position = origin + Vector3(
			drift.x * p + sin(_time * 2.6 + float(j)) * 0.12,
			0.35 + p * max_rise,
			drift.y * p + cos(_time * 2.3 + float(j)) * 0.12
		)
		sm.rotation = Vector3(p * 1.6, float(j) * 0.8 + p * 2.2, p * 0.9)
		var puff_sc: float = sin(p * PI) * (1.35 if fierce else 0.86)
		sm.scale = Vector3.ONE * maxf(0.05, puff_sc)

	if fierce:
		for k: int in range(_ember_nodes.size()):
			var ep: float = fposmod(_ember_phases[k] + _time * 1.05, 1.0)
			var orig: Vector3 = _flame_anchors[_ember_anchor_idx[k]]
			var em: MeshInstance3D = _ember_nodes[k]
			var swirl: float = _time * 4.2 + float(k) * 1.7
			em.position = orig + Vector3(cos(swirl) * 0.38 * ep, 0.2 + ep * 2.4, sin(swirl) * 0.38 * ep)
			em.scale = Vector3.ONE * maxf(0.05, (1.0 - ep) * 1.15)


func _make_crossed_flame_mesh(width: float, height: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = width * 0.5
	for rot_deg: float in [0.0, 90.0]:
		var r: float = deg_to_rad(rot_deg)
		var c: float = cos(r)
		var s: float = sin(r)
		var bl := Vector3(-hw * c, 0.0, -hw * s)
		var br := Vector3(hw * c, 0.0, hw * s)
		var mid_l := Vector3(-hw * 0.72 * c, height * 0.45, -hw * 0.72 * s)
		var mid_r := Vector3(hw * 0.72 * c, height * 0.45, hw * 0.72 * s)
		var tip := Vector3(0.0, height, 0.0)
		var n := Vector3(-s, 0.25, c).normalized()
		# Lower quad
		st.set_normal(n); st.add_vertex(bl)
		st.set_normal(n); st.add_vertex(br)
		st.set_normal(n); st.add_vertex(mid_r)
		st.set_normal(n); st.add_vertex(bl)
		st.set_normal(n); st.add_vertex(mid_r)
		st.set_normal(n); st.add_vertex(mid_l)
		# Upper pointed flame tongue
		st.set_normal(n); st.add_vertex(mid_l)
		st.set_normal(n); st.add_vertex(mid_r)
		st.set_normal(n); st.add_vertex(tip)
	return st.commit()
