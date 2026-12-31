class_name UniformLook
extends RefCounted
## Paints the mannequin as a ballplayer: a copy of its mesh where every
## vertex carries its body region (in UV2.x, an exact float) from its strongest bone
## and its rest-pose height, read by the uniform shader. Built once and
## shared; each player's colors live in his own material.

const SHADER := preload("res://presentation/match/uniform.gdshader")
const CLOTH_SHADER := preload("res://presentation/match/cloth.gdshader")
enum Region { JERSEY, TRIM, BELT, PANTS, SOCKS, CLEATS, SKIN, HANDS, EYES, BROWS }
## Rest-pose heights (m): jersey tucks in above the belt, pants end below
## the knee, sleeves end partway down the upper arm.
const BELT_TOP := 0.99
const BELT_BOTTOM := 0.94
const SOCK_TOP := 0.37
const SLEEVE_END := 0.33
const CUFF := 0.03
## Kept a little deep: the ballpark sun and sky light wash pale tones out.
const SKIN_TONES := [Color(0.86, 0.66, 0.52), Color(0.78, 0.56, 0.4), Color(0.66, 0.45, 0.3),
	Color(0.52, 0.34, 0.22), Color(0.4, 0.26, 0.17), Color(0.3, 0.19, 0.12)]

static var _mesh: ArrayMesh
static var _shell: ArrayMesh
## The browser build bakes both meshes, with levels of detail, ahead of
## time (tools/bake_web_actors.gd): no per-vertex work on the first pitch,
## and distant fielders draw a few hundred triangles instead of 16,000.
const WEB_BODY_MESH := "res://web_generated/body_mesh.res"
const WEB_SHELL_MESH := "res://web_generated/shell_mesh.res"
## Compact copies for players far from the camera. Index LODs leave every
## vertex in place, and the Compatibility renderer skins every vertex of
## a visible mesh each frame; these carry only the vertices they draw.
const WEB_BODY_FAR := "res://web_generated/body_far.res"
const WEB_SHELL_FAR := "res://web_generated/shell_far.res"
## Camera distance (m) where a player changes to the compact copies:
## past the pitcher seen from behind the plate, about 70 px tall at 1080p.
const FAR_FROM := 30.0


## RGBA8 keeps head coordinates fixed to the moving skin (RGB) and the
## build mask in alpha. The same mask on the kit and skin keeps cuffs
## together. No displacement at hands, feet, head or equipment anchors.
static func _profile(p: Vector3) -> Color:
	var weight := smoothstep(0.36, 0.88, p.y) * (1.0 - smoothstep(1.41, 1.53, p.y))
	weight *= 1.0 - 0.58 * smoothstep(0.14, 0.34, absf(p.x))
	weight *= 1.0 - smoothstep(0.50, 0.71, absf(p.x))
	return Color(clampf(0.5 + p.x * 5.0, 0.0, 1.0), clampf((p.y - 1.57) * 4.0, 0.0, 1.0),
			clampf(p.z * 8.0, 0.0, 1.0), weight)


static var _features := {}


## The source eyes and brows are separate skinned surfaces. Give them
## the same rest coordinates and shader as the face, once per mesh.
static func feature_mesh(source: MeshInstance3D, region: Region) -> ArrayMesh:
	if not _features.has(region):
		var arrays := source.mesh.surface_get_arrays(0)
		# Discard unused secondary import channels (custom float UV sets).
		for channel in range(Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM3 + 1):
			arrays[channel] = null
		var profile := PackedColorArray()
		var regions := PackedVector2Array()
		for v: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			profile.append(_profile(v))
			regions.append(Vector2(float(region), 0.0))
		arrays[Mesh.ARRAY_COLOR] = profile
		arrays[Mesh.ARRAY_TEX_UV2] = regions
		var mesh := ArrayMesh.new()
		var shapes := []
		if region == Region.BROWS:
			# Lift the inside corners for an open, relaxed expression.
			# A rest-space shape follows the head through turns and dives.
			var raised: Array = []
			raised.resize(Mesh.ARRAY_MAX)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX].duplicate()
			for i in vertices.size():
				var inside := 1.0 - smoothstep(0.009, 0.053, absf(vertices[i].x))
				vertices[i].y += 0.007 * inside
				vertices[i].z += 0.002 * inside
			raised[Mesh.ARRAY_VERTEX] = vertices
			raised[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
			raised[Mesh.ARRAY_TANGENT] = arrays[Mesh.ARRAY_TANGENT]
			mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
			mesh.add_blend_shape("Relax")
			shapes.append(raised)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes)
		_features[region] = mesh
	return _features[region]


