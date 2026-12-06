class_name SkillVFXFactory
extends Object

## Procedural 3D VFX & skill choreography spawners for all 4 Hero classes' 12 skills.

const HIT_SPARKS_SCENE: PackedScene = preload("res://scenes/vfx/hit_sparks.tscn")


static func make_ring_mesh(inner_r: float, outer_r: float, segs: int = 28) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(segs):
		var a0: float = (TAU * float(i)) / float(segs)
		var a1: float = (TAU * float(i + 1)) / float(segs)
		var p_in0 := Vector3(cos(a0) * inner_r, 0.0, sin(a0) * inner_r)
		var p_out0 := Vector3(cos(a0) * outer_r, 0.0, sin(a0) * outer_r)
		var p_out1 := Vector3(cos(a1) * outer_r, 0.0, sin(a1) * outer_r)
		var p_in1 := Vector3(cos(a1) * inner_r, 0.0, sin(a1) * inner_r)
		st.set_normal(Vector3.UP)
		st.add_vertex(p_in0)
		st.set_normal(Vector3.UP)
		st.add_vertex(p_out0)
		st.set_normal(Vector3.UP)
		st.add_vertex(p_out1)
		st.set_normal(Vector3.UP)
		st.add_vertex(p_in0)
		st.set_normal(Vector3.UP)
		st.add_vertex(p_out1)
		st.set_normal(Vector3.UP)
		st.add_vertex(p_in1)
	return st.commit()


static func spawn_shockwave_ring(
	parent: Node,
	pos: Vector3,
	color: Color,
	r_start: float,
	r_end: float,
	duration: float = 0.36
) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(color.r, color.g, color.b, 0.92)

	var ring := MeshInstance3D.new()
	ring.mesh = make_ring_mesh(0.82, 1.04, 28)
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ring)
	ring.global_position = Vector3(pos.x, 0.08, pos.z)
	ring.scale = Vector3.ONE * maxf(0.15, r_start)

	var tw: Tween = ring.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector3.ONE * r_end, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, duration).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(ring.queue_free)


static func spawn_afterimage(
	parent: Node,
	tex: Texture2D,
	frame_idx: int,
	flip_h_val: bool,
	px_size: float,
	pos: Vector3,
	tint: Color = Color(0.68, 0.40, 1.0, 0.65)
) -> void:
	if parent == null or not is_instance_valid(parent) or tex == null:
		return
	var ghost := Sprite3D.new()
	ghost.texture = tex
	ghost.hframes = 4
	ghost.vframes = 3
	ghost.frame = frame_idx
	ghost.flip_h = flip_h_val
	ghost.pixel_size = px_size
	ghost.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	ghost.shaded = false
	ghost.double_sided = true
	ghost.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	ghost.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	ghost.modulate = tint
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ghost)
	ghost.global_position = pos + Vector3(0.0, 0.78, 0.0)

	var tw: Tween = ghost.create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, 0.28).set_ease(Tween.EASE_OUT)
	tw.tween_callback(ghost.queue_free)


static func spawn_shield_aura(hero: Node3D, duration: float = 3.5) -> void:
	if hero == null or not is_instance_valid(hero):
		return
	var aura := MeshInstance3D.new()
	aura.mesh = make_ring_mesh(0.95, 1.18, 12)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(0.42, 0.82, 1.0, 0.78)
	aura.material_override = mat
	aura.position = Vector3(0.0, 0.52, 0.0)
	aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hero.add_child(aura)

	var tw: Tween = aura.create_tween()
	tw.set_parallel(true)
	tw.tween_property(aura, "rotation_degrees:y", 540.0, duration)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.55).set_delay(maxf(0.1, duration - 0.55))
	tw.chain().tween_callback(aura.queue_free)


