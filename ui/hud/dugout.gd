extends Control
## Paused between pitches. The substitutions tab compares the incumbent
## and the eligible reserves. The scouting tabs are always read-only.

const PANEL_SIZE := Vector2(1320, 700)
const GOLD := MenuStyle.GOLD
const DIM := Color("adc3df")
const RULE := Color("476589")
const FORM := [Color("7bc5ff"), Color("beb4ff"), Color("f0f5ff"), Color("73f4ce"), Color("ffca4f")]
const ROSTER_ROWS := 9

var _roster: MatchRoster
var _state: MatchState
var _tuning: BaseballTuning
var _team := 0
var _options: Array[StringName] = []
var _tab := 0
var _rows: Array[StringName] = []
var _index := 0
var _hint: RichTextLabel


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint = RichTextLabel.new()
	_hint.bbcode_enabled = true
	_hint.scroll_active = false
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.add_theme_font_size_override("normal_font_size", 17)
	add_child(_hint)
	_hint.set_anchors_preset(Control.PRESET_CENTER)


func open(roster: MatchRoster, state: MatchState, tuning: BaseballTuning, team: int, options: Array[StringName], pad: bool) -> void:
	_roster = roster
	_state = state
	_tuning = tuning
	_team = team
	_options = options.duplicate()
	visible = true
	_tab = 0
	_set_rows()
	_hint.size = Vector2(PANEL_SIZE.x, 46)
	_hint.position = (size - PANEL_SIZE) * 0.5 + Vector2(0, 649)
	refresh_hint(pad)
	queue_redraw()


func close() -> void:
	visible = false
	_state = null
	_roster = null
	_options.clear()
	_rows.clear()


func _club() -> int:
	return 1 - _team if _tab == 2 else _team


func _set_rows() -> void:
	_rows = []
	if _tab == 0:
		_rows.assign(_options)
		_index = mini(1, _rows.size() - 1)  # first available substitute
		return
	_rows = _state.in_game(_club())
	for p in _roster.teams[_club()].roster:
		if not _rows.has(p.id):
			_rows.append(p.id)
	var current := _state.pitcher(_club()) if _state.fielding_team() == _club() else _state.current_batter()
	_index = maxi(_rows.find(current), 0)


func navigate(horizontal: int, vertical: int, pad: bool) -> void:
	if horizontal != 0:
		_tab = posmod(_tab + horizontal, 3)
		_set_rows()
	elif vertical != 0:
		_index = posmod(_index + vertical, _rows.size())
	refresh_hint(pad)
	queue_redraw()


func choice() -> StringName:
	return _rows[_index] if visible and _tab == 0 and _index > 0 else &""


func refresh_hint(pad: bool) -> void:
	if not visible:
		return
	var hint := "{move}  Up / down to select       {sideways}  Left / right for tabs"
	if choice() != &"":
		hint += "       {pitch_primary}  Substitute"
	_hint.text = "[center]" + PromptIcons.render(hint + "       {open_subs}  Close", pad, 31) + "[/center]"


static func condition_color(level: int) -> Color:
	return FORM[clampi(level, -2, 2) + 2]


## Never truncate a trait name. Fit a second one only if it reads in full.
static func summary(p: PlayerDef, width: float) -> String:
	var result := ""
	for id in PlayerTraits.for_player(p).slice(0, 2):
		var title := PlayerTraits.title(id)
		var line := result + "  ·  " + title if result != "" else title
		if MenuStyle.text_width(line, MenuStyle.body(), 15) > width:
			break
		result = line
	return result


func _text(x: float, y: float, word: String, px: int, color: Color = Color.WHITE, heading: bool = false, width: float = 0.0) -> void:
	var font := MenuStyle.HEAD_FONT if heading else MenuStyle.body()
	while width > 0.0 and px > 14 and MenuStyle.text_width(word, font, px) > width:
		px -= 1
	MenuStyle.draw_text(self, Vector2(x, y), word, font, px, color, false)


