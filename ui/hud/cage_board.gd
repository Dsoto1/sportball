extends Control
## Only draw on the menu, a new delivery or a result. The pitch itself
## uses the unmodified batting camera, zone and timing guide.
const Cage := preload("res://app/batting_cage.gd")
const PLAY := 10
const BACK := 11
const ZONE := 12
const REPEAT := 13
const INK := Color("071632")
const BLUE := Color("163968")
const LINE := Color("395e90")
const ICE := Color("afc9ec")
const MINT := Color("69f6d0")
const GOLD := MenuStyle.GOLD
const HEAD := MenuStyle.HEAD_FONT
const BOX := Vector2(1600, 900)
var session: Cage
var pad := false
var recap := false
var loading := false
var _family := ""
var _result: ContactResult
var _feel := ContactFeedback.Feel.NORMAL
var _areas: Array[Rect2] = []
var _actions: Array[Vector2i] = []
var _poster: Control
var _body := MenuStyle.body(700)


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_poster = preload("res://ui/menu/web_cover.gd").new()
	_poster.show_behind_parent = true
	add_child(_poster)


func setup(cage: Cage, gamepad: bool) -> void:
	session = cage
	pad = gamepad
	recap = false
	_result = null
	_poster.show()
	show()
	queue_redraw()


func ready_pitch(family: String) -> void:
	_family = family
	recap = false
	_result = null
	_poster.hide()
	queue_redraw()


func result(contact: ContactResult, kind: ContactFeedback.Feel) -> void:
	_result = contact
	_feel = kind
	queue_redraw()


func _scale_factor() -> float:
	return minf(size.x / BOX.x, size.y / BOX.y)


func hit(point: Vector2) -> Vector2i:
	var p := get_global_transform_with_canvas().affine_inverse() * point
	p = (p - size * 0.5) / _scale_factor() + BOX * 0.5
	for i in _areas.size():
		if _areas[i].has_point(p):
			return _actions[i]
	return Vector2i(-1, 0)


func _button(r: Rect2, action: int, step := 0) -> void:
	_areas.append(r)
	_actions.append(Vector2i(action, step))


func _text(x: float, y: float, text: String, px: int, ink: Color = Color.WHITE, body := false, width := 0.0, center := false) -> void:
	var font := _body if body else HEAD
	if width > 0:
		var measure := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if measure > width:
			px = maxi(14, floori(px * width / measure))
	draw_string(font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT,
		width if width > 0 else -1.0, px, ink)


func _panel(r: Rect2, fill := INK, rim := LINE) -> void:
	draw_rect(r, fill)
	draw_rect(r, rim, false, 2.0)


func _arrow(r: Rect2, sign_x: int, color: Color) -> void:
	var c := r.get_center()
	var d := Vector2(sign_x * 7, 0)
	draw_polyline(PackedVector2Array([c - d - Vector2(0, 13), c + d, c - d + Vector2(0, 13)]), color, 4, true)


func _cta(rect: Rect2, title: String, action: int, primary := false) -> void:
	var color := GOLD if primary else BLUE
	MenuStyle.draw_panel(self, rect, color, color if primary else LINE, 2.0, 0.15, false)
	_text(rect.position.x + 14, rect.get_center().y + 11, title, 34, INK if primary else Color.WHITE, false, rect.size.x - 28, true)
	_button(rect, action)


func _draw() -> void:
	_areas.clear()
	_actions.clear()
	if not visible or session == null:
		return
	var zoom := _scale_factor()
	draw_set_transform((size - BOX * zoom) * 0.5, 0, Vector2.ONE * zoom)
	if session.panel:
		_setup_card()
	elif recap:
		_summary()
	else:
		_live()


