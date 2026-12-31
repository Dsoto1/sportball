extends SceneTree
## Exercise a full manual run with eight-way movement, replay the card,
## then leave before the first pitch. Use a disposable XDG_DATA_HOME.
## godot --headless --fixed-fps 60 -s res://tools/rush_check.gd -- --web-playtest --seed=3575

var d: MatchDirector
var before: MatchState
var stage := 0
var index := -1
var clock := 0.0
var held: Array[StringName] = []
var thrown := 0
var seed_value := 0
var snapped := false
var first := Vector3.ZERO
var best := 0
var idle := OS.get_cmdline_user_args().has("--idle")


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	root.add_child(load("res://app/main.tscn").instantiate())


func _press(action: StringName) -> void:
	Input.action_press(action)
	held.append(action)


func _shot(title: String) -> void:
	if OS.get_cmdline_user_args().has("--shots"):
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/feel"))
		RenderingServer.force_draw()
		RenderingServer.force_draw()
		root.get_texture().get_image().save_png("res://build/feel/%s.png" % title)


func _fail(message: String) -> void:
	push_error("%s at %d, stage %d" % [message, index, stage])
	quit(1)


func _process(delta: float) -> bool:
	clock += delta
	if clock > 210.0:
		_fail("Timed out")
		return false
	if stage == 7:
		quit()
		return false
	if d == null:
		d = root.get_node_or_null("Main/MatchDirector")
		if d != null:
			d.use_wall_clock = false
		return false
	for action in held:
		Input.action_release(action)
	held.clear()
	var rush := d._rush
	match stage:
		0:
			before = d.state
			d.tuning.rookie_assist = false
			d.open_rush()
			stage += 1
		1:
			_shot("intro")
			_press(&"pitch_primary")
			stage += 1
		2:
			if rush.panel:
				print("[rush] ", rush.total, " ", rush.medal(), " ", rush.rows)
				if not rush.complete() or rush.assisted or before != d.state or d._show.points != 0:
					_fail("Incomplete or leaked exhibition state")
					return false
				if idle and (rush.total != 0 or rush.made != 0):
					_fail("Passive play earned points")
					return false
				if not idle and (rush.made < 6 or not rush.rows[6].made or not rush.rows[8].made):
					_fail("Could not complete the manual signature plays")
					return false
				if rush.read_best() < rush.total:
					_fail("Record lost")
					return false
				seed_value = rush.seed_value
				best = rush.best
				stage += 1
				return false
			if not rush.active or d.loading:
				return false
			if index != rush.rows.size():
				index = rush.rows.size()
				thrown = 0
				snapped = false
				if index == 0:
					first = Vector3(d._contact.exit_velocity, d._contact.spray_angle, d._contact.launch_angle)
				return false
			if d._waiting_for_break:
				if index == 3:
					_shot("ready")
				_press(&"pitch_primary")
			elif d._outcome == null and not idle:
				_drive()
		3:
			_shot("idle" if idle else "recap")
			_press(&"show_play")
			stage += 1
		4:
			if rush.previous.size() != 9 or not d._waiting_for_break or rush.seed_value != seed_value or first != Vector3(d._contact.exit_velocity, d._contact.spray_angle, d._contact.launch_angle):
				_fail("Changed retry")
			_press(&"switch_fielder")
			stage += 1
		5:
			if rush.read_best() != best or rush.active or d.state != before:
				_fail("Abort changed record or matchup")
			_press(&"switch_fielder")
			stage += 1
		6:
			if not d._hud.practice_board.visible:
				_fail("Practice inaccessible")
			else:
				print("[rush] same nine, local record and exhibition restored")
				root.get_node("Main").queue_free()
				stage = 7
	return false


func _drive() -> void:
	var live := d._live
	var play := d._play
	if live == null:
		return
	var t := play.time
	if not live.is_secured():
		if index == 6:
			_press(&"sprint")
			_press(&"aim_left")
			if t >= 1.30 and thrown == 0:
				_press(&"dive")
				_press(&"throw_base_1")
				thrown = 1
		else:
			var offset := live.route_target() - live.positions[live.controlled]
			if offset.length() > 0.21:
				_press(&"sprint")
				if absf(offset.x) > absf(offset.z) * 0.41:
					_press(&"aim_right" if offset.x > 0 else &"aim_left")
				if absf(offset.z) > absf(offset.x) * 0.41:
					_press(&"aim_up" if offset.z < 0 else &"aim_down")
			if live.jump_ready():
				_press(&"show_play")
				_press(&"dive")
	if index in [1, 5, 6] and not snapped and t > (1.42 if index == 6 else 2.0):
		_shot("play%d" % index)
		snapped = true
	if index in [6, 8]:
		return
	if t > 0.24 and thrown == 0:
		var base: int = [1, 2, 2, 4, 1, 2, 1, 2, 4][index]
		_press(StringName("throw_base_%d" % base))
		thrown = 1
	elif index in [2, 7] and thrown == 1 and play.ball == LivePlay.Ball.FLIGHT:
		if index == 7 and not play.no_look_ready():
			return
		if index == 7:
			_press(&"show_play")
		_press(&"throw_base_1")
		thrown = 2
