extends RefCounted
## A single skinned-to-head accessory. Seven tapered locks share a tie
## and fan out at the tips. Local -Z is the back of the player.

static var _mesh: ArrayMesh


static func make() -> MeshInstance3D:
	if _mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 7:
			_lock(st, i)
		st.index()
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://presentation/match/tied_hair.gdshader")
		st.set_material(mat)
		_mesh = st.commit()
	var hair := MeshInstance3D.new()
	hair.mesh = _mesh
	hair.name = "Ponytail"
	hair.visibility_range_end = 38.0
	return hair


static func _lock(st: SurfaceTool, index: int) -> void:
	const SIDES := 7
	const STEPS := 8
	var a := TAU * index / 6.0
	var length := 0.148 + 0.028 * cos(index * 5.0)
	var spread := Vector3(cos(a), sin(a), 0.0) if index != 6 else Vector3.ZERO
	for k in STEPS:
		for j in SIDES:
			for corner: int in [0, 1, 2, 2, 1, 3]:
				var t := float(k + (corner >> 1)) / STEPS
				var theta := TAU * (j + corner % 2) / SIDES
				var radius := 0.011 + 0.013 * sin(t * PI) - 0.010 * t
				var normal := Vector3(sin(theta), cos(theta), 0.0)
				var center := Vector3(0, -0.089 * t * t + 0.012 * sin(t * TAU), -t * length)
				center += spread * (0.009 + 0.031 * sin(t * 2.2))
				st.set_uv(Vector2(t, index + 0.5 * cos(theta)))
				st.set_normal(normal)
				st.add_vertex(center + normal * radius)
