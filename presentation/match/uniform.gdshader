shader_type spatial;
// A ballplayer's kit on the mannequin. Each vertex carries its body region
// in UV2.x (see UniformLook): jersey, sleeve trim, belt, pants, socks,
// cleats, skin, hands. Colors come from the team and the player.

uniform vec4 jersey : source_color = vec4(0.2, 0.3, 0.7, 1.0);
uniform vec4 trim : source_color = vec4(1.0, 0.8, 0.2, 1.0);
uniform vec4 pants : source_color = vec4(0.93, 0.93, 0.9, 1.0);
uniform vec4 socks : source_color = vec4(0.15, 0.2, 0.5, 1.0);
uniform vec4 cleats : source_color = vec4(0.08, 0.08, 0.09, 1.0);
uniform vec4 skin : source_color = vec4(0.85, 0.65, 0.5, 1.0);
// Batting gloves (trim color) or bare hands (skin).
uniform bool gloved = false;
// The base character's own skin texture (arms and knuckles), tinted
// from its typical color to the player's tone; its normal map for skin.
uniform sampler2D skin_tex : source_color, filter_linear_mipmap, hint_default_white;
uniform sampler2D skin_normal : hint_normal, filter_linear_mipmap;
uniform vec3 skin_ref = vec3(0.66, 0.46, 0.32);
uniform bool textured_skin = false;

uniform int sleeves;
uniform float physique = 0.0;
varying float v_region;
varying float neck;
varying float inset;

void vertex() {
	v_region = UV2.x;
	neck = 1.0 - COLOR.r;
	inset = (1.0 - smoothstep(0.08, 0.15, abs(VERTEX.x))) * smoothstep(1.45, 1.53, VERTEX.y);
	VERTEX += NORMAL * (physique * COLOR.a);
}

// Body and sleeves share one surface. UV.x runs along the arm from
// shoulder to hand, with the sign selecting the side of the uniform.
vec3 arm_finish(vec3 skin_color, float u, float up, float front, float aa) {
	float x = abs(u);
	vec3 white = vec3(0.94,0.95,1.0);
	vec3 ink = mix(vec3(0.012,0.016,0.034), jersey.rgb, 0.19);
	vec3 accent = mix(trim.rgb, white, 0.22);
	if (x < 0.351) {
		// Raglan seam across the deltoid and a rib-knit folded cuff.
		float seam = x - 0.193 + up * 0.032;
		vec3 fabric = mix(jersey.rgb, jersey.rgb * 0.78, smoothstep(-aa, aa, seam));
		fabric *= 1.0 - 0.28 * (1.0 - smoothstep(0.0, 0.007 + aa, abs(seam)));
		float edge = x + up * 0.007;
		fabric = mix(fabric, trim.rgb, 1.0-smoothstep(0.008,0.010+aa,abs(edge-0.283)));
		fabric = mix(fabric, accent, 1.0-smoothstep(0.0025,0.004+aa,abs(edge-0.304)));
		fabric = mix(fabric, ink, smoothstep(0.314-aa,0.318+aa,x));
		fabric = mix(fabric, trim.rgb, 1.0-smoothstep(0.003,0.004+aa,abs(x-0.336)));
		float fold = sin(x*140.0 + front*5.0);
		return fabric * (1.0 + 0.07 * fold * smoothstep(0.24,0.31,x));
	}
	bool covered = sleeves == 3 || (u > 0.0 && sleeves == 1) || (u < 0.0 && sleeves == 2);
	vec3 col = skin_color * mix(vec3(0.95,0.79,0.74), vec3(1.0), smoothstep(0.35, 0.52, x));
	if (covered) {
		col = mix(ink, jersey.rgb, 0.12 + 0.26*smoothstep(0.45,0.64,x));
		float stitch = abs(front - 0.48 + 0.32*sin(x*14.0));
		col = mix(col, accent, 0.38*(1.0-smoothstep(0.02,0.06+aa*16.0,stitch)));
		float chevron = x + 0.018*abs(front);
		float bars = abs(abs(chevron-0.596)-0.011);
		col = mix(col, trim.rgb, 0.92*(1.0-smoothstep(0.003,0.005+aa,bars)));
	}
	// Soft contact shadows cast by the sleeve hem and the wrist strap.
	col *= 0.54 + 0.46*smoothstep(0.35,0.382,x);
	col *= 1.0 - 0.25*(1.0-smoothstep(0.0,0.018,abs(x-0.643)));
	vec3 tape = mix(ink, white, (gloved || covered) ? 0.90 : 0.06);
	tape = mix(tape, trim.rgb, 1.0-smoothstep(0.004,0.006+aa,abs(x-0.654)));
	tape *= 1.0 - 0.28*smoothstep(0.68,0.689,x);
	return mix(col, tape, smoothstep(0.642-aa,0.645+aa,x) * (1.0-smoothstep(0.686-aa,0.690+aa,x)));
}

