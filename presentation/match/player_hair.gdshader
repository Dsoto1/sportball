shader_type spatial;
render_mode cull_disabled;
uniform vec4 dye : source_color;
uniform vec4 trim : source_color;
uniform bool running;
uniform float phase;
varying vec3 local;

void vertex() {
	// UV.x is the free length. The roots and hair bands stay on the head.
	float t = TIME * (running ? 11.8 : 3.9) + phase * 6.283;
	float loose = UV.x * UV.x;
	VERTEX.x += loose * (running ? 0.028 : 0.012) * sin(t - UV.x * 2.8);
	VERTEX.y += loose * (running ? 0.027 : 0.009) * cos(t - UV.x * 4.0);
	VERTEX.z -= loose * (running ? 0.032 : 0.0);
	local = VERTEX;
}

void fragment() {
	bool band = UV.y < 0.0;
	float phase_angle = UV.y * 6.283;
	float ridge = 0.5 + 0.5 * cos(phase_angle * 2.0 - UV.x * 2.4);
	float fiber = 0.5 + 0.5 * sin(phase_angle * 8.0 + UV.x * 5.0);
	float near = 1.0 - smoothstep(0.001, 0.006, length(fwidth(local)));
	vec3 tint = dye.rgb;
	tint *= 0.83 + 0.26 * ridge + 0.12 * fiber * near;
	tint *= 0.62 + 0.38 * smoothstep(0.0,0.05,-local.y);
	float glint = pow(max(0.0, dot(NORMAL, normalize(vec3(0.32,0.6,0.79)))), 9.0);
	tint += mix(tint,vec3(0.34,0.27,0.29),0.30) * glint * (0.38 + 0.62 * ridge);
	ALBEDO = band ? mix(trim.rgb, vec3(1.0), 0.16) : tint;
	float rim = pow(max(0.0,1.0-abs(dot(NORMAL,VIEW))), 3.4);
	EMISSION = rim * mix(vec3(0.14,0.34,0.61),vec3(0.59,0.22,0.08),smoothstep(-0.45,0.6,NORMAL.x)) * 0.52 + tint * 0.11;
	ROUGHNESS = band ? 0.35 : 0.59;
	SPECULAR = 0.26;
}
