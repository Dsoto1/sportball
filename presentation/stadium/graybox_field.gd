class_name GrayboxField
extends Node3D
## Primitive-mesh field built from FieldLayout + tuning. Changing it never
## changes baseball rules. Grass and dirt use the field surface shader:
## project palette colors with CC0 ambientCG texture as subtle detail.

const GRASS := Color(0.13, 0.38, 0.13)
const TURF := Color(0.07, 0.4, 0.2)
const DIRT := Color(0.64, 0.37, 0.22)
const FOUL_POLE := Color(1.0, 0.8, 0.1)
const CHALK := Color(0.95, 0.95, 0.9)
const WALL := Color(0.16, 0.22, 0.38)
const WALL_CAP := Color(0.98, 0.72, 0.15)
## StadiumDef.mowing names, in the field shader's pattern order (from 1).
const MOWING := ["checker", "diamond", "stripes", "diagonal", "rings", "sunburst", "plain"]
## The field's layers, each well clear of the one under it (the camera's
## depth buffer keeps 3+ cm apart clean from the stands): tops in m.
const GRASS_TOP := 0.0
const TRACK_TOP := 0.03
## The infield's surfaces lie within 2 cm of the ground (players stand
## and the ball rolls at 0): which one shows is settled by each layer's
## pull toward the camera (LAYER_PULL), not by height.
const ARC_TOP := 0.006
const DIRT_TOP := 0.008
const INFIELD_GRASS_TOP := 0.01
const CUTOUT_TOP := 0.012
const CHALK_TOP := 0.016
const CHALK_SHADER := preload("res://presentation/stadium/chalk.gdshader")
## Pull toward the camera per surface (by node name prefix), bottom to top.
const LAYER_PULL := {
	"InfieldArc": 0.0004, "InfieldDirt": 0.0006, "InfieldGrass": 0.0009,
	"HomeCircle": 0.0012, "BaseCircle": 0.0012, "PlateClay": 0.0014, "Mound": 0.0014,
	"HomePlateRim": 0.0017, "HomePlate": 0.002, "BoxLine": 0.0018, "CatcherBox": 0.0018,
	"RunnersLane": 0.0018, "CoachBox": 0.0018, "OnDeckCircle": 0.0018, "FoulLine": 0.0018,
}
## The batter's box, 6 ft long, centered on the plate.
const BOX_LENGTH := 1.8288
## The plate's back point (toward the catcher), m behind its middle.
const PLATE_POINT := 0.2159

const SURFACE := preload("res://presentation/stadium/field_surface.gdshader")
const WEB_SURFACE := preload("res://presentation/stadium/web_field.gdshader")
const GRASS_TEX := preload("res://assets/third_party/ambientcg/Grass004/Grass004_512_Color.jpg")
const GRASS_NORMAL := "res://assets/third_party/ambientcg/Grass004/Grass004_512_NormalGL.jpg"
const DIRT_TEX := preload("res://assets/third_party/ambientcg/Ground037/Ground037_512_Color.jpg")
const DIRT_NORMAL := "res://assets/third_party/ambientcg/Ground037/Ground037_512_NormalGL.jpg"

var _tuning: BaseballTuning
var _grass_mat: ShaderMaterial
var _infield_grass_mat: ShaderMaterial
var _dirt_mat: ShaderMaterial
var _clay_mat: ShaderMaterial
var _park: StadiumDef
var _web_halo := false
var _pads: ShaderMaterial


## park (optional) dresses the outfield wall: color and style.
func build(tuning: BaseballTuning, park: StadiumDef = null, web: bool = WebProfile.enabled()) -> void:
	# MatchView builds once without a venue while loading the pairing.
	_web_halo = web and (park == null or park.id == &"halo_dome")
	_tuning = tuning
	_park = park
	_pads = null
	for child in get_children():
		child.queue_free()
	var turf := park != null and park.turf
	# Turf: a brighter, flatter green in crisp 5-yard seams instead of mowing.
	var grass := TURF if turf else GRASS
	if park != null and park.grass_color.a > 0.0 and not turf:
		grass = park.grass_color
	var dirt := park.dirt_color if park != null and park.dirt_color.a > 0.0 else DIRT
	var pattern := MOWING.find(park.mowing if park != null else "checker") + 1
	_grass_mat = _surface(grass, GRASS_TEX, GRASS_NORMAL, 0.385, 2.5, 0.05 if turf else 0.07, _web_halo)
	_grass_mat.set_shader_parameter("stripe_width", 4.57 if turf else (park.mowing_width if park != null else 9.0))
	_grass_mat.set_shader_parameter("pattern", 3 if turf else pattern)
	_infield_grass_mat = _surface(grass.lightened(0.04), GRASS_TEX, GRASS_NORMAL, 0.385, 2.5, 0.05 if turf else 0.06, _web_halo)
	# The infield: its own finer cut (a checker on most, the turf's seams on turf).
	_infield_grass_mat.set_shader_parameter("stripe_width", 4.57 if turf else 3.0)
	_infield_grass_mat.set_shader_parameter("pattern", 3 if turf else (0 if pattern == 7 else 1))
	if turf:
		for m in [_grass_mat, _infield_grass_mat]:
			m.set_shader_parameter("detail_strength", 0.25)
	_dirt_mat = _surface(dirt, DIRT_TEX, DIRT_NORMAL, 0.556, 3.0, 0.0, _web_halo)
	# Packing clay: the darker, redder, firmer clay of the mound and the
	# plate area (batter's boxes, catcher), as on every real field.
	_clay_mat = _surface(dirt.darkened(0.18).lerp(Color(0.62, 0.26, 0.14), 0.25), DIRT_TEX, DIRT_NORMAL, 0.556, 3.0, 0.0, _web_halo)
	_clay_mat.set_shader_parameter("pattern", 0)
	_clay_mat.set_shader_parameter("detail_strength", 0.3)
	_dirt_mat.set_shader_parameter("pattern", 0)
	_dirt_mat.set_shader_parameter("detail_strength", 0.45)
	_add_box("Grass", Vector3(320, 0.1, 320), Vector3(0, GRASS_TOP - 0.05, -110), GRASS).material_override = _grass_mat
	_build_infield()
	_build_foul_lines()
	_layer_surfaces()
	_build_fence()
	_build_lighting(web)


