extends Node3D
## Browser shader warm-up behind the matchup card. WebGL keeps no shader
## cache between visits, and the Compatibility renderer compiles and links
## a material's programs the first time it is drawn: the first wall drill
## spent 1.5-3 s in one frame doing that. This draws every material in the
## match view once, a millimetre wide in front of the camera, then renders
## each view the game cuts to into a small off-screen view of the same
## world (nothing changes on screen), so the driver also prepares the
## state those views draw with. Then it frees itself.

## Frames spent on each view the game cuts to: behind the batter, over
## the pitcher, the field camera following a drive to center and the
## camera along the wall for a leap at the fence.
const FRAMES_PER_VIEW := 1
## Stand-ins added per frame. All of them go in the park's own first frame,
## which already waits on its shaders: spread over frames, the work outlasts
## a player who starts the wall drill straight away, and the stalls return.
const PER_FRAME := 1024
## A render layer only the stand-ins use: the off-screen camera sees just
## them (beside the main camera) while they compile, then the whole park.
const STAND_IN_LAYER := 1 << 19

## Off-screen size: enough to rasterize every material the views show.
const TOUR_SIZE := Vector2i(240, 135)

var _views: Array[Transform3D] = []
var _camera: Camera3D
var _tour: SubViewport
var _frames := 0
var _holder: Node3D
var _pending: Array[GeometryInstance3D] = []


## Starts the warm-up for `view` seen through `camera`; `extra` holds the
## materials of effects that only exist once they play.
static func start(view: Node3D, camera: Camera3D, extra: Array[Material]) -> Node3D:
	var warm = (load("res://presentation/match/web_prewarm.gd") as GDScript).new()
	warm.name = "WebPrewarm"
	view.add_child(warm)
	warm._build(view, camera, extra)
	return warm


func _build(view: Node3D, camera: Camera3D, extra: Array[Material]) -> void:
	var holder := Node3D.new()
	add_child(holder)
	var done := {}
	for gi: GeometryInstance3D in view.find_children("*", "GeometryInstance3D", true, false):
		if is_ancestor_of(gi) or (gi is MeshInstance3D and (gi as MeshInstance3D).skin != null):
			# Skinned players are on screen behind the card already.
			continue
		var mesh := _mesh_of(gi)
		var batched := gi is MultiMeshInstance3D or gi is CPUParticles3D
		for material in _materials_of(gi, mesh):
			# Team colours and jersey numbers are uniforms. The same shader
			# with the same mesh layout needs only one representative.
			var key := "%d %s" % [material.get_instance_id(), batched]
			if material is ShaderMaterial and mesh != null and mesh.get_surface_count() > 0 and not batched:
				var shader := (material as ShaderMaterial).shader
				if shader != null and mesh is ArrayMesh:
					key = "shader %d %d" % [shader.get_instance_id(), (mesh as ArrayMesh).surface_get_format(0)]
			if done.has(key):
				continue
			done[key] = true
			_pending.append(_stand_in(mesh, material, gi))
	for material in extra:
		if material != null and not done.has("%d false" % material.get_instance_id()):
			_pending.append(_stand_in(QuadMesh.new(), material, null))
	_holder = holder
	# Each stand-in sits inside the near plane's frustum, far too small to see.
	holder.transform = view.global_transform.affine_inverse() * camera.global_transform.translated_local(Vector3(0, 0, -2.0))
	_tour = SubViewport.new()
	_tour.size = TOUR_SIZE
	_tour.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	# Scaled 3D draws to an intermediate buffer with its own shader
	# variants. The stand-ins compile the variants the screen uses now;
	# the tour compiles the scaled ones, so the first change of resolution
	# (WebQuality) recompiles nothing.
	_tour.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	var current := view.get_viewport().scaling_3d_scale
	# Performance never reaches 1.0. A fixed preset/override also needs
	# just one pipeline. Only adaptive Balanced can cross the boundary.
	if WebQuality.preset == "balanced" and WebQuality.requested_scale() == 0.0:
		_tour.scaling_3d_scale = 0.8 if is_equal_approx(current, 1.0) else 1.0
	else:
		_tour.scaling_3d_scale = current
	add_child(_tour)
	_camera = Camera3D.new()
	_camera.fov = camera.fov
	_camera.near = camera.near
	_camera.far = camera.far
	_tour.add_child(_camera)
	for spot: Array in MatchView.CAMERA_SPOTS.values():
		_views.append(Transform3D.IDENTITY.looking_at(spot[1] - spot[0], Vector3.UP).translated(spot[0]))
	var deep := Vector3(0.0, 0.0, -112.0)
	var field: Array = MatchView.CAMERA_SPOTS[MatchView.CameraMode.FIELD]
	var from: Vector3 = field[0] * 1.15 + deep
	_views.append(Transform3D.IDENTITY.looking_at(deep - from, Vector3.UP).translated(from))
	_views.append(MatchView.wall_camera(deep + Vector3.FORWARD * 6.0, deep, deep + Vector3(0.0, 4.0, -6.0)))
	_camera.global_transform = camera.global_transform
	_camera.cull_mask = STAND_IN_LAYER
	_camera.current = true


static func _mesh_of(gi: GeometryInstance3D) -> Mesh:
	var mesh: Mesh = null
	if gi is MeshInstance3D:
		mesh = (gi as MeshInstance3D).mesh
	elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh != null:
		mesh = (gi as MultiMeshInstance3D).multimesh.mesh
	elif gi is CPUParticles3D:
		mesh = (gi as CPUParticles3D).mesh
	# Trails and other empty immediate meshes draw on a plain quad.
	if mesh == null or mesh.get_surface_count() == 0:
		mesh = QuadMesh.new()
	return mesh


static func _materials_of(gi: GeometryInstance3D, mesh: Mesh) -> Array[Material]:
	var out: Array[Material] = []
	if gi.material_override != null:
		out.append(gi.material_override)
		return out
	for s in mesh.get_surface_count():
		var material: Material = (gi as MeshInstance3D).get_active_material(s) if gi is MeshInstance3D else mesh.surface_get_material(s)
		if material != null:
			out.append(material)
	return out


## One copy of `mesh` drawn with `material`, the way `like` draws it:
## instanced (with colors and custom data) for crowds and particles.
static func _stand_in(mesh: Mesh, material: Material, like: GeometryInstance3D) -> GeometryInstance3D:
	var out: GeometryInstance3D
	if like is MultiMeshInstance3D or like is CPUParticles3D:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		if like is MultiMeshInstance3D:
			mm.use_colors = (like as MultiMeshInstance3D).multimesh.use_colors
			mm.use_custom_data = (like as MultiMeshInstance3D).multimesh.use_custom_data
		else:
			mm.use_colors = true
			mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = 1
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		out = mmi
	else:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		out = mi
	out.material_override = material
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.extra_cull_margin = 16384.0
	out.layers = 1 | STAND_IN_LAYER
	out.scale = Vector3.ONE * 0.001
	return out


func _process(_delta: float) -> void:
	if not _pending.is_empty():
		for i in mini(PER_FRAME, _pending.size()):
			_holder.add_child(_pending.pop_front())
		return
	if _camera.cull_mask == STAND_IN_LAYER:
		# Both cameras saw the material probes once. Keeping them visible
		# would resubmit every probe throughout the camera tour.
		_holder.visible = false
		_camera.cull_mask = 0xFFFFF
		_camera.global_transform = _views.pop_front()
		return
	_frames += 1
	if _frames < FRAMES_PER_VIEW:
		return
	_frames = 0
	if not _views.is_empty():
		_camera.global_transform = _views.pop_front()
		return
	queue_free()
