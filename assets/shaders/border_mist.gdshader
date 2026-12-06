shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform vec4 mist_color : source_color = vec4(0.76, 0.85, 0.82, 1.0);
uniform float mist_opacity : hint_range(0.0, 1.0) = 0.65;
uniform float drift_speed = 0.035;
uniform float noise_scale = 3.2;
uniform float is_ground_sheet = 0.0;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 41.3);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm2(vec2 p) {
	float v = 0.58 * vnoise(p);
	v += 0.28 * vnoise(p * 2.13 + vec2(3.7, 1.9));
	v += 0.14 * vnoise(p * 4.31 - vec2(5.1, 2.3));
	return v;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 flow_a = vec2(TIME * drift_speed, TIME * drift_speed * 0.42);
	vec2 flow_b = vec2(-TIME * drift_speed * 0.68, TIME * drift_speed * 0.26);
	vec2 sample_uv = world_pos.xz * (noise_scale * 0.04) + vec2(world_pos.y * 0.18, 0.0);

	float n1 = fbm2(sample_uv + flow_a);
	float n2 = fbm2(sample_uv * 1.45 + flow_b + vec2(7.3, 4.1));
	float billow = smoothstep(0.24, 0.84, mix(n1, n2, 0.48));

	float edge_fade = 1.0;
	if (is_ground_sheet > 0.5) {
		// Inner edge (UV.y = 0) fades smoothly onto grass; outer edge deepens solidly.
		float inner = smoothstep(0.02, 0.52, UV.y + (n1 - 0.5) * 0.24);
		float side_feather = smoothstep(0.0, 0.08, UV.x) * (1.0 - smoothstep(0.92, 1.0, UV.x));
		edge_fade = inner * side_feather;
	} else {
		float v_bot = smoothstep(0.0, 0.18, UV.y);
		float v_top = 1.0 - smoothstep(0.45, 0.98, UV.y + (n2 - 0.5) * 0.20);
		float side_x = smoothstep(0.0, 0.10, UV.x) * (1.0 - smoothstep(0.90, 1.0, UV.x));
		edge_fade = v_bot * v_top * side_x;
	}

	float alpha = clamp(edge_fade * mix(0.48, 1.0, billow) * mist_opacity, 0.0, 0.95);
	ALBEDO = mist_color.rgb * mix(0.94, 1.05, n2);
	ALPHA = alpha;
}
