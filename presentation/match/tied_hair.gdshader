shader_type spatial;
render_mode cull_disabled;
void vertex() {
	float tip = UV.x * UV.x;
	VERTEX.x += 0.024 * tip * sin(TIME * 4.3 - UV.x * 2.0);
	VERTEX.y += 0.017 * tip * cos(TIME * 5.3 - UV.x * 3.0);
}
void fragment() {
	float wave = 0.5 + 0.5 * sin(UV.y * 7.0 - UV.x * 3.0);
	float edge = 1.0 - abs(dot(NORMAL, VIEW));
	ALBEDO = mix(vec3(0.068, 0.032, 0.033), vec3(0.146, 0.058, 0.058), wave);
	EMISSION = vec3(0.48, 0.21, 0.09) * edge * edge * wave;
	ROUGHNESS = 0.52;
}
