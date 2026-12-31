shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
// One soft shadow on the foot plane. The two legs follow the individual
// ankles, converging on a torso projected away from the left flood bank.
varying vec2 plane;
varying vec2 ankle;

void vertex() {
	vec3 across = MODEL_MATRIX[0].xyz;
	vec3 along = MODEL_MATRIX[2].xyz;
	ankle = normalize(across).xz * max(0.0, length(across) - 0.86) * 0.5;
	vec3 offset = normalize(across) * VERTEX.x * (length(across) + 2.5) + normalize(along) * VERTEX.z * 3.8;
	plane = offset.xz;
	vec4 view = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz + offset, 1.0);
	view.xyz *= 0.9977;
	POSITION = PROJECTION_MATRIX * view;
}

float capsule(vec2 a, vec2 b) {
	vec2 axis = b - a;
	float t = clamp(dot(plane - a, axis) / max(dot(axis, axis), 0.0001), 0.0, 1.0);
	return length(plane - a - axis * t);
}

void fragment() {
	vec2 hip = vec2(0.46, 0.17);
	float sole = min(length(plane - ankle), length(plane + ankle));
	float leg = min(capsule(ankle, hip), capsule(-ankle, hip));
	float body = capsule(hip, hip * 1.78);
	float dist = min(leg - 0.095, body - 0.22);
	float contact = 1.0 - smoothstep(0.025, 0.32, sole);
	float cast = 1.0 - smoothstep(-0.04, 0.086, dist);
	ALBEDO = vec3(0.048, 0.018, 0.104);
	ALPHA = cast * 0.47 + contact * 0.32;
}
