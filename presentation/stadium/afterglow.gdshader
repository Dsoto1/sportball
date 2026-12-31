shader_type sky;
// Fixed dusk, with long wind-swept cloud banks on a horizontal layer.
float cloud(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	vec4 a = i.x + 71.0 * i.y + vec4(0.0, 1.0, 71.0, 72.0);
	vec4 v = fract(sin(a) * 1234.54);
	return mix(mix(v.x, v.y, f.x), mix(v.z, v.w, f.x), f.y);
}

void sky() {
	float h = max(0.0, EYEDIR.y);
	vec2 uv = EYEDIR.xz / (h + 0.05) * vec2(1.35, 2.5);
	float n = cloud(uv) * 0.55 + cloud(uv * 2.48) * 0.3 + cloud(uv * 6.67) * 0.15;
	float edge = smoothstep(0.39, 0.68, n);
	vec3 base = mix(vec3(1.0, 0.74, 0.36), vec3(1.0, 0.39, 0.47), smoothstep(0.06, 0.28, h));
	base = mix(base, vec3(0.18, 0.12, 0.43), smoothstep(0.21, 0.48, h + 0.065 * n));
	vec3 haze = mix(vec3(1.0, 0.62, 0.42), vec3(0.30, 0.13, 0.43), edge);
	COLOR = mix(base, haze, smoothstep(0.29, 0.52, n) * smoothstep(0.08, 0.25, h) * 0.69);
}
