class_name Stadium
extends Node3D
## The ballpark around the field, built in code from a StadiumDef. The core
## every park has: a stepped seating bowl (outfield bleachers, a dark
## batter's eye in center, aisles), a crowd of billboard fans that jumps on
## big moments, dugouts, a backstop net and distance markers. Everything
## else is a module placed by the park's pieces (StadiumModules: scoreboards,
## light towers, skyline, halo, bay, warehouse, fountains, dome), built with
## the kit below (box, label, glow, point, profile). Presentation only: the
## field's rules live in BaseballTuning.

const WebHalo := preload("res://presentation/stadium/web_halo.gd")
const CROWD_SHADER := preload("res://presentation/stadium/crowd.gdshader")
## Fans baked from the player mannequin (tools/bake_crowd.gd).
const CROWD_ATLAS := preload("res://assets/generated/crowd/crowd_atlas.png")
const SKYLINE_SHADER := preload("res://presentation/stadium/skyline.gdshader")
const FOUNTAIN_SHADER := preload("res://presentation/stadium/fountain.gdshader")
const DISPLAY_FONT := preload("res://assets/third_party/fonts/bungee/Bungee-Regular.ttf")

const ROW_DEPTH := 0.9
const ROW_RISE := 0.45
## Each deck above the first starts this much higher than the row below it
## would: its front is the fascia band that carries the club's wordmarks.
const DECK_JUMP := 2.6
## How far an upper deck reaches out over the one below (in the foul
## stands; it fades out past the foul poles with the decks' split), and its
## fascia's depth below the tread and parapet above it.
const OVERHANG := 2.2
const FASCIA_DROP := 0.9
const PARAPET := 0.9
## Wordmarks on a deck's fascia: capital height, and where their middle
## sits against the deck's tread (below the bunting from the parapet).
const FASCIA_LETTER := 0.8
const FASCIA_LETTER_Y := -0.4
## Behind home the first deck's fascia carries the club's name alone.
const HOME_NAME_SPAN := 26.0
## The centerpiece behind home, per architecture set (as each sheet's
## pitcher's view shows it): which of the set's sections stands on the
## first deck behind the plate, and how wide (m).
const HOME_PIECE := {
	&"deco": [&"bay", 24.0], &"foundry": [&"bay", 27.0], &"bank": [&"bay", 24.0],
	&"pier": [&"block", 21.0], &"kiln": [&"bay", 22.5], &"alpine": [&"block", 15.0],
	&"reactor": [&"gate", 22.5], &"lamp": [&"gate", 21.0], &"rail": [&"gate", 24.0],
	&"garden": [&"gate", 22.5], &"vault": [&"bay", 22.5], &"temple": [&"bay", 27.0],
	&"atlantis": [&"gate", 22.5], &"sky": [&"bay", 25.5], &"forum": [&"gate", 22.5],
	&"volcano": [&"gate", 22.5], &"gothic": [&"bay", 24.0], &"desert": [&"bay", 24.0],
}
## The columns holding up each deck's front, per set: round or square, and
## a color of their own where the set has one (else the facade's).
const COLUMN_STYLE := {
	&"deco": [&"round"], &"bank": [&"round"], &"garden": [&"round"], &"forum": [&"round"],
	&"desert": [&"round"], &"sky": [&"round"], &"atlantis": [&"round"],
	&"temple": [&"round", Color(0.62, 0.1, 0.08)], &"pier": [&"square", Color(0.42, 0.28, 0.16)],
	&"alpine": [&"square", Color(0.36, 0.24, 0.14)], &"foundry": [&"square", Color(0.16, 0.15, 0.15)],
	&"reactor": [&"square", Color(0.2, 0.22, 0.22)], &"vault": [&"square", Color(0.14, 0.15, 0.17)],
}
const ANGLE_STEP := 1.0
## Inner edge of the stands (meters from home) by |spray angle| past the
## foul poles; inside the poles the bleachers start just behind the wall.
const FOUL_EDGE := [[45.0, 97.0], [55.0, 72.0], [65.0, 52.0], [80.0, 40.0], [100.0, 34.0], [130.0, 27.0], [180.0, 24.0]]
const BATTERS_EYE := 6.0
const AISLE_EVERY := 8.0
const SEAT_SPACING := 0.62
## A chair on each tread, m from the tread's front edge: the pan's front,
## its height, the back's face and its top.
const SEAT_FRONT := 0.42
const SEAT_PAN := 0.42
const SEAT_BACK := 0.72
const SEAT_TOP := 0.85
## The dugouts: centered this far round from center field on each side
## (first-base side home, third-base side visitors), DUGOUT_WIDTH m wide,
## sunk into the front of the stands, whose first rows lift to
## DUGOUT_ROOF m over them.
const DUGOUT_ANGLE := 95.0
const DUGOUT_WIDTH := 18.0
const DUGOUT_ROOF := 2.9
## The padded wall round the foul territory, foul pole to foul pole behind
## home (the stands start on top of it), taller behind the plate, with a
## dirt track in front as along the outfield wall.
const FIELD_WALL := 2.0
const BACKSTOP_WALL := 3.0
const TRACK_WIDTH := 4.4
## The grandstand behind home plate (between the dugouts, full by
## GRAND_FULL degrees off center): GRAND_ROWS more rows (a deck more), each
## deck lifted SUITE_LIFT m more for a glazed suite level under it, and a
## roof over the top.
const GRAND_FROM := 112.0
const GRAND_FULL := 135.0
const GRAND_ROWS := 12
const SUITE_LIFT := 2.6
const GRAND_ROOF_DEPTH := 16.0
const FIELD_CENTER := Vector3(0.0, 0.0, -45.0)
const WATER := Color(0.06, 0.22, 0.36)
## How far out the bay reaches (meters from home).
const WATER_EDGE := 420.0
## How far the land runs: past the haze, so it meets the sky with no edge.
const GROUND_RIM := 2600.0
## The paved concourse round the back of the stands.
const PLAZA_WIDTH := 22.0
const GROUND_SHADER := preload("res://presentation/stadium/ground.gdshader")
## City blocks (m, street to street) and street width: the ground's grid and
## the skyline's lots share them.
const CITY_BLOCK := 72.0
const CITY_STREET := 12.0

## The preview only ships the Halo Dome. Keep desktop parks on their full art path.
var web_halo := false
## The park being built and its rules (for wall distances and heights).
var def: StadiumDef
var tuning: BaseballTuning
## Seeded from the park, so a park looks the same every visit.
var rng := RandomNumberGenerator.new()
## Browser caches keyed by park id. The bowl and the seat layout depend on
## the park alone (the seat draw uses the park's own seeded stream), so the
## matchup card's rebuild on every change of club reuses them.
static var _bowl_cache := {}
static var _crowd_cache := {}
var _crowd_mat: ShaderMaterial
var _home: TeamDef
var _away: TeamDef
## The visiting club the park is dressed against (the video board).
var away_team: TeamDef
var _excitement := 0.0
var _water: Array[StadiumPiece] = []
var _names := {}
## Every scoreboard in the park: {cells, lamps, batter, first_column}.
var _boards: Array[Dictionary] = []
var _board_key := ""


func build(p_tuning: BaseballTuning, p_def: StadiumDef, home: TeamDef, away: TeamDef, web: bool = WebProfile.enabled()) -> void:
	away_team = away
	tuning = p_tuning
	def = p_def
	web_halo = web and def.id == &"halo_dome"
	rng.seed = hash(def.id)
	_boards.clear()
	_names.clear()
	_board_key = ""
	for child in get_children():
		child.queue_free()
	_water = def.pieces_of(&"bay")
	# The core every park has: the bowl and its crowd, the batter's eye,
	# dugouts, backstop and wall markers. Then its modules, in order.
	_build_bowl()
	_build_crowd(home, away)
	_build_batters_eye()
	_build_dugouts(home, away)
	_build_backstop()
	_build_backstop_banner(home)
	if def.grandstand.get("banners", false):
		_build_hanging_banners(home)
	_build_grandstand()
	_build_home_stand()
	if not web_halo:
		_build_back_facade()
	_build_markers(home)
	if web_halo:
		WebHalo.new().build(self, home, away)
	else:
		_build_fascia(home)
		_build_pieces(home, away)
	# The park casts no shadows on the field: the sheets' fields are evenly
	# lit, and low suns would rake the stands' shadows across the infield.
	# Players keep theirs.
	for gi: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_pieces(home: TeamDef, away: TeamDef) -> void:
	# The city goes up last, on the lots the park's own pieces left free.
	for piece in def.pieces:
		if piece != null and piece.kind != &"skyline":
			StadiumModules.build(self, piece, home, away)
	for piece in def.pieces_of(&"skyline"):
		StadiumModules.build(self, piece, home, away)


## The crowd reacts (0..1); it settles back over a couple of seconds.
func cheer(level: float) -> void:
	_excitement = maxf(_excitement, clampf(level, 0.0, 1.0))


func _process(delta: float) -> void:
	_excitement = move_toward(_excitement, 0.08, delta * 0.4)
	if _crowd_mat != null:
		_crowd_mat.set_shader_parameter("excitement", _excitement)


# --- Bowl ---------------------------------------------------------------

## Inner edge radius, first row height and row count at a spray angle.
## Modules use it to stand behind or on top of the stands.
func profile(angle: float) -> Vector3:
	angle = wrapf(angle, -180.0, 180.0)
	var a := absf(angle)
	var inner := FieldLayout.fence_distance(angle, tuning) + 5.0 if a <= 45.0 else profile_inner(angle)
	var foul := smoothstep(40.0, 60.0, a)
	var first := lerpf(FieldLayout.fence_height(clampf(angle, -45.0, 45.0), tuning) + 0.6, field_wall_height(angle) + 0.3, foul)
	var outfield := float(def.outfield_rows)
	if def.outfield_open > 0.0:
		outfield *= smoothstep(def.outfield_open, def.outfield_open + 10.0, a)
	var rows := roundf(lerpf(outfield, float(def.foul_rows), foul) + GRAND_ROWS * grandstand(angle))
	# Over the dugouts the stands start higher, easing in at the ends.
	var dug := 1.0 - smoothstep(dugout_half_angle(), dugout_half_angle() + 4.0, absf(a - DUGOUT_ANGLE))
	first = maxf(first, lerpf(first, DUGOUT_ROOF, dug))
	if is_water(angle):
		rows = minf(rows, 5.0)  # a low wall of seats along the water
	return Vector3(inner, first, rows)


## Rows per deck: the foul stands split evenly into def.decks decks.
func rows_per_deck() -> int:
	return maxi(1, ceili(float(def.foul_rows) / maxi(def.decks, 1)))


## The last row under a deck front is a walkway: no fans standing in
## front of the fascia's wordmarks.
func _is_walkway(angle: float, k: int) -> bool:
	return absf(angle) > 50.0 and is_deck_front(k + 1)


## How far the decks overhang at a spray angle (0 where they don't split).
func overhang(angle: float) -> float:
	return OVERHANG * smoothstep(45.0, 60.0, absf(wrapf(angle, -180.0, 180.0)))


## The front of deck row k (a deck front, k > 0) at a spray angle: the
## radius of its fascia's face and the height of its tread. Bunting,
## wordmarks and icicles hang here.
func deck_front(angle: float, p: Vector3, k: int) -> Vector2:
	return Vector2(p.x + k * ROW_DEPTH - overhang(angle), row_height(angle, p, k))


func is_deck_front(k: int) -> bool:
	return def.decks > 1 and k % rows_per_deck() == 0