func _draw() -> void:
	if not visible or _rows.is_empty():
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(MenuStyle.DEEP, 0.78))
	draw_set_transform((size - PANEL_SIZE) * 0.5)
	MatchHud.draw_hud_panel(self, Rect2(Vector2.ZERO, PANEL_SIZE), MenuStyle.NAVY, GOLD)
	var club := _roster.teams[_club()]
	var pitching := _team == _state.fielding_team()
	MenuStyle.club_mark(self, Rect2(46, 15, 58, 58), club)
	_text(118, 21, club.full_name().to_upper(), 36, Color.WHITE, true, 430)
	var tabs := ["PITCHING CHANGE" if pitching else "PINCH HITTER", _roster.teams[_team].abbreviation + " ROSTER", _roster.teams[1 - _team].abbreviation + " ROSTER"]
	for i in tabs.size():
		var x := 604 + i * 226
		if _tab == i:
			draw_colored_polygon(MenuStyle.slanted(Rect2(x, 19, 215, 50)), GOLD)
		draw_string(MenuStyle.HEAD_FONT, Vector2(x, 54), tabs[i], HORIZONTAL_ALIGNMENT_CENTER, 215, 27, MenuStyle.NAVY if _tab == i else DIM)
	draw_line(Vector2(36, 89), Vector2(1284, 89), RULE, 2.0)
	draw_line(Vector2(36, 637), Vector2(1284, 637), RULE, 2.0)
	draw_line(Vector2(654, 110), Vector2(654, 616), RULE)
	if _tab == 0:
		_draw_subs(pitching)
	else:
		_draw_roster()
	_draw_player(_roster.player(_rows[_index]), club)


func _highlight(y: float, height: float) -> void:
	draw_rect(Rect2(42, y, 587, height), MenuStyle.BLUE)
	draw_rect(Rect2(42, y, 6, height), GOLD)


func _form(p: PlayerDef, x: float, y: float, px: int = 24) -> void:
	var level := _roster.condition(p.id, _state)
	_text(x, y, PlayerTraits.condition_name(level).to_upper(), px, condition_color(level), true)


func _draw_subs(pitching: bool) -> void:
	var current := _roster.player(_rows[0])
	var header := "AT BAT"
	if pitching:
		var count := _state.pitches_thrown(current.id)
		var fatigue := Ratings.fatigue(current, count, _tuning)
		header = "PITCHER   ·   %d PITCHES   ·   %d%% TIRED" % [count, roundi(fatigue * 100)]
	_text(54, 112, header, 15, DIM)
	var keys := ["VEL", "CTL", "STF"] if pitching else ["CON", "POW", "SPD"]
	for i in 3:
		_text(450 + i * 58, 112, keys[i], 15, DIM)
	var bench := "BULLPEN" if pitching else "BENCH"
	var start := maxi(1, _index - 3)
	if _rows.size() > 5:
		bench += "    %d – %d / %d" % [start, start + 3, _rows.size() - 1]
	_text(54, 248, bench, 15, DIM)
	if _rows.size() == 1:
		_text(54, 288, "No substitutes left", 22)
	for i in _rows.size():
		if i != 0 and (i < start or i >= start + 4):
			continue
		var p := _roster.player(_rows[i])
		var y := 143 if i == 0 else 280 + (i - start) * 85
		if i == _index:
			_highlight(y, 78)
		_text(60, y + 6, "#%d  %s" % [p.number, p.display_name.to_upper()], 27, Color.WHITE, true, 260)
		_form(p, 335, y + 8)
		var hand := "%sHP" % p.throws if pitching else "BATS %s" % p.bats
		_text(60, y + 44, hand + "   ·   " + summary(p, 284), 15, DIM)
		var stats := [p.velocity, p.control, p.stuff] if pitching else [p.contact, p.power, p.speed]
		for j in 3:
			_text(454 + j * 58, y + 18, str(stats[j]), 31, Color.WHITE, true)


