extends RefCounted
## A shared leather fielding glove, drawn with one vertex-colored surface.
## In hand_l space the palm faces +X, fingers point up, thumb is on +Z.

const LEATHER := Color("ae5427")
const PALM := Color("7d371d")
const EDGE := Color("4a2118")
const LACE := Color("efae5d")
const HEIGHTS := [0.66, 0.85, 0.96, 0.9]

static var _mesh: ArrayMesh


static func make() -> Node3D:
	if _mesh == null:
		_mesh = _build()
	var glove := MeshInstance3D.new()
	glove.mesh = _mesh
	return glove


static func _build() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# A shallow pocket centered on the hand's existing ball attachment.
	_roll(st, PALM, 0.5, [
		Vector3(0, -0.88, 0), Vector3(-0.04, -0.64, 0), Vector3(-0.14, -0.26, 0),
		Vector3(-0.16, 0.15, -0.08), Vector3(-0.08, 0.4, -0.12),
	], [0, 0.4, 0.55, 0.46, 0])
	# Flared fingers curve around the ball. Shorten the little finger.
	for i in 4:
		var z := -0.5 + 0.245 * i
		var height: float = HEIGHTS[i]
		var tip := z * 1.1 - 0.135
		_roll(st, LEATHER, 1.25, [
			Vector3(0, -0.55, z * 0.6), Vector3(-0.09, -0.2, z * 0.88),
			Vector3(-0.13, 0.24, z - 0.065), Vector3(0.04, height - 0.15, tip),
			Vector3(0.14, height - 0.04, tip), Vector3(0.19, height, tip),
		], [0, 0.168, 0.18, 0.151, 0.108, 0])
	_roll(st, LEATHER, 1.1, [
		Vector3(0, -0.79, 0.13), Vector3(0.13, -0.5, 0.32),
		Vector3(0.33, -0.05, 0.48), Vector3(0.48, 0.34, 0.57),
		Vector3(0.52, 0.46, 0.58), Vector3(0.55, 0.51, 0.58),
	], [0, 0.22, 0.205, 0.176, 0.12, 0])

	# Keep the knuckles behind a raised, padded heel when the glove
	# opens over the wall. The leather still clears the catch pocket.
	_roll(st, LEATHER, 0.67, [
		Vector3(0.02, -0.78, 0), Vector3(0.08, -0.59, 0.01),
		Vector3(0.07, -0.29, 0), Vector3(0.02, -0.12, -0.05),
	], [0, 0.38, 0.34, 0])
	# The crossbars form an open web between thumb and index finger.
	for i in 3:
		var y := 0.22 * i
		_roll(st, EDGE if i < 2 else LACE, 0.72, [
			Vector3(-0.04, y + 0.22, 0.07), Vector3(0.02, y + 0.26, 0.14),
			Vector3(0.33 + y * 0.32, y, 0.48), Vector3(0.4 + y * 0.32, y, 0.58),
		], [0, 0.105, 0.105, 0], 5)
	# Leather cord across the back of the fingertips.
	_roll(st, EDGE, 1.0, [
		Vector3(0, 0.52, -0.8), Vector3(-0.15, 0.51, -0.685),
		Vector3(-0.15, 0.67, -0.41), Vector3(-0.15, 0.75, -0.14),
		Vector3(-0.15, 0.71, 0.115), Vector3(0.01, 0.69, 0.23),
	], [0, 0.043, 0.043, 0.043, 0.043, 0], 5)
	_roll(st, EDGE, 0.68, [
		Vector3(0, -0.95, 0), Vector3(0, -0.92, 0), Vector3(0, -0.62, 0), Vector3(0, -0.53, 0),
	], [0, 0.39, 0.45, 0])
	_roll(st, LACE, 0.55, [
		Vector3(-0.1, -0.72, -0.41), Vector3(-0.25, -0.71, -0.25),
		Vector3(-0.31, -0.7, 0), Vector3(-0.25, -0.71, 0.115), Vector3(-0.1, -0.72, 0.41),
	], [0, 0.07, 0.07, 0.07, 0], 5)

	st.generate_normals()
	st.index()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.8
	st.set_material(mat)
	return st.commit()


## Sweep elliptical rings along a curved centerline. The ends taper to
## points, so only one triangle is needed per side at either cap.
static func _roll(st: SurfaceTool, color: Color, depth: float, path: Array[Vector3], widths: Array[float], sides: int = 8) -> void:
	var previous := PackedVector3Array()
	st.set_color(color)
	for i in path.size():
		var axis := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var across := Vector3.RIGHT.cross(axis).normalized()
		var outward := axis.cross(across)
		var ring := PackedVector3Array()
		for j in sides:
			var a := TAU * j / sides
			ring.append(path[i] + (outward * depth * cos(a) + across * sin(a)) * widths[i])
		if i > 0:
			for j in sides:
				var next := (j + 1) % sides
				if widths[i - 1] > 0:
					st.add_vertex(previous[j])
					st.add_vertex(previous[next])
					st.add_vertex(ring[j])
				if widths[i] > 0:
					st.add_vertex(ring[j])
					st.add_vertex(previous[next])
					st.add_vertex(ring[next])
		previous = ring