## The unshaded crowd's brightness, to sit with the park's lit surfaces.
func crowd_light() -> float:
	if def.is_roofed():
		return 0.72
	return {&"day": 0.8, &"golden": 0.78, &"sunset": 0.72, &"dusk": 0.6, &"underwater": 0.68, &"night": 0.64}.get(def.sky_kind(), 0.8)


## How much light row k gets at a spray angle: the rows under an
## overhanging deck sit in its shade (0.62); everything else 1.
func row_light(angle: float, k: int) -> float:
	if def.decks < 2 or overhang(angle) < 0.05:
		return 1.0
	var next_front := (k / rows_per_deck() + 1) * rows_per_deck()
	if next_front >= int(profile(angle).z):
		return 1.0
	return 0.62 if (next_front - k) * ROW_DEPTH <= overhang(angle) + 0.3 else 1.0


## Height of row k's tread at a spray angle (p = profile(angle)). The decks
## step up in the foul stands; the outfield bleachers are one deck, and
## the jump fades in past the foul poles so the bowl stays closed.
func row_height(angle: float, p: Vector3, k: int) -> float:
	var deck := floori(float(k) / rows_per_deck()) if def.decks > 1 else 0
	return p.y + k * ROW_RISE + deck * (DECK_JUMP + SUITE_LIFT * grandstand(angle)) * smoothstep(45.0, 60.0, absf(angle))


## The back and top of the stands at a spray angle: (radius, height of the
## last row's tread). Modules stand on or behind this.
func stand_top(angle: float) -> Vector2:
	var p := profile(angle)
	var rows := int(p.z)
	return Vector2(p.x + rows * ROW_DEPTH, row_height(angle, p, rows - 1))


## How tall the park's arcade facades stand at a spray angle (0 where
## there is none), cornice included.
func facade_height(angle: float) -> float:
	angle = wrapf(angle, -180.0, 180.0)
	var best := 0.0
	for piece in def.pieces_of(&"arcade"):
		var spans := [[piece.angle, float(piece.param("span"))]]
		if piece.mirrored:
			spans.append([-piece.angle, -float(piece.param("span"))])
		for sp: Array in spans:
			var lo := minf(sp[0], sp[0] + sp[1])
			var hi := maxf(sp[0], sp[0] + sp[1])
			var a := angle
			if a < lo:
				a += 360.0
			if a >= lo and a <= hi:
				best = maxf(best, float(piece.param("height")) * piece.size * facade_factor(piece, sp[0], sp[1], a) + 0.7)
	return best


## Facade massing: an arcade run is grouped into blocks of "block" bays,
## each standing a step taller or lower (up to "massing" of its height), so
## it reads as a row of buildings rather than one wall. The factor for the
## bay of the run (from start across span) that holds this angle; a mirror
## twin gets the mirror pattern.
const MASSING_STEPS := [0.0, 1.0, -0.55, 0.6, -0.25, 0.85, 0.3]


func facade_factor(piece: StadiumPiece, start: float, span: float, angle: float) -> float:
	var m := float(piece.param("massing"))
	if m <= 0.0 or span == 0.0:
		return 1.0
	var bay := float(piece.param("bay"))
	var radius_mid := stand_top(start + span * 0.5).x
	var steps := maxi(1, int(absf(deg_to_rad(span)) * radius_mid / bay))
	var i := clampi(int((angle - start) / span * steps), 0, steps - 1)
	var block := maxi(1, int(piece.param("block")))
	var k := absi(hash(str(absf(start)) + ":" + str(i / block))) % MASSING_STEPS.size()
	return 1.0 + m * float(MASSING_STEPS[k])


## The top of everything standing on the back of the stands at an angle:
## (radius, height) of the stands' last row raised by any facade there.
## Boards, signs, flags and lamps stand on this so a facade never hides them.
func skyline_top(angle: float) -> Vector2:
	var top := stand_top(angle)
	return Vector2(top.x, top.y + facade_height(angle))


## Open water at this spray angle: within 22 degrees of a bay piece.
func is_water(angle: float) -> bool:
	for bay in _water:
		var side := signf(bay.angle) if bay.angle != 0.0 else 1.0
		if signf(angle) == side and absf(absf(angle) - absf(bay.angle)) < 22.0:
			return true
	return false


func _is_aisle(angle: float) -> bool:
	return fmod(absf(angle) + 0.5, AISLE_EVERY) < 1.0


## The height of whatever a falling ball would land on at a point: the
## tread of the row of seats there, the top of the back wall, or the
## ground (0) beyond the stands and inside the field.
func surface_height(at: Vector3) -> float:
	var angle := FieldLayout.spray_angle_of(at)
	var radius := Vector2(at.x, at.z).length()
	var p := profile(angle)
	var rows := int(p.z)
	if radius < p.x or rows <= 0:
		return 0.0
	var k := int((radius - p.x) / ROW_DEPTH)
	if k >= rows:
		return 0.0 if radius > p.x + rows * ROW_DEPTH + 1.0 else row_height(angle, p, rows - 1) + 1.2
	return row_height(angle, p, k)


func point(angle: float, radius: float, height: float) -> Vector3:
	return FieldLayout.direction_for_spray(angle) * radius + Vector3.UP * height


func _build_bowl() -> void:
	# The browser rebuilds the park on every change of club on the matchup
	# card; the bowl's shape depends on the park alone, so build it once.
	var meshes: Array = _bowl_cache.get(def.id, []) if web_halo else []
	if meshes.is_empty():
		meshes = _bowl_meshes()
		if web_halo:
			_bowl_cache[def.id] = meshes
	var mi := MeshInstance3D.new()
	mi.name = "SeatingBowl"
	mi.mesh = meshes[0]
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.85
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	add_child(mi)
	if StadiumSurfaces.KINDS.has(def.stand_surface):
		# Its own copy, drawn from both sides: the bowl's faces wind either
		# way round the circle, and a culled tread shows the grass under it.
		var stand_mat: StandardMaterial3D = StadiumSurfaces.material(def.stand_surface, Color.WHITE, true).duplicate()
		stand_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = stand_mat
	var paving: StringName = &"stone" if def.structure_surface == &"stone" else &"concrete"
	for part: Array in [[meshes[1], "Facade", def.facade_surface, def.facade_tint()], [meshes[2], "Plaza", paving, def.structure_color.lerp(Color(0.78, 0.76, 0.72), 0.6)]]:
		var piece := MeshInstance3D.new()
		piece.name = part[1]
		piece.mesh = part[0]
		var surface_mat := StadiumSurfaces.material(part[2], part[3])
		surface_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		piece.material_override = surface_mat
		add_child(piece)
	var land := MeshInstance3D.new()
	land.name = "Ground"
	land.mesh = meshes[3]
	land.material_override = ground_material()
	add_child(land)