func _build_infield() -> void:
	var half := FieldLayout.BASE_DISTANCE / sqrt(2.0)
	# Dirt the way a real infield lies: the base paths (3 ft either side of
	# the lines, round the diamond), the arc out past the bases (95 ft from
	# the rubber, fair territory only), the circle round home (13 ft) and
	# the cutouts round the bags; grass inside the diamond and all round.
	var dirt := _add_box("InfieldDirt", Vector3(FieldLayout.BASE_DISTANCE + 1.83, 0.04, FieldLayout.BASE_DISTANCE + 1.83), Vector3(0, DIRT_TOP - 0.02, -half), DIRT)
	dirt.rotation_degrees.y = 45.0
	dirt.material_override = _dirt_mat
	_build_infield_arc()
	var grass := _add_box("InfieldGrass", Vector3(FieldLayout.BASE_DISTANCE - 1.83, 0.05, FieldLayout.BASE_DISTANCE - 1.83), Vector3(0, INFIELD_GRASS_TOP - 0.025, -half), GRASS.lightened(0.05))
	grass.rotation_degrees.y = 45.0
	grass.material_override = _infield_grass_mat
	_add_disc("HomeCircle", 3.96, Vector3(0, CUTOUT_TOP - 0.01, 0), _dirt_mat)
	# The packed clay round the plate: under both boxes and the catcher.
	_add_disc("PlateClay", 2.1, Vector3(0, CUTOUT_TOP - 0.008, 0.35), _clay_mat)
	for base in [FieldLayout.FIRST, FieldLayout.SECOND, FieldLayout.THIRD]:
		_add_disc("BaseCircle%d" % base, 2.6, FieldLayout.base_position(base) + Vector3(0, CUTOUT_TOP - 0.01, 0), _dirt_mat)
	# The mound: 18 ft across, 10 in high, a flat table round the rubber
	# sloping off to the grass (FieldLayout.ground_height is its surface).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := FieldLayout.MOUND_CENTER
	var rings := 18
	var sides := 72
	for i in rings:
		var r0 := FieldLayout.MOUND_RADIUS * i / rings
		var r1 := FieldLayout.MOUND_RADIUS * (i + 1) / rings
		for k in sides:
			var a0 := TAU * k / sides
			var a1 := TAU * (k + 1) / sides
			var pts := []
			for rr: Array in [[r0, a0], [r1, a0], [r1, a1], [r0, a1]]:
				var q := c + Vector3(cos(rr[1]) * rr[0], 0.0, sin(rr[1]) * rr[0])
				q.y = FieldLayout.ground_height(q) + CUTOUT_TOP - 0.004
				pts.append(q)
			for v: Vector3 in [pts[0], pts[2], pts[1], pts[0], pts[3], pts[2]]:
				st.add_vertex(v)
	st.generate_normals()
	var mound := MeshInstance3D.new()
	mound.name = "Mound"
	mound.mesh = st.commit()
	mound.material_override = _clay_mat
	add_child(mound)
	_build_home_plate()
	_build_batters_boxes()
	_build_field_marks()
	for base in [FieldLayout.FIRST, FieldLayout.SECOND, FieldLayout.THIRD]:
		# A bag 15 in square and 4 in tall, standing on the dirt.
		var bag := _add_box("Base%d" % base, Vector3(FieldLayout.BASE_SIZE, FieldLayout.BASE_HEIGHT, FieldLayout.BASE_SIZE), FieldLayout.base_position(base) + Vector3(0, FieldLayout.BASE_HEIGHT * 0.5, 0), CHALK)
		bag.rotation_degrees.y = 45.0
		_wear_model(bag, BASE_MODEL, Vector3(FieldLayout.BASE_SIZE, FieldLayout.BASE_HEIGHT, FieldLayout.BASE_SIZE), true)


## The owner's Meshy bag and rubber (tools/meshy_prop.py).
const BASE_MODEL := "res://assets/generated/meshy/field/base.glb"
const RUBBER_MODEL := "res://assets/generated/meshy/field/pitching_rubber.glb"


