shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

// Keep the oval above the field's topmost chalk layer (pull 0.002)
// without writing depth over shoes, base markers or the ball.
void vertex() {
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	view.xyz *= 0.9977;
	POSITION = PROJECTION_MATRIX * view;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	ALBEDO = vec3(0.008, 0.004, 0.018);
	ALPHA = 0.43 * (1.0 - smoothstep(0.02, 1.0, dot(p, p)));
}