## The seating bowl, its facade, the plaza and the land outside, as
## [bowl, facade, plaza, ground] meshes.
func _bowl_meshes() -> Array:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The facade and the ground outside are their own meshes, each in its
	# own surface.
	var facade := SurfaceTool.new()
	facade.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ground := SurfaceTool.new()
	ground.begin(Mesh.PRIMITIVE_TRIANGLES)
	var plaza := SurfaceTool.new()
	plaza.begin(Mesh.PRIMITIVE_TRIANGLES)
	var riser := def.structure_color.darkened(0.35)
	var eye := Color(0.06, 0.1, 0.09)
	# Concrete treads (vertex colors are used as they are: this is mid-gray).
	var tread := def.structure_color.lerp(Color(0.3, 0.3, 0.29), 0.6).darkened(0.25)
	var concourse := def.structure_color.darkened(0.7)
	var fascia := def.accent_color.lerp(def.structure_color, 0.25)
	var prev_back := -1.0
	var prev_top := 0.0
	var a := -180.0
	while a < 180.0:
		var b := a + (2.0 if web_halo else ANGLE_STEP)
		var pa := profile(a)
		var pb := profile(b)
		var mid := (a + b) * 0.5
		var rows := int(maxf(pa.z, pb.z))
		for k in rows:
			var seat := def.seat_color if k % 2 == 0 else def.seat_color_alt
			if _is_aisle(mid):
				seat = def.structure_color
			if absf(mid) < BATTERS_EYE:
				seat = eye
			var ra := pa.x + k * ROW_DEPTH
			var rb := pb.x + k * ROW_DEPTH
			var ha := row_height(a, pa, k)
			var hb := row_height(b, pb, k)
			var lit := row_light(mid, k)
			var below_a := 0.0 if k == 0 else row_height(a, pa, k - 1)
			var below_b := 0.0 if k == 0 else row_height(b, pb, k - 1)
			# Riser (the step's face), then the tread (where fans sit). A
			# deck's front is its fascia band, in the park's accent.
			var face := riser
			if absf(mid) < BATTERS_EYE:
				face = eye
			elif k > 0 and is_deck_front(k):
				# Under an overhanging deck: the concourse's back wall, in shade.
				face = concourse if overhang(mid) > 0.05 else def.accent_color.lerp(def.structure_color, 0.25)
			# The front wall opens onto the dugouts.
			if k > 0 or absf(absf(mid) - DUGOUT_ANGLE) > dugout_half_angle():
				_quad(st, point(a, ra, below_a), point(b, rb, below_b), point(b, rb, hb), point(a, ra, ha), face * lit)
			# An upper deck reaches out over the one below: its slab (the
			# soffit under it in shade), the fascia across its front and a
			# parapet on top.
			var oa := overhang(a)
			var ob := overhang(b)
			if k > 0 and is_deck_front(k) and maxf(oa, ob) > 0.05:
				var fa := ra - oa
				var fb := rb - ob
				_quad(st, point(a, fa, ha), point(b, fb, hb), point(b, rb, hb), point(a, ra, ha), tread)
				_quad(st, point(b, fb, hb - FASCIA_DROP), point(a, fa, ha - FASCIA_DROP), point(a, ra, ha - FASCIA_DROP), point(b, rb, hb - FASCIA_DROP), concourse)
				_quad(st, point(a, fa, ha - FASCIA_DROP), point(b, fb, hb - FASCIA_DROP), point(b, fb, hb + PARAPET), point(a, fa, ha + PARAPET), fascia)
				_quad(st, point(a, fa, ha + PARAPET), point(b, fb, hb + PARAPET), point(b, fb + 0.3, hb + PARAPET), point(a, fa + 0.3, ha + PARAPET), fascia.darkened(0.3))
				_quad(st, point(a, fa + 0.3, ha + PARAPET), point(b, fb + 0.3, hb + PARAPET), point(b, fb + 0.3, hb), point(a, fa + 0.3, ha), fascia.darkened(0.45))
			# The tread is concrete; the seats are a row of chairs on it (a
			# pan and a back), one per step of the sweep, a shade apart so
			# they read as single seats. Fans sit just in front of them.
			var seated := not _is_aisle(mid) and absf(mid) >= BATTERS_EYE and not _is_walkway(a, k)
			var surface := tread if seated or absf(mid) >= BATTERS_EYE else seat
			# On the web carry the seat palette on the treads, leaving
			# the thousands of individual chair backs out of the mesh.
			if web_halo and seated:
				surface = seat.srgb_to_linear()
			_quad(st, point(a, ra, ha), point(b, rb, hb), point(b, rb + ROW_DEPTH, hb), point(a, ra + ROW_DEPTH, ha), surface * lit)
			if seated and not web_halo:
				# Vertex colors are used as they are (linear): convert, so the
				# chairs keep the park's own (dark) seat colors and never read
				# as grass from above.
				var chair := (seat.darkened(0.12) if int(a) % 2 == 0 else seat).srgb_to_linear() * lit
				for part: Vector4 in [Vector4(SEAT_FRONT, 0.0, SEAT_FRONT, SEAT_PAN), Vector4(SEAT_FRONT, SEAT_PAN, SEAT_BACK, SEAT_PAN), Vector4(SEAT_BACK, SEAT_PAN, SEAT_BACK, SEAT_TOP), Vector4(SEAT_BACK, SEAT_TOP, SEAT_BACK + 0.08, SEAT_TOP)]:
					# Each part runs from (radius x, height y) to (z, w) off the tread's front edge.
					_quad(st, point(a, ra + part.x, ha + part.y), point(b, rb + part.x, hb + part.y), point(b, rb + part.z, hb + part.w), point(a, ra + part.z, ha + part.w), chair if part.y < SEAT_TOP else chair.darkened(0.2))
		# Back of the stand: a facade down to the ground with a trim band.
		var top_a := row_height(a, pa, rows - 1)
		var top_b := row_height(b, pb, rows - 1)
		var back_a := pa.x + rows * ROW_DEPTH
		var back_b := pb.x + rows * ROW_DEPTH
		_quad(st, point(a, back_a, top_a), point(b, back_b, top_b), point(b, back_b, top_b + 1.2), point(a, back_a, top_a + 1.2), def.accent_color.darkened(0.2))
		_quad(facade, point(b, back_b, 0.0), point(a, back_a, 0.0), point(a, back_a, top_a + 1.2), point(b, back_b, top_b + 1.2), Color.WHITE)
		# Where the stands step deeper or shallower from one degree to the
		# next, a wall closes the step (no slit through to the ground).
		if prev_back > 0.0 and absf(prev_back - back_a) > 0.01:
			var hi := maxf(prev_top, top_a) + 1.2
			_quad(facade, point(a, minf(prev_back, back_a), 0.0), point(a, maxf(prev_back, back_a), 0.0), point(a, maxf(prev_back, back_a), hi), point(a, minf(prev_back, back_a), hi), Color.WHITE)
			_quad(st, point(a, minf(prev_back, back_a), hi), point(a, maxf(prev_back, back_a), hi), point(a, maxf(prev_back, back_a), hi - 1.2), point(a, minf(prev_back, back_a), hi - 1.2), def.accent_color.darkened(0.2))
		prev_back = back_b
		prev_top = top_b
		# Outside the park: the bay on the water side, ground everywhere else.
		var outside := def.skyline_color.darkened(0.45) if def.ground_color.a == 0.0 else def.ground_color
		if is_city():
			# Paved city lots, a little of the skyline's tone in the gray
			# (vertex colors are used as they are, linear: this is mid-gray).
			outside = Color(0.15, 0.145, 0.14).lerp(def.skyline_color.darkened(0.6), 0.2)
		# Behind the outfield wall, up to the bleachers' front (or the
		# plaza where none stand): a paved gangway, never bare field grass.
		if absf(mid) <= 46.0:
			var wa := FieldLayout.fence_distance(clampf(a, -45.0, 45.0), tuning) + 0.25
			var wb := FieldLayout.fence_distance(clampf(b, -45.0, 45.0), tuning) + 0.25
			var to_a := pa.x if pa.z > 0 else back_a
			var to_b := pb.x if pb.z > 0 else back_b
			_quad(st, point(a, wa, 0.13), point(a, to_a + 0.05, 0.13), point(b, to_b + 0.05, 0.13), point(b, wb, 0.13), tread)
		# The plaza (or water) runs right up to the back wall.
		var edge_a := back_a - 0.05
		var edge_b := back_b - 0.05
		if is_water(mid):
			_quad(st, point(a, edge_a, 0.14), point(a, WATER_EDGE, 0.14), point(b, WATER_EDGE, 0.14), point(b, edge_b, 0.14), WATER)
			edge_a = WATER_EDGE
			edge_b = WATER_EDGE
		else:
			# The concourse: paving round the back of the stands, a step up
			# from the land so the two never flicker.
			# From under the stands (hidden by them) so a step in their depth
			# never opens a slit; the land starts under the plaza for the same
			# reason.
			_quad(plaza, point(a, pa.x, 0.12), point(a, edge_a + PLAZA_WIDTH, 0.12), point(b, edge_b + PLAZA_WIDTH, 0.12), point(b, pb.x, 0.12), Color.WHITE)
			edge_a += PLAZA_WIDTH * 0.5
			edge_b += PLAZA_WIDTH * 0.5
		# Above the field's 320 m grass slab (top at -0.01), so the two never flicker.
		_quad(ground, point(a, edge_a, 0.1), point(a, GROUND_RIM, 0.1), point(b, GROUND_RIM, 0.1), point(b, edge_b, 0.1), outside)
		a = b
	var meshes := []
	for tool: SurfaceTool in [st, facade, plaza, ground]:
		tool.generate_normals()
		meshes.append(tool.commit())
	return meshes


## The land round the park (or, with `water`, open water in it): its
## surface texture, a street grid in a city, and haze into the horizon.
func ground_material(water: bool = false, water_color: Color = WATER, glow: float = 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GROUND_SHADER
	if not web_halo and StadiumSurfaces.KINDS.has(def.ground_surface):
		var spec: Array = StadiumSurfaces.spec(def.ground_surface)
		m.set_shader_parameter("detail", spec[0])
		m.set_shader_parameter("detail_normal", spec[1])
		m.set_shader_parameter("tile", float(spec[2]) * 1.5)
		m.set_shader_parameter("has_detail", 1.0)
	elif not web_halo and is_city():
		var concrete: Array = StadiumSurfaces.spec(&"concrete")
		m.set_shader_parameter("detail", concrete[0])
		m.set_shader_parameter("detail_normal", concrete[1])
		m.set_shader_parameter("tile", 6.0)
		m.set_shader_parameter("has_detail", 1.0)
	m.set_shader_parameter("water", 1.0 if water else 0.0)
	m.set_shader_parameter("water_color", water_color)
	m.set_shader_parameter("water_glow", glow)
	if is_city() and not water:
		m.set_shader_parameter("streets", 1.0)
		m.set_shader_parameter("block", CITY_BLOCK)
		m.set_shader_parameter("street_width", CITY_STREET)
		m.set_shader_parameter("grid_origin", Vector2(FIELD_CENTER.x, FIELD_CENTER.z))
		m.set_shader_parameter("streets_from", city_from())
		m.set_shader_parameter("asphalt", def.skyline_color.darkened(0.7).lerp(Color(0.15, 0.15, 0.16), 0.6))
		m.set_shader_parameter("sidewalk", def.structure_color.lerp(Color(0.6, 0.59, 0.56), 0.7))
		m.set_shader_parameter("lawn", Color(0.2, 0.31, 0.13).darkened(0.35 if def.night else 0.0))
	m.set_shader_parameter("haze_color", horizon_color())
	m.set_shader_parameter("center", Vector2(FIELD_CENTER.x, FIELD_CENTER.z))
	return m


## A city park: its skyline stands on a street grid (land without a surface
## of its own reads as paved city).
func is_city() -> bool:
	return not def.pieces_of(&"skyline").is_empty() and def.ground_color.a == 0.0


## Where the city's streets begin, m from the middle of the field: past the
## park's own landmark ring.
func city_from() -> float:
	return 300.0


## The sky's color at the horizon, which the land fades into.
func horizon_color() -> Color:
	if def.is_roofed():
		return Color(0.05, 0.05, 0.07)
	return GrayboxField.horizon_for(def, web_halo)


func _quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, color: Color) -> void:
	st.set_color(color)
	st.add_vertex(p0)
	st.add_vertex(p1)
	st.add_vertex(p2)
	st.add_vertex(p0)
	st.add_vertex(p2)
	st.add_vertex(p3)


# --- Crowd --------------------------------------------------------------

func _build_crowd(home: TeamDef, away: TeamDef) -> void:
	_home = home
	_away = away
	if web_halo and _crowd_cache.has(def.id):
		# Replay each batch from the random state it started with, so the
		# fans' shirts come out exactly as on the first build.
		var cached: Dictionary = _crowd_cache[def.id]
		for batch: Array in cached["batches"]:
			rng.state = batch[2]
			add_fans(batch[0], "Crowd", null, batch[1])
		rng.state = cached["end"]
		return
	var batches := []
	var seats: Array[Vector3] = []
	var shades := PackedFloat32Array()
	var a := -180.0
	while a < 180.0:
		var p := profile(a)
		for k in int(p.z):
			# On the chair's pan (the shader steps standing fans forward).
			var radius := p.x + k * ROW_DEPTH + (SEAT_FRONT + SEAT_BACK) * 0.5
			var spacing := SEAT_SPACING * (1.35 if web_halo and radius > 50.0 else 1.0)
			if web_halo and WebQuality.preset == "performance":
				spacing *= 1.6
			var step_deg := rad_to_deg(spacing / radius)
			var s := a
			while s < a + ANGLE_STEP:
				if not _is_aisle(s) and absf(s) >= BATTERS_EYE + 1.0 and not _is_walkway(a, k) and not _behind_home_piece(s, k) and rng.randf() < def.attendance:
					seats.append(point(s + rng.randf_range(-0.1, 0.1) * step_deg, radius, row_height(a, p, k)))
					shades.append(row_light(a, k))
				s += step_deg
		a += ANGLE_STEP
		# One batch per wedge lets the web renderer skip every spectator
		# behind the camera. All batches share the same reaction shader.
		if web_halo and int(a) % 45 == 0:
			batches.append([seats.duplicate(), shades.duplicate(), rng.state])
			add_fans(seats, "Crowd", null, shades)
			seats.clear()
			shades.clear()
	batches.append([seats.duplicate(), shades.duplicate(), rng.state])
	add_fans(seats, "Crowd", null, shades)
	if web_halo:
		_crowd_cache[def.id] = {"batches": batches, "end": rng.state}


## Fans standing at these spots (one billboard each), dressed in the home,
## away and neutral colors at the park's fan shares, all cheering together
## with the main crowd. Used by the bowl and by modules that put fans on
## balconies and terraces.
## With `club`, they are its players instead (its jerseys, sitting tight).
func add_fans(seats: Array[Vector3], node_name: String = "Fans", club: TeamDef = null, shades := PackedFloat32Array()) -> void:
	if seats.is_empty() or _home == null:
		return
	var home := _home
	var away := _away
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var quad := QuadMesh.new()
	# The atlas cell: 2.4 m tall, 1.2 wide, a standing fan's feet 0.22 m
	# above its bottom (baked from a little above).
	quad.size = Vector2(1.2, 2.4)
	quad.center_offset = Vector3(0.0, 0.98, 0.0)
	mm.mesh = quad
	mm.instance_count = seats.size()
	var neutral := [Color(0.92, 0.92, 0.9), Color(0.35, 0.35, 0.38), Color(0.85, 0.2, 0.2), Color(0.95, 0.8, 0.2), Color(0.2, 0.6, 0.65), Color(0.15, 0.15, 0.18)]
	for i in seats.size():
		# Turned to face home plate: the shader steps standing fans that way.
		var toward := Vector3(-seats[i].x, 0.0, -seats[i].z)
		var basis := Basis.looking_at(toward.normalized()) if toward.length() > 0.1 else Basis()
		mm.set_instance_transform(i, Transform3D(basis, seats[i]))
		var roll := rng.randf()
		var shirt: Color
		if roll < def.home_fan_share:
			shirt = home.primary_color if rng.randf() < 0.65 else home.secondary_color
		elif roll < def.home_fan_share + def.away_fan_share:
			shirt = away.primary_color if rng.randf() < 0.7 else away.secondary_color
		else:
			shirt = neutral[rng.randi_range(0, neutral.size() - 1)]
		var temper := rng.randf()
		if club != null:
			shirt = club.primary_color
			temper = rng.randf_range(0.3, 0.6)
		var fan := shirt.lightened(rng.randf_range(-0.1, 0.1)) if club == null else shirt
		# Alpha: the shade the fan sits in (the shader dims the whole figure).
		fan.a = shades[i] if i < shades.size() else 1.0
		mm.set_instance_color(i, fan)
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), temper, rng.randf()))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = unique_name(node_name)
	mmi.multimesh = mm
	if _crowd_mat == null:
		_crowd_mat = ShaderMaterial.new()
		_crowd_mat.shader = CROWD_SHADER
		_crowd_mat.set_shader_parameter("atlas", CROWD_ATLAS)
		_crowd_mat.set_shader_parameter("light_level", 0.94 if web_halo else crowd_light())
	mmi.material_override = _crowd_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


