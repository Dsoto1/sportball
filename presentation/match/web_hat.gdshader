shader_type spatial;
render_mode cull_disabled;
// Paint the trim on the shell itself. No overlapping decal geometry.
uniform vec4 team : source_color;
uniform vec4 trim : source_color;
uniform bool helmet;
varying vec3 p;

void vertex() {
	p = VERTEX;
}

void fragment() {
	float rim = helmet ? -0.103 : -0.098;
	vec3 ink = vec3(0.013, 0.018, 0.04);
	vec3 accent = mix(trim.rgb, vec3(1.0), 0.24);
	vec3 col = team.rgb;
	float edge = max(fwidth(p.y), 0.001);
	if (helmet ? UV.y < 0.5 : (p.z > 0.095 && p.y < rim + 0.012)) {
		// Underside of the bill cuts glare.
		col = mix(ink, trim.rgb, smoothstep(rim - 0.006, rim, p.y));
	} else {
		float lip = helmet ? UV.x : p.y - rim;
		col = mix(ink, team.rgb, smoothstep(0.002, 0.009, lip));
		float band = abs(lip - 0.013);
		col = mix(col, accent, 1.0 - smoothstep(0.001, 0.003 + edge, band));
		if (helmet && abs(p.x) > 0.085) {
			float vent = length(p.zy - vec2(-0.013, -0.164));
			col = mix(ink, col, smoothstep(0.011 - edge, 0.014 + edge, vent));
		}
		if (helmet && p.z < -0.092) {
			// Paired recessed vents above the rear binding.
			vec2 slot = vec2(abs(p.x) - 0.042, p.y + 0.105);
			slot.x -= slot.y * 0.25;
			slot.y -= clamp(slot.y, -0.012, 0.012);
			col = mix(ink, col, smoothstep(0.003, 0.005 + edge, length(slot)));
		}
		if (p.z > 0.065) {
			float crest = abs(p.x) + abs(p.y + 0.060);
			float aa = max(edge, 0.0015);
			col = mix(col, accent, 1.0 - smoothstep(0.004, 0.006 + aa, abs(crest - 0.022)));
			col = mix(col, trim.rgb, 1.0 - smoothstep(0.008, 0.012, crest));
		}
	}
	ALBEDO = FRONT_FACING ? col : ink;
	ROUGHNESS = helmet ? 0.34 : 0.78;
	SPECULAR = FRONT_FACING ? (helmet ? 0.55 : 0.22) : 0.0;
}
