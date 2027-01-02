class_name MainMenu
extends Control
## The main menu, laid out as the owner's UI/UX reference: the big
## slanted buttons down the left, profile / sound / power icons at
## the top right, the matchup poster over the stadium flyover and
## gold flashes in the corners. CAREER and CREATOR STUDIO open their tile
## screens; their modes aren't built yet, so the tiles say "coming soon".
## Gamepad, keyboard and mouse all work (focus navigation).

signal play_pressed
signal drill_pressed
signal rush_pressed
signal cage_pressed
signal quit_pressed

enum Screen { HOME, CAREER, CREATOR, SETTINGS }

var _screen := Screen.HOME
var _home: Control
var _career: Control
var _creator: Control
var _settings: SettingsPanel
var _poster: MatchPoster
var _sound: MenuTile
var _toast := ""
var _toast_until := 0.0
var _first_home: MenuTile
var _return_to: MenuTile
var _clock := 0.0
## The sound effects, if the match view's are available.
var sfx: Sfx


func _ready() -> void:
	# Godot can supply D-pad navigation with keyboard-only accept/cancel.
	# Match the A/B prompts on the home, settings and pause screens.
	for action: StringName in [&"ui_accept", &"ui_cancel"]:
		var button := InputEventJoypadButton.new()
		button.device = -1
		button.button_index = JOY_BUTTON_A if action == &"ui_accept" else JOY_BUTTON_B
		if not InputMap.action_has_event(action, button):
			InputMap.action_add_event(action, button)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# Under a CanvasLayer the anchors have no parent rect: size to the view.
	size = get_viewport_rect().size
	get_viewport().size_changed.connect(func() -> void: size = get_viewport_rect().size)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if WebProfile.enabled():
		var cover := preload("res://ui/menu/web_cover.gd").new()
		cover.show_behind_parent = true
		add_child(cover)
	_home = _screen_root()
	_poster = MatchPoster.new()
	_poster.position = Vector2(650, 214)
	_poster.size = Vector2(870, 460)
	_poster.pressed.connect(_play)
	_home.add_child(_poster)
	var web := WebProfile.enabled()
	var column := [
		["PLAY NOW", &"play", "Choose from 18 clubs" if web else "", _play],
		["GLOVE RUSH", &"trophy", "Nine plays   /   Chase gold", func() -> void: rush_pressed.emit()],
		["BATTING CAGE", &"batter", "Pick a pitch and build a streak", func() -> void: cage_pressed.emit()],
	]
	if web:
		column.append(["WALL CATCH DRILL", &"cap", "Time a jump at the fence", func() -> void: drill_pressed.emit()])
		column.append(["CONTROLS", &"diamond", "Keyboard and controller", _open_controls])
	else:
		column.append(["CAREER", &"cap", "My Player   |   My Franchise", _show.bind(Screen.CAREER)])
		column.append(["CREATOR STUDIO", &"tools", "", _show.bind(Screen.CREATOR)])
	column.append(["SETTINGS", &"gear", "Audio, display and gameplay" if web else "", _show.bind(Screen.SETTINGS)])
	var top := 205.0
	for i in column.size():
		var b := MenuTile.new(MenuTile.Kind.WIDE, column[i][0], column[i][1], column[i][2])
		b.custom_minimum_size = Vector2(516, 98 if i == 0 else 88)
		b.position = Vector2(82, top)
		b.size = b.custom_minimum_size
		top += b.size.y + 12.0
		b.pressed.connect(column[i][3])
		b.focus_entered.connect(_tick)
		_home.add_child(b)
		if i == 0:
			_first_home = b
	# Profile, sound and power, top right.
	var bar := HBoxContainer.new()
	bar.position = Vector2(1300, 34)
	bar.add_theme_constant_override("separation", 10)
	_home.add_child(bar)
	var profile := MenuTile.new(MenuTile.Kind.ICON, "", &"person")
	profile.pressed.connect(_say.bind("PROFILES · COMING SOON"))
	_sound = MenuTile.new(MenuTile.Kind.ICON, "", &"mute" if GameSettings.get_value("muted") else &"sound")
	_sound.pressed.connect(_toggle_mute)
	var power := MenuTile.new(MenuTile.Kind.ICON, "", &"power")
	power.pressed.connect(func() -> void: quit_pressed.emit())
	for b in [profile, _sound, power]:
		b.focus_entered.connect(_tick)
		bar.add_child(b)
	if WebProfile.enabled():
		power.hide()
		profile.hide()
		bar.position.x = 1460
	_career = _tiles_screen("CAREER", &"cap", [["MY PLAYER", &"batter"], ["MY\nFRANCHISE", &"trophy"]])
	_creator = _tiles_screen("CREATOR STUDIO", &"tools", [["BALLPARK\nCREATOR", &"diamond"], ["TEAM\nCREATOR", &"jersey"], ["LEAGUE\nCREATOR", &"bats"]])
	_settings = SettingsPanel.new()
	_settings.visible = false
	_settings.closed.connect(_show.bind(Screen.HOME))
	add_child(_settings)
	_show(Screen.HOME)