# --- Field-level pieces ---------------------------------------------------

## A dark wall above the center-field bleachers so the pitch reads cleanly.
func _build_batters_eye() -> void:
	var p := profile(0.0)
	var top := stand_top(0.0)
	var eye := box(Vector3(2.0 * BATTERS_EYE * PI / 180.0 * top.x, 6.0, 1.0), Color(0.06, 0.1, 0.09))
	eye.position = point(0.0, top.x, top.y + 3.0 + ROW_RISE)
	if web_halo:
		var screen := ShaderMaterial.new()
		screen.shader = preload("res://presentation/stadium/batters_eye.gdshader")
		eye.material_override = screen
	eye.name = "BattersEye"


## How much of the home-plate grandstand stands at a spray angle (0..1).
func grandstand(angle: float) -> float:
	return smoothstep(GRAND_FROM, GRAND_FULL, absf(wrapf(angle, -180.0, 180.0)))


## The outside of the bowl, seen from the air and the approach: the back
## wall broken into bays by pilasters, a string course at each deck's
## height and rows of windows (lit after dark), in the park's own tones,
## so it never reads as one blank drum.
func _build_back_facade() -> void:
	var pilasters: Array[Transform3D] = []
	var courses: Array[Transform3D] = []
	var windows: Array[Transform3D] = []
	var step := 3.0
	for side: float in [-1.0, 1.0]:
		var a := 46.0
		while a <= 180.0:
			var angle := a * side
			var p := profile(angle)
			var rows := int(p.z)
			if rows > 0 and not is_water(angle):
				var back := p.x + rows * ROW_DEPTH
				var top := row_height(angle, p, rows - 1) + 1.2
				var outward := point(angle, 1.0, 0.0)
				var basis := Basis.looking_at(outward)
				pilasters.append(Transform3D(basis * Basis.from_scale(Vector3(0.9, top, 0.6)), point(angle, back + 0.25, top * 0.5)))
				# Between this pilaster and the next: windows, a row per floor.
				var mid := angle + step * 0.5 * side
				var pm := profile(mid)
				if int(pm.z) > 0 and absf(mid) <= 180.0:
					var back_m := pm.x + int(pm.z) * ROW_DEPTH
					var top_m := row_height(mid, pm, int(pm.z) - 1) + 1.2
					var bay := deg_to_rad(step) * back_m
					var floor_y := 3.0
					while floor_y + 2.6 < top_m - 1.5:
						windows.append(Transform3D(Basis.looking_at(point(mid, 1.0, 0.0)) * Basis.from_scale(Vector3(bay * 0.42, 2.2, 0.12)), point(mid, back_m + 0.06, floor_y + 1.1)))
						floor_y += 4.6
					for d in range(1, def.decks):
						var kd := d * rows_per_deck()
						if kd < int(pm.z):
							courses.append(Transform3D(Basis.looking_at(point(mid, 1.0, 0.0)) * Basis.from_scale(Vector3(bay + 0.1, 0.45, 0.3)), point(mid, back_m + 0.12, row_height(mid, pm, kd))))
			a += step
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE
	var tone := def.facade_tint()
	var lit := def.night or def.sky_kind() == &"dusk" or def.is_roofed()
	var glass: BaseMaterial3D = glow(def.window_color, 1.1) if lit else StandardMaterial3D.new()
	if not lit:
		glass.albedo_color = tone.darkened(0.7).lerp(Color(0.12, 0.16, 0.22), 0.5)
		glass.roughness = 0.25
	for part: Array in [["BackPilasters", pilasters, surface_mat(&"facade", tone.darkened(0.22))], ["BackCourses", courses, surface_mat(&"facade", def.accent_color.lerp(tone, 0.5))], ["BackWindows", windows, glass]]:
		var list: Array = part[1]
		if list.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = cube
		mm.instance_count = list.size()
		for n in list.size():
			mm.set_instance_transform(n, list[n])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = part[0]
		mmi.multimesh = mm
		mmi.material_override = part[2]
		add_child(mmi)


## The first deck's centerpiece behind home: the set section (HOME_PIECE)
## and how far it reaches either side of 180 (deg), or [] for none.
func home_piece() -> Array:
	var set_name := StringName(def.grandstand.get("set", &""))
	if web_halo or def.decks < 2 or not HOME_PIECE.has(set_name):
		return []
	var role := StringName("set_%s_%s" % [set_name, HOME_PIECE[set_name][0]])
	if not ModelKit.has(role):
		return []
	var r := deck_front(180.0, profile(180.0), rows_per_deck()).x
	return [role, float(HOME_PIECE[set_name][1]), rad_to_deg(HOME_PIECE[set_name][1] * 0.5 / r) + 0.5]


## Whether row k at a spray angle sits behind the home centerpiece (no
## fans there: they would show through it).
func _behind_home_piece(angle: float, k: int) -> bool:
	if k < rows_per_deck():
		return false
	var piece := home_piece()
	return not piece.is_empty() and absf(wrapf(angle - 180.0, -180.0, 180.0)) < piece[2]


## Behind home, as on every sheet's pitcher's view: the park's own
## centerpiece on the first deck behind the plate, columns in its style
## under each overhanging deck's front with a lantern on each, and a row
## of warm lamps under every deck so the concourses glow.
func _build_home_stand() -> void:
	var root := Node3D.new()
	root.name = "HomeStand"
	add_child(root)
	var set_name := StringName(def.grandstand.get("set", &""))
	var piece := home_piece()
	if not piece.is_empty():
		var model := ModelKit.spawn(piece[0], 1.0, RandomNumberGenerator.new())
		# Bounds in the model's own units (spawn's scale aside).
		var box := ModelKit._aabb(model)
		# As wide as asked, never taller than the deck above can take.
		var size := minf(float(piece[1]) / maxf(box.size.x, 0.01), 18.0 / maxf(box.size.y, 0.01))
		model.name = "HomePiece"
		root.add_child(model)
		var front := deck_front(180.0, profile(180.0), rows_per_deck())
		var at := point(180.0, front.x + 0.3 + box.size.z * size * 0.5, front.y)
		# Facing home (the set's models face +Z), centered on its bounds.
		var basis := Basis.looking_at(Vector3(0, 0, 0) - at * Vector3(1, 0, 1)).rotated(Vector3.UP, PI) * Basis.from_scale(Vector3.ONE * size)
		var center := box.get_center()
		model.transform = Transform3D(basis, at - basis * Vector3(center.x, box.position.y, center.z))
	var style: Array = COLUMN_STYLE.get(set_name, [&"square"])
	var column_color: Color = style[1] if style.size() > 1 else def.facade_tint()
	var shafts: Array[Transform3D] = []
	var caps: Array[Transform3D] = []
	var lamps: Array[Transform3D] = []
	var half_piece: float = piece[2] if not piece.is_empty() else 0.0
	for d in range(1, def.decks):
		var k := d * rows_per_deck()
		for side: float in [-1.0, 1.0]:
			# Lamps under the deck, every couple of degrees.
			var a := 62.0
			while a <= 180.0:
				var angle := a * side
				var p := profile(angle)
				if k < int(p.z) and overhang(angle) > 0.05:
					var front := deck_front(angle, p, k)
					var spot := point(angle, front.x + 0.9, front.y - FASCIA_DROP - 0.06)
					lamps.append(Transform3D(Basis.looking_at(-spot * Vector3(1, 0, 1)) * Basis.from_scale(Vector3(0.7, 0.07, 0.3)), spot))
				a += 2.5
			# Columns on the aisles, under the deck's front.
			a = 64.0
			while a <= 176.0:
				var angle := a * side
				var p := profile(angle)
				if k < int(p.z) and overhang(angle) > 0.05 and absf(180.0 - a) > half_piece + 1.0:
					var front := deck_front(angle, p, k)
					var radius := front.x + 0.45
					var under := clampi(int((radius - p.x) / ROW_DEPTH), 0, k - 1)
					var base := row_height(angle, p, under)
					var top := front.y - FASCIA_DROP
					var basis := Basis.looking_at(-point(angle, 1.0, 0.0))
					var mid := point(angle, radius, (base + top) * 0.5)
					var thick := 0.85 if style[0] == &"square" else 0.9
					shafts.append(Transform3D(basis * Basis.from_scale(Vector3(thick, top - base, thick)), mid))
					caps.append(Transform3D(basis * Basis.from_scale(Vector3(thick + 0.35, 0.35, thick + 0.35)), point(angle, radius, top - 0.17)))
					caps.append(Transform3D(basis * Basis.from_scale(Vector3(thick + 0.3, 0.4, thick + 0.3)), point(angle, radius, base + 0.2)))
					# A lantern on the field side, at head height above the rows.
					var lantern := point(angle, radius - thick * 0.5 - 0.25, base + (top - base) * 0.62)
					lamps.append(Transform3D(basis * Basis.from_scale(Vector3(0.4, 0.62, 0.4)), lantern))
				a += AISLE_EVERY
	var column_mesh: Mesh
	if style[0] == &"round":
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.5
		cyl.bottom_radius = 0.5
		cyl.height = 1.0
		cyl.radial_segments = 12
		cyl.rings = 1
		column_mesh = cyl
	else:
		var cube := BoxMesh.new()
		cube.size = Vector3.ONE
		column_mesh = cube
	var cap_mesh := BoxMesh.new()
	cap_mesh.size = Vector3.ONE
	var warm := def.window_color.lerp(Color(1.0, 0.85, 0.6), 0.5)
	for part: Array in [["Columns", column_mesh, shafts, surface_mat(&"facade", column_color)], ["ColumnCaps", cap_mesh, caps, surface_mat(&"facade", column_color.darkened(0.25))], ["Lamps", cap_mesh, lamps, glow(warm, 3.2)]]:
		var list: Array = part[2]
		if list.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = part[1]
		mm.instance_count = list.size()
		for n in list.size():
			mm.set_instance_transform(n, list[n])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = part[0]
		mmi.multimesh = mm
		mmi.material_override = part[3]
		root.add_child(mmi)


