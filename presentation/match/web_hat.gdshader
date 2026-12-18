shader_type spatial;
// Paint the trim on the shell itself. No overlapping decal geometry.
uniform vec4 team : source_color;
uniform vec4 trim : source_color;
uniform bool helmet;
varying vec3 p;

void vertex() {
	p = VERTEX;
}

void fragment() {
	float rim = helmet ? -0.114 : -0.098;
	vec3 ink = vec3(0.013, 0.018, 0.04);
	vec3 accent = mix(trim.rgb, vec3(1.0), 0.24);
	vec3 col = team.rgb;
	float edge = max(fwidth(p.y), 0.001);
	if (p.z > 0.095 && p.y < rim + 0.012) {
		// Underside of the bill cuts glare.
		col = mix(ink, trim.rgb, smoothstep(rim - 0.006, rim, p.y));
	} else if (helmet && p.y < rim) {
		float vent = length(p.zy - vec2(0.004, -0.146));
		col = mix(ink, team.rgb, smoothstep(0.011 - edge, 0.014 + edge, vent));
	} else {
		col = mix(ink, team.rgb, smoothstep(rim, rim + 0.01, p.y));
		// Team piping around the crown and a diamond on the forehead.
		float band = abs(p.y - rim - 0.013);
		col = mix(col, accent, 1.0 - smoothstep(0.001, 0.003 + edge, band));
		if (p.z > 0.065) {
			float crest = abs(p.x) + abs(p.y + 0.060);
			float aa = max(edge, 0.0015);
			col = mix(col, accent, 1.0 - smoothstep(0.004, 0.006 + aa, abs(crest - 0.022)));
			col = mix(col, trim.rgb, 1.0 - smoothstep(0.008, 0.012, crest));
		}
	}
	ALBEDO = col;
	ROUGHNESS = helmet ? 0.34 : 0.78;
	SPECULAR = helmet ? 0.55 : 0.22;
}
