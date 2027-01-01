extends RefCounted
## Lightweight kit in skeleton-space metres. Both platforms use the hats.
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


## The shell runs from the brow over both ears to the nape. Rim height
## from front to back at 15-degree intervals, mirrored across the head.
const HELMET_RIM: Array[float] = [-0.108, -0.108, -0.109, -0.115, -0.135, -0.205,
		-0.223, -0.213, -0.182, -0.169, -0.179, -0.187, -0.179]


## The fitted band runs lower at the temples and curves over the ears.
const CAP_RIM: Array[float] = [-0.113, -0.114, -0.115, -0.117, -0.116, -0.113,
		-0.117, -0.126, -0.131, -0.134, -0.134]


static func _crown(st: SurfaceTool, helmet: bool) -> void:
	# Start inside the lip, roll out and up, then round off the crown.
	# Each row is half width, half depth, height and fraction of rim height.
	var rows := [
		[0.088, 0.105, 0.004, 1.0], [0.096, 0.112, 0.0, 1.0],
		[0.102, 0.120, 0.008, 1.0], [0.107, 0.124, -0.088, 0.0],
		[0.101, 0.118, -0.046, 0.0], [0.074, 0.092, -0.017, 0.0],
		[0.041, 0.051, -0.005, 0.0], [0.0, 0.0, 0.0, 0.0],
	]
	if not helmet:
		rows = [
			[0.078, 0.095, 0.004, 1.0], [0.091, 0.109, 0.0, 1.0],
			[0.094, 0.114, 0.007, 1.0], [0.095, 0.116, -0.064, 0.0],
			[0.089, 0.109, -0.035, 0.0], [0.069, 0.084, -0.014, 0.0],
			[0.036, 0.046, -0.003, 0.0], [0.0, 0.0, 0.0, 0.0],
		]
	var profile := HELMET_RIM if helmet else CAP_RIM
	var segments := (profile.size() - 1) * 2
	var last := PackedVector3Array()
	for row: Array in rows:
		var ring := PackedVector3Array()
		for i in segments:
			var a := TAU * i / segments
			var rim: float = profile[mini(i, segments - i)]
			# Roll the back inward below the occiput, without moving the bill.
			var tuck: float = (0.009 if helmet else 0.008) * row[3] * maxf(0.0, -cos(a))
			ring.append(Vector3(row[0] * sin(a), row[2] + rim * row[3], row[1] * cos(a) - 0.004 + tuck))
		if not last.is_empty():
			for i in segments:
				var j := (i + 1) % segments
				_shell_vertex(st, last[i], profile[mini(i, segments - i)])
				_shell_vertex(st, ring[i], profile[mini(i, segments - i)])
				_shell_vertex(st, last[j], profile[mini(j, segments - j)])
				if ring[i] != ring[j]:
					_shell_vertex(st, ring[i], profile[mini(i, segments - i)])
					_shell_vertex(st, ring[j], profile[mini(j, segments - j)])
					_shell_vertex(st, last[j], profile[mini(j, segments - j)])
		last = ring
	st.set_uv(Vector2.ZERO)


static func _shell_vertex(st: SurfaceTool, point: Vector3, rim: float) -> void:
	# Paint the binding along the actual edge, including the ear guards.
	st.set_uv(Vector2(point.y - rim, 1.0))
	st.add_vertex(point)


static func _hat(st: SurfaceTool, helmet: bool) -> void:
	st.set_color(Color.WHITE)
	_crown(st, helmet)
	if not helmet:
		st.set_uv(Vector2(0.11, 1.0))
		_loft(st, Color.WHITE, [[-0.003, 0.011, 0.011, -0.004],
			[0.004, 0.010, 0.010, -0.004], [0.006, 0, 0, -0.004]], 8)
	_bill(st, helmet)


## Sweep a curved cross-section from temple to temple. The inner edge
## passes through the crown. UV.y separates the visor from the crown,
## UV.x runs along the bill, with hard normals at its bound edge.
static func _bill(st: SurfaceTool, helmet: bool) -> void:
	var last: Array[Vector3] = []
	for i in 13:
		var u := sin((i - 6) * PI / 12.0)
		var bend := u * u
		var x := u * (0.088 if helmet else 0.084)
		var y := (-0.092 if helmet else -0.095) - 0.014 * bend
		var start := Vector3(x, y, 0.094 - 0.057 * bend)
		var end_z := 0.071 + 0.112 * sqrt(maxf(0.0, 1.0 - bend)) + 0.014 * (1.0 - bend)
		var tip := Vector3(x, y - 0.005, end_z)
		var depth := Vector3.DOWN * (0.007 if helmet else 0.006)
		var strip: Array[Vector3] = [start, tip, tip + depth, start + depth]
		if i > 0:
			for j in 3:
				_bill_quad(st, last[j], strip[j], last[j + 1], strip[j + 1], j)
		if i == 0:
			_bill_quad(st, strip[0], strip[1], strip[3], strip[2], 3)
		if i == 12:
			_bill_quad(st, strip[1], strip[0], strip[2], strip[3], 3)
		last = strip