## The region-painted copy of the mannequin mesh (same skinning).
## The feet drawn smaller, inside the cleats (rest pose, m): below this
## height, pulled toward the foot's middle by FOOT_TUCK.
const FOOT_TUCK_BELOW := 0.15
const FOOT_TUCK := 0.76
const FOOT_X := 0.089
const FOOT_MID_Y := 0.055
const FOOT_MID_Z := -0.01


static func mesh_for(source: MeshInstance3D, cleats: bool = WebProfile.enabled() or ResourceLoader.exists(ActorView.CLEAT)) -> ArrayMesh:
	if _mesh != null:
		return _mesh
	if WebProfile.enabled() and ResourceLoader.exists(WEB_BODY_MESH):
		_mesh = load(WEB_BODY_MESH) as ArrayMesh
		return _mesh
	var src := source.mesh
	var names := PackedStringArray()
	for b in source.skin.get_bind_count():
		names.append(String(source.skin.get_bind_name(b)))
	_mesh = ArrayMesh.new()
	var wears_cleats := cleats
	for s in src.get_surface_count():
		var arrays := src.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var per := bones.size() / verts.size()
		var profile := PackedColorArray()
		var regions := PackedVector2Array()
		regions.resize(verts.size())
		for i in verts.size():
			var best := 0
			for k in per:
				if weights[i * per + k] > weights[i * per + best]:
					best = k
			var bone_name := names[bones[i * per + best]]
			var region := region_for(bone_name, verts[i])
			regions[i] = Vector2(float(region), float(region == Region.SKIN))
			profile.append(_profile(verts[i]))
			if wears_cleats and (bone_name.begins_with("foot_") or bone_name.begins_with("ball_")) and verts[i].y < FOOT_TUCK_BELOW:
				# Tucked inside the cleat that covers it (toes included).
				var v := verts[i]
				var centre := Vector3(signf(v.x) * FOOT_X, FOOT_MID_Y, FOOT_MID_Z)
				verts[i] = centre + (v - centre) * FOOT_TUCK
		arrays[Mesh.ARRAY_COLOR] = profile
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_TEX_UV2] = regions
		_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _mesh


