shader_type spatial;
render_mode unshaded, cull_disabled;
// Keep a dark, translucent-looking core between fans of white water.
// Opaque sheets avoid sorting six layers against signs and the crowd.
void fragment() {
	float x = UV.x * 107.0;
	float y = UV.y;
	float t = TIME * 5.0;
	float flow = sin(x * 1.4 + sin(y * 8.0 - t)) * sin(x * 2.1 - y * 5.0 + t);
	float ridge = sin(x * 0.37 + sin(x * 0.8)) + 0.7 * sin(x * 1.82);
	float torn = 0.5 + 0.26 * ridge + 0.21 * flow;
	float froth = smoothstep(0.74, 1.03, y + 0.12 * flow) + 1.0 - smoothstep(0.02, 0.12, y);
	vec3 stream = mix(vec3(0.015, 0.28, 0.47), vec3(0.16, 0.97, 1.0), torn + 0.16 * y);
	ALBEDO = mix(stream, vec3(0.85, 1.0, 1.0), clamp(froth + smoothstep(0.78, 1.0, torn) * 0.82, 0.0, 1.0));
}
