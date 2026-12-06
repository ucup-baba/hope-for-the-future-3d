shader_type spatial;

uniform sampler2D water_tex : source_color, filter_nearest, repeat_enable;
uniform vec2 lake_center = vec2(13.2, 10.8);
uniform float texel_density : hint_range(2.0, 16.0) = 9.0;
uniform vec4 shallow_color : source_color = vec4(0.35, 0.55, 0.49, 1.0);
uniform vec4 deep_color : source_color = vec4(0.23, 0.41, 0.37, 1.0);
uniform vec4 caustic_color : source_color = vec4(0.58, 0.78, 0.69, 1.0);
uniform vec4 foam_color : source_color = vec4(0.93, 0.97, 0.98, 1.0);
uniform vec4 seafoam_color : source_color = vec4(0.60, 0.78, 0.72, 1.0);
uniform float fast_water : hint_range(0.0, 1.0) = 0.0;

varying vec3 world_pos;

vec2 hash22(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453123);
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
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

// Returns vec2(f1_dist, f2_minus_f1_ridge)
vec2 voronoi_caustics(vec2 uv) {
	vec2 i_st = floor(uv);
	vec2 f_st = fract(uv);
	float m_dist1 = 8.0;
	float m_dist2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 neighbor = vec2(float(x), float(y));
			vec2 pt = hash22(i_st + neighbor);
			pt = 0.5 + 0.38 * sin(TIME * 1.15 + 6.2831 * pt);
			vec2 diff = neighbor + pt - f_st;
			float dist = length(diff);
			if (dist < m_dist1) {
				m_dist2 = m_dist1;
				m_dist1 = dist;
			} else if (dist < m_dist2) {
				m_dist2 = dist;
			}
		}
	}
	return vec2(m_dist1, m_dist2 - m_dist1);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 q = floor(world_pos.xz * texel_density) / texel_density;
	vec2 rel = q - lake_center;
	if (dot(rel, rel) > 46.0) {
		discard;
	}
	float sd = lake_sdf(q, lake_center);
	float ang = (length(rel) > 0.0001) ? atan(rel.y, rel.x) : 0.0;
	float wave = sin(TIME * 2.0 + ang * 4.0) * 0.10;

	if (sd > 0.05) {
		discard;
	}

	float depth_t = clamp((-sd - 0.45) / 2.8, 0.0, 1.0);
	float bed_n = hash21(q * 1.35);
	vec3 water_col = mix(shallow_color.rgb, deep_color.rgb, depth_t);
	water_col = mix(water_col, deep_color.rgb * 0.86, step(0.72, bed_n) * 0.35);

	// Pixelated caustics (fast 2-wave mode for low/mobile, full Voronoi for medium/high)
	float web_mask = 0.0;
	float caustic_amt = 0.0;
	if (fast_water > 0.5) {
		float r1 = sin(q.x * 1.85 + TIME * 1.45) * cos(q.y * 1.75 - TIME * 1.15);
		float r2 = sin((q.x + q.y) * 2.2 - TIME * 1.30);
		web_mask = step(0.55, r1 + 0.35 * r2);
		float glint = step(0.76, bed_n * 0.55 + r1 * 0.5);
		caustic_amt = max(web_mask * 0.45, glint * 0.42);
	} else {
		vec2 vor = voronoi_caustics(q * 0.72 + vec2(TIME * 0.14, -TIME * 0.09));
		web_mask = 1.0 - step(0.095, vor.y);
		float glint = 1.0 - step(0.085, vor.x);
		float ripple_break = step(0.22, fract(q.x * 0.9 + q.y * 0.7 + bed_n * 0.35));
		caustic_amt = max(web_mask * ripple_break * 0.72, glint * 0.48);
	}
	water_col = mix(water_col, caustic_color.rgb, caustic_amt);

	// Crisp white shoreline foam + 1-texel inner seafoam highlight
	float sd_wave = sd + wave;
	float is_foam = step(-0.34, sd_wave);
	float is_inner_seafoam = step(-0.52, sd_wave) * (1.0 - is_foam);
	water_col = mix(water_col, seafoam_color.rgb, is_inner_seafoam * 0.75);
	water_col = mix(water_col, foam_color.rgb, is_foam);

	ALBEDO = water_col;
	EMISSION = foam_color.rgb * is_foam * 0.08 + caustic_color.rgb * web_mask * 0.06;
	ROUGHNESS = 0.22;
	METALLIC = 0.06;
}
