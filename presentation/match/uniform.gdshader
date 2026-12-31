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
// The base character's own skin texture (face, lips, knuckles), tinted
// from its typical color to the player's tone; its normal map for skin.
uniform sampler2D skin_tex : source_color, filter_linear_mipmap, hint_default_white;
uniform sampler2D skin_normal : hint_normal, filter_linear_mipmap;
uniform vec3 skin_ref = vec3(0.66, 0.46, 0.32);
uniform bool textured_skin = false;

uniform float physique = 0.0;
uniform vec4 brow : source_color = vec4(0.12, 0.06, 0.04, 1.0);
uniform vec4 iris : source_color = vec4(0.3, 0.17, 0.08, 1.0);
uniform vec2 expression = vec2(0.0);
uniform bool eye_black;
varying float v_region;
varying vec3 face;

void vertex() {
	v_region = UV2.x;
	VERTEX += NORMAL * (physique * COLOR.a);
	// Millimetres relative to the bridge of the nose, before skinning.
	face = vec3((COLOR.r - 0.5) * 200.0, COLOR.g * 250.0 - 128.0, COLOR.b * 125.0);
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
	else if (r == 4) { col = socks.rgb; }
	else if (r == 5) { col = cleats.rgb; rough = 0.35; }
	vec3 skin_col = skin.rgb;
	if (textured_skin) {
		skin_col = clamp(texture(skin_tex, UV).rgb * (skin.rgb / skin_ref), 0.0, 1.0);
	}
	bool bare = r == 6 || (r == 7 && !gloved);
	if (r == 6) { col = skin_col; rough = 0.78; }
	else if (r == 7) { col = gloved ? trim.rgb : skin_col; rough = gloved ? 0.5 : 0.78; }
	float rim = pow(max(0.0, 1.0 - abs(dot(NORMAL, VIEW))), 2.4);
	float aa = max(0.48, length(fwidth(face.xy)) * 0.46);
	float closeup = 1.0 - smoothstep(3.0, 11.0, aa);
	vec3 ink = vec3(0.009, 0.011, 0.024);
	float x = abs(face.x);
	if (bare && textured_skin && face.z > 39.0 && face.y > -105.0) {
		// Warm the cheeks, shade beneath the brim and sweep the paint
		// up and out toward the temples.
		float cheek = length((vec2(x, face.y) - vec2(42.0, -25.0)) / vec2(33.0, 22.0));
		col *= mix(vec3(1.13, 0.86, 0.82), vec3(1.0), smoothstep(0.0, 1.0, cheek));
		col *= 1.0 - smoothstep(-16.0, 23.0, face.y) * 0.42;
		if (eye_black) {
			vec2 stripe = vec2(x - 40.0, face.y + 18.0 - (x - 40.0) * 0.16);
			stripe.x -= clamp(stripe.x, -13.0, 13.0);
			float paint = 1.0 - smoothstep(4.7 - aa, 5.1 + aa, length(stripe));
			col = mix(col, ink, paint * 0.94 * closeup);
		}
		// Smile rises at the corners. Exertion holds a flatter, tight jaw.
		float smile = max(expression.y, 0.0);
		float effort = max(-expression.y, 0.0);
		float span = 22.0 + 5.0 * smile;
		float arch = min(x / span, 1.0);
		float line = face.y + 74.0 - (smile * 8.0 - effort * 2.4) * arch * arch;
		float opening = (1.15 + 5.2 * smile + 2.6 * effort) * (1.0 - arch * arch);
		float mouth = max(abs(line) - opening, x - span);
		float teeth = smoothstep(0.3, 0.95, abs(expression.y)) * smoothstep(-aa, aa, line + opening * 0.5);
		vec3 inside = mix(ink, vec3(0.92, 0.86, 0.76), teeth * (1.0 - smoothstep(-2.0, 0.0, mouth)));
		col = mix(col, inside, (1.0 - smoothstep(-aa, aa, mouth)) * closeup);
	}
	if (r == 8) {
		vec2 eye = vec2(x - 33.0, face.y - 0.7);
		float radius = length(eye);
		vec3 lens = mix(iris.rgb * (1.1 - 0.075 * eye.y), ink, smoothstep(5.9, 7.2, radius));
		lens = mix(ink, lens, smoothstep(3.0, 4.0, radius));
		col = mix(lens, vec3(0.81, 0.78, 0.70), smoothstep(7.3 - aa, 7.3 + aa, radius));
		float sparkle = length(eye - vec2(-sign(face.x) * 2.0, 2.5));
		col = mix(col, vec3(1.0), 1.0 - smoothstep(1.2 - aa, 1.8 + aa, sparkle));
		float lid = eye.y - expression.x * (0.24 * eye.x - 4.3);
		col = mix(col, brow.rgb, smoothstep(6.2 - aa, 6.2 + aa, lid));
		rough = 0.43;
	} else if (r == 9) {
		col = brow.rgb;
	}
	vec3 bounce = mix(vec3(0.26, 0.63, 1.0), vec3(1.0, 0.47, 0.16), smoothstep(-0.52, 0.47, NORMAL.x));
	EMISSION = bounce * rim * 0.87;
	if (r >= 8) { EMISSION = col * (r == 8 ? 0.22 : 0.04); }
	if (bare && textured_skin) {
		EMISSION += col * vec3(0.16, 0.064, 0.05);
		rough = 0.56;
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	if (r >= 8) {
		NORMAL_MAP = vec3(0.5, 0.5, 1.0);
		SPECULAR = 0.15;
	} else if (textured_skin) {
		// Full anatomy on bare skin; cloth only keeps a hint of it.
		NORMAL_MAP = texture(skin_normal, UV).rgb;
		NORMAL_MAP_DEPTH = bare ? 1.0 : 0.25;
	} else {
		// The browser robot has a steel finish instead of a skin map.
		NORMAL_MAP = vec3(0.5, 0.5, 1.0);
		if (bare) {
			METALLIC = 0.42;
			ROUGHNESS = 0.32;
		}
	}
}
