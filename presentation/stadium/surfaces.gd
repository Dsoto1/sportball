class_name StadiumSurfaces
## The park's material kit: tileable CC0 surfaces (ambientCG) stored as
## grayscale detail + normal maps and tinted by the park's palette, so every
## park stays in its own colors. Mapped in world space (triplanar), because
## the stadium's geometry is built in code without UVs. A designer picks a
## surface per layer (facade, structure, ground) by name.

## name: [ambientCG set, meters per tile, roughness, metallic]
const KINDS := {
	&"brick": ["Bricks085", 2.4, 0.9, 0.0],
	&"stone": ["Bricks084", 3.0, 0.9, 0.0],
	&"concrete": ["Concrete034", 4.0, 0.85, 0.0],
	&"steel": ["MetalPlates013", 3.0, 0.5, 0.55],
	&"wood": ["Planks037A", 2.5, 0.8, 0.0],
	&"rock": ["Rock051", 14.0, 0.95, 0.0],
	&"snow": ["Snow004", 8.0, 0.7, 0.0],
	&"marble": ["Marble012", 3.0, 0.35, 0.0],
	&"sand": ["Ground054", 6.0, 0.95, 0.0],
}

static var _cache := {}


static func kinds() -> Array:
	return KINDS.keys()


## Only load a park's chosen maps on demand. Browser exports omit
## these textures and only carry the two field color maps.
static func spec(kind: StringName) -> Array:
	var info: Array = KINDS[kind]
	var prefix := "res://assets/third_party/ambientcg/%s/%s_512_" % [info[0], info[0]]
	var detail: Texture2D
	var normal: Texture2D
	if not WebProfile.enabled():
		detail = load(prefix + "Detail.jpg")
		normal = load(prefix + "NormalGL.jpg")
	return [detail, normal, info[1], info[2], info[3]]


## A material of this surface tinted to `color` (plain color for an unknown
## or empty name). `vertex_color` multiplies in mesh vertex colors (the bowl).
static func material(kind: StringName, color: Color, vertex_color: bool = false, scale: float = 1.0) -> StandardMaterial3D:
	if WebProfile.enabled() or not KINDS.has(kind):
		var plain := GrayboxField._mat(color)
		plain.vertex_color_use_as_albedo = vertex_color
		return plain
	var key := "%s|%s|%s|%s" % [kind, color.to_html(), vertex_color, scale]
	if _cache.has(key):
		return _cache[key]
	var maps := spec(kind)
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.albedo_texture = maps[0]
	m.normal_enabled = true
	m.normal_texture = maps[1]
	m.normal_scale = 0.8
	m.roughness = maps[3]
	m.metallic = maps[4]
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / (float(maps[2]) * scale)
	m.vertex_color_use_as_albedo = vertex_color
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_cache[key] = m
	return m