func set_matchup(away: TeamDef, home: TeamDef, venue: String) -> void:
	_poster.clubs = [away, home]
	_poster.venue = venue
	_poster.queue_redraw()


func open() -> void:
	visible = true
	_show(Screen.HOME)


func _screen_root() -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


## A sub-menu: the gold header band, a row of tiles (all coming soon),
## and BACK.
func _tiles_screen(heading: String, icon: StringName, tiles: Array) -> Control:
	var root := _screen_root()
	var head := MenuHeader.new(heading, icon)
	head.position = Vector2(200, 230)
	head.size = Vector2(1200, 380)
	root.add_child(head)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	root.add_child(row)
	var first: MenuTile = null
	for t: Array in tiles:
		var tile := MenuTile.new(MenuTile.Kind.TILE, t[0], t[1])
		tile.soon = true
		tile.custom_minimum_size = Vector2(300, 240)
		tile.pressed.connect(_say.bind("%s · COMING SOON" % String(t[0]).replace("\n", " ")))
		tile.focus_entered.connect(_tick)
		row.add_child(tile)
		if first == null:
			first = tile
	var width := tiles.size() * 300.0 + (tiles.size() - 1) * 26.0
	row.position = Vector2(800 - width * 0.5, 330)
	var back := MenuTile.new(MenuTile.Kind.BAR, "BACK", &"back")
	back.custom_minimum_size = Vector2(240, 58)
	back.position = Vector2(1130, 640)
	back.pressed.connect(_show.bind(Screen.HOME))
	back.focus_entered.connect(_tick)
	root.add_child(back)
	root.set_meta("first", first)
	return root


func _show(screen: Screen) -> void:
	var from := _screen
	if from == Screen.HOME and screen != Screen.HOME:
		_return_to = get_viewport().gui_get_focus_owner() as MenuTile
	_screen = screen
	_home.visible = screen == Screen.HOME
	_career.visible = screen == Screen.CAREER
	_creator.visible = screen == Screen.CREATOR
	_settings.visible = false
	match screen:
		Screen.HOME:
			# Controls and Settings share a screen. Return to the actual opener.
			var button := _return_to if _return_to != null else _first_home
			button.grab_focus()
			_return_to = null
		Screen.CAREER:
			(_career.get_meta("first") as MenuTile).grab_focus()
		Screen.CREATOR:
			(_creator.get_meta("first") as MenuTile).grab_focus()
		Screen.SETTINGS:
			_settings.open()
	if from != screen and sfx != null:
		sfx.play(&"ui_select")
	queue_redraw()


func _open_controls() -> void:
	_show(Screen.SETTINGS)
	_settings.open_controls()


func _play() -> void:
	if sfx != null:
		sfx.play(&"ui_confirm")
	play_pressed.emit()


func _toggle_mute() -> void:
	GameSettings.set_value("muted", not bool(GameSettings.get_value("muted")))
	_sound.icon = &"mute" if GameSettings.get_value("muted") else &"sound"
	_sound.queue_redraw()


