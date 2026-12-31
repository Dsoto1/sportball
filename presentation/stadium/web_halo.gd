extends RefCounted
## The Halo Dome's browser scenery. The same box mesh carries the stepped
## skyline, ivory fins, gold trim, trunks and the lamps above the falls.
## Transforms and colors are batched per material, never per prop.

const FALL := preload("res://presentation/stadium/modules/waterfalls_module.gd")
const IVORY := Color("ffecc9")
const VIOLET := Color("392476")
const GLASS := Color("17193d")
const GOLD := Color("ffab38")

var _solid: Array[Transform3D] = []
var _colors: Array[Color] = []
var _lamps: Array[Transform3D] = []
var _glare: Array[Transform3D] = []
var _city: Array[Transform3D] = []


func build(stadium: Stadium, home: TeamDef, away: TeamDef) -> void:
	# Fold the dugouts' plain boxes into the same painted batch.
	for dugout: Node3D in stadium.find_children("Dugout_*", "Node3D", false, false):
		if not dugout.is_queued_for_deletion():
			_collect_trim(dugout)
	# Keep working screens, team branding, the overhead ring and hovercars.
	for piece in stadium.def.pieces:
		if piece != null and piece.kind in [&"centerpiece", &"slogan_board", &"halo", &"flying_craft", &"wall_art", &"water"]:
			StadiumModules.build(stadium, piece, home, away)
			if piece.kind == &"centerpiece":
				# The centerpiece creates one local frame for its screen.
				var board := stadium.get_child(-1) as Node3D
				_collect_trim(board)
				board.scale *= 0.84
				_marquee(board.transform)
				var sign := stadium.label("HALO DOME", 156, Color("ffdd81"), board)
				sign.pixel_size = 0.023
				sign.position = Vector3(0, 22.2, 2.4)
				sign.outline_size = 17
				sign.outline_modulate = Color("31173d")
	var root := Node3D.new()
	root.name = "HaloTerraces"
	stadium.add_child(root)
	var water := ShaderMaterial.new()
	water.shader = preload("res://presentation/stadium/spillway.gdshader")
	_colonnade(stadium)
	for side: float in [-1.0, 1.0]:
		_cascade(root, stadium, side, water)
		for a: float in [11.0, 23.0, 27.0, 33.0, 39.0, 44.0]:
			_palm(stadium, side * a)
		for a: float in [12.0, 28.0, 40.0, 63.0, 107.0, 145.0]:
			_tower(stadium, side * a)
		for a: float in [16.0, 48.0, 85.0, 125.0]:
			_lights(stadium, side * a)
	_skyline(stadium, root)
	_loges(stadium)
	var leaves := ShaderMaterial.new()
	leaves.shader = preload("res://presentation/stadium/frond.gdshader")
	boxes(root, "Palms", _palms, leaves, [], _fan())
	var glare := ShaderMaterial.new()
	glare.shader = preload("res://presentation/stadium/flood_glare.gdshader")
	var plane := QuadMesh.new()
	plane.size = Vector2(46.0, 32.0)
	boxes(root, "FloodGlow", _glare, glare, [], plane)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://presentation/stadium/deco.gdshader")
	boxes(root, "Deco", _solid, paint, _colors)
	boxes(root, "Marquee", _lamps, Stadium.glow(Color("fff2bc"), 2.6))


## Only static, opaque, untextured trim directly under a local frame.
## Emblems, lamps, labels and the changing video board stay independent.
func _collect_trim(frame: Node3D) -> void:
	for part: MeshInstance3D in frame.find_children("*", "MeshInstance3D", false, false):
		var box := part.mesh as BoxMesh
		var paint := part.material_override as StandardMaterial3D
		if box == null or paint == null or part.get_child_count() != 0:
			continue
		if paint.emission_enabled or paint.albedo_texture != null or paint.albedo_color.a < 1.0:
			continue
		_block(frame.transform * part.transform, Vector3.ZERO, box.size, paint.albedo_color)
		part.free()


## A local frame with +Z facing home, seated beyond the last row.
func _frame(stadium: Stadium, angle: float, setback: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -deg_to_rad(angle)), Scenery.behind(stadium, angle, setback))


func _block(at: Transform3D, center: Vector3, size: Vector3, color: Color) -> void:
	_solid.append(at * Transform3D(Basis.from_scale(size), center))
	_colors.append(color)


func _lamp(at: Transform3D, center: Vector3, size: Vector3) -> void:
	_lamps.append(at * Transform3D(Basis.from_scale(size), center))


