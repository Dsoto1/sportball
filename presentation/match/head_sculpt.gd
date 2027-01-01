extends RefCounted
## Parametric heads in millimetres, +Z forward. The origin sits at eye
## level. The crown and ear positions stay fixed across the seven sculpts.
## Each profile sets jaw width, lower face length, cheek width, nose
## projection, eye spacing and eye height.
const PROFILES := [
	[1.00, 1.00, 1.00, 0.86, 34.0, 1.00],
	[1.23, 1.02, 1.03, 1.15, 35.0, 0.85],
	[0.86, 0.91, 1.00, 0.66, 34.5, 1.13],
	[1.10, 0.96, 1.08, 0.80, 36.0, 1.03],
	[0.96, 1.10, 0.95, 1.38, 32.0, 0.83],
	[1.08, 0.90, 1.06, 0.74, 35.0, 1.14],
	[0.88, 1.04, 1.04, 1.22, 33.0, 0.90],
]
# Height, half-width, nose-side depth, back depth and bridge relief.
const RINGS := [
	[-105, 0, 64, -64, 0], [-102, 21, 80, -28, 0], [-95, 37, 87, 4, 0],
	[-83, 54, 88, 29, 0], [-71, 62, 93, 46, 0], [-59, 68, 93, 60, 0],
	[-49, 72, 92, 72, 3], [-43, 74, 91, 79, 13], [-37, 76, 92, 85, 16],
	[-29, 78, 93, 92, 12], [-19, 79, 92, 98, 9], [-10, 79, 88, 102, 7],
	[0, 78, 88, 105, 6], [10, 78, 90, 107, 4], [18, 79, 95, 108, 1],
	[27, 80, 96, 108, 0], [45, 80, 94, 105, 0], [71, 75, 87, 98, 0],
	[93, 64, 73, 81, 0], [112, 40, 41, 55, 0], [122, 0, -6, 6, 0],
]
const HALF := [0, 5, 10, 16, 23, 31, 39, 48, 58, 69, 80, 90, 104, 119, 134, 149, 164, 180]
static var _heads := {}
static var _brows := {}


static func _point(profile: Array, row: Array, a: float) -> Vector3:
	var h := float(row[0])
	var jaw := 1.0 - smoothstep(-84.0, -32.0, h)
	var cheek := (1.0 - jaw) * (1.0 - smoothstep(-21.0, 18.0, h))
	var width: float = row[1] * (1.0 + jaw * (profile[0] - 1.0) + cheek * (profile[2] - 1.0))
	var x := width * sin(a)
	var z := lerpf(-row[3], row[2], (1.0 + cos(a)) * 0.5)
	# The underside of the cap rolls inward behind the head.
	z += 13.0 * smoothstep(-60.0, 8.0, h) * maxf(0.0, -cos(a))
	if cos(a) > 0.0:
		# Flatten the midface slightly. Sculpt the nose, cheek and eye
		# socket into the same continuous surface as the jaw.
		var fade := 1.0 - smoothstep(18.0, 64.0, h)
		var temple := sin(a) * sin(a) * cos(a)
		z += 23.0 * temple * fade * smoothstep(-104.0, -74.0, h)
		var bridge := absf(x) / (12.0 + 3.0 * smoothstep(-27.0, -42.0, h))
		z += row[4] * profile[3] * exp(-bridge * bridge)
		var eye := Vector2((absf(x) - profile[4]) / 18.0, h / 13.0)
		z += 4.7 * exp(-eye.length_squared())
	return Vector3(x, h * lerpf(1.0, profile[1], smoothstep(-8.0, -75.0, h)), z) * 0.001


static func _join(st: SurfaceTool, lower: PackedVector3Array, upper: PackedVector3Array) -> void:
	if lower.is_empty():
		return
	for i in lower.size():
		var j := (i + 1) % lower.size()
		if not lower[i].is_equal_approx(lower[j]):
			st.add_vertex(lower[i])
			st.add_vertex(upper[i])
			st.add_vertex(lower[j])
		if not upper[i].is_equal_approx(upper[j]):
			st.add_vertex(upper[i])
			st.add_vertex(upper[j])
			st.add_vertex(lower[j])


static func head(shape: int, distant := false) -> ArrayMesh:
	var key := Vector2i(shape, int(distant))
	if _heads.has(key):
		return _heads[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_uv(Vector2.ZERO)
	var last := PackedVector3Array()
	var angles := [0, 30, 60, 90, 120, 150, 180] if distant else HALF
	var sectors := 2 * (angles.size() - 1)
	for k in RINGS.size():
		if distant and k not in [0, 2, 4, 8, 12, 15, 17, 20]:
			continue
		var ring := PackedVector3Array()
		for i in sectors:
			var a: float = deg_to_rad(angles[mini(i, sectors - i)])
			ring.append(_point(PROFILES[shape], RINGS[k], a if i < angles.size() else -a))
		_join(st, last, ring)
		last = ring
	if not distant:
		for side in [-1, 1]:
			st.set_uv(Vector2.ONE)
			last = PackedVector3Array()
			for t in range(-3, 4):
				var ring := PackedVector3Array()
				var v := t * PI / 6.0
				for i in 10:
					var a := TAU * i / 10.0
					var x: float = side * (79.0 + 4.0 * sin(v)) + 12.0 * sin(a) * cos(v)
					var z := -6.0 - 6.0 * sin(v) + 15.0 * cos(a) * cos(v)
					ring.append(Vector3(x, -12.0 + 25.0 * sin(v), z) * 0.001)
				_join(st, last, ring)
				last = ring
	st.index()
	st.generate_normals()
	_heads[key] = st.commit()
	return _heads[key]


## A tapered strip follows the contour of the forehead. Its inner end
## rises on a relaxed face and drops in the load and swing.
static func brows(shape: int, thickness: float) -> ArrayMesh:
	var key := Vector2(shape, thickness)
	if _brows.has(key):
		return _brows[key]
	var profile: Array = PROFILES[shape]
	var vertices := PackedVector3Array()
	var up := PackedVector3Array()
	var indices := PackedInt32Array()
	var normals := PackedVector3Array()
	for side in [-1, 1]:
		for i in 9:
			var t := i / 8.0
			var x: float = (profile[4] - 22.0 + 50.0 * t) * side
			var arch: float = 10.0 * profile[5]
			var y := 12.0 + arch * sin(t * 2.48) - 3.0 * t
			var z := 2.7 + 1000.0 * _point(profile, RINGS[14], asin(x / 79.0)).z
			var width := thickness * (4.7 - 1.3 * t) * (1.0 - smoothstep(0.60, 1.03, t))
			var idx := vertices.size()
			for edge in [-1, 1]:
				var p := Vector3(x, y + width * edge, z) * 0.001
				vertices.append(p)
				up.append(p + Vector3.UP * (0.009 - 0.011 * t))
				normals.append(Vector3(x * 0.01, 0.1, 1.0).normalized())
			if i > 0:
				for corner in [0, 1, 2, 2, 1, 3]:
					indices.append(idx - 2 + corner)
	var surface := []
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX] = vertices
	surface[Mesh.ARRAY_NORMAL] = normals
	surface[Mesh.ARRAY_INDEX] = indices
	var raised := []
	raised.resize(Mesh.ARRAY_MAX)
	raised[Mesh.ARRAY_VERTEX] = up
	raised[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_blend_shape("Relax")
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface, [raised])
	_brows[key] = mesh
	return mesh