func _say(text: String) -> void:
	_toast = text
	_toast_until = _clock + 2.0
	if sfx != null:
		sfx.play(&"ui_error")
	queue_redraw()


func _tick() -> void:
	if sfx != null and visible:
		sfx.play(&"ui_tick")


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel") and _screen in [Screen.CAREER, Screen.CREATOR]:
		get_viewport().set_input_as_handled()
		_show(Screen.HOME)


func _process(delta: float) -> void:
	_clock += delta
	if _toast != "" and _clock > _toast_until:
		_toast = ""
		queue_redraw()


func _draw() -> void:
	var s := size
	# Navy wash, heaviest on the left behind the buttons, a vignette.
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x * 0.62, 0), Vector2(s.x * 0.42, s.y), Vector2(0, s.y)]),
		PackedColorArray([Color(MenuStyle.DEEP, 0.82), Color(MenuStyle.DEEP, 0.0), Color(MenuStyle.DEEP, 0.0), Color(MenuStyle.DEEP, 0.85)]))
	draw_rect(Rect2(0, s.y - 120, s.x, 120), Color(MenuStyle.DEEP, 0.35))
	if _screen != Screen.HOME:
		draw_rect(Rect2(Vector2.ZERO, s), Color(MenuStyle.DEEP, 0.45))
	# Gold flashes: top-left and bottom-right corners.
	MenuStyle.draw_stripe(self, Vector2(-40, 0), 210, 16, MenuStyle.GOLD)
	MenuStyle.draw_stripe(self, Vector2(-80, 30), 150, 6, Color(MenuStyle.GOLD, 0.6))
	MenuStyle.draw_stripe(self, Vector2(s.x - 380, s.y - 22), 420, 22, MenuStyle.GOLD)
	MenuStyle.draw_stripe(self, Vector2(s.x - 300, s.y - 40), 340, 6, Color(MenuStyle.GOLD, 0.6))
	if _screen == Screen.HOME:
		var brand := Transform2D(Vector2.RIGHT, Vector2(-0.17, 1), Vector2(98, 54))
		draw_set_transform_matrix(brand)
		var split := MenuStyle.text_width("SPORT", MenuStyle.HEAD_FONT, 120)
		MenuStyle.draw_text(self, Vector2.ZERO, "SPORT", MenuStyle.HEAD_FONT, 120, Color.WHITE)
		MenuStyle.draw_text(self, Vector2(split, 0), "BALL", MenuStyle.HEAD_FONT, 120, MenuStyle.GOLD)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		MenuStyle.draw_stripe(self, Vector2(80, 177), 394, 6, MenuStyle.GOLD)
		for i in 3:
			MenuStyle.draw_stripe(self, Vector2(481 + i * 25, 177), 18, 6, Color(MenuStyle.GOLD, 0.8 - i * 0.2))
	# Prompt line, bottom left.
	var hint := "ENTER / A  select      ESC / B  back      F11  full screen" if _screen != Screen.HOME else "ENTER / A  select      F11  full screen"
	if WebProfile.enabled():
		hint = "ENTER / A   Select        ESC / B   Back" if _screen != Screen.HOME else "ENTER / A   Select         ↑ ↓   Navigate"
		if _screen == Screen.HOME:
			MenuStyle.draw_text(self, Vector2(556, 135), "WEB PLAYTEST", MenuStyle.body(700), 18, MenuStyle.GOLD)
	MenuStyle.draw_text(self, Vector2(64, s.y - 52), hint, MenuStyle.body(600), 17, Color(MenuStyle.NEUTRAL, 0.75))
	if _toast != "":
		var a := clampf((_toast_until - _clock) / 0.3, 0.0, 1.0)
		var tw := MenuStyle.text_width(_toast, MenuStyle.HEAD_FONT, 40) + 80.0
		var r := Rect2(Vector2((s.x - tw) * 0.5, s.y - 190), Vector2(tw, 62))
		MenuStyle.draw_panel(self, r, Color(MenuStyle.NAVY, a), Color(MenuStyle.GOLD, a), 2.5, 0.2)
		MenuStyle.draw_text(self, r.position + Vector2(40, 12), _toast, MenuStyle.HEAD_FONT, 40, Color(MenuStyle.GOLD, a))


