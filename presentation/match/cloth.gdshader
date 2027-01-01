shader_type spatial;
render_mode cull_disabled;
// The uniform as cloth over the mannequin (UniformLook.shell_for). UV is
// the rest-pose position across the body (x, z: +Z the front), UV2 the
// region (jersey, sleeve trim, belt, pants) and rest height. On top of the
// team colors: a woven fabric grain, folds where kits gather (the waist,
// behind the knee, the blousing over the socks, the inside of the elbow),
// the button placket down the jersey's front, and piping down the pants'
// sides. Inside a sleeve or a pant leg it is in shadow.

uniform vec4 jersey : source_color = vec4(0.2, 0.3, 0.7, 1.0);
uniform vec4 trim : source_color = vec4(1.0, 0.8, 0.2, 1.0);
uniform vec4 pants : source_color = vec4(0.93, 0.93, 0.9, 1.0);

uniform sampler2D digits : filter_linear_mipmap, repeat_disable;
uniform int jersey_number = -1;

uniform float physique = 0.0;
uniform sampler2D marks : source_color, filter_linear_mipmap, repeat_disable;
uniform int club = -1;
varying vec3 v_rest;
varying float v_region;

void vertex() {
	VERTEX += NORMAL * (physique * COLOR.a);
	v_rest = vec3(UV.x, UV2.y, UV.y);
	v_region = UV2.x;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	int r = int(round(v_region));
	vec3 p = v_rest;
	// The region blends across a triangle, and one spanning the jersey and
	// the pants passed through the trim and belt colors on the way (a
	// jagged gold and brown band at the waist). Off the sleeves, the torso
	// and legs go by rest height instead: jersey, belt band, pants.
	if (r != 1 || abs(p.x) < 0.3) {
		// The belt sits at the waist above the seat, slim: lower, a crouch
		// stretched it over the whole seat.
		r = p.y >= 1.025 ? 0 : (p.y >= 0.99 ? 2 : 3);
		if (r == 0 && abs(p.x) > 0.3) { r = int(round(v_region)) == 1 ? 1 : 0; }
	}
	vec3 col = jersey.rgb;
	float rough = 0.82;
	if (r == 1) { col = trim.rgb; }
	else if (r == 2) { col = trim.rgb * 0.55; rough = 0.4; }
	else if (r == 3) { col = pants.rgb; rough = 0.88; }
	// Folds: soft bands across the body, strongest where the kit gathers.
	float gather = 0.0;
	float along = p.y;
	if (r == 0) {
		gather = smoothstep(1.16, 1.02, p.y);
	} else if (r == 3) {
		gather = max(smoothstep(0.62, 0.5, p.y) * smoothstep(0.38, 0.45, p.y) * (p.z < 0.0 ? 1.0 : 0.45), smoothstep(0.86, 0.95, p.y) * 0.4);
	}
	float wobble = noise(vec2(p.x * 9.0 + p.z * 7.0, p.y * 3.0)) * 0.6;
	float fold = sin((along + wobble * 0.02) * 120.0 + p.x * 14.0) * 0.5 + 0.5;
	float closeup = 1.0 - smoothstep(0.004, 0.013, length(fwidth(p)));
	col *= 1.0 - gather * 0.29 * fold * closeup;
	// Broader creases gather diagonally off the hip and inside the knee.
	float bend = sin(p.y * 76.0 + p.x * 33.0 + wobble * 6.0);
	col *= 1.0 + 0.13 * bend * gather * closeup;
	if (r == 0 && abs(p.x) < 0.19) {
		float tuck = 1.0 - smoothstep(1.02, 1.16, p.y);
		col *= 1.0 - tuck * 0.33;
		float seam = abs(abs(p.x) - 0.161 + tuck * 0.035);
		col = mix(col, trim.rgb, (1.0 - smoothstep(0.0, 0.004, seam)) * closeup);
	}
	// The button placket and buttons down the jersey's front.
	if (r == 0 && p.z > 0.05 && p.y > 1.0 && p.y < 1.43) {
		float edge = abs(p.x);
		if (edge < 0.016 && edge > 0.009) { col = mix(col, trim.rgb, 0.85); }
		float button = length(vec2(p.x, mod(p.y - 1.02, 0.075) - 0.0375));
		if (button < 0.006) { col = vec3(0.92, 0.91, 0.88); rough = 0.3; }
	}
	// Piping down the outside of each pant leg.
	if (r == 3 && abs(p.z) < 0.012 && abs(p.x) > 0.06) { col = trim.rgb; }
	// Print on the skinned back panel. Body +X is left as seen from behind.
	vec2 panel = vec2(-p.x / 0.146, (1.315 - p.y) / 0.228);
	if (jersey_number >= 0 && jersey_number <= 99 && r == 0 && p.z < -0.035) {
		bool pair = jersey_number >= 10;
		int digit = pair && panel.x < 0.0 ? jersey_number / 10 : jersey_number % 10;
		vec2 cell = vec2(float(digit % 8), float(digit / 8));
		vec2 local = vec2(pair ? abs(panel.x) - 0.5 : panel.x, panel.y);
		if (pair && panel.x < 0.0) { local.x = -local.x; }
		if (abs(local.x) < 0.5 && abs(local.y) < 0.5) {
			vec4 ink = texture(digits, (cell + local + 0.5) / vec2(8.0, 2.0));
			vec3 face = mix(trim.rgb, vec3(1.0), 0.60);
			col = mix(col, mix(jersey.rgb * 0.22, face, ink.r), ink.a);
		}
	}
	// Contrasting sleeve bands and a narrow shoulder seam. Fade threads
	// smaller than a pixel so distant players do not sparkle in motion.
	float footprint = max(length(fwidth(p)), 0.0001);
	if (r == 0 && abs(p.x) > 0.19) {
		float seam = abs(abs(p.x) - 0.245);
		// Two racing stripes cut across the sleeve, a dark cuff below.
		float band = abs(abs(p.x) - 0.277);
		col = mix(col, trim.rgb, 1.0 - smoothstep(0.010, 0.013 + footprint, band));
		float coverage = 1.0 - smoothstep(0.003, 0.006 + footprint, seam);
		col = mix(col, mix(trim.rgb, vec3(1.0), 0.38), coverage * min(1.0, 0.012 / footprint));
	}
	// Ribbed neckline follows the V around to the back.
	if (r == 0 && abs(p.x) < 0.16) {
		float front = 1.464 + 0.69 * abs(p.x);
		float back = 1.498 + 0.38 * abs(p.x);
		float neck = p.y - mix(back, front, smoothstep(-0.075, 0.0, p.z));
		float band = smoothstep(-0.003 - footprint, 0.002, neck);
		col = mix(col, mix(trim.rgb, jersey.rgb * 0.27, smoothstep(0.007, 0.010 + footprint, neck)), band);
	}
	// Same front patch as the hat, including the generic kit fallback.
	if (r == 0 && p.z > 0.04 && abs(p.x) < 0.19) {
		vec2 patch_pos = p.xy - vec2(0.095, 1.354);
		float diamond = abs(patch_pos.x) + abs(patch_pos.y);
		float border = 1.0 - smoothstep(0.049, 0.052 + footprint, diamond);
		vec3 ivory = vec3(1.0, 0.94, 0.76);
		vec3 badge = mix(trim.rgb, ivory, smoothstep(0.035, 0.039 + footprint, diamond));
		badge = mix(ivory, badge, smoothstep(0.014, 0.018 + footprint, diamond));
		float wing = abs(p.y - 1.214 - abs(p.x) * 0.32);
		float stripe = 1.0 - smoothstep(0.009, 0.012 + footprint, wing);
		if (abs(p.x) > 0.016) { col = mix(col, trim.rgb, stripe); }
		if (club < 0) {
			col = mix(col, badge, border);
		} else {
			vec2 uv = vec2(patch_pos.x, -patch_pos.y) / 0.117 + 0.5;
			if (all(greaterThan(uv, vec2(0.0))) && all(lessThan(uv, vec2(1.0)))) {
				vec2 cell = vec2(float(club % 6), float(club / 6));
				vec4 logo = texture(marks, (cell + uv) / vec2(6.0, 3.0));
				col = mix(col, logo.rgb, logo.a * (1.0 - smoothstep(0.021, 0.055, footprint)));
			}
		}
	}
	// A fine woven grain.
	float grain = noise(vec2(p.x + p.z, p.y) * 900.0) - 0.5;
	col *= 1.0 + grain * 0.06 * (1.0 - smoothstep(0.0005, 0.002, footprint));
	// Seen from behind: inside a sleeve or pant leg, a little shaded; and
	// where a deep bend (the seat in a crouch, behind the knee) folds the
	// cloth over, the fold must still read as the same cloth (darker read
	// as a brown patch on the pants).
	if (!FRONT_FACING) {
		col *= 0.8;
	}
	// Stadium edge light separates the silhouette from the stands.
	float edge_light = 1.0 - abs(dot(NORMAL, VIEW));
	// The inset at the neck is under the jaw, away from the outer rim.
	float collar = (1.0 - smoothstep(0.085, 0.14, abs(p.x))) * smoothstep(1.45, 1.53, p.y);
	edge_light *= 1.0 - 0.84 * collar;
	EMISSION = mix(vec3(0.28, 0.68, 1.0), vec3(1.0, 0.54, 0.18), smoothstep(-0.45, 0.45, NORMAL.x)) * pow(edge_light, 2.5) * 1.25;
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.38;
	ROUGHNESS -= closeup * gather * fold * 0.18;
}
