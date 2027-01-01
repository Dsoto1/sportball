class_name UniformLook
extends RefCounted
## Paints the mannequin as a ballplayer: a copy of its mesh where every
## vertex carries its body region (in UV2.x, an exact float) from its strongest bone
## and its rest-pose height, read by the uniform shader. Built once and
## shared; each player's colors live in his own material.

const Arms := preload("res://presentation/match/player_arms.gd")
const SHADER := preload("res://presentation/match/uniform.gdshader")
const CLOTH_SHADER := preload("res://presentation/match/cloth.gdshader")
enum Region { JERSEY, TRIM, BELT, PANTS, SOCKS, CLEATS, SKIN, HANDS }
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


## Use the same build mask on the uniform and skin. Fade the displacement
## to zero at equipment anchors and the neck.
static func _profile(p: Vector3) -> Color:
	var weight := smoothstep(0.36, 0.88, p.y) * (1.0 - smoothstep(1.41, 1.53, p.y))
	weight *= 1.0 - 0.58 * smoothstep(0.14, 0.34, absf(p.x))
	weight *= 1.0 - smoothstep(0.50, 0.71, absf(p.x))
	# Pack rest coordinates for the glove and socks before skinning.
	return Color(1, 1, absf(p.x) if p.y > 1.27 else minf(p.y, 1.0), weight)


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
		var original := verts.duplicate()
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
			if Arms.shoulder_end(verts[i]):
				Arms.seal_shoulder(verts[i], names, bones, weights, i * per)
			verts[i] = Arms.tuck(verts[i])
			if region == Region.SKIN and verts[i].y > 1.46 and absf(verts[i].x) < 0.15:
				# Close the shirt under the new collar. Retain the shoulder
				# weights below it, but tuck the old throat into the torso.
				var v := verts[i]
				var tuck := smoothstep(1.51, 1.57, v.y)
				verts[i] = v.lerp(Vector3(0, 1.526, -0.04), tuck)
				region = Region.JERSEY
			regions[i] = Vector2(float(region), float(region == Region.SKIN))
			profile.append(Color(1, 1, 1, 0) if Arms.shoulder_end(original[i]) else _profile(verts[i]))
			if wears_cleats and (bone_name.begins_with("foot_") or bone_name.begins_with("ball_")) and verts[i].y < FOOT_TUCK_BELOW:
				# Tucked inside the cleat that covers it (toes included).
				var v := verts[i]
				var centre := Vector3(signf(v.x) * FOOT_X, FOOT_MID_Y, FOOT_MID_Z)
				verts[i] = centre + (v - centre) * FOOT_TUCK
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		arrays[Mesh.ARRAY_COLOR] = profile
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_TEX_UV2] = regions
		# The stock head and jaw no longer contribute to the body.
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var kept := PackedInt32Array()
		for i in range(0, indices.size(), 3):
			if original[indices[i]].y > 1.553 and original[indices[i + 1]].y > 1.553 and original[indices[i + 2]].y > 1.553:
				continue
			if Arms.inside_arm(original[indices[i]]) and Arms.inside_arm(original[indices[i + 1]]) and Arms.inside_arm(original[indices[i + 2]]):
				continue
			for j in 3:
				kept.append(indices[i + j])
		var compact := _compact(arrays, kept)
		_add_neck(compact, names)
		Arms.add_to(compact, names, Region.SKIN)
		_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, compact)
	return _mesh


## In millimetres, each row gives height, half width, half depth, centre Z,
## drop at the throat, spine weight and head weight. The rest follows neck_01.
## The first rings form a rolled undershirt above the jersey's V.
const NECK := [
	[1504, 95, 90, -43, 24, 0.80, 0.00],
	[1535, 86, 84, -42, 24, 0.56, 0.00],
	[1551, 78, 78, -39, 19, 0.40, 0.00],
	[1556, 74, 74, -38, 18, 0.34, 0.00],
	[1555, 68, 68, -38, 18, 0.34, 0.00],
	[1551, 66, 65, -37, 17, 0.32, 0.00],
	[1568, 60, 62, -32, 11, 0.12, 0.12],
	[1592, 56, 60, -26, 4, 0.00, 0.49],
	[1624, 50, 54, -21, 0, 0.00, 1.00],
]
const SIDES := 24
const NECK_SLOPE := [0.3, 0.4, 0.54, 0.95, 1.0, 0.36, 0.18, 0.09, 0.03]