func _setup_card() -> void:
	draw_rect(Rect2(-500, -500, 2600, 1900), Color(0.015, 0.04, 0.14, 0.46))
	_text(85, 75, "SPORTBALL    /    TRAINING", 23, MINT, true)
	_text(81, 164, "BATTING CAGE", 101)
	_text(620, 152, Cage.NOTES[session.mode], 28, Color.WHITE, true, 880)
	_panel(Rect2(86, 203, 850, 494))
	var is_tour := session.mode == Cage.Mode.TOUR
	for i in Cage.TITLES.size():
		var y := 216.0 + 78.0 * i
		var focus := i == session.row
		var r := Rect2(100, y, 822, 74)
		var locked := is_tour and i == Cage.Option.TARGET
		if focus:
			draw_rect(r, GOLD)
		elif i % 2 == 1:
			draw_rect(r, Color("10274a"))
		var ink := INK if focus else (ICE if locked else Color.WHITE)
		_text(130, y + 46, Cage.TITLES[i].to_upper(), 22, INK if focus else ICE, true)
		_text(355, y + 51, session.value(i).to_upper(), 43, ink, false, 473, true)
		if not locked:
			for step: int in [-1, 1]:
				_arrow(Rect2(277 if step < 0 else 835, y, 76, 74), step, ink if focus else GOLD)
			_button(Rect2(260, y, 95, 74), i, -1)
			_button(Rect2(355, y, 567, 74), i, 1)
			_button(Rect2(100, y, 160, 74), i)
	_panel(Rect2(962, 203, 550, 494), Color("0a2040"))
	var hitter := session.batter()
	MenuStyle.club_mark(self, Rect2(988, 221, 77, 77), session.team())
	_text(1084, 255, hitter.display_name.to_upper(), 39, Color.WHITE, false, 402)
	var hand := "LEFT" if hitter.bats_left() else "RIGHT"
	_text(1084, 286, "%s  /  %s STANCE" % [hand, BattingStyles.NAMES[BattingStyles.for_player(hitter)].to_upper()], 20, ICE, true, 405)
	draw_line(Vector2(991, 313), Vector2(1483, 313), LINE, 2)
	var selected := Cage.MIX if is_tour else session.target
	_grid(Vector2(1110, 337), 84, selected, not is_tour)
	var label := "ROTATING TARGETS" if is_tour else session.target_name(selected).to_upper()
	_text(981, 640, label, 36, GOLD, false, 510, true)
	_text(983, 675, "BATTER’S VIEW", 18, ICE, true, 508, true)
	if loading:
		_panel(Rect2(86, 731, 1426, 91))
		_text(122, 791, "PREPARING THE FIELD…", 44, GOLD)
		return
	_cta(Rect2(97, 743, 222, 68), "LT   BACK" if pad else "F   BACK", BACK)
	_text(365, 769, "D-pad to choose and adjust" if pad else "Arrows to adjust or click a target", 24, Color.WHITE, true, 706)
	var rule := "+250 for squaring up an edge pitch" if is_tour else "Chain perfect hits for up to +500 per swing"
	_text(365, 804, rule, 22, MINT, true, 720)
	_cta(Rect2(1122, 734, 380, 85), "A    START" if pad else "SPACE    START", PLAY, true)


func _grid(origin: Vector2, cell: float, selected: int, interactive := false) -> void:
	for i in 9:
		var pos := origin + Vector2(i % 3, floori(i / 3.0)) * cell
		var r := Rect2(pos, Vector2.ONE * cell)
		var chosen := selected == i
		draw_rect(r.grow(-2), GOLD if chosen else BLUE)
		if selected == Cage.MIX or chosen:
			draw_circle(r.get_center(), cell * 0.165, INK if chosen else MINT, true, -1, true)
		if interactive:
			_button(r, ZONE, i)


func _live() -> void:
	var n := session.reps + int(_result == null)
	var tally := "REP %02d" % n if session.mode == Cage.Mode.FREE else "%02d / 10" % n
	_panel(Rect2(32, 28, 444, 127), Color("071632f2"))
	_grid(Vector2(50, 43), 32, session.location)
	_text(166, 84, _family.to_upper(), 45, Color.WHITE, false, 279)
	_text(166, 127, "%d MPH   /   %s" % [session.mph, session.target_name(session.location).to_upper()], 21, MINT, true, 289)
	_panel(Rect2(1094, 28, 473, 115), Color("071632f2"))
	_text(1117, 69, Cage.MODES[session.mode].to_upper() + "     " + tally, 24, ICE, true, 425)
	_text(1117, 124, "%d PTS" % session.score, 50, GOLD, false, 219)
	_text(1345, 119, "%d STREAK" % session.chain, 31, MINT)
	if _result != null:
		_feedback()
	_cta(Rect2(34, 812, 229, 59), "LT   SETUP" if pad else "F   SETUP", BACK)
	if _result == null:
		var controls := "Left stick   Aim     A   Contact     X   Power" if pad else "WASD   Aim     J   Contact     K   Power"
		_panel(Rect2(286, 813, 593, 58), Color("071632ee"))
		_text(303, 850, controls, 22, Color.WHITE, true, 560, true)
	elif not session.complete():
		if session.mode == Cage.Mode.FREE:
			_cta(Rect2(289, 812, 250, 59), "LB   REPEAT" if pad else "Q   REPEAT", REPEAT, true)
		_cta(Rect2(564, 812, 223, 59), "RB   NEXT" if pad else "E   NEXT", PLAY)


