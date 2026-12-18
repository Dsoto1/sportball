shader_type spatial;
render_mode unshaded, cull_disabled;
// The browser park is always at dusk. Bake the field light into its tint,
// sample the grass or clay once and keep Halo's checker and sunburst cuts.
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

void fragment() {
	float grain = dot(texture(detail, field / tile).rgb, vec3(0.299, 0.587, 0.114)) - detail_mid;
	float shade = 1.0 + grain * detail_strength * 1.6;
	if (pattern != 0) {
		float w = PI * 0.7071 / stripe_width;
		float cut = pattern == 6 ? sin(atan(field.x, -field.y) * 18.0)
			: sin((field.x + field.y) * w) * sin((field.x - field.y) * w);
		shade += (smoothstep(-0.25, 0.25, cut) * 2.0 - 1.0) * stripe_strength;
	}
	ALBEDO = base_color.rgb * shade;
}
