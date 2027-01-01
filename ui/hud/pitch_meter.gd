class_name PitchMeter
extends Control
## Timing windows share the same boundaries as the command and power stops.
const Duel := preload("res://baseball/pitch/pitch_duel.gd")
const ICE := Color("79edff")
const HOT := Color("ff7858")
var value := 0.0
var sweet_spot := 0.88
var sweep := 1.1
var _caption := ""
var _hint := ""
var _power_key := ""
var _flash_color := Color.WHITE
var _flash := 0.0


func hint(cue: StringName, moving: bool, pad: bool) -> void:
	var keys := ("A  COMMAND" if pad else "SPACE  COMMAND") if moving else ("A  START" if pad else "SPACE  START")
	var note := ("X  POWER" if pad else "K  POWER") if moving else "STOP ON WHITE OR GOLD"
	var line := ""
	if cue == Duel.REPEAT:
		line = "SAME SPOT  /  BATTER READY"
	elif cue == Duel.CHANGE:
		line = "CHANGE OF SPEED"
	if keys == _caption and line == _hint and note == _power_key:
		return
	_flash = 0.0
	_caption = keys
	_power_key = note
	_hint = line
	queue_redraw()


func release(grade: String, offset: float, clean: bool) -> void:
	_flash_color = MenuStyle.GOLD if clean else HOT
	var ms := roundi(offset * 1000.0)
	var timing := "ON TIME" if ms == 0 else "%d MS %s" % [absi(ms), "EARLY" if ms < 0 else "LATE"]
	_caption = grade + "    /    " + timing
	_hint = ""
	_flash = 1.0
	queue_redraw()


func flashing() -> bool:
	return _flash > 0.0


func _process(delta: float) -> void:
	if flashing():
		_flash = maxf(_flash - delta * 2.1, 0.0)
		queue_redraw()


func _draw() -> void:
	var w := size.x
	var x := sweet_spot * w
	var head := value * w
	var plate := Rect2(-16, -44, w + 32, size.y + 58)
	draw_colored_polygon(MenuStyle.slanted(plate, 0.18), Color(MenuStyle.DEEP, 0.96))
	draw_rect(Rect2(Vector2.ZERO, size), Color("244266"))
	draw_rect(Rect2(0, 0, head, size.y), ICE)
	for i in range(1, 10):
		draw_rect(Rect2(w * i / 10.0, 0, 2, 6), Color.WHITE)
	for band in [Duel.COMMAND, Duel.POWER]:
		var radius: float = band * w / sweep
		var rect := Rect2(x - radius, -4, 2 * radius, size.y + 8)
		if band == Duel.POWER:
			draw_rect(rect.grow(4), MenuStyle.DEEP)
		draw_rect(rect, MenuStyle.GOLD if band == Duel.POWER else Color.WHITE)
	draw_rect(Rect2(head - 4, -9, 8, size.y + 18), MenuStyle.DEEP)
	draw_rect(Rect2(head - 2, -8, 4, size.y + 16), _flash_color if flashing() else Color.WHITE)
	if flashing():
		draw_rect(plate.grow(9.0 * (1.0 - _flash)), Color(_flash_color, _flash), false, 3)
		draw_string(MenuStyle.HEAD_FONT, Vector2(0, -14), _caption, HORIZONTAL_ALIGNMENT_CENTER, w, 29, _flash_color)
	else:
		draw_string(MenuStyle.HEAD_FONT, Vector2(0, -14), _caption, HORIZONTAL_ALIGNMENT_LEFT, w, 27)
		draw_string(MenuStyle.HEAD_FONT, Vector2(0, -14), _power_key, HORIZONTAL_ALIGNMENT_RIGHT, w, 27, MenuStyle.GOLD)
	if not _hint.is_empty():
		draw_colored_polygon(MenuStyle.slanted(Rect2(w * 0.2, -81, w * 0.6, 37), 0.2), HOT if _hint.begins_with("SAME") else ICE)
		draw_string(MenuStyle.HEAD_FONT, Vector2(0, -54), _hint, HORIZONTAL_ALIGNMENT_CENTER, w, 24, MenuStyle.DEEP)
