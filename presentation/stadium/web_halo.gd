extends RefCounted
## The Halo Dome's browser scenery. The same box mesh carries the stepped
## skyline, ivory fins, gold trim, palms and the lamps above the falls.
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
		if piece != null and piece.kind in [&"centerpiece", &"slogan_board", &"halo", &"flying_craft", &"wall_art", &"planters", &"water"]:
			StadiumModules.build(stadium, piece, home, away)
			if piece.kind == &"centerpiece":
				# The centerpiece creates one local frame for its screen.
				var board := stadium.get_child(-1) as Node3D
				_collect_trim(board)
				_marquee(board.transform)
	var root := Node3D.new()
	root.name = "HaloTerraces"
	stadium.add_child(root)
	var water := FALL._water(&"water", true)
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
	var glare := ShaderMaterial.new()
	glare.shader = preload("res://presentation/stadium/flood_glare.gdshader")
	var plane := QuadMesh.new()
	plane.size = Vector2(30.0, 20.0)
	boxes(root, "FloodGlow", _glare, glare, [], plane)
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.65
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
	var h := s.stand_top(angle).y + s.rng.randf_range(26.0, 46.0)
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
	var h := maxf(s.stand_top(angle).y + 11.0, 36.0)
	_glare.append(at.translated_local(Vector3(0, h, 1.15)))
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
	deck.transform = _frame(s, side * 18.5, 8.0)
	for i in 3:
		var y := 20.0 - i * 5.0
		var z := float(i * 3)
		var width := 18.0 + i * 3.0
		_block(deck.transform, Vector3(0, y * 0.5, z - 3.0), Vector3(width, y, 6), IVORY)
		_block(deck.transform, Vector3(0, y, z - 0.5), Vector3(width + 1.0, 0.7, 2), GOLD)
		FALL._sheet(deck, water, 0.0, z + 0.6, width * 0.66, y + 0.3, y - 5.0)


func _palm(s: Stadium, angle: float) -> void:
	var at := _frame(s, angle, 2.0)
	var h := s.stand_top(angle).y + s.rng.randf_range(12.0, 19.0)
	_block(at, Vector3(0, h * 0.5, 0), Vector3(0.75, h, 0.75), Color("835344"))
	for i in 8:
		var direction := Basis(Vector3.UP, TAU * i / 8.0)
		var tip := Transform3D(direction.rotated(direction.x, 0.38 if i % 2 else -0.12), Vector3.UP * h)
		var green := Color("317d56") if i % 2 else Color("62a34c")
		_block(at * tip, Vector3(0, 0, 1.4), Vector3(1.2, 0.38, 3), green)
		tip = tip.translated_local(Vector3(0, 0, 2.7)).rotated_local(Vector3.RIGHT, 0.65)
		_block(at * tip, Vector3(0, 0, 1), Vector3(0.78, 0.36, 2.4), green)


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
		var size := Vector3(s.rng.randf_range(17, 40), s.rng.randf_range(25, 92), 25)
		_city.append(Transform3D(Basis.from_scale(size), pos + Vector3.UP * size.y * 0.5))
	var city := ShaderMaterial.new()
	city.shader = Stadium.SKYLINE_SHADER
	city.set_shader_parameter("wall_color", s.def.skyline_color)
	city.set_shader_parameter("window_color", s.def.window_color)
	city.set_shader_parameter("haze_color", s.horizon_color())
	city.set_shader_parameter("haze_start", 190.0)
	city.set_shader_parameter("haze_end", 610.0)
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