static func _bill_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, face: int) -> void:
	for i in [0, 1, 2, 2, 1, 3]:
		st.set_uv(Vector2(float(i >= 2), -float(face)))
		st.add_vertex([a, b, c, d][i])


## The toe and heel stud pairs sit under FootPlant's contact points.
## Join all the layers in the same surface as the upper.
static func _shoe(st: SurfaceTool) -> void:
	var rubber := Color("182135")
	var leather := Color("2c3952")
	var gold := Color("ffa634")
	_loft(st, rubber, [[0.014, 0, 0, 0], [0.014, 0.060, 0.145, 0], [0.022, 0.065, 0.151, 0]])
	_loft(st, CHALK, [[0.022, 0.065, 0.151, 0], [0.036, 0.065, 0.152, 0]])
	_loft(st, leather, [[0.036, 0.065, 0.152, 0], [0.059, 0.066, 0.152, -0.002],
		[0.080, 0.063, 0.142, -0.010], [0.097, 0.060, 0.108, -0.035],
		[0.122, 0.053, 0.068, -0.071]])
	_loft(st, rubber, [[0.122, 0.053, 0.068, -0.071], [0.137, 0.055, 0.065, -0.071],
		[0.132, 0, 0, -0.071]])
	for side in [-1, 1]:
		_quarter(st, side, CHALK, 0.004, 0.030)
		_quarter(st, side, gold, -0.031, 0.013)
		for row in [[0.023, -0.107], [0.036, -0.055], [0.039, 0.058], [0.025, 0.113]]:
			var z: float = row[1]
			_loft(st, gold, [[0, 0, 0, z], [0, 0.011, 0.013, z], [0.016, 0.015, 0.016, z]], 4, side * row[0])
	for i in 4:
		var z := 0.085 - 0.021 * i
		var y := 0.096 + 0.007 * i
		_loft(st, CHALK, [[y - 0.008, 0, 0, z], [y, 0.039, 0.006, z], [y + 0.004, 0, 0, z]], 7)


## Two swept panels on the outside and inside of the shoe. Follow the
## changing section of the upper without a separate decal or material.
static func _quarter(st: SurfaceTool, side: int, color: Color, start: float, width: float) -> void:
	st.set_color(color)
	var last := PackedVector3Array()
	for row in [[0.037, 0.065, 0.152, 0, 0], [0.059, 0.066, 0.152, -0.002, -0.018],
			[0.080, 0.063, 0.142, -0.010, -0.047], [0.097, 0.060, 0.108, -0.035, -0.070]]:
		var pair := PackedVector3Array()
		for edge in [0, 1]:
			var z: float = start + edge * width + row[4]
			var x: float = row[1] * sqrt(1.0 - pow((z - row[3]) / row[2], 2.0))
			pair.append(Vector3(side * (x + 0.001), row[0], z))
		if not last.is_empty():
			var panel := [last[0], last[1], pair[0], pair[0], last[1], pair[1]]
			if side < 0:
				panel.reverse()
			for vertex: Vector3 in panel:
				st.add_vertex(vertex)
		last = pair


static func _face(st: SurfaceTool) -> void:
	# Taper into the sweatband below both crowns. Keep the top of the
	# visor behind the curved bill and the chin in front of the base rig.
	_loft(st, STEEL, [[-0.146, 0, 0, 0.042], [-0.126, 0.060, 0.087, 0.023],
		[-0.078, 0.080, 0.114, 0.019], [-0.046, 0.094, 0.127, 0.018],
		[0.005, 0.095, 0.117, 0.001], [0.033, 0.084, 0.104, -0.003],
		[0.079, 0, 0, 0]], 14)
	_loft(st, VISOR, [[-0.050, 0.091, 0.131, 0.017], [-0.030, 0.102, 0.134, 0.011],
		[0.003, 0.101, 0.136, 0.006], [0.014, 0.092, 0.112, 0.002],
		[0.031, 0.082, 0.103, -0.003]])
	_loft(st, EYES, [[-0.016, 0.091, 0.115, 0.036], [-0.005, 0.091, 0.115, 0.036]])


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