static func _add_neck(arrays: Array, names: PackedStringArray) -> void:
	var first: int = arrays[Mesh.ARRAY_VERTEX].size()
	var joints := PackedInt32Array([names.find("neck_01"), names.find("spine_03"), names.find("Head"), 0])
	for j in NECK.size():
		var row: Array = NECK[j]
		var weights := PackedFloat32Array([1.0 - row[5] - row[6], row[5], row[6], 0.0])
		for i in SIDES:
			var a := TAU * i / SIDES
			var front := maxf(0.0, cos(a))
			var y: float = row[0] - row[4] * front * front
			var v := Vector3(row[1] * sin(a), y, row[3] + row[2] * cos(a))
			var slope: float = NECK_SLOPE[j]
			var normal := Vector3(sin(a), slope - 0.24 * cos(a), cos(a)).normalized()
			arrays[Mesh.ARRAY_VERTEX].append(v * 0.001)
			arrays[Mesh.ARRAY_NORMAL].append(normal)
			arrays[Mesh.ARRAY_TANGENT].append_array(PackedFloat32Array([cos(a), 0, -sin(a), 1]))
			arrays[Mesh.ARRAY_COLOR].append(Color(0, 1, 1, 0))
			arrays[Mesh.ARRAY_TEX_UV].append(Vector2(front, j))
			arrays[Mesh.ARRAY_TEX_UV2].append(Vector2(Region.SKIN, 1))
			arrays[Mesh.ARRAY_BONES].append_array(joints)
			arrays[Mesh.ARRAY_WEIGHTS].append_array(weights)
			if j == 0:
				continue
			var k := first + j * SIDES + i
			var next := first + j * SIDES + (i + 1) % SIDES
			for corner in [k - SIDES, k, next - SIDES, next - SIDES, k, next]:
				arrays[Mesh.ARRAY_INDEX].append(corner)


## The uniform as cloth: the jersey, belt and pants copied out and
## stood off the skin (looser at the waist and above the socks), with the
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
		region.resize(verts.size())
		for i in verts.size():
			var best := 0
			for k in per:
				if weights[i * per + k] > weights[i * per + best]:
					best = k
			region[i] = region_for(names[bones[i * per + best]], verts[i])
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
				if region[indices[t + c]] > Region.PANTS or Arms.inside_arm(verts[indices[t + c]]):
					cloth = false
			if not cloth:
				continue
			for c in 3:
				var i := indices[t + c]
				if not remap.has(i):
					remap[i] = out_v.size()
					var n: Vector3 = (smooth[Vector3i((verts[i] * 2000.0).round())] as Vector3).normalized()
					var end := Arms.shoulder_end(verts[i])
					if end:
						Arms.seal_shoulder(verts[i], names, bones, weights, i * per)
					var offset := 0.0 if end else _stand_off(region[i], verts[i])
					out_v.append(Arms.tuck(verts[i]) + n * offset)
					out_n.append(n)
					out_profile.append(Color(1, 1, 1, 0) if end else _profile(verts[i]))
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
		var compact := _compact(arrays, indices)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, compact, [], {}, importer.get_surface_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		out.surface_set_material(s, importer.get_surface_material(s))
	return out


static func _compact(arrays: Array, indices: PackedInt32Array) -> Array:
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
	return compact


## How far the cloth stands off the skin (m) at a rest-pose spot.
static func _stand_off(region: int, rest: Vector3) -> float:
	match region:
		Region.BELT:
			# Level with the jersey bloused above and the pants below: a
			# narrower belt pinched the cloth in and turned it inside out.
			return 0.03
		Region.TRIM:
			return 0.03
		Region.PANTS:
			# Roomy through the seat and thigh, bloused over the sock top.
			return 0.014 + 0.012 * smoothstep(0.75, 0.9, rest.y) + 0.009 * smoothstep(0.52, 0.4, rest.y)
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


## A skin tone picked steadily from a player's id.
static func skin_for(id: String) -> Color:
	return SKIN_TONES[absi(hash(id)) % SKIN_TONES.size()]


static func material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	return m
