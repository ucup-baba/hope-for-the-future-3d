shader_type spatial;
render_mode cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_nearest;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float wind_speed : hint_range(0.2, 6.0) = 2.0;
uniform float wind_strength : hint_range(0.0, 0.4) = 0.095;
uniform float blue_glow_mask : hint_range(0.0, 1.0) = 0.0;
uniform float night_glow_strength : hint_range(0.0, 3.0) = 0.0;
uniform float card_scale : hint_range(0.5, 2.0) = 1.0;

varying float v_shade;

void vertex() {
	VERTEX *= card_scale;
	if (INSTANCE_CUSTOM.a > 0.5) {
		UV.x = mix(UV.x, 1.0 - UV.x, step(0.5, INSTANCE_CUSTOM.r));
		v_shade = mix(0.84, 1.05, INSTANCE_CUSTOM.g);
	} else {
		v_shade = 1.0;
	}
	vec3 inst_world = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float tip = 1.0 - UV.y;
	float phase = inst_world.x * 0.45 + inst_world.z * 0.40 + INSTANCE_CUSTOM.b * 6.28318;
	float sway = sin(TIME * wind_speed + phase) * wind_strength * tip * tip;
	VERTEX.x += sway;
	VERTEX.z += sway * 0.35;
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	// Force both front and back faces to share the upward meadow normal
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	float tip_shade = mix(0.85, 1.00, 1.0 - UV.y);

	ALBEDO = tex.rgb * tint.rgb * tip_shade * v_shade;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 0.96;

	if (blue_glow_mask > 0.5) {
		float is_blue = step(tex.r * 1.25, tex.b) * step(tex.g * 1.10, tex.b);
		EMISSION = tex.rgb * is_blue * night_glow_strength;
	}
}
