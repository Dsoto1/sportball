shader_type spatial;
render_mode cull_disabled;

uniform vec4 team : source_color;
uniform vec4 trim : source_color;
uniform bool helmet;
uniform int club = -1;
uniform sampler2D marks : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D digits : filter_linear_mipmap, repeat_disable;
uniform int jersey_number = -1;
varying vec3 p;

void vertex() {
	p = VERTEX;
}

float stroke(float distance_to_line, float width, float aa) {
	return 1.0 - smoothstep(width - aa, width + aa, abs(distance_to_line));
}

void fragment() {
	vec3 ink = vec3(0.009, 0.014, 0.034);
	vec3 accent = mix(trim.rgb, vec3(1.0), 0.18);
	vec3 col = team.rgb;
	float pixel = max(0.00045, length(fwidth(p)) * 0.45);
	float detail = 1.0 - smoothstep(0.002, 0.009, pixel);
	float print_mask = 0.0;
	float shine = helmet ? 1.0 : 0.0;
	if (UV.y < 0.5) {
		// Bound edge, contrast top and matte anti-glare lining.
		col = mix(team.rgb, trim.rgb, helmet ? 0.36 : 0.89);
		col = mix(col, ink, 0.38 * stroke(UV.x - 0.93, 0.012, pixel * 10.0) * detail);
		if (UV.y < -0.5) {
			col = UV.y > -1.5 ? accent : ink;
			shine = 0.0;
		}
	} else {
		float lip = UV.x;
		col = mix(ink, col, smoothstep(0.002, 0.008, lip));
		col = mix(col, accent, stroke(lip - 0.012, 0.002, pixel) * detail);
		if (helmet) {
			// Swept temple stripe, ear port and a pair of recessed rear slots.
			if (abs(p.x) > 0.063) {
				float stripe = p.y + 0.091 + p.z * 0.32;
				float sweep = smoothstep(0.062, 0.087, abs(p.x));
				col = mix(col, team.rgb * 0.44, (1.0 - smoothstep(-0.004, 0.0, stripe)) * sweep);
				col = mix(col, trim.rgb, stroke(stripe, 0.004, pixel) * sweep);
				col = mix(col, accent, stroke(stripe - 0.009, 0.001, pixel) * sweep * detail);
				float ear = length(p.zy - vec2(-0.006, -0.168));
				col = mix(col, accent, stroke(ear - 0.018, 0.002, pixel) * detail);
				shine *= smoothstep(0.012, 0.018, ear);
				col = mix(ink, col, smoothstep(0.012 - pixel, 0.013 + pixel, ear));
			}
			if (p.z < -0.083) {
				vec2 slot = vec2(abs(p.x) - 0.046, p.y + 0.098);
				slot.x -= slot.y * 0.32;
				slot.y -= clamp(slot.y, -0.016, 0.016);
				col = mix(ink, col, smoothstep(0.004 - pixel, 0.006 + pixel, length(slot)));
			}
		} else {
			// Six panels share a top button. Work in radial coordinates
			// so the seams converge over the curved top of the crown.
			vec2 q = vec2(p.x, (p.z + 0.004) * 0.835);
			float seam = min(abs(q.x), abs(abs(q.x) * 0.5 - abs(q.y) * 0.866));
			float hole = length(vec2(seam - 0.041, p.y + 0.026));
			col *= 1.0 - 0.4 * stroke(seam, 0.0014, pixel) * detail;
			col = mix(col, accent, stroke(seam - 0.003, 0.0006, pixel) * detail * 0.47);
			col = mix(col, accent, stroke(hole - 0.004, 0.001, pixel) * detail);
			col = mix(ink, col, smoothstep(0.002 - pixel, 0.003 + pixel, hole));
			if (p.y > -0.002 && length(q) < 0.013) { col = trim.rgb; }
		}
		// Project once in local space. Fade subpixel logos before sampling
		// starts bleeding between neighbouring cells in the mip chain.
		vec2 badge = vec2(p.x, -p.y - 0.054) / vec2(0.082, 0.078) + 0.5;
		if (club >= 0 && p.z > 0.072 && all(greaterThan(badge, vec2(0.0))) && all(lessThan(badge, vec2(1.0)))) {
			vec2 cell = vec2(float(club % 6), float(club / 6));
			vec4 mark = texture(marks, (cell + badge) / vec2(6.0, 3.0));
			print_mask = mark.a * (1.0 - smoothstep(0.007, 0.019, pixel));
			col = mix(col, mark.rgb, print_mask);
		}
		if (p.z < -0.085 && jersey_number >= 0 && jersey_number <= 99) {
			vec2 panel = vec2(-p.x, -p.y - (helmet ? 0.074 : 0.054)) / vec2(0.029, 0.046);
			bool pair = jersey_number >= 10;
			bool left = pair && panel.x < 0.0;
			int digit = left ? jersey_number / 10 : jersey_number % 10;
			if (pair) { panel.x += left ? 0.5 : -0.5; }
			if (max(abs(panel.x), abs(panel.y)) < 0.5) {
				vec2 cell = vec2(float(digit % 8), float(digit / 8));
				vec4 number = texture(digits, (cell + panel + 0.5) / vec2(8.0, 2.0));
				print_mask = number.a * detail;
				col = mix(col, mix(ink, vec3(1.0, 0.96, 0.85), number.r), print_mask);
			}
		}
	}
	shine *= 1.0 - print_mask * 0.88;
	float fresnel = pow(max(0.0, 1.0 - abs(dot(NORMAL, VIEW))), 2.3);
	vec3 r = reflect(-VIEW, NORMAL);
	float bank = 1.0 - smoothstep(0.025, 0.16, abs(r.y - 0.36));
	float bulbs = pow(max(0.0, cos(r.x * 36.0)), 5.0);
	float horizon = 1.0 - smoothstep(0.0, 0.06, abs(r.y - 0.1));
	vec3 rim = mix(vec3(0.28, 0.64, 1.0), vec3(1.0, 0.55, 0.19), smoothstep(-0.5, 0.5, NORMAL.x));
	EMISSION = rim * fresnel * (0.46 + 0.4 * shine) + col * print_mask * 0.24;
	EMISSION += vec3(1.0, 0.87, 0.79) * shine * (bank * (0.11 + 0.61 * bulbs * detail) + 0.17 * horizon);
	ALBEDO = FRONT_FACING ? col * mix(1.0, 0.55 + 0.44 * smoothstep(-0.3, 0.4, r.y), shine) : ink;
	ROUGHNESS = mix(0.81, 0.24, shine);
	SPECULAR = FRONT_FACING ? mix(0.18, 0.5, shine) : 0.0;
}
