extends Control
## Draw only on changes. The score strip shares the ball camera with the
## scorebug and field map, with no per-frame widget construction.
const Rush := preload("res://app/glove_rush.gd")
const Show := preload("res://app/show_meter.gd")
enum { CARD, LIVE, CROWD, FEATURE, REMATCH }
var _rival_title := ""
var _objective := ""
var _partner: PlayerDef
var _turns := 0
var _star: PlayerDef
var _u := 0.0
enum { PLAY, REPEAT, BACK }
const GOLD := Color("ffda58")
const ICE := Color("adcae6")
const MINT := Color("55f5d0")
const INK := Color("07162f")
const BLUE := Color("17456b")
const CORAL := Color("ff997f")
const HEAD := MenuStyle.HEAD_FONT
const BUTTONS := [Rect2(923, 710, 474, 80), Rect2(548, 710, 345, 80), Rect2(201, 710, 317, 80)]
var _mode := CARD
var _rush: Rush
var _club: TeamDef
var _show: Show
var _waiting := false
var _reaction := false


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()


func hit(at: Vector2) -> int:
	var p := get_global_transform_with_canvas().affine_inverse() * at - size * 0.5 + Vector2(800, 450)
	for i in BUTTONS.size():
		if (i != REPEAT or _rush.complete()) and BUTTONS[i].has_point(p):
			return i
	return -1


func present(run: Rush, team: TeamDef) -> void:
	_mode = CARD
	_rush = run
	_club = team
	show()
	queue_redraw()


func live(run: Rush, waiting: bool) -> void:
	_mode = LIVE
	_rush = run
	_waiting = waiting
	show()
	queue_redraw()


func crowd(meter: Show, reaction := true) -> void:
	_mode = CROWD
	_show = meter
	_reaction = reaction
	visible = reaction or meter.points > 0
	queue_redraw()


func _write(x: float, y: float, title: String, fs: int, ink: Color, small := false) -> void:
	MenuStyle.draw_text(self, Vector2(x, y), title, MenuStyle.body(600) if small else HEAD, fs, ink, false)


func _center(box: Rect2, title: String, fs: int, ink: Color) -> void:
	var at := box.get_center() - Vector2(MenuStyle.text_width(title, HEAD, fs), HEAD.get_height(fs)) * 0.5
	_write(at.x, at.y, title, fs, ink)


func _panel(rect: Rect2, fill: Color, rim: Color) -> void:
	MenuStyle.draw_panel(self, rect, fill, rim, 2.0, 0.12, false)


func _draw() -> void:
	if _mode == CARD:
		draw_rect(Rect2(Vector2.ZERO, size), INK)
		draw_set_transform(size * 0.5 - Vector2(800, 450))
		_card()
		return
	draw_set_transform(Vector2(size.x * 0.5 - 800, 0))
	if _mode == REMATCH:
		_panel(Rect2(517, 18, 566, 85), INK, GOLD)
		_panel(Rect2(517, 18, 133, 85), GOLD, GOLD)
		_center(Rect2(517, 18, 133, 85), "RIVALS", 39, INK)
		_fit(671, 23, _rival_title, 34, 387, Color.WHITE)
		_write(671, 66, _objective, 19, MINT, true)
	elif _mode == FEATURE:
		_feature()
	elif _mode == CROWD:
		_crowd_bar()
	else:
		_score_strip()