void fragment() {
	int r = int(round(v_region));
	// A triangle crossing a sleeve or collar can interpolate through
	// several unrelated region indices. Use its skin weight instead.
	if (UV2.y > 0.0 && v_region < 6.0) { r = UV2.y > 0.2 ? 6 : 0; }
	vec3 col = jersey.rgb;
	float rough = 0.75;
	if (r == 1) { col = trim.rgb; }
	else if (r == 2) { col = trim.rgb * 0.55; rough = 0.4; }  // belt
	else if (r == 3) { col = pants.rgb; rough = 0.85; }
	else if (r == 4) {
		// Two knit stripes below the knee, aligned in rest space.
		float line = abs(abs(COLOR.b - 0.292) - 0.017);
		col = mix(socks.rgb, trim.rgb, 1.0 - smoothstep(0.005, 0.010, line));
	}
	else if (r == 5) { col = cleats.rgb; rough = 0.35; }
	vec3 skin_col = skin.rgb;
	if (textured_skin) {
		skin_col = clamp(texture(skin_tex, UV).rgb * (skin.rgb / skin_ref), 0.0, 1.0);
	}
	bool bare = r == 6 || (r == 7 && !gloved);
	if (r == 6) { col = skin_col; rough = 0.78; }
	else if (r == 7) {
		// White leather fingertips, team palms and a dark wrist closure.
		float hand_x = COLOR.b;
		float palm = smoothstep(0.715, 0.74, hand_x);
		vec3 leather = mix(jersey.rgb * 0.20, mix(jersey.rgb, trim.rgb, 0.32), palm);
		leather = mix(leather, vec3(0.92,0.94,1.0), smoothstep(0.803,0.82,hand_x));
		col = gloved ? leather : mix(skin.rgb, skin_col, 0.31);
		rough = gloved ? 0.58 : 0.78;
	}
	if (neck > 0.5) {
		// UV.y counts the rings from the shirt up. The rolled edge and
		// the shadow under the chin follow the skinning during head turns.
		float row = UV.y;
		vec3 knit = mix(jersey.rgb * 0.32, vec3(0.018, 0.022, 0.048), 0.60);
		float piping = smoothstep(1.05, 1.25, row) * (1.0 - smoothstep(1.50, 1.70, row));
		knit = mix(knit, trim.rgb, piping * 0.86);
		knit *= 1.0 - 0.50 * smoothstep(3.0, 4.0, row);
		float shade = smoothstep(5.2, 7.7, row + 0.74 * UV.x);
		vec3 throat = skin.rgb * mix(vec3(0.91,0.80,0.76), vec3(0.43,0.32,0.32), shade);
		col = mix(knit, throat, smoothstep(4.0, 4.6, row));
	}
	bool arm = COLOR.g < 0.5;
	float aa = clamp(fwidth(UV.x) * 0.58, 0.0008, 0.012);
	if (arm) {
		col = arm_finish(skin.rgb, UV.x, COLOR.b * 2.0 - 1.0, UV.y, aa);
		rough = 0.77;
	}
	float rim = pow(max(0.0, 1.0 - abs(dot(NORMAL, VIEW))), 2.4);
	vec3 bounce = mix(vec3(0.26, 0.63, 1.0), vec3(1.0, 0.47, 0.16), smoothstep(-0.52, 0.47, NORMAL.x));
	EMISSION = bounce * rim * mix(arm ? 0.58 : 0.87, 0.15, inset);
	if (bare && textured_skin && !arm) {
		EMISSION += col * vec3(0.16, 0.064, 0.05);
		rough = 0.64;
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	if (textured_skin) {
		// Full anatomy on bare skin; cloth only keeps a hint of it.
		NORMAL_MAP = texture(skin_normal, UV).rgb;
		NORMAL_MAP_DEPTH = arm ? 0.0 : (bare ? 0.55 * (1.0 - neck) : 0.25);
	} else {
		// The browser robot has a steel finish instead of a skin map.
		NORMAL_MAP = vec3(0.5, 0.5, 1.0);
		if (bare) {
			METALLIC = 0.42;
			ROUGHNESS = 0.32;
		}
	}
}
