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
	float rim = pow(max(0.0, 1.0 - abs(dot(NORMAL, VIEW))), 2.4);
	vec3 bounce = mix(vec3(0.26, 0.63, 1.0), vec3(1.0, 0.47, 0.16), smoothstep(-0.52, 0.47, NORMAL.x));
	EMISSION = bounce * rim * mix(0.87, 0.15, inset);
	if (bare && textured_skin) {
		EMISSION += col * vec3(0.16, 0.064, 0.05);
		rough = 0.56;
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	if (textured_skin) {
		// Full anatomy on bare skin; cloth only keeps a hint of it.
		NORMAL_MAP = texture(skin_normal, UV).rgb;
		NORMAL_MAP_DEPTH = bare ? 1.0 - neck : 0.25;
	} else {
		// The browser robot has a steel finish instead of a skin map.
		NORMAL_MAP = vec3(0.5, 0.5, 1.0);
		if (bare) {
			METALLIC = 0.42;
			ROUGHNESS = 0.32;
		}
	}
}