## A glowing semicircular arch over the live screen, with a recessed
## violet fan behind the club crest. The crest itself stays a team asset.
func _marquee(at: Transform3D) -> void:
	for side: float in [-1.0, 1.0]:
		_block(at, Vector3(side * 19.5, -6, -1.8), Vector3(3.8, 32, 3.8), IVORY)
		_block(at, Vector3(side * 19.5, -6, 0.16), Vector3(0.75, 32, 0.18), GOLD)
		_block(at, Vector3(side * 19.5, 10, -1.8), Vector3(5, 2, 4.5), GOLD)
	var spring := at.translated_local(Vector3(0, 10, -1.8))
	for i in 32:
		var angle := PI * ((i + 0.5) / 32.0 - 0.5)
		var rad := spring.rotated_local(Vector3.BACK, angle)
		_block(rad, Vector3(0, 19.5, 0), Vector3(2.2, 3.8, 3.8), IVORY)
		_block(rad, Vector3(0, 18.5, 2), Vector3(2.1, 0.9, 0.5), GOLD)
		_lamp(rad, Vector3(0, 20.6, 2), Vector3(2.1, 0.35, 0.5))
		_block(rad, Vector3(0, 8.9, -2.8), Vector3(1.9, 17.9, 0.4), VIOLET)
		if i % 2 == 0:
			_block(rad, Vector3(0, 14, -2.1), Vector3(0.55, 8.0, 0.3), GOLD)
	_lamp(spring, Vector3(0, 19.5, 2.2), Vector3(2.0, 4.6, 0.8))


## A curved hotel promenade beyond the seats. Vary the height along
## the outfield so the spillways and marquee remain unobstructed.
func _colonnade(s: Stadium) -> void:
	for angle in range(-78, 79, 4):
		if abs(angle) < 12:
			continue
		var at := _frame(s, angle, 12.0)
		var width := at.origin.length() * deg_to_rad(4.0)
		var h := s.stand_top(angle).y + 9.0
		_block(at, Vector3(0, h * 0.5, 0), Vector3(width + 1.8, h, 8), VIOLET)
		_block(at, Vector3(0, h, 0), Vector3(width + 2.2, 1.0, 9), GOLD)
		_block(at, Vector3(0, h - 4, 4), Vector3(width + 1.8, 5.5, 0.4), GLASS)
		_block(at, Vector3(0, h - 7.0, 4), Vector3(width + 1.8, 1, 1), IVORY)
		_block(at, Vector3(0, h * 0.5, 4.5), Vector3(1.0, h, 1.4), IVORY)
		_lamp(at, Vector3(0, h - 4, 5.3), Vector3(0.3, 3.8, 0.4))


func _tower(s: Stadium, angle: float) -> void:
	var at := _frame(s, angle, 17.0)
	var h := s.stand_top(angle).y + s.rng.randf_range(20.0, 37.0)
	_block(at, Vector3(0, h * 0.5, 0), Vector3(13, h, 10), GLASS)
	for side: float in [-1.0, 1.0]:
		_block(at, Vector3(side * 6, h * 0.45, 0), Vector3(4, h * 0.9, 13), VIOLET)
		for x: float in [4.5, 6.5]:
			_block(at, Vector3(side * x, h * 0.45, 6.6), Vector3(0.5, h * 0.9, 0.5), IVORY)
		_lamp(at, Vector3(side * 2.5, h * 0.5, 5.1), Vector3(0.35, h, 0.5))
	for i in 3:
		_block(at, Vector3(0, h + 1.5 * i, 0), Vector3(13 - 4 * i, 1.6, 11 - i * 3), GOLD)
	_lamp(at, Vector3(0, h + 6, 0), Vector3(0.5, 6, 0.5))


func _lights(s: Stadium, angle: float) -> void:
	var at := _frame(s, angle, 5.0)
	var h := maxf(s.stand_top(angle).y + 11.0, 32.0)
	_glare.append(at.translated_local(Vector3(0, h, 2.5)))
	_block(at, Vector3(0, h * 0.5, 0), Vector3(1.6, h, 1.6), VIOLET)
	_block(at, Vector3(0, h * 0.5, 0.8), Vector3(0.6, h, 0.2), GOLD)
	_block(at, Vector3(0, h, 0), Vector3(8.4, 5.6, 1), GOLD)
	_block(at, Vector3(0, h, 0.5), Vector3(8, 5.2, 0.4), GLASS)
	for row in 3:
		for col in 5:
			_lamp(at, Vector3((col - 2) * 1.55, h + (row - 1) * 1.65, 0.8), Vector3(1.2, 1.2, 0.3))


func _cascade(root: Node3D, s: Stadium, side: float, water: Material) -> void:
	var deck := Node3D.new()
	root.add_child(deck)
	deck.transform = _frame(s, side * 17.5, 5.0)
	for i in 3:
		var y := 22.0 - i * 5.6
		var z := float(i * 3)
		var width := 22.0 + i * 3.0
		_block(deck.transform, Vector3(0, y * 0.5, z - 3.0), Vector3(width, y, 6), IVORY)
		_block(deck.transform, Vector3(0, y, z - 0.5), Vector3(width + 1.0, 0.7, 2), GOLD)
		FALL._sheet(deck, water, 0.0, z + 0.6, width * 0.94, y + 0.3, y - 5.6)