## The uniform as cloth: the jersey, sleeve trim, belt and pants of the
## mannequin copied out and stood off the skin (looser at the waist, the
## sleeve cuffs and above the socks, where real kits blouse), with the
## body's own skinning so it moves with every clip. UV carries the rest
## position across the body (x, z) and UV2 the region and rest height,
## for the cloth shader's placket, stripes and folds.
static func shell_for(source: MeshInstance3D) -> ArrayMesh:
	if _shell != null:
		return _shell
	if WebProfile.enabled() and ResourceLoader.exists(WEB_SHELL_MESH):
		_shell = load(WEB_SHELL_MESH) as ArrayMesh
		return _shell
	var src := source.mesh
	var names := PackedStringArray()
	for b in source.skin.get_bind_count():
		names.append(String(source.skin.get_bind_name(b)))
	_shell = ArrayMesh.new()
	for s in src.get_surface_count():
		var arrays := src.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var per := bones.size() / verts.size()
		# Normals averaged over vertices sharing a spot (split along UV
		# seams), so the cloth stands off as one piece without cracks.
		var smooth := {}
		for i in verts.size():
			var key := Vector3i((verts[i] * 2000.0).round())
			smooth[key] = smooth.get(key, Vector3.ZERO) + normals[i]
		var region := PackedInt32Array()
		var bone_of := PackedStringArray()
		region.resize(verts.size())
		bone_of.resize(verts.size())
		for i in verts.size():
			var best := 0
			for k in per:
				if weights[i * per + k] > weights[i * per + best]:
					best = k
			bone_of[i] = names[bones[i * per + best]]
			region[i] = region_for(bone_of[i], verts[i])
		var remap := {}
		var out_v := PackedVector3Array()
		var out_n := PackedVector3Array()
		var out_profile := PackedColorArray()
		var out_b := PackedInt32Array()
		var out_w := PackedFloat32Array()
		var out_uv := PackedVector2Array()
		var out_uv2 := PackedVector2Array()
		var out_i := PackedInt32Array()
		for t in range(0, indices.size(), 3):
			var cloth := true
			for c in 3:
				if region[indices[t + c]] > Region.PANTS:
					cloth = false
			if not cloth:
				continue
			for c in 3:
				var i := indices[t + c]
				if not remap.has(i):
					remap[i] = out_v.size()
					var n: Vector3 = (smooth[Vector3i((verts[i] * 2000.0).round())] as Vector3).normalized()
					out_v.append(verts[i] + n * _stand_off(region[i], bone_of[i], verts[i]))
					out_n.append(n)
					out_profile.append(_profile(verts[i]))
					for k in per:
						out_b.append(bones[i * per + k])
						out_w.append(weights[i * per + k])
					out_uv.append(Vector2(verts[i].x, verts[i].z))
					out_uv2.append(Vector2(float(region[i]), verts[i].y))
				out_i.append(remap[i])
		var shell := []
		shell.resize(Mesh.ARRAY_MAX)
		shell[Mesh.ARRAY_VERTEX] = out_v
		shell[Mesh.ARRAY_NORMAL] = out_n
		shell[Mesh.ARRAY_COLOR] = out_profile
		shell[Mesh.ARRAY_BONES] = out_b
		shell[Mesh.ARRAY_WEIGHTS] = out_w
		shell[Mesh.ARRAY_TEX_UV] = out_uv
		shell[Mesh.ARRAY_TEX_UV2] = out_uv2
		shell[Mesh.ARRAY_INDEX] = out_i
		if out_i.size() > 0:
			var flags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0
			_shell.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, shell, [], {}, flags)
	return _shell


## The same surfaces with automatic levels of detail (index lists only,
## so skinning, regions and UVs are untouched). Build-time only: the
## simplifier is part of the editor's import tools.
static func with_lods(mesh: ArrayMesh) -> ArrayMesh:
	var importer := ImporterMesh.new()
	for s in mesh.get_surface_count():
		var flags := mesh.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		importer.add_surface(mesh.surface_get_primitive_type(s), mesh.surface_get_arrays(s), [], {}, mesh.surface_get_material(s), "", flags)
	importer.generate_lods(25.0, 60.0, [])
	return importer.get_mesh()


