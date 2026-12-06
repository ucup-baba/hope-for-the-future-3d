shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;

uniform vec4 core_color : source_color = vec4(1.0, 0.96, 0.85, 1.0);
uniform vec4 edge_color : source_color = vec4(1.0, 0.58, 0.16, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.35;
uniform float arc_span : hint_range(0.5, 6.2832) = 2.55;
uniform float flipped : hint_range(0.0, 1.0) = 0.0;
uniform float emission_boost : hint_range(0.5, 6.0) = 2.4;

void fragment() {
	// Pixelate UV slightly for stylized pixel-3D slash feel
	vec2 q_uv = floor(UV * 64.0) / 64.0;
	vec2 p = q_uv * 2.0 - 1.0;
	float r = length(p);

	// Angle centered around -Z (p.y < 0 on PlaneMesh)
	float ang = atan(p.x, -p.y);
	if (flipped > 0.5) {
		ang = -ang;
	}

	float half_arc = arc_span * 0.5;
	float norm_ang = (ang + half_arc) / arc_span; // 0..1 across active arc

	// Leading head sweeps across norm_ang as progress increases
	float head = mix(-0.15, 1.25, progress);
	float dist_behind = head - norm_ang;
	float arc_mask = smoothstep(0.0, 0.08, dist_behind) * (1.0 - smoothstep(0.18, 0.85, dist_behind));
	arc_mask *= step(0.0, norm_ang) * step(norm_ang, 1.0);

	// Crescent thickness tapers toward outer ends
	float end_taper = sin(clamp(norm_ang, 0.0, 1.0) * 3.14159265);
	float inner_r = mix(0.76, 0.50, end_taper);
	float outer_r = 0.96;
	float ring_mask = smoothstep(inner_r - 0.04, inner_r + 0.03, r) * (1.0 - smoothstep(outer_r - 0.03, outer_r + 0.02, r));

	float fade = sin(clamp(progress, 0.0, 1.0) * 3.14159265);
	float mask = clamp(arc_mask * ring_mask * fade * 1.4, 0.0, 1.0);

	float core_band = smoothstep(0.45, 0.95, ring_mask) * (1.0 - smoothstep(0.0, 0.35, dist_behind));
	vec3 col = mix(edge_color.rgb, core_color.rgb, clamp(core_band, 0.0, 1.0)) * emission_boost;

	ALBEDO = col;
	ALPHA = mask;
}
