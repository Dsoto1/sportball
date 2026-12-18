shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
// A single instanced quad for each bank. Depth testing keeps the flare
// behind players and the ball. No screen read or bloom pass.
void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float glow = max(0.0, 1.0 - dot(d, d));
	float streak = max(0.0, 1.0 - abs(d.y) * 12.0);
	ALBEDO = mix(vec3(0.28, 0.52, 1.0), vec3(1.0, 0.82, 0.42), glow);
	ALPHA = glow * glow * (0.38 * glow + 0.22 * streak * streak);
}