## The grandstand behind home, in the park's architecture
## (StadiumDef.grandstand): the suites' fronts on the back wall under each
## overhanging deck (glass, arches, timber screens or portholes, lit from
## inside), a roof over the top rows on columns (flat, gable, barrel, sail,
## pagoda, sawtooth or battlement, in the park's roof material and color)
## and the architecture set's towers at its two ends.
func _build_grandstand() -> void:
	var style: Dictionary = def.grandstand
	var roof_kind: StringName = style.get("roof", &"flat")
	var suites: StringName = style.get("suites", &"glass")
	var glass := SurfaceTool.new()
	glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	var frame := SurfaceTool.new()
	frame.begin(Mesh.PRIMITIVE_TRIANGLES)
	var roof := SurfaceTool.new()
	roof.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mullion := def.structure_color.darkened(0.5).srgb_to_linear()
	var wall := def.facade_tint().srgb_to_linear()
	var trim := def.accent_color.srgb_to_linear()
	var timber := Color(0.36, 0.22, 0.12).srgb_to_linear()
	var roofed := not def.is_roofed()
	var a := GRAND_FROM
	while a < 180.0 - 0.01:
		var b := a + 1.0
		for side: float in [-1.0, 1.0]:
			# Always in increasing spray angle, so both sides face the same way.
			var sa := a * side if side > 0.0 else -b
			var sb := b * side if side > 0.0 else -a
			var ga := grandstand(sa)
			var gb := grandstand(sb)
			if maxf(ga, gb) < 0.3:
				continue
			var pa := profile(sa)
			var pb := profile(sb)
			for k in int(minf(pa.z, pb.z)):
				if k == 0 or not is_deck_front(k):
					continue
				var ra := pa.x + k * ROW_DEPTH - 0.06
				var rb := pb.x + k * ROW_DEPTH - 0.06
				var lo_a := row_height(sa, pa, k - 1) + 0.25
				var lo_b := row_height(sb, pb, k - 1) + 0.25
				var hi_a := row_height(sa, pa, k) - FASCIA_DROP - 0.15
				var hi_b := row_height(sb, pb, k) - FASCIA_DROP - 0.15
				if hi_a - lo_a < 1.0:
					continue
				_suite_bay(suites, glass, frame, sa, sb, ra, rb, lo_a, lo_b, hi_a, hi_b, int(a), mullion, wall, timber)
			if roofed:
				_roof_bay(roof_kind, roof, frame, sa, sb, ga, gb, int(a), mullion, trim)
		a = b
	for part: Array in [[glass, "Suites"], [frame, "GrandstandFrame"], [roof, "GrandstandRoof"]]:
		var tool: SurfaceTool = part[0]
		tool.generate_normals()
		var mi := MeshInstance3D.new()
		mi.name = part[1]
		mi.mesh = tool.commit()
		var m: BaseMaterial3D
		if part[1] == "Suites":
			m = glow(def.window_color.lerp(Color(0.55, 0.7, 0.85), 0.6 if suites == &"glass" else 0.2), 1.4 if def.night else 0.6)
			m.albedo_color = Color(0.2, 0.3, 0.42)
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		elif part[1] == "GrandstandRoof":
			var tint: Color = style.get("roof_color", def.structure_color)
			m = StadiumSurfaces.material(style.get("surface", &""), tint).duplicate()
			m.albedo_color = tint
			m.vertex_color_use_as_albedo = false
		else:
			m = StandardMaterial3D.new()
			m.vertex_color_use_as_albedo = true
			m.roughness = 0.7
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m
		add_child(mi)
	_grandstand_towers(StringName(style.get("set", &"")))


## One degree of suite front between spray angles sa and sb.
func _suite_bay(kind: StringName, glass: SurfaceTool, frame: SurfaceTool, sa: float, sb: float, ra: float, rb: float, lo_a: float, lo_b: float, hi_a: float, hi_b: float, step: int, mullion: Color, wall: Color, timber: Color) -> void:
	var sill := func() -> void: _quad(frame, point(sa, ra - 0.05, lo_a - 0.2), point(sb, rb - 0.05, lo_b - 0.2), point(sb, rb - 0.05, lo_b), point(sa, ra - 0.05, lo_a), mullion)
	match kind:
		&"arches":
			# Bays three degrees wide between piers, each glazed under a
			# round-headed arch: the spandrels fill the corners above it.
			_quad(glass, point(sa, ra, lo_a), point(sb, rb, lo_b), point(sb, rb, hi_b), point(sa, ra, hi_a), Color.WHITE)
			var u0 := float(step % 3) / 3.0
			var u1 := u0 + 1.0 / 3.0
			var spring_a := lerpf(lo_a, hi_a, 0.62)
			var spring_b := lerpf(lo_b, hi_b, 0.62)
			# The arch's curve over the bay: height at u (0..1 across it).
			var curve := func(u: float, lo: float, hi: float) -> float: return lerpf(lerpf(lo, hi, 0.62), hi - 0.1, sqrt(maxf(0.0, 1.0 - pow(u * 2.0 - 1.0, 2.0))))
			var ya: float = curve.call(u0, lo_a, hi_a)
			var yb: float = curve.call(u1, lo_b, hi_b)
			_quad(frame, point(sa, ra - 0.05, ya), point(sb, rb - 0.05, yb), point(sb, rb - 0.05, hi_b + 0.05), point(sa, ra - 0.05, hi_a + 0.05), wall)
			if step % 3 == 0:
				_quad(frame, point(sa, ra - 0.06, lo_a - 0.2), point(sa, ra - 0.06, hi_a), point(sa + 0.45, ra - 0.06, hi_a), point(sa + 0.45, ra - 0.06, lo_a - 0.2), wall)
				_quad(frame, point(sa - 0.05, ra - 0.07, spring_a - 0.15), point(sa - 0.05, ra - 0.07, spring_a + 0.1), point(sa + 0.5, ra - 0.07, spring_a + 0.1), point(sa + 0.5, ra - 0.07, spring_a - 0.15), wall.darkened(0.25))
			sill.call()
		&"screens":
			# Timber slats over warm-lit rooms, a rail top and bottom.
			_quad(glass, point(sa, ra, lo_a), point(sb, rb, lo_b), point(sb, rb, hi_b), point(sa, ra, hi_a), Color.WHITE)
			for t in [0.0, 0.5]:
				var s0 := lerpf(sa, sb, t)
				_quad(frame, point(s0, ra - 0.05, lo_a), point(s0, ra - 0.05, hi_a), point(s0 + 0.12, ra - 0.05, hi_a), point(s0 + 0.12, ra - 0.05, lo_a), timber)
			for y: float in [0.0, 0.5, 1.0]:
				var ha := lerpf(lo_a, hi_a, y)
				var hb := lerpf(lo_b, hi_b, y)
				_quad(frame, point(sa, ra - 0.08, ha - 0.08), point(sb, rb - 0.08, hb - 0.08), point(sb, rb - 0.08, hb + 0.08), point(sa, ra - 0.08, ha + 0.08), timber)
		&"portholes":
			# A plated wall with a round window every three degrees.
			_quad(frame, point(sa, ra - 0.03, lo_a - 0.2), point(sb, rb - 0.03, lo_b - 0.2), point(sb, rb - 0.03, hi_b), point(sa, ra - 0.03, hi_a), wall)
			if step % 3 == 1:
				var mid := (sa + sb) * 0.5
				var r := (ra + rb) * 0.5 - 0.08
				var cy := (lo_a + hi_a) * 0.5
				var rad := minf((hi_a - lo_a) * 0.36, 0.9)
				var deg := rad_to_deg(rad / r)
				for i in 10:
					var t0 := TAU * i / 10.0
					var t1 := TAU * (i + 1) / 10.0
					var c := point(mid, r, cy)
					var p0 := point(mid + cos(t0) * deg, r, cy + sin(t0) * rad)
					var p1 := point(mid + cos(t1) * deg, r, cy + sin(t1) * rad)
					_quad(glass, c, p0, p1, c, Color.WHITE)
					var q0 := point(mid + cos(t0) * deg * 1.25, r + 0.01, cy + sin(t0) * rad * 1.25)
					var q1 := point(mid + cos(t1) * deg * 1.25, r + 0.01, cy + sin(t1) * rad * 1.25)
					_quad(frame, p0, q0, q1, p1, mullion)
		_:
			_quad(glass, point(sa, ra, lo_a), point(sb, rb, lo_b), point(sb, rb, hi_b), point(sa, ra, hi_a), Color.WHITE)
			if step % 3 == 0:
				_quad(frame, point(sa, ra - 0.04, lo_a), point(sa, ra - 0.04, hi_a), point(sa + 0.15, ra - 0.04, hi_a), point(sa + 0.15, ra - 0.04, lo_a), mullion)
			sill.call()


## The roof's rise over the top rows at depth u (0 at the back, 1 at the
## front edge), in multiples of the roof's depth, and at spray angle s.
func _roof_rise(kind: StringName, u: float, s: float) -> float:
	match kind:
		&"gable":
			return 0.06 + 0.2 * (1.0 - absf(u * 2.0 - 1.0))
		&"barrel":
			return 0.05 + 0.26 * sin(PI * u)
		&"sail":
			# Cloth pulled up to the masts every six degrees, sagging between.
			var mast := absf(cos(deg_to_rad(s) * 30.0))
			return 0.1 * u + (0.22 * mast - 0.05) * sin(PI * clampf(u * 1.1, 0.0, 1.0))
		&"pagoda":
			return 0.12 + 0.06 * u + 0.32 * pow(u, 4.0) - 0.12 * pow(1.0 - u, 2.0) * 0.0
		&"sawtooth":
			return 0.04 + 0.14 * fmod(u * 3.0, 1.0)
	return 0.12 * u


func _roof_bay(kind: StringName, roof: SurfaceTool, frame: SurfaceTool, sa: float, sb: float, ga: float, gb: float, step: int, column: Color, trim: Color) -> void:
	var ta := stand_top(sa)
	var tb := stand_top(sb)
	var da := GRAND_ROOF_DEPTH * ga
	var db := GRAND_ROOF_DEPTH * gb
	if maxf(da, db) < 1.0:
		return
	var base_a := ta.y + 6.5
	var base_b := tb.y + 6.5
	var n := 12
	var edge_a := Vector3.ZERO
	var edge_b := Vector3.ZERO
	for i in n:
		var u0 := float(i) / n
		var u1 := float(i + 1) / n
		var p0a := point(sa, ta.x + 0.5 - (da + 0.5) * u0, base_a + _roof_rise(kind, u0, sa) * GRAND_ROOF_DEPTH)
		var p0b := point(sb, tb.x + 0.5 - (db + 0.5) * u0, base_b + _roof_rise(kind, u0, sb) * GRAND_ROOF_DEPTH)
		var p1a := point(sa, ta.x + 0.5 - (da + 0.5) * u1, base_a + _roof_rise(kind, u1, sa) * GRAND_ROOF_DEPTH)
		var p1b := point(sb, tb.x + 0.5 - (db + 0.5) * u1, base_b + _roof_rise(kind, u1, sb) * GRAND_ROOF_DEPTH)
		# Sawtooth: the steep faces are glazed north-lights.
		_quad(roof, p0a, p0b, p1b, p1a, Color.WHITE)
		edge_a = p1a
		edge_b = p1b
	# The front edge: a fascia in the park's accent; a battlement's is a
	# crenellated parapet.
	var h := 0.9
	if kind == &"battlement":
		h = 2.4 if step % 2 == 0 else 1.2
	_quad(frame, edge_a, edge_b, edge_b + Vector3.UP * h, edge_a + Vector3.UP * h, trim if kind != &"battlement" else column.lightened(0.15))
	if kind == &"pagoda" and step % 4 == 0:
		# A ridge ornament along the eaves.
		_quad(frame, edge_a + Vector3.UP * 0.9, edge_b + Vector3.UP * 0.9, edge_b + Vector3.UP * 1.5, edge_a + Vector3.UP * 1.5, trim)
	# Columns from the back of the stands every six degrees (masts for a
	# sail, standing on up through it).
	if step % 6 == 0:
		var foot := point(sa, ta.x + 0.3, ta.y)
		var across := (point(sa + 0.5, ta.x, 0.0) - point(sa - 0.5, ta.x, 0.0)).normalized() * 0.3
		var outward := point(sa, 1.0, 0.0).normalized() * 0.3
		var top := Vector3(foot.x, base_a + (9.0 if kind == &"sail" else 0.0), foot.z)
		_quad(frame, foot - across, foot + across, top + across, top - across, column)
		_quad(frame, foot - across - outward, foot - across, top - across, top - across - outward, column)


