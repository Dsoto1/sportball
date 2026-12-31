shader_type spatial;
render_mode unshaded;
// A dark matte windscreen behind the pitch. Reveal the mesh and
// upright battens only from the warning track to avoid distant moiré.
varying vec2 panel;
void vertex() {
	panel = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xy;
}

void fragment() {
	float distance_fade = 1.0 - smoothstep(0.006, 0.06, length(fwidth(panel)));
	float weave = sin(panel.x * 130.0) * sin(panel.y * 96.0);
	float rail = 1.0 - smoothstep(0.01, 0.056, abs(fract(panel.x / 1.8) - 0.5));
	float lip = smoothstep(8.1, 11.0, panel.y);
	ALBEDO = vec3(0.075, 0.055, 0.14) + vec3(0.097, 0.044, 0.08) * lip
		+ (weave * 0.016 - rail * 0.026) * distance_fade;
}