## Home plate to the rulebook: a five-sided slab of whitened rubber, 17 in
## across the front (facing the pitcher), 8.5 in down each side, and two
## 12 in edges meeting at the point toward the catcher, with a beveled
## black rubber rim, set flush in its dirt cutout.
## The infield arc: dirt from home out to 95 ft from the rubber's front,
## across fair territory (a fan from home between the foul lines).
func _build_infield_arc() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := Vector3(0.0, 0.0, FieldLayout.RUBBER_FRONT_Z)
	var radius := 95.0 * 0.3048
	var y := ARC_TOP
	var steps := 90
	var prev := Vector3.ZERO
	for i in steps + 1:
		var a := -_tuning.foul_line_angle + 2.0 * _tuning.foul_line_angle * i / steps
		var d := FieldLayout.direction_for_spray(a)
		# Where the ray from home meets the arc: |t d - c| = radius.
		var b := d.dot(c)
		var t := b + sqrt(maxf(b * b - c.length_squared() + radius * radius, 0.0))
		var edge := d * t + Vector3(0, y, 0)
		if i > 0:
			for v: Vector3 in [Vector3(0, y, 0), prev, edge]:
				st.set_normal(Vector3.UP)
				st.add_vertex(v)
		prev = edge
	var arc := MeshInstance3D.new()
	arc.name = "InfieldArc"
	arc.mesh = st.commit()
	arc.material_override = _dirt_mat
	add_child(arc)


func _build_home_plate() -> void:
	var w := 0.2159  # half of 17 in
	var outline := [Vector2(-w, -w), Vector2(w, -w), Vector2(w, 0.0), Vector2(0.0, w), Vector2(-w, 0.0)]
	for layer: Array in [[1.08, CHALK_TOP, Color(0.08, 0.08, 0.09)], [1.0, CHALK_TOP + 0.006, CHALK]]:
		var scale: float = layer[0]
		var top: float = layer[1]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var center := Vector3(0, top, 0.0)
		for i in outline.size():
			var a: Vector2 = outline[i] * scale
			var b: Vector2 = outline[(i + 1) % outline.size()] * scale
			# Top, then the sloped edge down to the dirt.
			st.set_normal(Vector3.UP)
			st.add_vertex(center)
			st.add_vertex(Vector3(b.x, top, b.y))
			st.add_vertex(Vector3(a.x, top, a.y))
			var out_a := Vector3(a.x, 0.0, a.y) * 1.04
			var out_b := Vector3(b.x, 0.0, b.y) * 1.04
			for v: Vector3 in [Vector3(a.x, top, a.y), Vector3(b.x, top, b.y), out_b, Vector3(a.x, top, a.y), out_b, out_a]:
				st.add_vertex(v)
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.name = "HomePlate" if scale == 1.0 else "HomePlateRim"
		mi.mesh = st.commit()
		var m := _mat(layer[2])
		m.roughness = 0.6
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m
		add_child(mi)


## The batter's boxes and catcher's box in chalk, as on a real field: each
## batter's box 4 ft wide and 6 ft long, its inside line 6 in off the
## plate, centered on the plate's middle; the catcher's box behind. Every
## batting stance's feet, stride included, land inside them.
func _build_batters_boxes() -> void:
	var line := 0.076  # 3 in chalk
	var inside := 0.2159 + 0.1524
	var width := 1.2192
	var length := BOX_LENGTH
	# Centered on the plate's middle: the same box BattingStyles keeps every
	# stance's feet in (BOX_TOWARD_PITCHER / BOX_TOWARD_CATCHER from the
	# batter's spot).
	var mid_z := 0.0
	for side: float in [-1.0, 1.0]:
		var x0 := side * inside
		var x1 := side * (inside + width)
		var xm := (x0 + x1) * 0.5
		for z: float in [mid_z - length * 0.5, mid_z + length * 0.5]:
			_add_box("BoxLine", Vector3(width + line, 0.012, line), Vector3(xm, CHALK_TOP - 0.004, z), CHALK)
		for x: float in [x0, x1]:
			_add_box("BoxLine", Vector3(line, 0.012, length), Vector3(x, CHALK_TOP - 0.004, mid_z), CHALK)
	# The catcher's box: 43 in wide, running 8 ft back from the boxes.
	var back := mid_z + length * 0.5
	for x: float in [-0.546, 0.546]:
		_add_box("CatcherBox", Vector3(line, 0.012, 2.44), Vector3(x, CHALK_TOP - 0.004, back + 1.22), CHALK)