## The park's architecture-set towers standing at the grandstand's two
## ends, on the back of the stands, a little taller than its roof.
func _grandstand_towers(set_name: StringName) -> void:
	var role := StringName("set_%s_tower" % set_name)
	if web_halo or set_name == &"" or not ModelKit.has(role):
		return
	for side: float in [-1.0, 1.0]:
		var angle := (GRAND_FROM + 6.0) * side
		var top := stand_top(angle)
		var tower := ModelKit.spawn(role, top.y + 16.0, RandomNumberGenerator.new())
		tower.name = "GrandstandTower"
		add_child(tower)
		var at := point(angle, top.x + 4.0, 0.0)
		tower.look_at_from_position(at, Vector3(0, 0, 0), Vector3.UP)
		tower.rotate_object_local(Vector3.UP, PI)


## The foul-territory wall's height at a spray angle: taller behind home.
func field_wall_height(angle: float) -> float:
	return lerpf(FIELD_WALL, BACKSTOP_WALL, smoothstep(130.0, 150.0, absf(wrapf(angle, -180.0, 180.0))))


## Half the dugout's opening in the stands' front wall, in degrees.
func dugout_half_angle() -> float:
	return rad_to_deg(asin(DUGOUT_WIDTH * 0.5 / profile_inner(DUGOUT_ANGLE)))


## The foul stands' inner edge at a spray angle (past the foul poles):
## from this side's own corner, closing in behind home. A monotone cubic
## through FOUL_EDGE's points (no kinks where they meet, no overshoot),
## level at 180 so the two sides join in one smooth arc behind the plate.
func profile_inner(angle: float) -> float:
	var a := absf(wrapf(angle, -180.0, 180.0))
	var xs: Array[float] = []
	var ys: Array[float] = []
	for i in FOUL_EDGE.size():
		xs.append(FOUL_EDGE[i][0])
		ys.append(FieldLayout.fence_distance(signf(angle) * 45.0, tuning) + 5.0 if i == 0 else FOUL_EDGE[i][1])
	if a >= xs[-1]:
		return ys[-1]
	var n := xs.size()
	var secant: Array[float] = []
	for i in n - 1:
		secant.append((ys[i + 1] - ys[i]) / (xs[i + 1] - xs[i]))
	# Fritsch-Carlson slopes: harmonic means of the neighboring secants.
	var slope: Array[float] = [secant[0]]
	for i in range(1, n - 1):
		var s0 := secant[i - 1]
		var s1 := secant[i]
		slope.append(0.0 if s0 * s1 <= 0.0 else 2.0 / (1.0 / s0 + 1.0 / s1))
	slope.append(0.0)
	var i := 0
	while i < n - 2 and a > xs[i + 1]:
		i += 1
	var h := xs[i + 1] - xs[i]
	var t := clampf((a - xs[i]) / h, 0.0, 1.0)
	var t2 := t * t
	var t3 := t2 * t
	return (2.0 * t3 - 3.0 * t2 + 1.0) * ys[i] + (t3 - 2.0 * t2 + t) * h * slope[i] \
		+ (-2.0 * t3 + 3.0 * t2) * ys[i + 1] + (t3 - t2) * h * slope[i + 1]


func _build_dugouts(home: TeamDef, away: TeamDef) -> void:
	# Home on the first-base side, visitors on third (the reference sheets):
	# sunk into the front of the stands under the first rows, a step down
	# from the field, the club's name on the roof's fascia, its emblem on
	# the back wall and the players on the bench. The visitors' fascia
	# reads VISITORS.
	for side: float in [-1.0, 1.0]:
		var is_home := side > 0.0
		var club := home if is_home else away
		# Flush with the stands' front edge, which slants here (out toward
		# the foul pole): along the chord across the opening.
		var h := dugout_half_angle()
		var p1 := point((DUGOUT_ANGLE - h) * side, profile_inner((DUGOUT_ANGLE - h) * side), 0.0)
		var p2 := point((DUGOUT_ANGLE + h) * side, profile_inner((DUGOUT_ANGLE + h) * side), 0.0)
		var front := (p1 + p2) * 0.5
		var along := (p2 - p1).normalized()
		var out := along.cross(Vector3.UP)
		if out.dot(front) < 0.0:
			out = -out
		var dugout := Node3D.new()
		dugout.name = "Dugout_%s" % club.abbreviation
		add_child(dugout)
		# -Z faces the field; +Z runs back under the stands.
		dugout.look_at_from_position(front, front - out, Vector3.UP)
		var w := p1.distance_to(p2)
		var inside := def.structure_color.darkened(0.55)
		var floor_y := -0.3
		var floor_slab := box(Vector3(w, 0.1, 4.2), inside.darkened(0.3), dugout, &"concrete")
		floor_slab.position = Vector3(0, floor_y - 0.05, 1.5)
		var back := box(Vector3(w, DUGOUT_ROOF - floor_y, 0.3), inside, dugout, &"facade")
		back.position = Vector3(0, (DUGOUT_ROOF + floor_y) * 0.5, 3.6)
		var ceiling := box(Vector3(w + 0.6, 0.3, 3.8), inside.darkened(0.3), dugout)
		ceiling.position = Vector3(0, DUGOUT_ROOF - 0.15, 1.7)
		for end: float in [-1.0, 1.0]:
			var wall := box(Vector3(0.4, DUGOUT_ROOF - floor_y, 5.4), def.structure_color.darkened(0.2), dugout, &"facade")
			wall.position = Vector3(end * (w * 0.5 + 0.2), (DUGOUT_ROOF + floor_y) * 0.5, 1.1)
		# The lip at field level and the padded rail the players lean on.
		var lip := box(Vector3(w, -floor_y, 0.3), inside, dugout)
		lip.position = Vector3(0, floor_y * 0.5, -0.15)
		var rail := box(Vector3(w, 0.12, 0.12), def.accent_color, dugout)
		rail.position = Vector3(0, 0.75, -0.2)
		for k in 7:
			var post := box(Vector3(0.08, 0.75, 0.08), def.accent_color.darkened(0.3), dugout)
			post.position = Vector3(-w * 0.5 + 0.5 + k * (w - 1.0) / 6.0, 0.37, -0.2)
		# The signboard over the opening (as on the sheets): a tall band in
		# the club's color, the name large between its emblems, a lit trim.
		var band_h := 1.5
		var band_y := DUGOUT_ROOF + band_h * 0.5 - 0.5
		var fascia := box(Vector3(w + 1.0, band_h, 0.3), club.primary_color.darkened(0.15) if is_home else home.dark_color, dugout)
		fascia.position = Vector3(0, band_y, -0.35)
		for edge: float in [-1.0, 1.0]:
			var stripe := box(Vector3(w + 1.1, 0.1, 0.32), home.accent_color, dugout)
			stripe.position = Vector3(0, band_y + edge * (band_h * 0.5 - 0.05), -0.37)
			stripe.material_override = glow(home.accent_color, 1.2)
			var badge := Emblem.build(club, 1.15, 0.5)
			badge.position = Vector3(edge * (w * 0.5 - 0.6), band_y, -0.55)
			badge.rotation.y = PI
			dugout.add_child(badge)
		var sign := label(club.full_name().to_upper() if is_home else "VISITORS", 150, home.highlight_color, dugout)
		sign.position = Vector3(0, band_y, -0.52)
		sign.rotation.y = PI
		sign.outline_size = 16
		sign.outline_modulate = home.dark_color
		# Fit the name inside the band: capitals about 60% of its height,
		# and between the badges.
		sign.pixel_size = band_h * 0.6 / (0.7 * sign.font_size)
		var room := w - 3.0
		var wide := sign.font.get_string_size(sign.text, HORIZONTAL_ALIGNMENT_LEFT, -1, sign.font_size).x * sign.pixel_size
		if wide > room * 0.82:
			sign.pixel_size *= room * 0.82 / wide
		# Under the roof, a row of warm lamps (the sheets' dugouts glow), and
		# a lantern on the wall either side of the opening.
		var warm := Color(1.0, 0.86, 0.6)
		var lamps := int(w / 1.6)
		for k in lamps:
			var bulb := box(Vector3(0.45, 0.07, 0.22), warm, dugout)
			bulb.position = Vector3(-w * 0.5 + (k + 0.5) * w / lamps, DUGOUT_ROOF - 0.34, 0.5)
			bulb.material_override = glow(warm, 3.0)
		for end: float in [-1.0, 1.0]:
			var lantern := Node3D.new()
			lantern.position = Vector3(end * (w * 0.5 + 0.2), 1.7, -0.6)
			dugout.add_child(lantern)
			box(Vector3(0.46, 0.08, 0.46), def.accent_color.darkened(0.4), lantern).position.y = 0.42
			box(Vector3(0.46, 0.08, 0.46), def.accent_color.darkened(0.4), lantern).position.y = -0.42
			var flame := box(Vector3(0.36, 0.76, 0.36), warm, lantern)
			flame.material_override = glow(warm, 3.5)
			box(Vector3(0.1, 0.1, 0.4), def.accent_color.darkened(0.4), lantern).position = Vector3(0, 0.3, 0.3)
		# The bench along the front, the players sitting on it in their
		# club's jerseys (as on every sheet), the back wall dark behind.
		var bench := box(Vector3(w - 1.0, 0.1, 0.5), club.secondary_color.darkened(0.2), dugout)
		bench.position = Vector3(0, floor_y + 0.47, 1.05)
		var bench_back := box(Vector3(w - 1.0, 0.5, 0.08), club.secondary_color.darkened(0.35), dugout)
		bench_back.position = Vector3(0, floor_y + 0.75, 1.32)
		# Against the back wall: the helmet cubbies and the bat rack either
		# side of the emblem, the drinks cooler down at one end.
		for prop: Array in [[&"helmet_cubbies", -w * 0.3, 2.3, 3.1, 0.0], [&"bat_rack", w * 0.3, 1.5, 3.36, 0.5], [&"water_cooler", w * 0.5 - 1.3, 0.75, 2.3, 0.0]]:
			if web_halo or not ModelKit.has(prop[0]):
				continue
			var item := ModelKit.spawn(prop[0], prop[2], RandomNumberGenerator.new())
			var box := ModelKit._aabb(item)
			var c := box.get_center() * item.scale.x
			# Models face +Z; the dugout's field side is -Z.
			item.rotation.y = PI
			item.position = Vector3(prop[1] + c.x, floor_y + prop[4] - box.position.y * item.scale.y, prop[3] + c.z)
			dugout.add_child(item)
		var mark := Emblem.build(club, 1.8, 0.4)
		mark.position = Vector3(0, 1.4, 3.44)
		mark.rotation.y = PI
		dugout.add_child(mark)
		var spots: Array[Vector3] = []
		var x := -w * 0.5 + 1.0
		while x < w * 0.5 - 1.0:
			if rng.randf() < 0.85:
				spots.append(dugout.transform * Vector3(x, floor_y, 0.8))
			x += 0.75
		var bench_shade := PackedFloat32Array()
		bench_shade.resize(spots.size())
		bench_shade.fill(0.78)
		add_fans(spots, "Bench_%s" % club.abbreviation, club, bench_shade)
		# Seated whatever the stands are doing.
		var bench_node: MultiMeshInstance3D = get_node_or_null("Bench_%s" % club.abbreviation)
		if bench_node != null:
			var m: ShaderMaterial = (bench_node.material_override as ShaderMaterial).duplicate()
			m.set_shader_parameter("excitement", 0.0)
			bench_node.material_override = m