static func spawn_frost_nova(parent: Node, pos: Vector3, radius: float = 4.4) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	spawn_shockwave_ring(parent, pos, Color(0.55, 0.95, 1.0), 0.35, radius, 0.42)

	var holder := Node3D.new()
	parent.add_child(holder)
	holder.global_position = Vector3(pos.x, 0.0, pos.z)

	var frost_mat := StandardMaterial3D.new()
	frost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	frost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	frost_mat.albedo_color = Color(0.42, 0.90, 1.0, 0.78)

	var pillars: Array[MeshInstance3D] = []
	for i: int in range(10):
		var ang: float = (TAU * float(i)) / 10.0 + 0.15
		var rr: float = radius * (0.48 if i % 2 == 0 else 0.76)
		var shard := MeshInstance3D.new()
		var box := BoxMesh.new()
		var h: float = randf_range(1.25, 2.05)
		box.size = Vector3(0.32, h, 0.32)
		shard.mesh = box
		shard.material_override = frost_mat
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shard.position = Vector3(cos(ang) * rr, h * 0.42, sin(ang) * rr)
		shard.rotation_degrees = Vector3(sin(ang) * 18.0, rad_to_deg(-ang), cos(ang) * 18.0)
		shard.scale = Vector3(1.0, 0.05, 1.0)
		holder.add_child(shard)
		pillars.append(shard)

	var tw: Tween = holder.create_tween()
	tw.set_parallel(true)
	for shard: MeshInstance3D in pillars:
		tw.tween_property(shard, "scale:y", 1.0, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(0.45)
	tw.chain().tween_property(frost_mat, "albedo_color:a", 0.0, 0.35)
	tw.chain().tween_callback(holder.queue_free)

	_spawn_sparks_at(parent, pos + Vector3(0.0, 0.65, 0.0), Color(0.60, 0.96, 1.0), 22)


static func spawn_shadow_cross(parent: Node, pos: Vector3, radius: float = 4.2) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	spawn_shockwave_ring(parent, pos, Color(0.76, 0.44, 1.0), 0.4, radius + 0.5, 0.38)

	var holder := Node3D.new()
	parent.add_child(holder)
	holder.global_position = Vector3(pos.x, 0.0, pos.z)

	var cross_mat := StandardMaterial3D.new()
	cross_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cross_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cross_mat.albedo_color = Color(0.84, 0.56, 1.0, 0.94)

	var beams: Array[MeshInstance3D] = []
	for yaw_deg: float in [45.0, -45.0]:
		var beam := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(radius * 2.1, 0.24, 0.48)
		beam.mesh = box
		beam.material_override = cross_mat
		beam.position = Vector3(0.0, 0.36, 0.0)
		beam.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
		beam.scale = Vector3(0.2, 1.0, 1.5)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(beam)
		beams.append(beam)

	var tw: Tween = holder.create_tween()
	tw.set_parallel(true)
	for b: MeshInstance3D in beams:
		tw.tween_property(b, "scale", Vector3(1.1, 1.0, 0.25), 0.26).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(cross_mat, "albedo_color:a", 0.0, 0.32).set_delay(0.10)
	tw.chain().tween_callback(holder.queue_free)

	_spawn_sparks_at(parent, pos + Vector3(0.0, 0.75, 0.0), Color(0.82, 0.52, 1.0), 26)


static func spawn_meteor_strike(
	parent: Node,
	target_pos: Vector3,
	dmg: float,
	burn_dps: float,
	aoe_radius: float = 3.2,
	team_id: int = 0
) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var site := Node3D.new()
	parent.add_child(site)
	site.global_position = Vector3(target_pos.x, 0.0, target_pos.z)

	var rune_mat := StandardMaterial3D.new()
	rune_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rune_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rune_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	rune_mat.albedo_color = Color(1.0, 0.46, 0.14, 0.85)

	var rune := MeshInstance3D.new()
	rune.mesh = make_ring_mesh(aoe_radius * 0.78, aoe_radius * 0.94, 24)
	rune.material_override = rune_mat
	rune.position = Vector3(0.0, 0.07, 0.0)
	rune.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	site.add_child(rune)

	var meteor := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.55
	sp.height = 1.1
	meteor.mesh = sp
	var mmat := StandardMaterial3D.new()
	mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mmat.albedo_color = Color(1.0, 0.55, 0.14)
	meteor.material_override = mmat
	meteor.position = Vector3(2.4, 13.5, -2.4)
	meteor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	site.add_child(meteor)

	var tw: Tween = site.create_tween()
	tw.set_parallel(true)
	tw.tween_property(meteor, "position", Vector3(0.0, 0.35, 0.0), 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(rune, "rotation_degrees:y", 140.0, 0.28)
	tw.chain().tween_callback(func() -> void:
		if not is_instance_valid(site):
			return
		var tree: SceneTree = site.get_tree()
		if tree != null:
			_apply_aoe_damage(tree, site.global_position, aoe_radius, dmg, burn_dps, true, team_id)
		spawn_shockwave_ring(parent, site.global_position, Color(1.0, 0.52, 0.16), 0.35, aoe_radius + 0.6, 0.34)
		_spawn_sparks_at(parent, site.global_position + Vector3(0.0, 0.6, 0.0), Color(1.0, 0.58, 0.16), 22)
		EventBus.camera_trauma_requested.emit(0.28)
		AudioManager.play_sfx("sfx_meteor", -4.5, 0.12)
		meteor.visible = false
	)
	tw.tween_property(rune_mat, "albedo_color:a", 0.0, 0.22)
	tw.chain().tween_callback(site.queue_free)


static func spawn_arrow_shower_and_falcon(
	parent: Node,
	target_pos: Vector3,
	volley_dmg: float,
	falcon_dmg: float,
	aoe_radius: float = 4.2,
	team_id: int = 0
) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var holder := Node3D.new()
	parent.add_child(holder)
	holder.global_position = Vector3(target_pos.x, 0.0, target_pos.z)

	var rune_mat := StandardMaterial3D.new()
	rune_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rune_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rune_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	rune_mat.albedo_color = Color(1.0, 0.84, 0.32, 0.72)

	var ring := MeshInstance3D.new()
	ring.mesh = make_ring_mesh(aoe_radius * 0.86, aoe_radius * 0.98, 28)
	ring.material_override = rune_mat
	ring.position = Vector3(0.0, 0.07, 0.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(ring)

	var arrow_mat := StandardMaterial3D.new()
	arrow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	arrow_mat.albedo_color = Color(1.0, 0.88, 0.38)

	# 18 sky arrows falling in 3 rhythmic waves
	for wave_i: int in range(3):
		var wave_delay: float = float(wave_i) * 0.20
		for a_i: int in range(6):
			var arrow := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.08, 0.95, 0.08)
			arrow.mesh = box
			arrow.material_override = arrow_mat
			arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var ang: float = randf_range(0.0, TAU)
			var rr: float = randf_range(0.2, aoe_radius * 0.82)
			var ox: float = cos(ang) * rr
			var oz: float = sin(ang) * rr
			arrow.position = Vector3(ox - 1.2, 10.5, oz)
			arrow.rotation_degrees = Vector3(0.0, 0.0, -8.0)
			holder.add_child(arrow)

			var atw: Tween = arrow.create_tween()
			atw.tween_interval(wave_delay + float(a_i) * 0.02)
			atw.tween_property(arrow, "position", Vector3(ox, 0.25, oz), 0.18).set_ease(Tween.EASE_IN)
			atw.tween_callback(arrow.queue_free)

		var wtw: Tween = holder.create_tween()
		wtw.tween_interval(wave_delay + 0.17)
		wtw.tween_callback(func() -> void:
			if not is_instance_valid(holder):
				return
			var tree: SceneTree = holder.get_tree()
			if tree != null:
				_apply_aoe_damage(tree, holder.global_position, aoe_radius, volley_dmg, 0.0, false, team_id)
			AudioManager.play_sfx("sfx_arrow", -4.5, 0.14)
			_spawn_sparks_at(parent, holder.global_position + Vector3(0.0, 0.4, 0.0), Color(1.0, 0.88, 0.42), 8)
		)

	# Sleek 3D Golden Falcon swoop dive at 0.56s
	var falcon := Node3D.new()
	falcon.visible = false
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.albedo_color = Color(1.0, 0.86, 0.30)
	var wmat := StandardMaterial3D.new()
	wmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wmat.albedo_color = Color(0.45, 0.92, 1.0)

	var body := MeshInstance3D.new()
	var b_box := BoxMesh.new()
	b_box.size = Vector3(0.32, 0.24, 0.92)
	body.mesh = b_box
	body.material_override = fmat
	falcon.add_child(body)

	var wings := MeshInstance3D.new()
	var w_box := BoxMesh.new()
	w_box.size = Vector3(1.85, 0.08, 0.44)
	wings.mesh = w_box
	wings.material_override = wmat
	falcon.add_child(wings)

	falcon.position = Vector3(-7.0, 6.5, -7.0)
	falcon.rotation_degrees = Vector3(-24.0, 45.0, 0.0)
	holder.add_child(falcon)

	var ftw: Tween = holder.create_tween()
	ftw.tween_interval(0.56)
	ftw.tween_callback(func() -> void:
		if is_instance_valid(falcon):
			falcon.visible = true
			AudioManager.play_sfx("sfx_falcon", -3.0, 0.08)
	)
	ftw.tween_property(falcon, "position", Vector3(0.0, 0.95, 0.0), 0.22).set_ease(Tween.EASE_IN)
	ftw.tween_callback(func() -> void:
		if not is_instance_valid(holder):
			return
		var tree: SceneTree = holder.get_tree()
		if tree != null:
			_apply_aoe_damage(tree, holder.global_position, aoe_radius, falcon_dmg, 0.0, true, team_id)
		spawn_shockwave_ring(parent, holder.global_position, Color(0.48, 0.92, 1.0), 0.4, aoe_radius + 0.6, 0.38)
		_spawn_sparks_at(parent, holder.global_position + Vector3(0.0, 0.8, 0.0), Color(1.0, 0.88, 0.35), 24)
		EventBus.camera_trauma_requested.emit(0.30)
	)
	ftw.tween_property(falcon, "position", Vector3(7.5, 7.0, 7.5), 0.24).set_ease(Tween.EASE_OUT)
	ftw.tween_property(rune_mat, "albedo_color:a", 0.0, 0.22)
	ftw.chain().tween_callback(holder.queue_free)


static func _apply_aoe_damage(
	_tree: SceneTree,
	center: Vector3,
	radius: float,
	dmg: float,
	burn_dps: float,
	is_crit: bool,
	team_id: int = 0
) -> void:
	var r2: float = radius * radius
	for enemy: Node3D in GameManager.get_hostile_targets_for(team_id, true):
		var diff: Vector3 = enemy.global_position - center
		diff.y = 0.0
		if diff.length_squared() <= r2:
			var push: Vector3 = diff.normalized() if diff.length_squared() > 0.01 else Vector3.FORWARD
			GameManager.apply_combat_damage(enemy, dmg, null, push, is_crit)
			if burn_dps > 0.0 and enemy.has_method("apply_burn"):
				enemy.call("apply_burn", burn_dps, 3.5)
			EventBus.damage_dealt.emit(enemy.global_position + Vector3(0.0, 1.55, 0.0), int(round(dmg)), is_crit, false)


static func _spawn_sparks_at(parent: Node, pos: Vector3, color: Color, count: int) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var sparks: HitSparks = HIT_SPARKS_SCENE.instantiate() as HitSparks
	parent.add_child(sparks)
	sparks.global_position = pos
	sparks.configure_color(color, count)