## The rest of the rulebook's marks (Official Baseball Rules, 2.01 and its
## diagram): the pitcher's rubber, the runner's lane up the first-base
## line, both coach's boxes and both on-deck circles.
func _build_field_marks() -> void:
	var ft := 0.3048
	var chalk := 0.076
	var y := CHALK_TOP - 0.004
	# Pitcher's rubber: 24 x 6 in of whitened rubber, its front edge
	# 60 ft 6 in from the plate's back point, on the mound's top.
	var rubber := _add_box("PitchersRubber", Vector3(24 * 0.0254, 0.03, 6 * 0.0254), Vector3(0, FieldLayout.MOUND_HEIGHT + INFIELD_GRASS_TOP - 0.01, FieldLayout.RUBBER_FRONT_Z - 3 * 0.0254), CHALK)
	rubber.name = "PitchersRubber"
	_wear_model(rubber, RUBBER_MODEL, Vector3(24 * 0.0254, 0.03, 6 * 0.0254))
	for side: float in [-1.0, 1.0]:
		var along := FieldLayout.direction_for_spray(side * 45.0)
		var out := Vector3(side * along.z * -1.0, 0.0, side * along.x) * -1.0
		# `out` points into foul territory, square to this baseline.
		if out.dot(Vector3(side, 0, 0)) < 0.0:
			out = -out
		var corner := Vector3(0.0, 0.0, PLATE_POINT)
		var mark := func(node_name: String, from_ft: float, to_ft: float, off_ft: float) -> void:
			var a := corner + along * from_ft * ft + out * off_ft * ft
			var b := corner + along * to_ft * ft + out * off_ft * ft
			var m := _add_box(node_name, Vector3(chalk, 0.012, a.distance_to(b)), (a + b) * 0.5 + Vector3(0, y, 0), CHALK)
			m.look_at_from_position(m.position, m.position + (b - a), Vector3.UP)
		var across := func(node_name: String, at_ft: float, from_off: float, to_off: float) -> void:
			var a := corner + along * at_ft * ft + out * from_off * ft
			var b := corner + along * at_ft * ft + out * to_off * ft
			var m := _add_box(node_name, Vector3(chalk, 0.012, a.distance_to(b)), (a + b) * 0.5 + Vector3(0, y, 0), CHALK)
			m.look_at_from_position(m.position, m.position + (b - a), Vector3.UP)
		if side > 0.0:
			# The runner's lane: the last 45 ft to first, 3 ft wide, on the
			# foul side (the foul line is its inside edge).
			mark.call("RunnersLane", 45.0, 90.0, 3.0)
			across.call("RunnersLane", 45.0, 0.0, 3.0)
		# Coach's box: 20 x 10 ft, 15 ft off the line, its far end level
		# with the base.
		mark.call("CoachBox", 70.0, 90.0, 15.0)
		mark.call("CoachBox", 70.0, 90.0, 25.0)
		across.call("CoachBox", 70.0, 15.0, 25.0)
		across.call("CoachBox", 90.0, 15.0, 25.0)
		# On-deck circle: 5 ft across, between the plate and this side's
		# dugout, 37 ft from home.
		var spot := FieldLayout.direction_for_spray(side * 118.0) * 37.0 * ft
		var ring := MeshInstance3D.new()
		ring.name = "OnDeckCircle"
		var torus := TorusMesh.new()
		torus.inner_radius = 2.5 * ft - chalk
		torus.outer_radius = 2.5 * ft
		torus.rings = 48
		torus.ring_segments = 4
		ring.mesh = torus
		ring.scale = Vector3(1.0, 0.05, 1.0)
		ring.position = Vector3(spot.x, y, spot.z)
		ring.material_override = _mat(CHALK)
		add_child(ring)


func _build_foul_lines() -> void:
	for side in [-1.0, 1.0]:
		var dir := FieldLayout.direction_for_spray(side * _tuning.foul_line_angle)
		var length := FieldLayout.fence_distance(side * _tuning.foul_line_angle, _tuning)
		# The chalk starts where the line leaves the batter's box (its front
		# line, toward the pitcher): it meets the box, never runs through it.
		# As on a real field the line runs from the plate's back point (the
		# diamond's corner, 8.5 in behind its middle) and is chalked only
		# from the box's front line out, ending flush against it.
		var corner := Vector3(0.0, 0.0, PLATE_POINT)
		var start := (BOX_LENGTH * 0.5 + PLATE_POINT + 0.04) / maxf(absf(dir.z), 0.01)
		var run := (length + PLATE_POINT / maxf(absf(dir.z), 0.01)) - start
		var line := _add_box("FoulLine", Vector3(0.12, 0.03, run), corner + dir * (start + run * 0.5) + Vector3(0, CHALK_TOP - 0.015, 0), CHALK)
		line.look_at_from_position(line.position, line.position + dir, Vector3.UP)
		# Yellow, standing well above the wall, with a screen fin on the fair side.
		var tall := FieldLayout.fence_height(side * _tuning.foul_line_angle, _tuning) + 13.0
		var pole := _add_box("FoulPole", Vector3(0.35, tall, 0.35), dir * length + Vector3(0, tall * 0.5, 0), FOUL_POLE)
		pole.name = "FoulPole"
		var fair := (FieldLayout.direction_for_spray(side * (_tuning.foul_line_angle - 5.0)) - dir).normalized()
		var fin := _add_box("FoulPoleScreen", Vector3(0.06, tall * 0.6, 1.1), pole.position + fair * 0.6 + Vector3(0, tall * 0.15, 0), FOUL_POLE)
		fin.look_at_from_position(fin.position, fin.position + fair, Vector3.UP)


