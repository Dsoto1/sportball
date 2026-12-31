shader_type spatial;
render_mode unshaded;
varying vec3 at;
varying vec3 norm;
varying vec3 local;
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	norm = normalize(mat3(MODEL_MATRIX) * NORMAL);
	local = VERTEX;
}

void fragment() {
	vec3 paint = COLOR.rgb;
	float bounce = smoothstep(0.0, 24.0, at.y);
	float side = norm.x * 0.19 + norm.y * 0.34;
	float spec = pow(max(0.0, dot(NORMAL, VIEW)), 10.0);
	vec3 light = mix(vec3(0.44, 0.36, 0.65), vec3(1.0, 0.78, 0.75), bounce) + side;
	vec3 result = paint * light;
	if (paint.r < 0.14 && paint.b > 0.18 && abs(norm.y) < 0.4) {
		// Hotels. A fine mullion grid, lit rooms and reflected sky.
		vec2 pane = vec2(abs(norm.x) > abs(norm.z) ? at.z : at.x, at.y) / vec2(1.58, 2.38);
		vec2 uv = abs(fract(pane) - 0.5);
		float room = 1.0 - smoothstep(0.27, 0.43, max(uv.x, uv.y));
		float key = fract(52.982 * fract(dot(floor(pane), vec2(0.06711, 0.00584))));
		result += vec3(0.34, 0.14, 0.28) * smoothstep(8.0, 43.0, at.y);
		result += room * (key > 0.71 ? vec3(0.74, 0.49, 0.25) : vec3(0.11, 0.07, 0.19));
	} else {
		float edge = abs(abs(norm.x) > abs(norm.z) ? local.z : local.x);
		float fluting = smoothstep(0.37, 0.48, edge);
		result *= 0.79 + 0.26 * spec + 0.19 * fluting;
		result += vec3(0.44, 0.25, 0.22) * (fluting + spec * 0.26) * paint.r;
	}
	ALBEDO = result;
}
