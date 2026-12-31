shader_type spatial;
render_mode unshaded;
// A roll of stitched vinyl on each segment. Evaluate the face in local
// box coordinates so seams meet even when the wall changes direction.
uniform vec4 dye : source_color;
uniform bool rail = false;
varying vec2 panel;
varying vec3 at;

void vertex() {
	panel = VERTEX.xy + 0.5;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

uniform float cast_strength = 0.0;
uniform vec3 tangent_axis;
uniform vec2 joints[8];

float segment(vec2 p, vec2 a, vec2 b) {
	vec2 v = b - a;
	return length(p - a - v * clamp(dot(p - a, v) / max(0.0001, dot(v, v)), 0.0, 1.0));
}

float shadow(vec2 p) {
	vec2 shoulder = mix(joints[0], joints[1], 0.71);
	float d = segment(p, joints[0], shoulder) - 0.22;
	d = min(d, length(p - joints[1]) - 0.146);
	d = min(d, min(segment(p, joints[0], joints[2]), segment(p, joints[0], joints[4])) - 0.13);
	d = min(d, min(segment(p, joints[2], joints[3]), segment(p, joints[4], joints[5])) - 0.09);
	d = min(d, min(segment(p, shoulder, joints[6]), segment(p, shoulder, joints[7])) - 0.08);
	return 1.0 - smoothstep(-0.058, 0.12, d);
}

void fragment() {
	float edge = min(panel.x, 1.0 - panel.x);
	float y = panel.y;
	vec2 p = (at.xy + vec2(at.z, 0.0)) * 245.0;
	float grain = fract(52.982 * fract(dot(floor(p), vec2(0.06711, 0.00584)))) - 0.5;
	float weave = grain * (1.0 - smoothstep(1.0, 5.0, length(fwidth(p))));
	float seam = smoothstep(0.0, 0.032, edge);
	float piping = smoothstep(0.008, 0.018, edge) * (1.0 - smoothstep(0.018, 0.055, edge));
	float shine = pow(max(0.0, dot(VIEW, NORMAL)), 8.0);
	vec3 col = dye.rgb * (0.63 + 0.37 * seam + weave * 0.17);
	if (rail) {
		col *= 0.86 + 0.32 * y;
		col += vec3(1.0, 0.74, 0.42) * (smoothstep(0.69, 0.95, y) * 0.4 + 0.17 * piping);
	} else {
		col *= (0.53 + y * 0.64) * (0.63 + 0.37 * smoothstep(0.0, 0.11, y));
		col += vec3(0.14, 0.089, 0.21) * (shine * 0.55 + piping * 0.47 + weave * 0.3);
		col += vec3(1.0, 0.43, 0.165) * (0.26 * pow(y, 9.0) + 0.65 * smoothstep(0.95, 0.967, y));
	}
	if (cast_strength > 0.0) {
		vec2 p = vec2(dot(tangent_axis, at), at.y);
		if (abs(p.x - joints[0].x) < 1.9) {
			col *= 1.0 - 0.64 * cast_strength * shadow(p);
		}
	}
	ALBEDO = col;
}