func _build_fence() -> void:
	var segments := 72
	var angle := _tuning.foul_line_angle
	var wall_color := _park.outfield_wall_color if _park != null else WALL
	var cap_color := _park.accent_color if _park != null else WALL_CAP
	var style: StringName = _park.wall_style if _park != null else &"padded"
	var wall_mat: Material = _mat(wall_color)
	match style:
		&"ivy":
			wall_mat = _surface(wall_color, GRASS_TEX, GRASS_NORMAL, 0.385, 1.2, 0.0, _web_halo)
			wall_mat.set_shader_parameter("detail_strength", 1.3)
			wall_mat.set_shader_parameter("vertical_uv", true)
		&"brick", &"stone", &"wood", &"rock", &"marble":
			wall_mat = StadiumSurfaces.material(style, wall_color, false, 0.6)
		&"iron", &"rusted":
			wall_mat = StadiumSurfaces.material(&"steel", wall_color, false, 0.7)
		&"ice":
			wall_mat = StadiumSurfaces.material(&"marble", wall_color.lerp(Color(0.8, 0.92, 1.0), 0.5), false, 0.8)
		&"glass":
			var glass := StandardMaterial3D.new()
			glass.albedo_color = Color(wall_color.lerp(Color(0.2, 0.7, 0.8), 0.5), 0.6)
			glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			glass.emission_enabled = true
			glass.emission = wall_color.lerp(Color(0.2, 0.7, 0.8), 0.6)
			glass.emission_energy_multiplier = 0.7
			glass.roughness = 0.05
			wall_mat = glass
	var cap_mat: Material = _mat(cap_color)
	if style == &"neon":
		cap_mat = Stadium.glow(cap_color, 2.2)
	var stripe := _park.wall_stripe if _park != null else Color(0, 0, 0, 0)
	var stripe_mat: Material = null
	if stripe.a > 0.0:
		stripe_mat = Stadium.glow(stripe, _park.wall_stripe_glow) if _park.wall_stripe_glow > 0.0 else _mat(stripe)
	# Group the 72 padded panels, caps, seams and sections of warning track
	# into four draws. Use the same per-segment fence coordinates as desktop.
	var walls: Array[Transform3D] = []
	var caps: Array[Transform3D] = []
	var seams: Array[Transform3D] = []
	var tracks: Array[Transform3D] = []
	for i in segments:
		var a0 := lerpf(-angle, angle, float(i) / segments)
		var a1 := lerpf(-angle, angle, float(i + 1) / segments)
		var p0 := FieldLayout.direction_for_spray(a0) * FieldLayout.fence_distance(a0, _tuning)
		var p1 := FieldLayout.direction_for_spray(a1) * FieldLayout.fence_distance(a1, _tuning)
		var mid := (p0 + p1) * 0.5
		var length := p0.distance_to(p1) + 0.2
		var h := FieldLayout.fence_height((a0 + a1) * 0.5, _tuning)
		var inward := -mid.normalized() * 2.2
		if _web_halo:
			var face := Basis.looking_at((p1 - p0).cross(Vector3.UP), Vector3.UP)
			walls.append(Transform3D(face * Basis.from_scale(Vector3(length, h, 0.5)), mid + Vector3.UP * h * 0.5))
			caps.append(Transform3D(face * Basis.from_scale(Vector3(length, 0.25, 0.6)), mid + Vector3.UP * h))
			if i % 2 == 0:
				seams.append(Transform3D(face * Basis.from_scale(Vector3(0.08, h * 0.96, 0.54)), p0 + Vector3.UP * h * 0.5))
			tracks.append(Transform3D(face * Basis.from_scale(Vector3(length, 0.02, 4.4)), mid + inward + Vector3.UP * (TRACK_TOP - 0.01)))
			continue
		var wall := _add_box("Wall", Vector3(length, h, 0.5), mid + Vector3(0, h * 0.5, 0), WALL)
		wall.look_at_from_position(wall.position, wall.position + (p1 - p0).cross(Vector3.UP), Vector3.UP)
		wall.material_override = wall_mat
		var cap := _add_box("WallCap", Vector3(length, 0.25, 0.6), mid + Vector3(0, h, 0), cap_color)
		cap.rotation = wall.rotation
		cap.material_override = cap_mat
		if stripe_mat != null:
			var band := _add_box("WallStripe", Vector3(length, minf(0.3, h * 0.1), 0.54), mid + Vector3(0, h * 0.68, 0), stripe)
			band.rotation = wall.rotation
			band.material_override = stripe_mat
		if style in [&"padded", &"neon"] and i % 2 == 0:
			# Pad seams.
			var seam := _add_box("PadSeam", Vector3(0.08, h * 0.96, 0.54), p0 + Vector3(0, h * 0.5, 0), wall_color.darkened(0.35))
			seam.rotation = wall.rotation
		if style == &"ice":
			for k in 3:
				var icicle := MeshInstance3D.new()
				var cone := CylinderMesh.new()
				cone.top_radius = 0.12
				cone.bottom_radius = 0.0
				cone.height = 0.5 + 0.4 * ((i + k) % 3)
				icicle.mesh = cone
				icicle.material_override = Stadium.glow(Color(0.85, 0.95, 1.0), 0.3)
				icicle.position = p0.lerp(p1, (k + 0.5) / 3.0) + Vector3(0, h - cone.height * 0.5, 0) - mid.normalized() * 0.3
				add_child(icicle)
		if style == &"iron":
			# Riveted plate seams.
			for band in [0.35, 0.7]:
				var seam := _add_box("Seam", Vector3(length, 0.12, 0.56), mid + Vector3(0, h * band, 0), wall_color.lightened(0.25))
				seam.rotation = wall.rotation
		if style == &"rusted":
			_rust(i, p0, p1, h, wall.rotation, wall_color)
		# Warning track: a band of dirt in front of the wall.
		var track := _add_box("WarningTrack", Vector3(length, 0.02, 4.4), mid + inward + Vector3(0, TRACK_TOP - 0.01, 0), DIRT)
		track.rotation = wall.rotation
		track.material_override = _dirt_mat
	if _web_halo:
		_pads = _padding(wall_color, false)
		wall_mat = _pads
		cap_mat = _padding(cap_color, true)
		Stadium.WebHalo.boxes(self, "Wall", walls, wall_mat)
		Stadium.WebHalo.boxes(self, "WallCap", caps, cap_mat)
		Stadium.WebHalo.boxes(self, "PadSeam", seams, _mat(wall_color.darkened(0.35)))
		Stadium.WebHalo.boxes(self, "WarningTrack", tracks, _dirt_mat)