func _card() -> void:
	var done := _rush.complete()
	var tier := _rush.medal()
	var tint := GOLD if tier == "GOLD" else (Color("cfdfef") if tier == "SILVER" else (Color("f9ae76") if tier == "BRONZE" else MINT))
	draw_colored_polygon(PackedVector2Array([Vector2(-50,0),Vector2(756,0),Vector2(471,900),Vector2(-50,900)]), Color("0e2a50"))
	for i in 18:
		draw_line(Vector2(668 + i * 23, 0), Vector2(383 + i * 23, 900), Color("18477666"), 3, true)
	# Home plate and foul lines behind the scorecard.
	for r in [400, 412, 425, 505]:
		draw_arc(Vector2(1280, 461), r, -PI, 0, 80, Color("28649b60"), 3, true)
	_write(202, 48, "SPORTBALL     /     ARCADE DEFENSE", 18, MINT, true)
	_write(202, 74, "GLOVE", 107, Color.WHITE)
	_write(425, 74, "RUSH", 107, GOLD)
	MenuStyle.club_mark(self, Rect2(887, 57, 113, 113), _club)
	_write(1014, 68, _club.team_name.to_upper(), 43, Color.WHITE)
	_write(1014, 126, "ROOKIE ASSIST" if _rush.assisted else "MANUAL", 17, ICE, true)
	draw_rect(Rect2(202, 195, 1195, 3), Color("38709b"))
	if done:
		if _rush.pace() != "":
			_write(700, 209, _rush.pace(), 19, ICE, true)
		_write(202, 209, "NEW BEST" if _rush.new_best else "FINAL SCORE", 25, MINT, true)
		_write(202, 238, str(_rush.total), 93, Color.WHITE)
		_write(445, 257, tier if tier != "" else "UNRANKED", 49, tint)
		_write(701, 243, "%d / 9 MADE" % _rush.made, 43, Color.WHITE)
		_write(984, 243, "%d STREAK" % _rush.longest, 43, MINT)
		_write(1191, 243, "BEST %d" % _rush.best, 43, GOLD)
	else:
		_write(202, 220, "NINE PLAYS. ONE RUN.", 58, Color.WHITE)
		_write(202, 294, "Make the play for 800. Build a streak and earn style bonuses.", 19, ICE, true)
		_write(980, 222, "PERSONAL BEST", 19, MINT, true)
		_write(980, 249, str(_rush.best), 62, GOLD)
	for i in Rush.NAMES.size():
		var x := 202 + i % 3 * 406
		var y := 347 + floori(i / 3.0) * 91
		var r := Rect2(x, y, 384, 79)
		var color := MINT if i < 3 else (Color("83c4ff") if i < 6 else GOLD)
		if done:
			color = MINT if _rush.rows[i].made else CORAL
		_panel(r, Color("123055"), Color("32597e"))
		draw_colored_polygon(MenuStyle.slanted(Rect2(x, y, 66, 79), 0.12), color)
		_center(Rect2(x, y, 66, 79), "%02d" % (i+1), 37, INK)
		if done:
			_write(x + 79, y + 6, Rush.NAMES[i], 28, Color.WHITE)
			_write(x + 79, y + 44, _rush.rows[i].style, 15, color, true)
			_write(x + 295, y + 19, "+%d" % _rush.rows[i].points, 29, color)
		else:
			_write(x + 82, y + 17, Rush.NAMES[i], 36, Color.WHITE)
	if _rush.notice != "" or _rush.save_error:
		_write(204, 640, "Could not save the local record." if _rush.save_error else _rush.notice, 20, CORAL, true)
	else:
		for j in 3:
			var x := 236 + j * 406
			var color: Color = [Color("efaa75"), Color("d0deef"), GOLD][j]
			for r in [16.0, 21.0]:
				draw_arc(Vector2(x, 653), r, 0, TAU, 40, color, 2.5, true)
			_write(x + 43, 633, "%s    %d PTS" % [Rush.MEDALS[j+1], Rush.CUTS[j]], 34, color)
	for i in BUTTONS.size():
		if i == REPEAT and not done:
			continue
		_panel(BUTTONS[i], GOLD if i == PLAY else BLUE, GOLD if i == PLAY else ICE)
		_center(BUTTONS[i], ["NEW RUN" if done else "START RUN", "SAME NINE", "PRACTICE"][i], 40, INK if i == PLAY else Color.WHITE)


func _score_strip() -> void:
	var i := _rush.rows.size()
	if i >= Rush.MODES.size():
		return
	_panel(Rect2(510, 18, 580, 87), INK, Color("377597"))
	_write(541, 26, "RUSH   %d / 9" % (i + 1), 33, MINT)
	_write(739, 24, "%05d" % _rush.total, 41, Color.WHITE)
	_write(918, 26, "STREAK  %d" % _rush.chain, 31, GOLD)
	for j in 9:
		var color := GOLD if j == i else BLUE
		if j < i:
			color = MINT if _rush.rows[j].made else CORAL
		draw_colored_polygon(MenuStyle.slanted(Rect2(542 + j * 58, 77, 52, 9), 0.24), color)
	if _waiting and i > 0:
		var row := _rush.rows.back() as Dictionary
		var label := "%s     +%d" % [row.style, row.points]
		var color := MINT if row.made else CORAL
		if _rush.pace() != "":
			label += "    /    " + _rush.pace()
		var box := Rect2(510, 111, 580, 52)
		_panel(box, INK, color)
		_center(box, label, 30, color)