## The field's wall round the foul territory: from each foul pole round
## behind home, at the front of the stands, padded in the outfield wall's
## color with a cap rail and a dirt track in front, open at the dugouts;
## behind the plate it stands taller with the backstop net above it.
func _build_backstop() -> void:
	var pad := SurfaceTool.new()
	pad.begin(Mesh.PRIMITIVE_TRIANGLES)
	var track := SurfaceTool.new()
	track.begin(Mesh.PRIMITIVE_TRIANGLES)
	var net := SurfaceTool.new()
	net.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wall_color := def.outfield_wall_color
	var cap := def.accent_color.darkened(0.35)
	for side: float in [-1.0, 1.0]:
		var a := 45.0
		while a < 180.0 - 0.01:
			var b := minf(a + 1.0, 180.0)
			# Always in increasing spray angle, so both sides wind (and are
			# lit) the same way.
			var sa := a * side if side > 0.0 else -b
			var sb := b * side if side > 0.0 else -a
			var ra := profile(sa).x - 0.15
			var rb := profile(sb).x - 0.15
			var mid := (a + b) * 0.5
			# Out past the poles the outfield wall's own track runs on.
			if a >= 44.0:
				var t0 := smoothstep(45.0, 50.0, absf(sa))
				var t1 := smoothstep(45.0, 50.0, absf(sb))
				_quad(track, point(sa, ra - TRACK_WIDTH * t0, GrayboxField.TRACK_TOP), point(sa, ra, GrayboxField.TRACK_TOP), point(sb, rb, GrayboxField.TRACK_TOP), point(sb, rb - TRACK_WIDTH * t1, GrayboxField.TRACK_TOP), Color.WHITE)
			if absf(mid - DUGOUT_ANGLE) > dugout_half_angle() and not is_water(sa):
				var ha := profile(sa).y - 0.3
				var hb := profile(sb).y - 0.3
				_quad(pad, point(sa, ra, 0.0), point(sb, rb, 0.0), point(sb, rb, hb), point(sa, ra, ha), wall_color)
				_quad(pad, point(sa, ra - 0.12, ha), point(sb, rb - 0.12, hb), point(sb, rb - 0.12, hb + 0.18), point(sa, ra - 0.12, ha + 0.18), cap)
				_quad(pad, point(sa, ra - 0.12, ha + 0.18), point(sb, rb - 0.12, hb + 0.18), point(sb, rb + 0.3, hb + 0.18), point(sa, ra + 0.3, ha + 0.18), cap.darkened(0.2))
				_quad(pad, point(sa, ra - 0.12, ha), point(sb, rb - 0.12, hb), point(sb, rb, hb), point(sa, ra, ha), cap.darkened(0.3))
			# The backstop net over the wall behind the plate.
			if a >= 140.0:
				var h := BACKSTOP_WALL + 0.2
				_quad(net, point(sa, ra, h), point(sb, rb, h), point(sb, rb + 1.5, h + 9.0), point(sa, ra + 1.5, h + 9.0), Color.WHITE)
			a = b
	pad.generate_normals()
	var walls := MeshInstance3D.new()
	walls.name = "FieldWall"
	walls.mesh = pad.commit()
	var pad_mat := StandardMaterial3D.new()
	pad_mat.vertex_color_use_as_albedo = true
	pad_mat.vertex_color_is_srgb = true
	pad_mat.roughness = 0.75
	pad_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	walls.material_override = pad_mat
	add_child(walls)
	track.generate_normals()
	var dirt := MeshInstance3D.new()
	dirt.name = "FoulTrack"
	dirt.mesh = track.commit()
	var dirt_mat := GrayboxField._surface(GrayboxField.DIRT, GrayboxField.DIRT_TEX, GrayboxField.DIRT_NORMAL, 0.556, 3.0, 0.0, web_halo)
	dirt_mat.set_shader_parameter("detail_strength", 0.45)
	dirt.material_override = dirt_mat
	add_child(dirt)
	net.generate_normals()
	var netting := MeshInstance3D.new()
	netting.name = "Backstop"
	netting.mesh = net.commit()
	var net_mat := StandardMaterial3D.new()
	net_mat.albedo_color = Color(0.08, 0.08, 0.1, 0.32)
	net_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	net_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	net_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	netting.material_override = net_mat
	add_child(netting)


## The club's name behind home, as every sheet has it: a band in the
## club's dark color along the top of the backstop wall (a plain backdrop
## for the pitch), and the name with an emblem either end on the first
## deck's fascia above it, out of the pitcher's line to the plate.
func _build_backstop_banner(home: TeamDef) -> void:
	var root := Node3D.new()
	root.name = "BackstopBanner"
	add_child(root)
	var span := 26.0
	var band := SurfaceTool.new()
	band.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := BACKSTOP_WALL
	var lo := h * 0.32
	var hi := h - 0.12
	var a := 180.0 - span
	while a < 180.0 + span - 0.01:
		var b := a + 1.0
		var sa := wrapf(a, -180.0, 180.0)
		var sb := wrapf(b, -180.0, 180.0)
		var ra := profile(sa).x - 0.2
		var rb := profile(sb).x - 0.2
		_quad(band, point(sa, ra, lo), point(sb, rb, lo), point(sb, rb, hi), point(sa, ra, hi), home.dark_color.srgb_to_linear())
		a = b
	band.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = band.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.6
	mi.material_override = m
	root.add_child(mi)
	# Along the band either side of the plate, the club's emblem (as the
	# sheets paint theirs); straight behind the plate stays plain, the
	# pitcher's backdrop.
	for off: float in [-24.0, -17.0, -10.0, 10.0, 17.0, 24.0]:
		var ang := wrapf(180.0 + off, -180.0, 180.0)
		var mark := Emblem.build(home, (hi - lo) * 0.82, 0.3)
		mark.position = point(ang, profile(ang).x - 0.3, (lo + hi) * 0.5)
		root.add_child(mark)
		face_home(mark)
	# The name itself stands up on the first deck's fascia behind home,
	# above the pitcher's eye line rather than right behind the batter.
	var k := rows_per_deck()
	var text := home.team_name.to_upper()
	var px := FASCIA_LETTER / (0.7 * 110.0)
	var glyph := 110.0 * px * 0.66
	var r := deck_front(180.0, profile(180.0), k).x
	var total := rad_to_deg(text.length() * glyph / r)
	for i in text.length():
		var ang := wrapf(180.0 - total * 0.5 + total * (i + 0.5) / text.length(), -180.0, 180.0)
		var front := deck_front(ang, profile(ang), k)
		var letter := label(text[i], 110, home.highlight_color, root)
		letter.pixel_size = px
		letter.outline_size = 10
		letter.outline_modulate = home.dark_color
		letter.position = point(ang, front.x - 0.15, front.y + FASCIA_LETTER_Y)
		face_home(letter)
	for side: float in [-1.0, 1.0]:
		var ang := wrapf(180.0 + side * (total * 0.5 + 2.5), -180.0, 180.0)
		var front := deck_front(ang, profile(ang), k)
		var badge := Emblem.build(home, 1.2, 0.4)
		badge.position = point(ang, front.x - 0.2, front.y + FASCIA_LETTER_Y)
		root.add_child(badge)
		face_home(badge)


## Tall club banners hanging from the first deck's front either side of
## home, as the castle, temple and arena sheets show them: a rod, the cloth
## in the club's color with a trim either edge, the emblem on it, a
## pointed tail.
func _build_hanging_banners(home: TeamDef) -> void:
	var root := Node3D.new()
	root.name = "HangingBanners"
	add_child(root)
	var k := rows_per_deck() if def.decks > 1 else 0
	# Clear of the home centerpiece, either side of it.
	var piece := home_piece()
	var inner: float = (piece[2] + 3.0) if not piece.is_empty() else 12.0
	for off: float in [-inner - 12.0, -inner, inner, inner + 12.0]:
		var ang := wrapf(180.0 + off, -180.0, 180.0)
		var p := profile(ang)
		var top: float
		var radius: float
		if k > 0 and k < int(p.z):
			var front := deck_front(ang, p, k)
			top = front.y - FASCIA_DROP - 0.05
			radius = front.x - 0.25
		else:
			var st := stand_top(ang)
			top = st.y + 4.0
			radius = st.x - 0.4
		var length := clampf(top - (p.y + 2.5), 3.0, 8.0)
		var banner := Node3D.new()
		root.add_child(banner)
		banner.position = point(ang, radius, top)
		face_home(banner)
		# The club's boldest color on the inner pair, its dark on the outer.
		var bold := home.primary_color if home.primary_color.s * home.primary_color.v >= home.secondary_color.s * home.secondary_color.v else home.secondary_color
		var cloth_color := bold if absf(off) <= inner else home.dark_color
		box(Vector3(3.6, 0.14, 0.14), def.accent_color.darkened(0.2), banner).position = Vector3(0, 0, 0)
		var cloth := box(Vector3(3.0, length, 0.05), cloth_color, banner)
		cloth.position = Vector3(0, -length * 0.5, 0)
		for edge: float in [-1.0, 1.0]:
			var trim := box(Vector3(0.2, length, 0.07), home.highlight_color, banner)
			trim.position = Vector3(edge * 1.4, -length * 0.5, 0.01)
		for edge: float in [-1.0, 1.0]:
			var tail := box(Vector3(2.0, 1.0, 0.05), cloth_color, banner)
			tail.position = Vector3(edge * 0.75, -length - 0.3, 0)
			tail.rotation.z = edge * deg_to_rad(30.0)
		var badge := Emblem.build(home, 2.1, 0.4)
		badge.position = Vector3(0, -length * 0.45, 0.06)
		banner.add_child(badge)

## Where the wall's distance numbers stand (degrees): pole numbers at
## +-37 (showing the pole's distance), the alleys at +-22.5, center at 0.
const ALLEY_MARKS := [-37.0, -22.5, 0.0, 22.5, 37.0]