## A rusted iron plate (the foundry's wall): plate seams across and up,
## rivet rows along them, and rust blotches bleeding down the face in
## orange and brown, different on every plate.
func _rust(i: int, p0: Vector3, p1: Vector3, h: float, rot: Vector3, iron: Color) -> void:
	var length := p0.distance_to(p1)
	var out := -((p0 + p1) * 0.5).normalized()
	var seam_color := iron.lightened(0.18)
	for band: float in [0.33, 0.66]:
		var seam := _add_box("Seam", Vector3(length, 0.1, 0.54), (p0 + p1) * 0.5 + Vector3(0, h * band, 0), seam_color)
		seam.rotation = rot
	var post := _add_box("Seam", Vector3(0.12, h, 0.54), p0 + Vector3(0, h * 0.5, 0), seam_color)
	post.rotation = rot
	for k in 6:
		for band: float in [0.33, 0.66]:
			var rivet := _add_box("Rivet", Vector3(0.1, 0.1, 0.58), p0.lerp(p1, (k + 0.5) / 6.0) + Vector3(0, h * band + 0.12, 0), seam_color.lightened(0.15))
			rivet.rotation = rot
	# Rust: a steady pseudo-random pick per plate.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 * (i + 3)
	# Most plates carry a patch or two; some are clean iron.
	for k in rng.randi_range(0, 2):
		var t := rng.randf_range(0.2, 0.8)
		var y := rng.randf_range(0.45, 0.85) * h
		var w := rng.randf_range(0.5, 1.2)
		var tall := rng.randf_range(0.3, 0.7)
		var rust := Color(0.42, 0.2, 0.09).lerp(Color(0.3, 0.15, 0.08), rng.randf())
		var at := p0.lerp(p1, t) + out * 0.02
		var blotch := _add_box("Rust", Vector3(w, tall, 0.52), at + Vector3(0, y, 0), rust)
		blotch.rotation = rot
		# Drips running down from it.
		for d in rng.randi_range(0, 2):
			var drip_len := rng.randf_range(0.5, y - tall * 0.5)
			var drip := _add_box("Rust", Vector3(rng.randf_range(0.06, 0.16), drip_len, 0.515), p0.lerp(p1, t + rng.randf_range(-0.04, 0.04)) + out * 0.02 + Vector3(0, y - tall * 0.5 - drip_len * 0.5, 0), rust.darkened(0.2))
			drip.rotation = rot


## Day: sun and a painted sky. Night: floodlights from high over the
## infield under a dark sky, with glow so the lamps bloom. Dome: the same
## floods, brighter fill, no sky at all.
## Sky looks, from the parks' sheets: [sky top, horizon, sun color, sun
## elevation (deg), sun yaw (deg), sun energy, ambient energy]. The sun
## stays behind home plate, as on the sheets, so the field is lit warm
## from the batter's side.
const SKIES := {
	&"day": [Color(0.2, 0.45, 0.82), Color(0.72, 0.84, 0.95), Color(1.0, 0.96, 0.9), -48.0, 35.0, 1.0, 0.3],
	&"golden": [Color(0.3, 0.46, 0.78), Color(1.0, 0.76, 0.5), Color(1.0, 0.84, 0.62), -34.0, 25.0, 1.05, 0.3],
	&"sunset": [Color(0.32, 0.24, 0.55), Color(1.0, 0.58, 0.4), Color(1.0, 0.76, 0.58), -26.0, 15.0, 1.0, 0.32],
	&"dusk": [Color(0.1, 0.1, 0.3), Color(0.95, 0.5, 0.45), Color(1.0, 0.7, 0.55), -12.0, 10.0, 0.35, 0.45],
	&"underwater": [Color(0.02, 0.18, 0.3), Color(0.1, 0.55, 0.62), Color(0.7, 0.95, 1.0), -70.0, 20.0, 0.8, 0.4],
	&"night": [Color(0.01, 0.015, 0.05), Color(0.09, 0.1, 0.2), Color(1.0, 0.96, 0.88), -72.0, 15.0, 0.0, 0.4],
}


## Where each sky kind sits on the Binbun sky's day-night blend (1 noon,
## 0 sunset, -1 night with stars).
const SKY_BLEND := {&"day": 1.0, &"golden": 0.45, &"sunset": 0.12, &"dusk": -0.15, &"night": -1.0}
const SKY_DIR := "res://assets/BinbunSky/src/material/"


## The park's painted sky (its sky_preset from the owner's Binbun Skies
## pack) at its time of day, or null for the plain gradient (no preset,
## a roof, the underwater dome). Its own copy: the blend is per park.
static func sky_material(park: StadiumDef, web: bool = WebProfile.enabled()) -> ShaderMaterial:
	if web or park == null or park.sky_preset == "" or park.is_roofed() or not SKY_BLEND.has(park.sky_kind()):
		return null
	var path := SKY_DIR + park.sky_preset + ".tres"
	if not ResourceLoader.exists(path):
		return null
	var m: ShaderMaterial = (load(path) as ShaderMaterial).duplicate()
	# Fixed time of day (not from the sun light: our sun sits behind home
	# plate for the field's sake, not where the sky's sun would be).
	m.set_shader_parameter("use_directional_light", false)
	m.set_shader_parameter("day_night_mix", SKY_BLEND[park.sky_kind()])
	return m


