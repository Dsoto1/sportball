shader_type spatial;
render_mode unshaded, cull_disabled;
// The browser park is always at dusk. Bake the field light into its tint,
// use world-space detail at two scales with grazing-angle fade.
uniform vec4 base_color : source_color;
uniform sampler2D detail : source_color, filter_linear_mipmap, repeat_enable;
uniform float detail_mid;
uniform float tile;
uniform float detail_strength = 0.6;
uniform float stripe_strength = 0.0;
uniform float stripe_width = 7.0;
uniform int pattern = 0;
uniform float pull = 0.0;
varying vec2 field;

void vertex() {
	field = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	// Same depth bias as field_surface.gdshader and chalk.gdshader.
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	view.xyz *= 1.0 - pull;
	POSITION = PROJECTION_MATRIX * view;
}

float read_grain(vec2 uv) {
	return dot(texture(detail, uv).rgb, vec3(0.299, 0.587, 0.114)) - detail_mid;
}

void fragment() {
	float dist = length(field);
	float near_cut = 1.0 - smoothstep(0.016, 0.13, length(fwidth(field)));
	float grain = read_grain(field / tile);
	vec2 cross_cut = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * field;
	float fine = read_grain(cross_cut / 0.94);
	float mottling = read_grain(cross_cut / 13.7);
	vec3 surface = base_color.rgb;
	if (pattern != 0) {
		float w = PI * 0.7071 / stripe_width;
		float cut = pattern == 6 ? sin(atan(field.x, -field.y) * 18.0)
			: sin((field.x + field.y) * w) * sin((field.x - field.y) * w);
		float stripe = smoothstep(-0.11, 0.11, cut + grain * 0.19) * 2.0 - 1.0;
		float lit = 1.0 - smoothstep(20.0, 113.0, dist);
		vec3 dye = mix(vec3(0.81, 1.0, 1.88), vec3(1.38, 1.26, 1.18), lit);
		dye += vec3(0.27, 0.12, 0.08) * stripe * stripe_strength * 15.0;
		surface *= dye * (1.0 + (grain * 1.18 + fine * 0.7 + mottling * 0.75) * detail_strength);
		// Scuffed transition into the circle and the foot of the mound.
		float lip = min(dist - 3.96, length(field - vec2(0.0, -18.44)) - 2.7);
		surface *= 0.66 + 0.34 * smoothstep(-0.1, 0.24, lip + grain * 0.3);
	} else {
		float rake = sin(length(field - vec2(0.0, 0.15)) * 112.0 + grain * 6.0);
		vec2 box = vec2(abs(field.x) - 0.86, field.y);
		float wear = 1.0 - smoothstep(0.0, 0.38, length(vec2(box.x, abs(box.y) - 0.39)) + grain * 0.2);
		float grit = grain * 1.15 + fine * 1.55 + mottling * 0.61;
		surface *= vec3(1.18, 1.08, 1.36) * clamp(1.0 + grit * (0.55 + detail_strength) + near_cut * (0.044 * rake - 0.25 * wear), 0.46, 1.65);
		surface += vec3(0.04, 0.018, 0.045);
	}
	vec2 beam = (abs(field - vec2(0.0, -42.0)) - vec2(33.0, 32.0)) / 42.0;
	float pool = max(0.0, 1.0 - dot(beam, beam));
	ALBEDO = surface * (0.96 + 0.27 * pool * pool);
}