## A static matchup poster. The same two clubs open on the selection card.
class MatchPoster extends BaseButton:
	var clubs: Array[TeamDef] = []
	var venue := ""

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _heading(text: String, center: Vector2, fs: int, color: Color, small: bool = false) -> void:
		var font := MenuStyle.body(600) if small else MenuStyle.HEAD_FONT
		MenuStyle.draw_text(self, center - Vector2(MenuStyle.text_width(text, font, fs) * 0.5, font.get_height(fs) * 0.5), text, font, fs, color)

	func _draw() -> void:
		if clubs.size() != 2:
			return
		var paper := Rect2(Vector2.ZERO, size)
		draw_rect(Rect2(9, 11, size.x, size.y), Color(MenuStyle.DEEP, 0.6))
		draw_rect(paper, MenuStyle.DEEP)
		for i in 2:
			var club := clubs[i]
			var x := 212 + i * 446
			var ink := club.primary_color
			var poly := PackedVector2Array([Vector2(0, 54), Vector2(472, 54), Vector2(398, 398), Vector2(0, 398)]) if i == 0 else PackedVector2Array([Vector2(472, 54), Vector2(870, 54), Vector2(870, 398), Vector2(398, 398)])
			var low := ink.lerp(MenuStyle.DEEP, 0.88)
			draw_polygon(poly, PackedColorArray([ink, ink, low, low]))
			for line in 7:
				var start := Vector2(x - 168, 128 + 18 * line)
				MenuStyle.draw_stripe(self, start, 336, 6, Color(1, 1, 1, 0.10))
			MenuStyle.club_mark(self, Rect2(x - 110, 67, 220, 220), club)
			_heading(club.city.to_upper(), Vector2(x, 308), 19, Color.WHITE, true)
			var fs := 66
			while MenuStyle.text_width(club.team_name.to_upper(), MenuStyle.HEAD_FONT, fs) > 362 and fs > 36:
				fs -= 2
			_heading(club.team_name.to_upper(), Vector2(x, 355), fs, Color.WHITE)
		draw_line(Vector2(472, 54), Vector2(398, 398), MenuStyle.GOLD, 5, true)
		draw_circle(Vector2(435, 226), 48, MenuStyle.GOLD, true, -1, true)
		draw_circle(Vector2(435, 226), 43, MenuStyle.DEEP, true, -1, true)
		_heading("VS", Vector2(435, 226), 54, MenuStyle.GOLD)
		_heading("EXHIBITION", Vector2(435, 27), 32, Color.WHITE)
		_heading("AWAY", Vector2(67, 27), 18, MenuStyle.GOLD, true)
		_heading("HOME", Vector2(803, 27), 18, MenuStyle.GOLD, true)
		_heading(venue.to_upper(), Vector2(435, 429), 32, MenuStyle.NEUTRAL)
		draw_rect(paper, MenuStyle.GOLD if is_hovered() else Color("8ca9c6"), false, 3)


## A sub-menu's frame: a navy panel with a gold header band (icon, title).
class MenuHeader:
	extends Control
	var heading := ""
	var icon: StringName

	func _init(p_heading: String, p_icon: StringName) -> void:
		heading = p_heading
		icon = p_icon
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		MenuStyle.draw_panel(self, Rect2(Vector2.ZERO, size), MenuStyle.NAVY, MenuStyle.GOLD, 2.5, 0.05)
		var band := Rect2(Vector2(0, 0), Vector2(size.x * 0.55, 66))
		draw_polygon(MenuStyle.slanted(band, 0.0), PackedColorArray([MenuStyle.GOLD, MenuStyle.GOLD.darkened(0.1), Color(MenuStyle.GOLD, 0.0), MenuStyle.GOLD]))
		MenuStyle.draw_icon(self, icon, Vector2(48, 33), 40.0, MenuStyle.NAVY)
		MenuStyle.draw_text(self, Vector2(86, 10), heading, MenuStyle.HEAD_FONT, 48, MenuStyle.NAVY, false)
