shader_type spatial;
// Local coordinates follow the moving head. All fine details live on
// the skin itself, including the lids, lips and the fade at the hairline.
uniform vec4 skin : source_color;
uniform vec4 hair : source_color;
uniform vec4 iris : source_color;
uniform vec4 trim : source_color;
uniform vec2 expression;
uniform vec3 character;
uniform vec3 proportions; // spacing, eye height, lower face length
uniform float phase;
uniform int beard;
uniform int mark;
uniform int cut;
uniform bool distant;
uniform bool focused;
varying vec3 p;

void vertex() {
	p = VERTEX * 1000.0;
}

float fill(float d, float aa) {
	return 1.0 - smoothstep(-aa, aa, d);
}

float dot_at(vec2 pos, float radius, float aa) {
	return fill(length(pos) - radius, aa);
}

vec3 eyes(vec3 col, vec2 pos, float aa) {
	vec3 ink = vec3(0.016, 0.012, 0.028);
	float blink = focused ? 0.0 : 1.0 - smoothstep(0.018, 0.099, abs(mod(TIME + phase * 4.4, 4.4) - 2.2));
	float focus = expression.x;
	float smile = max(0.0, expression.y);
	vec2 q = vec2(abs(pos.x) - proportions.x, pos.y);
	q.y /= proportions.y * character.y;
	float u = q.x / 20.0;
	float curve = sqrt(max(0.0, 1.0 - u*u));
	float top = (10.4 - 5.1 * focus) * curve + u * (2.3 + 4.8 * focus + 1.8 * character.z);
	float low = -10.4 * curve + 3.4 * smile + 1.5 * focus;
	top = mix(top, low + 0.3, blink);
	float d = max(abs(q.x) - 20.0, max(q.y - top, low - q.y));
	float crease = abs(q.y - top - 4.9) - 0.68;
	col *= 1.0 - 0.21 * fill(crease, aa) * fill(abs(q.x) - 15.0, aa);
	vec3 white = mix(vec3(0.97,0.94,0.87), vec3(0.49,0.51,0.61), smoothstep(-6.0, 0.0, q.y - top));
	vec2 gaze = vec2(1.5 + sign(pos.x) * (0.75 + 2.6 * character.z), 0.25 - focus);
	vec2 lens = q + vec2(gaze.x, -gaze.y);
	lens.y *= proportions.y * character.y * 0.91;
	float r = length(lens);
	vec3 color = mix(iris.rgb * 1.45 + vec3(0.08,0.039,0.012), iris.rgb * 0.46, smoothstep(-6.0, 4.0, lens.y));
	color = mix(color, ink, fill(r - 5.9, aa));
	color = mix(color, ink, smoothstep(8.9-aa, 9.5+aa, r));
	white = mix(white, color, fill(r - 10.8, aa));
	lens.x *= sign(pos.x);
	float glint = dot_at(lens - vec2(-3.0, 3.4), 2.45, aa);
	glint += 0.82 * dot_at(lens - vec2(3.9, -3.0), 1.1, aa);
	white = mix(white, vec3(1.0), glint);
	col = mix(col, ink, fill(d - 1.1, aa));
	col = mix(col, white, fill(d, aa));
	float lid = max(abs(q.x) - 20.6, abs(q.y - top - 0.5) - 1.7 - 0.68 * u);
	return mix(col, ink, fill(lid, aa));
}

vec3 lips(vec3 col, vec2 q, float aa) {
	float happy = max(expression.y, 0.0) + (1.0-expression.x) * max(0.0,character.z)*0.20;
	float strain = max(-expression.y, 0.0);
	float width = 24.0 + 6.0 * happy + 2.0 * character.z;
	float u = clamp(q.x / width, -1.0, 1.0);
	float arc = 1.0 - u*u;
	float y = q.y + 68.0 + (2.6 + 6.0 * happy - strain * 6.0) * arc - u * character.z * 3.2;
	float openness = 1.7 + happy * 10.2 + strain * 4.5;
	float d = max(abs(q.x) - width, abs(y) - openness * arc - 0.25);
	vec3 lip = mix(col, vec3(0.52, 0.13, 0.085), 0.31);
	col = mix(col, lip, fill(d - 2.7 * arc, aa));
	float lower = abs(y + openness * arc + 4.1);
	col += vec3(0.11,0.051,0.036) * fill(lower - 0.8, aa) * arc;
	vec3 inside = vec3(0.098, 0.016, 0.026);
	inside = mix(inside, vec3(0.73,0.14,0.18), fill(y + 5.0, aa) * happy);
	float bite = max(d + 1.6, -y - 0.7 - 2.9 * strain);
	inside = mix(inside, vec3(1.0, 0.94, 0.83), fill(bite, aa) * smoothstep(0.26,0.80,abs(expression.y)));
	return mix(col, inside, fill(d, aa));
}