func _feedback() -> void:
	var fair := _result.outcome == ContactResult.Outcome.IN_PLAY
	var take := _result.outcome == ContactResult.Outcome.TAKE
	var title := ContactFeedback.contact_word(_feel)
	if not fair:
		title = ["TAKE", "SWING & MISS", "FOUL"][_result.outcome]
	elif _result.is_bunt:
		title = "BUNT"
	elif title.is_empty():
		title = "SOLID" if _result.quality >= ContactFeedback.SOLID else "IN PLAY"
	var ink := GOLD if session.chain > 0 else Color.WHITE
	_panel(Rect2(32, 183, 419, 245), Color("071632f5"))
	draw_rect(Rect2(32, 183, 7, 245), ink)
	_text(61, 251, title, 61, ink, false, 365)
	var ms := roundi(_result.timing_offset * 1000.0)
	var timing := "PERFECT TIMING" if absf(_result.timing_norm) <= ContactFeedback.PERFECT_NORM else "%d MS %s" % [absi(ms), "EARLY" if ms < 0 else "LATE"]
	_text(62, 296, "CALLED STRIKE" if take else timing, 24, MINT, true, 360)
	if fair:
		_text(62, 339, "%d MPH EXIT    /    %d° LAUNCH" % [roundi(_result.exit_velocity * ContactFeedback.MPH), roundi(_result.launch_angle)], 21, ICE, true, 363)
		var score := "+%d PTS" % session.last_points
		if session.bonus:
			score += "   INCL. +%d BONUS" % session.bonus
		_text(62, 396, score, 35, GOLD, false, 366)
	else:
		_text(62, 350, "Swing when the ring turns green." if take else "Track the ball with the yellow ring.", 21, ICE, true, 355)
		_text(62, 402, "+0 PTS", 34, Color.WHITE)


func _summary() -> void:
	draw_rect(Rect2(-500, -500, 2600, 1900), Color("030c20c9"))
	_panel(Rect2(225, 125, 1150, 650))
	_text(280, 202, Cage.MODES[session.mode].to_upper() + "    /    RESULTS", 31, MINT, true)
	_text(276, 317, "%d PTS" % session.score, 117, GOLD)
	var record := "NEW BEST" if session.score > session.best else "BEST   %d" % session.best
	_text(935, 271, record, 47, Color.WHITE)
	_text(935, 314, "GOAL MET" if session.score >= 7000 else "GOAL   7,000 PTS", 25, ICE, true)
	for i in session.results.size():
		var points := session.results[i]
		var x := 280.0 + i * 105.0
		_panel(Rect2(x, 367, 93, 95), BLUE)
		_text(x, 399, "%02d" % (i + 1), 19, ICE, true, 93, true)
		_text(x, 445, str(points), 39, GOLD if points >= 900 else Color.WHITE, false, 93, true)
	var labels := ["FAIR HITS", "PERFECT", "BEST STREAK", "TOP EXIT"]
	var values := [str(session.fair), str(session.perfects), str(session.longest), "%d MPH" % session.peak]
	for i in 4:
		var x := 285.0 + i * 268.0
		_text(x, 530, labels[i], 22, ICE, true)
		_text(x, 598, values[i], 60)
	_cta(Rect2(291, 658, 420, 72), "LT   SETUP" if pad else "F   SETUP", BACK)
	_cta(Rect2(887, 658, 418, 72), "A   SAME TEN" if pad else "SPACE   SAME TEN", PLAY, true)