## A copy holding only the vertices of the simplified level closest to
## `triangles`, with every attribute (skin weights included) kept.
static func compact_lod(mesh: ArrayMesh, triangles: int) -> ArrayMesh:
	var importer := ImporterMesh.new()
	var out := ArrayMesh.new()
	for s in mesh.get_surface_count():
		var flags := mesh.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		importer.add_surface(mesh.surface_get_primitive_type(s), mesh.surface_get_arrays(s), [], {}, mesh.surface_get_material(s), "", flags)
	importer.generate_lods(25.0, 60.0, [])
	for s in importer.get_surface_count():
		var arrays := importer.get_surface_arrays(s)
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for level in importer.get_surface_lod_count(s):
			var lod := importer.get_surface_lod_indices(s, level)
			if lod.size() / 3 < triangles:
				break
			indices = lod
		var count := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var remap := PackedInt32Array()
		remap.resize(count)
		remap.fill(-1)
		var order := PackedInt32Array()
		var new_indices := PackedInt32Array()
		for i in indices:
			if remap[i] < 0:
				remap[i] = order.size()
				order.append(i)
			new_indices.append(remap[i])
		var compact := []
		compact.resize(Mesh.ARRAY_MAX)
		for a in Mesh.ARRAY_MAX:
			var data = arrays[a]
			if a == Mesh.ARRAY_INDEX or data == null or data.size() == 0:
				continue
			var stride: int = data.size() / count
			var copy = data.duplicate()
			copy.resize(order.size() * stride)
			for n in order.size():
				for k in stride:
					copy[n * stride + k] = data[order[n] * stride + k]
			compact[a] = copy
		compact[Mesh.ARRAY_INDEX] = new_indices
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, compact, [], {}, importer.get_surface_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		out.surface_set_material(s, importer.get_surface_material(s))
	return out


## How far the cloth stands off the skin (m) at a rest-pose spot.
static func _stand_off(region: int, bone: String, rest: Vector3) -> float:
	match region:
		Region.BELT:
			# Level with the jersey bloused above and the pants below: a
			# narrower belt pinched the cloth in and turned it inside out.
			return 0.03
		Region.TRIM:
			return 0.03
		Region.PANTS:
			# Roomy through the seat and thigh, bloused over the sock top.
			return 0.022 + 0.01 * smoothstep(0.75, 0.9, rest.y) + 0.022 * smoothstep(0.52, 0.4, rest.y)
	if bone.begins_with("upperarm"):
		# Sleeves widen toward the cuff.
		return 0.02 + 0.012 * smoothstep(0.2, SLEEVE_END, absf(rest.x))
	# The jersey hangs looser lower down, bloused over the belt.
	return 0.016 + 0.016 * smoothstep(1.3, 1.02, rest.y)


static func cloth_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = CLOTH_SHADER
	m.set_shader_parameter("digits", preload("res://presentation/match/jersey_digits.png"))
	return m


## Body region for a vertex from its strongest bone and rest position.
static func region_for(bone: String, rest: Vector3) -> Region:
	if bone == "Head" or bone == "neck_01":
		return Region.SKIN
	if bone.begins_with("hand") or bone.begins_with("index") or bone.begins_with("middle") \
			or bone.begins_with("ring") or bone.begins_with("pinky") or bone.begins_with("thumb"):
		return Region.HANDS
	if bone.begins_with("lowerarm"):
		return Region.SKIN
	if bone.begins_with("upperarm"):
		var out := absf(rest.x)
		if out > SLEEVE_END + CUFF:
			return Region.SKIN
		return Region.TRIM if out > SLEEVE_END else Region.JERSEY
	if bone.begins_with("foot") or bone.begins_with("ball"):
		return Region.CLEATS
	if bone.begins_with("calf"):
		return Region.PANTS if rest.y > SOCK_TOP else Region.SOCKS
	if bone.begins_with("thigh"):
		return Region.PANTS
	# Torso and hips: jersey, belt, pants by height.
	if rest.y >= BELT_TOP:
		return Region.JERSEY
	return Region.BELT if rest.y >= BELT_BOTTOM else Region.PANTS


const HAIR_COLORS := [Color(0.08, 0.06, 0.05), Color(0.2, 0.12, 0.07), Color(0.38, 0.24, 0.12), Color(0.6, 0.44, 0.24), Color(0.5, 0.18, 0.08)]


## A hair color picked steadily from a player's id.
static func hair_for(id: String) -> Color:
	return HAIR_COLORS[absi(hash(id + "hair")) % HAIR_COLORS.size()]


## A skin tone picked steadily from a player's id.
static func skin_for(id: String) -> Color:
	return SKIN_TONES[absi(hash(id)) % SKIN_TONES.size()]


static func material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	return m
