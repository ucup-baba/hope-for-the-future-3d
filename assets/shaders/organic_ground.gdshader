shader_type spatial;

uniform vec4 grass_dark : source_color = vec4(0.24, 0.51, 0.14, 1.0);
uniform vec4 grass_mid : source_color = vec4(0.30, 0.60, 0.18, 1.0);
uniform vec4 grass_light : source_color = vec4(0.35, 0.67, 0.21, 1.0);
uniform vec4 dirt_dark : source_color = vec4(0.32, 0.24, 0.16, 1.0);
uniform vec4 dirt_warm : source_color = vec4(0.44, 0.34, 0.22, 1.0);
uniform vec4 sand_light : source_color = vec4(0.84, 0.77, 0.58, 1.0);
uniform vec4 sand_mid : source_color = vec4(0.75, 0.67, 0.49, 1.0);
uniform vec4 sand_wet : source_color = vec4(0.45, 0.44, 0.34, 1.0);
uniform vec2 lake_center = vec2(13.2, 10.8);
uniform float texel_density : hint_range(2.0, 16.0) = 9.0;
uniform float map_mist_start = 31.5;
uniform float map_mist_end = 45.0;
uniform vec4 mist_color : source_color = vec4(0.76, 0.85, 0.82, 1.0);

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	v += 0.55 * vnoise(p);
	v += 0.30 * vnoise(p * 2.13 + vec2(4.2, 1.7));
	v += 0.15 * vnoise(p * 4.41 + vec2(8.1, 5.9));
	return v;
}

float lake_sdf(vec2 p, vec2 center) {
	vec2 d = p - center;
	vec2 e = vec2(d.x / 1.18, d.y / 0.94);
	float r = length(e);
	float ang = (r > 0.0001) ? atan(e.y, e.x) : 0.0;
	float lobe = 0.52 * sin(ang * 2.0 + 0.55)
	           + 0.32 * cos(ang * 3.0 - 0.85)
	           + 0.16 * sin(ang * 5.0 + 1.35);
	return r - (4.25 + lobe);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 q = floor(world_pos.xz * texel_density) / texel_density;
	float n = fbm(q * 0.22);
	float micro = hash21(q * 3.1);

	vec3 grass = mix(grass_dark.rgb, grass_mid.rgb, step(0.34, n));
	grass = mix(grass, grass_light.rgb, step(0.66, n));
	grass = mix(grass, grass_light.rgb, step(0.84, micro) * 0.45);

	// Compact earth ring right under Central Bonfire + subtle gate thresholds so meadow stays lush
	float dirt_mask = 0.0;
	if (abs(q.x) < 10.5 && abs(q.y) < 10.5) {
		float wobble = (fbm(q * 0.45) - 0.5) * 1.1;
		float r_center = length(q) + wobble * 0.45;
		float center_dirt = (1.0 - smoothstep(1.0, 1.75, r_center)) * 0.72;

		float gate_zone_ns = smoothstep(5.8, 7.0, abs(q.y)) * (1.0 - smoothstep(8.2, 9.4, abs(q.y)));
		float gate_zone_ew = smoothstep(5.8, 7.0, abs(q.x)) * (1.0 - smoothstep(8.2, 9.4, abs(q.x)));
		float gate_ns = (1.0 - smoothstep(0.55, 1.35, abs(q.x) + wobble * 0.25)) * gate_zone_ns;
		float gate_ew = (1.0 - smoothstep(0.55, 1.35, abs(q.y) + wobble * 0.25)) * gate_zone_ew;
		dirt_mask = clamp(max(center_dirt, max(gate_ns, gate_ew) * 0.24), 0.0, 1.0);
	}

	vec3 dirt = mix(dirt_dark.rgb, dirt_warm.rgb, smoothstep(0.3, 0.75, n + micro * 0.12));
	vec3 ground_col = mix(grass, dirt, dirt_mask);

	// Runehold-style stepped sandy shoreline & wet bed around the organic lake
	vec3 final_col = ground_col;
	vec2 ld = q - lake_center;
	if (dot(ld, ld) < 58.0) {
		float sd = lake_sdf(q, lake_center);
		float dither = (micro - 0.5) * 0.18;
		vec3 sand_col = mix(sand_light.rgb, sand_mid.rgb, step(0.48, micro + n * 0.3));
		float shore_mask = 1.0 - step(1.05, sd + dither);
		float wet_mask = 1.0 - step(-0.10, sd);
		final_col = mix(ground_col, sand_col, shore_mask);
		final_col = mix(final_col, sand_wet.rgb, wet_mask);
	}

	// Soft dreamy perimeter mist dissolution beyond PLAYABLE_EXTENT
	float edge_d = max(abs(world_pos.x), abs(world_pos.z));
	float mist_f = 0.0;
	if (edge_d > map_mist_start - 4.0) {
		float mist_wobble = (fbm(world_pos.xz * 0.085) - 0.5) * 3.6;
		mist_f = smoothstep(map_mist_start, map_mist_end, edge_d + mist_wobble);
	}
	final_col = mix(final_col, mist_color.rgb, clamp(mist_f * 0.96, 0.0, 1.0));

	ALBEDO = final_col;
	EMISSION = mist_color.rgb * (mist_f * 0.16);
	ROUGHNESS = 0.96;
	METALLIC = 0.0;
}
