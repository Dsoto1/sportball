extends Control

const Practice := preload("res://app/field_practice.gd")
const INK := Color("09182f")
const AQUA := Color("65edce")
const GOLD := Color("ffd461")
const ICE := Color("b5cce6")
const BACK := 6
const RETRY := 7
const RUSH := 8
var session: Practice


func _init() -> void:
	hide()
	mouse_filter = MOUSE_FILTER_IGNORE


func box(i: int) -> Rect2:
	if i == RUSH:
		return Rect2(602, 746, 396, 52)
	if i >= BACK:
		return Rect2(246 if i == BACK else 1074, 746, 280, 52)
	return Rect2(246 + i % 2 * 564, 228 + floori(i / 2.0) * 131, 544, 113)


func hit(at: Vector2) -> int:
	var point := get_global_transform_with_canvas().affine_inverse() * at - size * 0.5 + Vector2(800, 450)
	if box(RUSH).has_point(point):
		return RUSH
	for i in 8 if session.mode else 7:
		if box(i).has_point(point):
			return i
	return -1


func _label(pos: Vector2, title: String, fs: int, color: Color, body := false) -> void:
	MenuStyle.draw_text(self, pos, title, MenuStyle.body(600) if body else MenuStyle.HEAD_FONT, fs, color, false)


func _diamond(p: Vector2, i: int, color: Color) -> void:
	var home := p + Vector2(0, 27)
	var first := p + Vector2(27, 0)
	var second := p - Vector2(0, 27)
	var third := p - Vector2(27, 0)
	draw_polyline(PackedVector2Array([home, first, second, third, home]), Color(color, 0.48), 2, true)
	draw_arc(home, 68, -PI * 0.75, -PI * 0.25, 32, Color(color, 0.6), 2, true)
	var left := p - Vector2(19, 17)
	var gap := p - Vector2(-21, 33)
	var routes := [[left, second, gap], [left, first], [gap, second], [left, second, first], [left, home], [home, second - Vector2(0, 14)]]
	var path := PackedVector2Array(routes[i])
	draw_polyline(path, color, 3, true)
	draw_circle(path[0], 4, color, true, -1, true)
	draw_circle(path[-1], 6, color, true, -1, true)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("050e20fa"))
	draw_set_transform(size * 0.5 - Vector2(800, 450))
	_label(Vector2(246, 66), "DEFENSE    /    TRAINING", 18, AQUA, true)
	_label(Vector2(246, 93), "FIELDING PRACTICE", 87, Color.WHITE)
	_label(Vector2(990, 99), "MADE   %d / %d" % [session.made, session.attempts], 37, GOLD)
	_label(Vector2(990, 146), "STREAK   %02d" % session.streak, 31, ICE)
	for i in Practice.TITLES.size():
		var r := box(i)
		var focus := i == session.selected
		var ink := INK if focus else Color.WHITE
		MenuStyle.draw_panel(self, r, GOLD if focus else Color("152e53"), GOLD if focus else Color("365379"), 2, 0.09, false)
		_diamond(r.position + Vector2(66, 62), i, INK if focus else AQUA)
		_label(r.position + Vector2(130, 13), Practice.TITLES[i].to_upper(), 42, ink)
		_label(r.position + Vector2(130, 65), Practice.GOALS[i], 19, INK if focus else ICE, true)
	draw_rect(Rect2(246, 629, 1108, 2), Color("365379"))
	if session.notice != "":
		_label(Vector2(246, 658), session.notice, 22, GOLD, true)
	elif session.feedback != "":
		_label(Vector2(246, 643), "MADE" if session.success else "MISSED", 34, AQUA if session.success else GOLD)
		_label(Vector2(390, 649), session.feedback, 21, Color.WHITE, true)
		var tip: String = Practice.TIPS[session.mode]
		if session.mode == Practice.GAP:
			tip = "Sprint across the flight path, then throw to second."
		_label(Vector2(390, 685), tip, 19, ICE, true)
	else:
		_label(Vector2(246, 658), "Choose a drill. Move when ready to put the ball in play.", 22, ICE, true)
	MenuStyle.draw_panel(self, box(RUSH), AQUA, ICE, 2, 0.1, false)
	_label(box(RUSH).position + Vector2(66, 7), "GLOVE RUSH   /   9 PLAYS", 31, INK)
	for i in [BACK, RETRY]:
		if i == RETRY and not session.mode:
			continue
		MenuStyle.draw_panel(self, box(i), Color("183465"), ICE, 1, 0.1, false)
		_label(box(i).position + Vector2(58, 7), "BACK TO MATCH" if i == BACK else "RETRY LAST BALL", 30, Color.WHITE)
