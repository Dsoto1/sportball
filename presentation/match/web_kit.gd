extends RefCounted
## Browser kit in skeleton-space metres. Each part is one shared surface.
## Caps and helmets use the team's tint. Soles, laces and the machine's
## visor are vertex colors, so they need no textures or extra draw calls.

const INK := Color("212634")
const CHALK := Color("e0e4e9")
const STEEL := Color("8196a8")
const VISOR := Color("0b1526")
const EYES := Color("5af5ed")

static var _meshes := {}


static func piece(kind: String) -> MeshInstance3D:
	if not _meshes.has(kind):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		match kind:
			"cap", "batting_helmet":
				_hat(st, kind == "batting_helmet")
			"cleat":
				_shoe(st)
			"face":
				_face(st)
		st.index()
		st.generate_normals()
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.roughness = 0.35 if kind == "face" else 0.72
		st.set_material(mat)
		_meshes[kind] = st.commit()
	var mi := MeshInstance3D.new()
	mi.name = kind
	mi.mesh = _meshes[kind]
	return mi


## Join elliptical sections from bottom to top. Each row holds
## height, half width, half depth and the center along the front axis.
static func _loft(st: SurfaceTool, color: Color, rows: Array, segments: int = 14, x: float = 0.0) -> void:
	st.set_color(color)
	var last := PackedVector3Array()
	for row: Array in rows:
		var ring := PackedVector3Array()
		for i in segments:
			var a := TAU * i / segments
			ring.append(Vector3(x + row[1] * sin(a), row[0], row[3] + row[2] * cos(a)))
		if not last.is_empty():
			for i in segments:
				var j := (i + 1) % segments
				if last[i] != last[j]:
					st.add_vertex(last[i])
					st.add_vertex(ring[i])
					st.add_vertex(last[j])
				if ring[i] != ring[j]:
					st.add_vertex(ring[i])
					st.add_vertex(ring[j])
					st.add_vertex(last[j])
		last = ring


static func _hat(st: SurfaceTool, helmet: bool) -> void:
	var width := 0.108 if helmet else 0.098
	var floor_y := -0.114 if helmet else -0.098
	_loft(st, Color.WHITE, [
		[floor_y, 0, 0, 0], [floor_y, width, 0.121, -0.007], [-0.068, width, 0.119, -0.007],
		[-0.035, width * 0.88, 0.104, -0.008], [-0.012, width * 0.55, 0.074, -0.008],
		[0, 0, 0, -0.008],
	], 18)
	# A curved bill and a dark seam under the crown.
	_loft(st, Color.WHITE, [
		[floor_y - 0.009, 0, 0, 0.137], [floor_y - 0.006, 0.094, 0.064, 0.118],
		[floor_y + 0.002, 0.091, 0.066, 0.114], [floor_y + 0.013, 0, 0, 0.086],
	])
	_loft(st, Color("bdbfc4"), [[floor_y, width + 0.001, 0.122, -0.007],
		[floor_y + 0.005, width + 0.001, 0.122, -0.007]], 18)
	if helmet:
		for side: int in [-1, 1]:
			_loft(st, Color.WHITE, [
				[-0.192, 0, 0, 0.0], [-0.178, 0.012, 0.031, 0.01],
				[-0.11, 0.019, 0.061, 0], [-0.078, 0, 0, 0],
			], 10, side * 0.089)
	else:
		_loft(st, Color.WHITE, [[-0.003, 0.012, 0.012, -0.008], [0.005, 0, 0, -0.008]], 8)


static func _shoe(st: SurfaceTool) -> void:
	_loft(st, CHALK, [[0, 0, 0, 0], [0.009, 0.056, 0.144, 0], [0.022, 0.061, 0.152, 0]])
	_loft(st, INK, [[0.022, 0.061, 0.152, 0], [0.053, 0.063, 0.152, -0.003],
		[0.08, 0.06, 0.138, -0.017], [0.128, 0.054, 0.066, -0.073], [0.128, 0, 0, -0.073]])
	for i in 4:
		var z := 0.082 - 0.019 * i
		var y := 0.092 + 0.009 * i
		_loft(st, CHALK, [[y - 0.007, 0, 0, z], [y, 0.036, 0.006, z], [y + 0.004, 0, 0, z]], 8)


static func _face(st: SurfaceTool) -> void:
	_loft(st, STEEL, [[-0.109, 0, 0, 0.045], [-0.091, 0.061, 0.088, 0.017],
		[-0.04, 0.095, 0.129, 0.004], [0.072, 0.096, 0.126, 0], [0.106, 0, 0, 0]], 10)
	_loft(st, VISOR, [[-0.044, 0.079, 0.119, 0.013], [-0.022, 0.101, 0.134, 0.011],
		[0.045, 0.102, 0.135, 0.006], [0.062, 0.096, 0.122, 0.001]])
	_loft(st, EYES, [[-0.004, 0.092, 0.112, 0.036], [0.008, 0.092, 0.112, 0.036]])


## One shared two-triangle contact shadow per player in place of
## rendering the fielders and their kit again in a light's shadow pass.
static func shadow() -> MeshInstance3D:
	if not _meshes.has("shadow"):
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE
		var material := ShaderMaterial.new()
		material.shader = preload("res://presentation/match/web_shadow.gdshader")
		plane.material = material
		_meshes["shadow"] = plane
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes["shadow"]
	mi.name = "ContactShadow"
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