## The sky's color at the horizon, for the haze the land fades into and
## the ambient light: the painted sky's own (as its shader mixes it at
## eye level), else the SKIES table's.
static func horizon_for(park: StadiumDef, web: bool = WebProfile.enabled()) -> Color:
	var kind: StringName = park.sky_kind() if park != null else &"day"
	var m := sky_material(park, web)
	if m == null:
		return SKIES.get(kind, SKIES[&"day"])[1]
	var blend: float = SKY_BLEND[kind]
	var day: Color = m.get_shader_parameter("horizon_day")
	var sunset: Color = m.get_shader_parameter("horizon_sunset")
	var night: Color = m.get_shader_parameter("horizon_night")
	var c := sunset.lerp(day, clampf(blend, 0.0, 1.0))
	return night.lerp(c, pow(clampf(1.0 + blend, 0.0, 1.0), 4.0))


## The park's sky (see SKIES) and its light: the sun low and warm at golden
## hour and sunset; floodlights (and a softer fill) whenever the lights are
## on, at dusk and night, with glow so lamps bloom. Dome: floods, no sky.
func _build_lighting(web: bool) -> void:
	var lights_on := _park != null and _park.night
	var roof := _park != null and _park.is_roofed()
	var kind: StringName = _park.sky_kind() if _park != null else &"day"
	var look: Array = SKIES.get(kind, SKIES[&"day"])
	if float(look[5]) > 0.0 and not roof:
		var sun := DirectionalLight3D.new()
		sun.name = "Sun"
		sun.rotation_degrees = Vector3(look[3], look[4], 0)
		sun.light_energy = look[5]
		sun.light_color = look[2]
		sun.shadow_enabled = not lights_on and not web
		add_child(sun)
	if lights_on or roof:
		var flood := DirectionalLight3D.new()
		flood.name = "Floodlights"
		flood.rotation_degrees = Vector3(-46, -51, 0) if _web_halo else Vector3(-72, 15, 0)
		flood.light_energy = 1.0 if kind == &"night" or roof else 0.75
		flood.light_color = Color(1.0, 0.96, 0.88)
		if _web_halo:
			flood.light_energy = 1.25
			flood.light_color = Color("ffdfb8")
		flood.shadow_enabled = not web
		flood.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		add_child(flood)
		var fill := DirectionalLight3D.new()
		fill.name = "FloodFill"
		fill.rotation_degrees = Vector3(-24, 144, 0) if web else Vector3(-60, 200, 0)
		fill.light_energy = 1.52 if web else 0.45
		fill.light_color = Color(0.51, 0.81, 1.0) if web else Color(0.92, 0.95, 1.0)
		fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		add_child(fill)
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	var sky := Sky.new()
	if web:
		sky.radiance_size = Sky.RADIANCE_SIZE_32
	var painted := sky_material(_park, web)
	if _web_halo:
		var dusk := ShaderMaterial.new()
		dusk.shader = preload("res://presentation/stadium/afterglow.gdshader")
		sky.sky_material = dusk
	elif painted != null:
		sky.sky_material = painted
	else:
		var sky_mat := ProceduralSkyMaterial.new()
		sky_mat.sky_top_color = Color("161851") if web else look[0]
		sky_mat.sky_horizon_color = Color("ff745b") if web else look[1]
		sky_mat.sky_curve = 0.19 if web else 0.12
		sky_mat.ground_bottom_color = (look[1] as Color).darkened(0.7)
		sky_mat.ground_horizon_color = look[1]
		sky_mat.sun_angle_max = 20.0
		sky.sky_material = sky_mat
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	# Ambient from a soft neutral of the horizon, not the blue sky dome, so
	# the grass stays green rather than mint.
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = horizon_for(_park, web).lerp(Color(0.85, 0.85, 0.8), 0.6)
	environment.ambient_light_energy = look[6]
	if web:
		environment.ambient_light_color = Color(0.72, 0.65, 1.0)
		environment.ambient_light_energy = 0.46
	if lights_on or roof:
		environment.glow_enabled = not web
		environment.glow_intensity = 0.6
		environment.glow_hdr_threshold = 1.2
	if kind == &"night" or roof:
		environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		environment.ambient_light_color = Color(0.55, 0.6, 0.75) if not roof else Color(0.7, 0.7, 0.75)
		environment.ambient_light_energy = 0.4 if not roof else 0.5
	if roof:
		environment.background_mode = Environment.BG_COLOR
		environment.background_color = Color(0.05, 0.05, 0.07)
	# The lighting pass: a filmic curve a little under 1 so whites and the
	# saturated club colors stop clipping, ambient occlusion where the
	# stands' rows, chairs and decks meet (Forward+ only), and a touch of
	# contrast rather than extra saturation.
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR if web else Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 1.0 if web else 0.92
	environment.tonemap_white = 6.0
	environment.ssao_enabled = not web
	environment.ssao_radius = 1.4
	environment.ssao_intensity = 1.6
	environment.ssao_light_affect = 0.15
	environment.adjustment_enabled = not web
	environment.adjustment_saturation = 0.96
	environment.adjustment_contrast = 1.1
	env.environment = environment
	add_child(env)