## Curved, split fronds share one mesh. The UVs carry bend weight and
## the frond index, so a light breeze only moves the loose ends.
static var _crown: ArrayMesh
var _palms: Array[Transform3D] = []


func _palm(s: Stadium, angle: float) -> void:
	var at := _frame(s, angle, 1.4)
	var h := s.stand_top(angle).y + s.rng.randf_range(14.0, 22.0)
	_block(at, Vector3(0, h * 0.5, 0), Vector3(0.48, h, 0.48), Color("673636"))
	_lamp(at, Vector3(0.21, h * 0.48, 0.24), Vector3(0.065, h * 0.95, 0.08))
	_palms.append(at.translated_local(Vector3.UP * h).rotated_local(Vector3.UP, angle))


static func _fan() -> ArrayMesh:
	if _crown != null:
		return _crown
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 13:
		var dir := Vector3.BACK.rotated(Vector3.UP, i * 2.4)
		var side := dir.cross(Vector3.UP)
		var rise := 6.6 + 3.5 * sin(i * 4.0)
		for k in 8:
			for sign_x: float in [-1.0, 1.0]:
				for corner: int in [0, 1, 2, 2, 1, 3]:
					var u := float(k + corner % 2) / 8.0
					var w := float(corner >> 1) * sin(u * PI)
					var length := u * (6.7 - 1.3 * sin(i * 4.0))
					var leaf := dir * length + Vector3.UP * (rise * u - 8.8 * u * u)
					leaf += (side * sign_x * 0.86 + Vector3.DOWN * 0.56 + dir * (0.16 + (corner % 2) * 0.39)) * w
					st.set_uv(Vector2(u, i + w * 0.9))
					st.add_vertex(leaf)
	st.index()
	_crown = st.commit()
	return _crown


## Add stepped loges between the spillways and the main bowl. The rows
## use the same crowd atlas, club palette and reactions as the bleachers.
func _loges(s: Stadium) -> void:
	var seats: Array[Vector3] = []
	for side: float in [-1.0, 1.0]:
		for degree in range(24, 34, 2):
			var at := _frame(s, side * (degree + 1), 0.0)
			var span := at.origin.length() * deg_to_rad(2.0)
			for row in 8:
				var h := 4.7 + row * 0.61
				var z := 3.6 - row * 0.81
				_block(at, Vector3(0, h - 0.64, z), Vector3(span + 0.25, 1.2, 0.86), VIOLET)
				for seat in 6:
					seats.append(at * Vector3((seat - 2.5) * span / 6.0, h, z))
			_block(at, Vector3(0, 10.8, -2.3), Vector3(span + 0.43, 0.56, 1.4), GOLD)
			_lamp(at, Vector3(0, 10.58, -1.6), Vector3(span + 0.35, 0.14, 0.14))
	s.add_fans(seats, "CrowdLoges")


func _skyline(s: Stadium, root: Node3D) -> void:
	# Low hotels form the street behind the promenade, with a second
	# staggered line of much taller, more distant buildings beyond.
	for i in 48:
		var angle := TAU * i / 48.0
		var pos := Stadium.FIELD_CENTER + Vector3(sin(angle), 0, -cos(angle)) * 210.0
		var size := Vector3(30, s.rng.randf_range(19, 29), 15)
		var basis := Basis(Vector3.UP, -angle) * Basis.from_scale(size)
		_city.append(Transform3D(basis, pos + Vector3.UP * size.y * 0.5))
	for i in 110:
		var angle := TAU * i / 110.0
		var pos := Stadium.FIELD_CENTER + Vector3(sin(angle), 0, -cos(angle)) * s.rng.randf_range(260, 530)
		var size := Vector3(s.rng.randf_range(17, 40), s.rng.randf_range(32, 117), 25)
		_city.append(Transform3D(Basis.from_scale(size), pos + Vector3.UP * size.y * 0.5))
	var city := ShaderMaterial.new()
	city.shader = Stadium.SKYLINE_SHADER
	city.set_shader_parameter("wall_color", s.def.skyline_color)
	city.set_shader_parameter("window_color", s.def.window_color)
	city.set_shader_parameter("haze_color", Color("e2779c"))
	city.set_shader_parameter("haze_start", 120.0)
	city.set_shader_parameter("haze_end", 550.0)
	boxes(root, "Skyline", _city, city)


static func boxes(parent: Node, label: String, transforms: Array[Transform3D], material: Material, colors: Array[Color] = [], mesh: Mesh = null) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.mesh = mesh if mesh != null else BoxMesh.new()
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		if mm.use_colors:
			mm.set_instance_color(i, colors[i])
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = mm
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