func _crowd_bar() -> void:
	var tier := mini(3, _show.points / 35)
	var color: Color = [Color("9acdf9"), MINT, GOLD, CORAL][tier]
	_panel(Rect2(607, 18, 386, 64), INK, color)
	_write(628, 21, "SHOW    /    %s" % ["WARMING UP", "BUZZING", "LOUD", "ROARING"][tier], 28, color)
	_write(887, 21, str(_show.points), 28, Color.WHITE)
	for j in 21:
		draw_rect(Rect2(630 + 16*j, 60, 13, 8), color if _show.points >= 5*(j+1) else BLUE)
	if _reaction:
		_center(Rect2(609, 84, 382, 44), "%s    +%d" % [_show.headline, _show.gain], 31, color)


func rematch(title: String, objective: String, bonus: int) -> void:
	_rival_title = title
	_objective = objective + ("   /   +%d SHOW" % bonus if bonus > 0 else "")
	_mode = REMATCH
	show()
	queue_redraw()


func clear_rematch() -> void:
	if _mode == REMATCH:
		hide()


func _fit(x: float, y: float, title: String, fs: int, width: float, tint: Color) -> void:
	while fs > 16 and MenuStyle.text_width(title, HEAD, fs) > width:
		fs -= 1
	_write(x, y, title, fs, tint)


func spotlight(player: PlayerDef, team: TeamDef, meter: Show, partner: PlayerDef = null, turns := 0) -> void:
	_partner = partner
	_turns = turns
	_mode = FEATURE
	_reaction = false
	_star = player
	_club = team
	_show = meter
	_u = 0
	show()
	queue_redraw()


func progress(u: float) -> void:
	_u = u
	queue_redraw()


func _feature() -> void:
	var kind := PlayerIdentity.role(_star)
	var x := 94.0 - 45.0 * (1.0 - smoothstep(0.0, 0.16, _u))
	_panel(Rect2(x, 588, 525, 186), INK, ICE)
	_panel(Rect2(x + 8, 558, 283, 52), GOLD, GOLD)
	var paired := _partner != null
	_center(Rect2(x + 8, 558, 283, 52), "DOUBLE PLAY DUO" if paired else "PLAYER SPOTLIGHT", 34, INK)
	MenuStyle.club_mark(self, Rect2(x + 12, 624, 106, 106), _club)
	var name := _star.display_name.to_upper()
	if paired:
		_fit(x + 132, 611, name, 38, 364, Color.WHITE)
		_fit(x + 132, 657, _partner.display_name.to_upper(), 38, 364, MINT)
		var tier := "FIRST TURN" if _turns == 1 else ("IN SYNC" if _turns < 5 else "LOCKED IN")
		_write(x + 132, 716, "%s    /    %d DP" % [tier, _turns], 30, GOLD)
	else:
		_fit(x + 132, 609, name, 48, 364, Color.WHITE)
		_write(x + 132, 674, "#%02d    /    %s" % [_star.number, PlayerIdentity.NAMES[kind].to_upper()], 21, MINT, true)
		_write(x + 132, 715, PlayerIdentity.TITLES[kind], 31, GOLD)
	if _show == null:
		return
	_crowd_bar()
	_panel(Rect2(30, 18, 405, 64), INK, GOLD)
	_center(Rect2(30, 18, 405, 64), "%s    +%d" % [_show.headline, _show.gain], 33, GOLD)
	_panel(Rect2(1016, 632, 500, 142), INK, ICE)
	var label := "ENCORE   +%d" % Show.BONUS if _show.encore == "ENCORE" else _show.encore
	var tint := MINT if _show.encore == "ENCORE" else CORAL
	if label.is_empty():
		label = "ENCORE"
		tint = GOLD if _u >= Show.OPEN and _u <= Show.CLOSE else Color.WHITE
	_write(1053, 646, label, 36, tint)
	if paired:
		var offer := "PARTNER   +%d" % Show.partner_bonus(_turns)
		if not _show.encore.is_empty() and _show.encore != "ENCORE":
			offer = "PARTNER   +0"
		_write(1300, 654, offer, 18, MINT if _show.encore == "ENCORE" else ICE, true)
	else:
		_write(1310, 654, "CHARISMA  %d" % PlayerIdentity.charisma(_star), 17, ICE, true)
	draw_rect(Rect2(1054, 720, 416, 14), BLUE)
	draw_rect(Rect2(1054 + 416 * Show.OPEN, 720, 416 * (Show.CLOSE - Show.OPEN), 14), GOLD)
	var cursor := _u if _show.tap_at < 0.0 else _show.tap_at
	draw_rect(Rect2(1050 + 416 * cursor, 711, 8, 32), tint if _show.tap_at >= 0.0 else Color.WHITE)