func _draw_roster() -> void:
	var start := clampi(_index - 4, 0, maxi(_rows.size() - ROSTER_ROWS, 0))
	_text(56, 112, "LINEUP  /  RESERVES", 15, DIM)
	_text(346, 112, "ROLE", 15, DIM)
	_text(461, 112, "FORM", 15, DIM)
	_text(555, 112, "%d / %d" % [_index + 1, _rows.size()], 15, GOLD)
	for i in range(start, mini(start + ROSTER_ROWS, _rows.size())):
		var p := _roster.player(_rows[i])
		var y := 147 + (i - start) * 53
		if i == _index:
			_highlight(y, 49)
		_text(59, y + 8, "#%d   %s" % [p.number, p.display_name.to_upper()], 26, Color.WHITE, true, 270)
		var slot: int = _state.lineups[_club()].find(p.id)
		var role := "SUBBED" if _state.removed.has(p.id) else "RESERVE"
		if slot >= 0:
			role = "BAT  %d" % (slot + 1)
		elif p.id == _state.pitcher(_club()):
			role = "PITCHER"
		_text(346, y + 14, role, 16, DIM)
		_form(p, 461, y + 10)


func _draw_player(p: PlayerDef, club: TeamDef) -> void:
	MatchHud.draw_badge(self, Rect2(690, 114, 72, 72), str(p.number), club.primary_color, club.secondary_color)
	_text(780, 109, p.display_name.to_upper(), 35, Color.WHITE, true, 314)
	_text(1122, 122, "FORM", 15, DIM)
	_form(p, 1185, 114, 28)
	var level := _roster.condition(p.id, _state)
	for i in 5:
		var active := i == level + 2
		draw_rect(Rect2(1123 + i * 27, 162, 23, 7), condition_color(level) if active else RULE)
	var positions := " / ".join(p.positions).to_upper()
	_text(780, 156, "%s    ·    BATS %s    ·    THROWS %s" % [positions, p.bats, p.throws], 16, DIM)
	var names := ["VELOCITY", "CONTROL", "STUFF", "STAMINA"] if p.is_pitcher() else ["CONTACT", "POWER", "VISION", "SPEED"]
	var stats := [p.velocity, p.control, p.stuff, p.stamina] if p.is_pitcher() else [p.contact, p.power, p.eye, p.speed]
	for j in 4:
		var x := 693 + j * 148
		_text(x, 207, names[j], 14, DIM)
		_text(x, 224, str(stats[j]), 34, Color.WHITE, true)
		draw_rect(Rect2(x + 45, 242, 77, 7), MenuStyle.DEEP)
		draw_rect(Rect2(x + 45, 242, 77 * stats[j] / 100.0, 7), MenuStyle.HIGHLIGHT)
	draw_line(Vector2(692, 278), Vector2(1264, 278), RULE)
	var kind := PlayerIdentity.role(p)
	_text(692, 285, PlayerIdentity.NAMES[kind].to_upper(), 29, MenuStyle.HIGHLIGHT, true)
	_text(895, 291, PlayerIdentity.TITLES[kind], 17, GOLD)
	_text(1110, 291, "CHARISMA  %d" % PlayerIdentity.charisma(p), 16, DIM)
	_text(692, 321, PlayerIdentity.PITCH[kind] if p.is_pitcher() else PlayerIdentity.BAT[kind], 17)
	var y := 357
	for id in PlayerTraits.for_player(p):
		var flaw := PlayerTraits.is_flaw(id)
		_text(692, y, ("FLAW  ·  " if flaw else "") + PlayerTraits.title(id).to_upper(), 24, Color("ffad96") if flaw else GOLD, true)
		draw_multiline_string(MenuStyle.body(), Vector2(692, y + 45), PlayerTraits.description(id), HORIZONTAL_ALIGNMENT_LEFT, 572, 17)
		y += 67