## The wall's dressing: distances in big numbers (the foul-pole distances
## near each pole, as on the sheets, and center field) and the home club's
## emblem near each pole and in the alleys. A park whose wall art has a
## sheet layout paints its own emblems, and may set the numbers' color.
func _build_markers(home: TeamDef) -> void:
	var art := def.pieces_of(&"wall_art")
	var laid_out := not art.is_empty() and not (art[0].param("layout") as Array).is_empty()
	var color := def.accent_color
	if not art.is_empty() and Color(art[0].param("numbers")).a > 0.0:
		color = Color(art[0].param("numbers"))
	# The poles' distances shown just in from each pole, then the alleys'
	# (left- and right-center, 22.5 degrees) and center field at their own
	# spots: every number is the real distance there.
	for spot_angle: float in ALLEY_MARKS:
		var at := signf(spot_angle) * 45.0 if absf(spot_angle) > 30.0 else spot_angle
		var d := FieldLayout.fence_distance(at, tuning)
		var h := FieldLayout.fence_height(spot_angle, tuning)
		var marker := label(str(roundi(d * 3.2808)), 200, color)
		# Big gold numbers, most of the wall's height, as on the sheets.
		marker.pixel_size = 0.016 * clampf(h / 4.0, 0.5, 1.0)
		marker.outline_size = 12
		marker.outline_modulate = Color(0, 0, 0, 0.6)
		var inward := wall_inward(spot_angle)
		# Off the wall face by enough that the wall either side (which turns
		# toward home at the center-field peak) never cuts into the digits.
		var spot := point(spot_angle, FieldLayout.fence_distance(spot_angle, tuning), minf(h * 0.55, 2.2)) + inward * 0.75
		if web_halo:
			# Keep the middle distance off the pitcher's silhouette and
			# off the shadow under the catch. Distance still reads at CF.
			marker.pixel_size *= 0.74
			if is_zero_approx(spot_angle):
				spot.x += 5.5
				spot.z = -FieldLayout.fence_distance(FieldLayout.spray_angle_of(spot), tuning) + 0.85
		marker.look_at_from_position(spot, spot - inward, Vector3.UP)
	if laid_out:
		return
	for angle: float in [-43.0, -12.0, 12.0, 43.0]:
		var h := FieldLayout.fence_height(angle, tuning)
		if h < 1.2:
			continue
		var mark := Emblem.build(home, minf(h * 0.75, 3.2), 0.4)
		mark.name = "WallEmblem"
		add_child(mark)
		var inward := wall_inward(angle)
		var spot := point(angle, FieldLayout.fence_distance(angle, tuning), minf(h * 0.5, 2.0)) + inward * 0.35
		mark.look_at_from_position(spot, spot - inward, Vector3.UP)


## Club wordmarks along the deck fronts (and the low wall of the first
## deck), alternating the club name and city, facing the field.
func _build_fascia(home: TeamDef) -> void:
	var root := Node3D.new()
	root.name = "Fascia"
	add_child(root)
	var words := [home.team_name.to_upper(), home.city.to_upper()]
	var n := 0
	for d in def.decks:
		var k := d * rows_per_deck()
		var pixel := FASCIA_LETTER / (0.7 * 110.0) if d > 0 else 0.009
		# Letter by letter, each on the band at its own angle, so the words
		# follow the curve of the stands. About 0.62 em per glyph.
		var glyph := 110.0 * pixel * 0.62
		var last := 180.0 - HOME_NAME_SPAN if d == 1 else (152.0 if d == 0 else 172.0)
		for side: float in [-1.0, 1.0]:
			var a := 62.0
			while true:
				var text: String = words[n % 2]
				var span := rad_to_deg((text.length() * glyph) / maxf(profile(a * side).x, 10.0))
				if a + span > last:
					break
				# The low wall opens onto the dugout: no words across it.
				var gap := dugout_half_angle() + 1.0
				if d == 0 and a < DUGOUT_ANGLE + gap and a + span > DUGOUT_ANGLE - gap:
					a = DUGOUT_ANGLE + gap
					continue
				# Whole words only: none where the deck runs out under them.
				var whole := true
				for i in text.length():
					if k >= int(profile((a + span * (i + 0.5) / text.length()) * side).z):
						whole = false
				for i in text.length() if whole else 0:
					var angle := (a + span * (i + 0.5) / text.length()) * side
					var p := profile(angle)
					var height := (row_height(angle, p, k) + (0.0 if k == 0 else row_height(angle, p, k - 1))) * 0.5
					var radius := p.x + k * ROW_DEPTH
					if k > 0 and overhang(angle) > 0.05:
						# On the overhanging deck's fascia, under the bunting.
						var front := deck_front(angle, p, k)
						radius = front.x
						height = front.y + FASCIA_LETTER_Y
					# Seen from the field, the third-base words run toward home.
					var letter := label(text[i] if side > 0.0 else text[text.length() - 1 - i], 110, home.dark_color if d > 0 else Color.WHITE, root)
					letter.pixel_size = pixel
					letter.position = point(angle, radius - 0.15, height)
					face_home(letter)
				if whole:
					n += 1
				a += span + rad_to_deg(6.0 / maxf(profile(a * side).x, 10.0))


# --- Scoreboard -----------------------------------------------------------

## Line score grid (9 innings, R H E), team names and count lamps on a board
## whose local +Z faces the field. Returns the board's updatable parts.
func board_face(board: Node3D, home: TeamDef, away: TeamDef, number_color: Color, header_color: Color, with_batter: bool) -> Dictionary:
	var cells := {}
	for c in 12:
		var x := -9.0 + c * 2.1
		var header: String = "%d" % (c + 1) if c < 9 else ["R", "H", "E"][c - 9]
		var h := label(header, 72, header_color, board)
		h.position = Vector3(x, 3.6, 0.3)
		for row in 2:
			var cell := label("", 88, number_color, board)
			cell.position = Vector3(x, 1.4 - row * 2.4, 0.3)
			cells[Vector2i(c, row)] = cell
	for row in 2:
		var club := away if row == 0 else home
		var name := label(club.abbreviation, 88, MatchHud.text_color(club), board)
		name.position = Vector3(-13.0, 1.4 - row * 2.4, 0.3)
	# Count lamps: balls, strikes, outs.
	var lamps := {}
	var groups := {"B": [3, Color(0.3, 1.0, 0.4)], "S": [2, Color(1.0, 0.3, 0.25)], "O": [2, Color(1.0, 0.75, 0.2)]}
	var gx := -12.0
	for key in ["B", "S", "O"]:
		var tag := label(key, 72, Color.WHITE, board)
		tag.position = Vector3(gx, -3.6, 0.3)
		var bulbs: Array[MeshInstance3D] = []
		for i in groups[key][0]:
			var lamp := MeshInstance3D.new()
			var sphere := SphereMesh.new()
			sphere.radius = 0.45
			sphere.height = 0.9
			lamp.mesh = sphere
			lamp.position = Vector3(gx + 1.4 + i * 1.15, -3.6, 0.3)
			board.add_child(lamp)
			bulbs.append(lamp)
		lamps[key] = [bulbs, groups[key][1]]
		gx += 7.5
	var batter: Label3D = null
	if with_batter:
		batter = label("", 72, Color.WHITE, board)
		batter.position = Vector3(0, -5.8, 0.3)
	return {"cells": cells, "lamps": lamps, "batter": batter}


## Takes the video board over for a celebration (see Jumbotron.play_moment).
func board_moment(kind: StringName, data: Dictionary = {}) -> void:
	for board in _boards:
		if board.has("jumbo"):
			(board["jumbo"] as Jumbotron).play_moment(kind, data)


## Updates the board from the match (cheap when nothing changed).
func update_scoreboard(state: MatchState, roster: MatchRoster) -> void:
	if _boards.is_empty():
		return
	var p := roster.player(state.current_batter()) if roster != null else null
	var key := "%s|%s|%s|%s|%d%d%d|%s" % [state.line_score, state.score, state.hits, state.errors, state.balls, state.strikes, state.outs, state.current_batter()]
	if key == _board_key:
		return
	_board_key = key
	var first := maxi(state.inning - 8, 1)  # extra innings scroll the window
	var lit := {"B": state.balls, "S": state.strikes, "O": state.outs}
	for board in _boards:
		if board.has("jumbo"):
			(board["jumbo"] as Jumbotron).show_state(state, roster)
		if board.has("card"):
			_fill_card(board["card"], p, state)
		if not board.has("cells"):
			continue
		var cells: Dictionary = board["cells"]
		for row in 2:
			var line: Array = state.line_score[row]
			for c in 9:
				var inning := first + c
				var text := ""
				if inning - 1 < line.size():
					text = str(line[inning - 1])
				elif inning == state.inning and (row == 0) == state.is_top and not state.game_over:
					text = "-"
				cells[Vector2i(c, row)].text = text
			cells[Vector2i(9, row)].text = str(state.score[row])
			cells[Vector2i(10, row)].text = str(state.hits[row])
			cells[Vector2i(11, row)].text = str(state.errors[row])
		var lamps: Dictionary = board["lamps"]
		for k in lamps:
			var bulbs: Array = lamps[k][0]
			for i in bulbs.size():
				var on: bool = i < lit[k]
				(bulbs[i] as MeshInstance3D).material_override = glow(lamps[k][1], 2.2) if on else GrayboxField._mat(Color(0.12, 0.12, 0.14))
		if board["batter"] != null:
			board["batter"].text = "AT BAT  #%d %s" % [p.number, p.display_name.to_upper()] if p != null else ""


## The centerpiece's batter card: number, name, position and season line.
func _fill_card(card: Dictionary, p: PlayerDef, state: MatchState) -> void:
	if p == null:
		for key in card:
			card[key].text = ""
		return
	var position: StringName = &"dh"
	var defense: Dictionary = state.defense[state.batting_team()]
	for pos: StringName in defense:
		if defense[pos] == p.id:
			position = pos
	var line := SeasonLine.for_player(p)
	card["number"].text = "#%d" % p.number
	card["name"].text = p.display_name.to_upper()
	card["position"].text = String(position).to_upper()
	card["avg"].text = SeasonLine.avg_text(line["avg"])
	card["hr"].text = str(line["hr"])
	card["rbi"].text = str(line["rbi"])


# --- Kit for modules --------------------------------------------------------

## A material for a surface name: a StadiumSurfaces kind, or &"structure",
## &"facade", &"stand" or &"ground" for the park's own picks.
func surface_mat(surface: StringName, color: Color) -> StandardMaterial3D:
	match surface:
		&"structure":
			surface = def.structure_surface
		&"facade":
			surface = def.facade_surface
			color = def.facade_tint() if color == def.structure_color else color
		&"stand":
			surface = def.stand_surface
		&"ground":
			surface = def.ground_surface
	return StadiumSurfaces.material(surface, color)


## A node name not yet used in this park ("Warehouse", "Warehouse2", ...),
## so a park can hold more than one of a module.
func unique_name(base: String) -> String:
	var n: int = _names.get(base, 0) + 1
	_names[base] = n
	return base if n == 1 else "%s%d" % [base, n]


## A scoreboard face (from board_face) the match keeps up to date.
func add_board(board: Dictionary) -> void:
	_boards.append(board)


## The direction off the outfield wall toward the field at a spray angle
## (the wall's own facing, following its curve).
func wall_inward(angle: float) -> Vector3:
	var before := FieldLayout.direction_for_spray(angle - 1.0) * FieldLayout.fence_distance(angle - 1.0, tuning)
	var after := FieldLayout.direction_for_spray(angle + 1.0) * FieldLayout.fence_distance(angle + 1.0, tuning)
	var inward := (after - before).cross(Vector3.UP).normalized()
	if inward.dot(-FieldLayout.direction_for_spray(angle)) < 0.0:
		inward = -inward
	return inward


## A box in a flat color, or in one of the park's surfaces (a
## StadiumSurfaces kind such as &"brick", or &"structure" / &"facade" for the
## park's own choice) tinted to that color.
func box(size: Vector3, color: Color, parent: Node = null, surface: StringName = &"") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = surface_mat(surface, color)
	(parent if parent != null else self).add_child(mi)
	return mi


func label(text: String, size: int, color: Color, parent: Node = null) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = DISPLAY_FONT
	l.font_size = size
	l.pixel_size = 0.012
	l.modulate = color
	l.outline_size = 0
	l.double_sided = false
	(parent if parent != null else self).add_child(l)
	return l


func face_home(node: Node3D) -> void:
	var p := node.position
	node.look_at_from_position(p, p + (p - Vector3(0, p.y, 0)), Vector3.UP)


static func glow(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m
