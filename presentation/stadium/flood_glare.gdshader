shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
// A single instanced quad for each bank. Depth testing keeps the flare
// behind players and the ball. No screen read or bloom pass.
void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float glow = max(0.0, 1.0 - dot(d, d));
	float streak = max(0.0, 1.0 - abs(d.y) * 12.0);
	float lens = glow * glow * glow;
	ALBEDO = vec3(1.0, 0.53, 0.19);
	ALPHA = lens * (0.29 + lens * lens * 0.62 + streak * 0.38);
}
