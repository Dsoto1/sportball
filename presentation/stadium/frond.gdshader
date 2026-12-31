shader_type spatial;
render_mode unshaded, cull_disabled;
void vertex() {
	float wave = sin(TIME * 1.58 + MODEL_MATRIX[3].x + UV.x * 3.0);
	VERTEX.xz += vec2(0.38, 0.21) * wave * UV.x * UV.x;
	VERTEX.y += wave * UV.x * 0.21;
}
void fragment() {
	float light = 0.5 + 0.5 * sin(floor(UV.y) * 4.3);
	vec3 leaf = mix(vec3(0.019, 0.08, 0.136), vec3(0.075, 0.31, 0.22), light);
	ALBEDO = leaf + vec3(0.39, 0.31, 0.052) * pow(fract(UV.y), 2.0) * light;
}
