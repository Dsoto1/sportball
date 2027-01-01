extends RefCounted
## Continuous sleeve, arm and wrist in the rig's T pose. Distances in mm.
## X runs from the chest through the shoulder (212), elbow (463) and
## wrist (706). The arm tapers differently in the front and side views.
## Each row is X, centre Y, centre Z, vertical radius, depth radius.
const SECTIONS := [
	[110, 1459, -48, 45, 55], [148, 1460, -52, 79, 85],
	[184, 1459, -56, 90, 94], [212, 1458, -61, 94, 97],
	[238, 1456, -64, 94, 94], [265, 1454, -66, 90, 89],
	[293, 1452, -68, 85, 83], [312, 1451, -68, 82, 81],
	[320, 1450, -69, 84, 83], [345, 1450, -69, 81, 80],
	[350, 1450, -69, 77, 76], [350, 1450, -69, 64, 62],
	[370, 1449, -69, 65, 63], [398, 1449, -69, 62, 58],
	[424, 1450, -71, 55, 52], [447, 1452, -74, 52, 51],
	[464, 1453, -76, 52, 53], [483, 1454, -74, 56, 52],
	[507, 1454, -71, 60, 55], [535, 1454, -69, 58, 54],
	[565, 1453, -68, 52, 49], [605, 1452, -67, 45, 43],
	[642, 1451, -66, 38, 38], [647, 1451, -66, 42, 42],
	[683, 1451, -66, 40, 41], [689, 1451, -66, 35, 36],
	[704, 1451, -66, 32, 36], [727, 1451, -66, 23, 30],
]
const SIDES := 16


# The first complete cross-section beyond the armpit is at 240 mm.
# Close it *before* deleting the rest of the sleeve. Otherwise the
# pitch camera can see through the back of the shirt when the arm drops.
const SEAL := 0.238


static func shoulder_end(v: Vector3) -> bool:
	return v.y > 1.27 and absf(v.x) >= SEAL and absf(v.x) < 0.35


## Collapse all copies of the edge onto the same moving point. Skin
## weights and cloth offsets must agree there, even after a shrug.
static func seal_shoulder(v: Vector3, names: PackedStringArray, bones: PackedInt32Array, weights: PackedFloat32Array, start: int) -> void:
	bones[start] = names.find("clavicle_l" if v.x > 0 else "clavicle_r")
	weights[start] = 1.0
	for i in range(1, 4):
		weights[start + i] = 0.0


## The stock hands and finger weights continue through the wrist bands.
static func inside_arm(v: Vector3) -> bool:
	return v.y > 1.27 and absf(v.x) > 0.26 and absf(v.x) < 0.696


static func tuck(v: Vector3) -> Vector3:
	if v.y < 1.27:
		return v
	var x := absf(v.x)
	if x > 0.61:
		var t := 1.0 - smoothstep(0.69, 0.732, x)
		return v.lerp(Vector3(signf(v.x) * 0.696, 1.451, -0.066), t * 0.55)
	var t := smoothstep(0.164, SEAL, x) * smoothstep(1.27, 1.38, v.y)
	return v.lerp(Vector3(signf(v.x) * 0.146, 1.444, -0.053), t)


static func add_to(arrays: Array, names: PackedStringArray, skin: int) -> void:
	for side: int in [-1, 1]:
		var suffix := "_l" if side == 1 else "_r"
		var joints := PackedInt32Array()
		for joint in ["clavicle", "upperarm", "lowerarm", "hand"]:
			joints.append(names.find(joint + suffix))
		var first: int = arrays[Mesh.ARRAY_VERTEX].size()
		for j in SECTIONS.size():
			var row: Array = SECTIONS[j]
			var x: float = row[0]
			var before: Array = SECTIONS[maxi(0, j - 1)]
			var after: Array = SECTIONS[mini(SECTIONS.size() - 1, j + 1)]
			var slope := atan2(before[3] - after[3], after[0] - before[0])
			var fullness := 0.5 - 0.28 * smoothstep(315, 685, x)
			for i in SIDES:
				var a := TAU * i / SIDES
				var up := cos(a)
				var front := sin(a)
				# The shoulder seam rolls over the deltoid while the
				# underarm stretches to reach out with the sleeve.
				var upper := smoothstep(137, 260 + 30 * up, x)
				var lower := smoothstep(419, 503, x)
				var hand := smoothstep(664, 725, x)
				var weights := PackedFloat32Array([1.0 - upper, upper - lower, lower - hand, hand])
				var point := Vector3(side * x, row[1] + row[3] * up, row[2] + row[4] * front)
				var radial := Vector3(0, up, front)
				var normal := Vector3(side * sin(slope), 0, 0) + radial * cos(slope)
				arrays[Mesh.ARRAY_VERTEX].append(point * 0.001)
				arrays[Mesh.ARRAY_NORMAL].append(normal)
				arrays[Mesh.ARRAY_TANGENT].append_array(PackedFloat32Array([0, -front, up, side]))
				# Green zero identifies these rings. Blue preserves the
				# angle at the shoulder without an interpolated UV seam.
				arrays[Mesh.ARRAY_COLOR].append(Color(1, 0, 0.5 + 0.5 * up, fullness))
				arrays[Mesh.ARRAY_TEX_UV].append(Vector2(side * x * 0.001, front))
				arrays[Mesh.ARRAY_TEX_UV2].append(Vector2(skin, 1))
				arrays[Mesh.ARRAY_BONES].append_array(joints)
				arrays[Mesh.ARRAY_WEIGHTS].append_array(weights)
				if j == 0:
					continue
				var k := first + j * SIDES + i
				var next := first + j * SIDES + (i + 1) % SIDES
				var corners := [k - SIDES, k, next - SIDES, next - SIDES, k, next]
				if side < 0:
					corners.reverse()
				for corner in corners:
					arrays[Mesh.ARRAY_INDEX].append(corner)