vec3 whiskers(vec3 col, vec2 pos, float aa) {
	float x = abs(pos.x);
	float t = pos.y;
	float edge = t + 79.0 - 0.009 * x*x;
	float jaw = fill(edge, aa + 2.0);
	float fuzz = 0.5 + 0.5 * sin(2.3 * x + floor(t*0.55)*4.8);
	vec3 tone = hair.rgb * (0.82 + 0.28*fuzz) + vec3(0.015);
	if (beard == 1) { return mix(col, tone, 0.43 * fill(edge-5.0, aa+6.0)); }
	float moustache = max(abs(t+57.0+0.011*x*x) - 6.1, x-31.0+0.33*(t+63.0));
	moustache += 2.5 * fill(x-2.0,1.0);
	float coverage = fill(moustache, aa);
	if (beard == 3) { coverage = max(coverage, jaw); }
	if (beard == 4) { coverage = max(coverage, jaw * fill(x-22.0,aa)); }
	if (beard == 5) { coverage = max(coverage, fill(edge - 10.0, aa)); }
	return mix(col, tone, coverage);
}

void fragment() {
	float x = abs(p.x);
	float aa = max(0.51, length(fwidth(p.xy))*0.42);
	float detail = 1.0 - smoothstep(3.5, 11.0, aa);
	vec3 col = skin.rgb;
	vec2 q = vec2(p.x, p.y / proportions.z);
	if (UV.x > 0.5) {
		float ear = length((p.yz + vec2(11.0,4.0)) / vec2(17.0,10.0));
		col *= mix(vec3(0.79,0.42,0.38),vec3(1.0,0.90,0.82),smoothstep(0.46,0.98,ear));
	} else {
		float side = smoothstep(52.0, 75.0, x);
		float fade = cut == 0 ? 1.0 : 0.0;
		float hairline = 27.0 + 0.34*p.y + 9.0*side - 12.0*fade;
		float scalp = max(p.z-hairline, -p.y-58.0+19.0*fade+10.0*side+0.07*abs(p.x));
		scalp = max(scalp, min(61.0-x,p.z+7.0));
		scalp += (1.0-fade) * (2.0*sin(p.x*0.33) + 1.2*cos(p.z*0.41));
		col = mix(col, hair.rgb, fill(scalp, aa + fade * 17.0));
		if (p.z > 25.0) {
			float cheek = length((vec2(x,p.y) - vec2(43.0,-27.0))/vec2(33,20));
			col *= mix(vec3(1.12,0.82,0.78),vec3(1.0),smoothstep(0.0,1.15,cheek));
			col *= 1.0 - 0.35*smoothstep(-14.0,30.0,p.y);
			if (beard > 0) { col = whiskers(col,q,aa); }
			if (!distant && detail > 0.0) {
				vec3 base = col;
				if (abs(p.y) < 24.0 && x > 8.0 && x < 62.0) { col = eyes(col,p.xy,aa); }
				if (q.y < -44.0 && x < 37.0) { col = lips(col,q,aa); }
				// Nose tip, nostrils and shadow below the bridge.
				col *= 1.0 - 0.48 * dot_at((vec2(x,q.y)-vec2(8.0,-43.0))*vec2(0.7,1.4), 2.7, aa);
				col += vec3(0.095,0.075,0.061) * dot_at(vec2(x,q.y+35.5)*vec2(0.65,1.0),3.5,aa);
				if (mark == 1) {
					vec2 stripe = vec2(x-42.0,p.y+23.0-(x-42.0)*0.19);
					stripe.x -= clamp(stripe.x,-13.5,13.5);
					col = mix(col, vec3(0.017,0.019,0.038), fill(length(stripe)-4.6,aa));
				} else if (mark == 2) {
					float mask = fill(cheek-0.77,0.32);
					vec2 grid = mat2(vec2(0.94,0.342),vec2(-0.342,0.94))*p.xy;
					vec2 g = floor(grid/7.0);
					float seed = fract(sin(dot(g, vec2(117.9,23.6))) * 2354.5);
					float spot = length(mod(grid,7.0)-vec2(1.7+fract(seed*19.0)*3.6,1.7+fract(seed*37.0)*3.6));
					col *= 1.0 - mask * fill(spot - seed * 1.85, aa) * 0.56;
				} else if (mark == 3) {
					float patch = max(x-16.0,abs(q.y + 26.0 - p.x * 0.12)-4.6);
					col = mix(col,mix(vec3(0.93,0.81,0.61), vec3(1.0,0.95,0.88),step(x,8.0)),fill(patch,aa));
				} else if (mark == 4 && p.x > 0.0) {
					vec2 slash = vec2(p.x-44.0 + (p.y+24.0)*0.5,p.y+24.0);
					float bars = max(abs(abs(slash.x)-5.0)-2.7, abs(slash.y)-7.5);
					col = mix(col,trim.rgb,fill(bars,aa));
				}
				col = mix(base,col,detail);
			}
		}
	}
	float edge = pow(max(0.0,1.0-abs(dot(NORMAL,VIEW))), 2.6);
	// Keep the underside of the chin in the shadow over the throat.
	edge *= mix(0.18, 1.0, smoothstep(-104.0, -76.0, q.y));
	vec3 rim = mix(vec3(0.25,0.55,0.96),vec3(1.0,0.46,0.16),smoothstep(-0.52,0.42,NORMAL.x));
	EMISSION = col * vec3(0.22,0.17,0.15) + edge * rim * 0.76;
	ALBEDO = col * 0.88;
	SPECULAR = 0.18;
	ROUGHNESS = 0.74;
}