## Gives each infield surface its pull toward the camera (LAYER_PULL, the
## longest matching name prefix): the field's own materials get a copy
## with the pull set, the flat marks a chalk material in their color.
func _layer_surfaces() -> void:
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		var pull := -1.0
		var best := 0
		for prefix: String in LAYER_PULL:
			if String(mi.name).begins_with(prefix) and prefix.length() > best:
				best = prefix.length()
				pull = LAYER_PULL[prefix]
		if pull < 0.0:
			continue
		var m := mi.material_override
		if m is ShaderMaterial and (m as ShaderMaterial).shader in [SURFACE, WEB_SURFACE]:
			var copy: ShaderMaterial = m.duplicate()
			copy.set_shader_parameter("pull", pull)
			mi.material_override = copy
		elif m is BaseMaterial3D:
			var chalk := ShaderMaterial.new()
			chalk.shader = CHALK_SHADER
			chalk.set_shader_parameter("albedo", (m as BaseMaterial3D).albedo_color)
			chalk.set_shader_parameter("roughness_value", (m as BaseMaterial3D).roughness)
			chalk.set_shader_parameter("pull", pull)
			mi.material_override = chalk


## Flat dirt or grass disc (thin cylinder) at a world position.
func _add_disc(node_name: String, radius: float, pos: Vector3, material: Material, height: float = 0.02) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 48
	mi.mesh = cyl
	mi.material_override = material
	mi.position = pos
	mi.name = node_name
	add_child(mi)
	return mi


## Project a few capsules on the local tangent to the outfield wall.
## Only the wall camera supplies a player, so no shadow-map pass is needed.
func wall_shadow(actor: ActorView = null) -> void:
	if _pads == null:
		return
	if actor == null:
		_pads.set_shader_parameter("cast_strength", 0.0)
		return
	var foot := actor.global_position
	var angle := FieldLayout.spray_angle_of(foot)
	var distance := FieldLayout.fence_distance(angle, _tuning) - foot.length()
	var strength := 1.0 - smoothstep(1.75, 3.3, distance)
	_pads.set_shader_parameter("cast_strength", strength)
	if strength <= 0.0:
		return
	var normal := foot.normalized()
	var tangent := normal.cross(Vector3.UP)
	var joints := PackedVector2Array()
	for p in actor.shadow_joints():
		var depth := distance - (p - foot).dot(normal)
		joints.append(Vector2(tangent.dot(p) + depth * 0.31, p.y - depth * 0.49))
	_pads.set_shader_parameter("tangent_axis", tangent)
	_pads.set_shader_parameter("joints", joints)


static func _padding(color: Color, rail: bool) -> ShaderMaterial:
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://presentation/stadium/padding.gdshader")
	skin.set_shader_parameter("dye", color)
	skin.set_shader_parameter("rail", rail)
	return skin


static func _surface(color: Color, tex: Texture2D, normal_path: String, mid: float, tile: float, stripes: float, web: bool = WebProfile.enabled()) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	if web:
		m.shader = WEB_SURFACE
		color *= Color(1, 0.96, 0.65) if stripes > 0.0 else Color(1, 0.89, 0.7)
	else:
		m.shader = SURFACE
		m.set_shader_parameter("detail_normal", load(normal_path))
	m.set_shader_parameter("base_color", color)
	m.set_shader_parameter("detail", tex)
	m.set_shader_parameter("detail_mid", mid)
	m.set_shader_parameter("tile", tile)
	m.set_shader_parameter("stripe_strength", stripes)
	return m


## Swaps a box for the owner's Meshy model of it (when present): the model
## stretched to the box's size and sitting where it sat. `flat`: the model
## stands upright (its face along Z) and is laid down onto it.
func _wear_model(mi: MeshInstance3D, path: String, size: Vector3, flat: bool = false) -> void:
	if _web_halo or not ResourceLoader.exists(path):
		return
	var scene: Node = (load(path) as PackedScene).instantiate()
	var src: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var mesh := src.mesh
	scene.free()
	var turn := Basis(Vector3.RIGHT, -PI * 0.5) if flat else Basis.IDENTITY
	var box := mesh.get_aabb()
	# The model's extent once turned (axis-aligned).
	var ext := (turn * box.size).abs()
	var lo := turn * box.position
	var hi := turn * box.end
	var low := Vector3(minf(lo.x, hi.x), minf(lo.y, hi.y), minf(lo.z, hi.z))
	var k := Vector3(size.x / maxf(ext.x, 0.0001), size.y / maxf(ext.y, 0.0001), size.z / maxf(ext.z, 0.0001))
	var holder := MeshInstance3D.new()
	holder.name = "Model"
	holder.mesh = mesh
	# Centred on the box, its base on the box's bottom.
	var centre := (low + ext * 0.5) * k
	holder.transform = Transform3D(Basis.from_scale(k) * turn, -Vector3(centre.x, low.y * k.y + size.y * 0.5, centre.z))
	mi.add_child(holder)
	mi.mesh = null


func _add_box(node_name: String, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = _mat(color)
	mi.position = pos
	mi.name = node_name
	add_child(mi)
	return mi


static func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	return m
