extends SceneTree
## godot --headless --fixed-fps 60 -s res://tools/practice_check.gd -- --web-playtest --seed=3575
## With a display, omit --headless and add --shots for captures in build/lab.

var d: MatchDirector
var before: MatchState
var held: StringName
var stage := 0
var rep := 0
var clock := 0.0
var first_ball: Vector3
var shot := false
var thrown := 0
var powered := false
var first_score := ""


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	root.add_child(load("res://app/main.tscn").instantiate())


func _tap(action: StringName) -> void:
	Input.action_press(action)
	held = action


func _capture(file: String) -> void:
	if not OS.get_cmdline_user_args().has("--shots"):
		return
	RenderingServer.force_draw()
	RenderingServer.force_draw()
	root.get_texture().get_image().save_png("res://build/lab/%s.png" % file)


func _fail(reason: String) -> void:
	push_error("%s, rep %d stage %d" % [reason, rep, stage])
	quit(1)


func _process(delta: float) -> bool:
	clock += delta
	if clock > 120.0:
		_fail("Timeout")
		return false
	if stage == 6:
		# Give the renderer a frame to release offscreen textures after
		# the scene and deferred frees have left the tree.
		RenderingServer.render_loop_enabled = true
		stage = 7
		return false
	if stage == 7:
		quit()
		return false
	if d == null:
		d = root.get_node_or_null("Main/MatchDirector")
		if d != null:
			d.use_wall_clock = false
		return false
	if held:
		Input.action_release(held)
		held = &""
	var board := d._hud.practice_board
	match stage:
		0:
			before = d.state
			d.tuning.rookie_assist = true
			_capture("matchup")
			_tap(&"pitch_next")
			stage = 1
		1:
			if not board.visible:
				_fail("Missing practice board")
				return false
			if rep == 0:
				_capture("practice")
			if rep == 6:
				_tap(&"switch_fielder")
				stage = 5
			else:
				d._practice.selected = maxi(1, rep)
				_tap(&"show_play" if rep == 1 else &"pitch_primary")
				stage = 2
		2:
			if not d._waiting_for_break or d.loading:
				return false
			var c := d._contact
			var spec := Vector3(c.exit_velocity, c.launch_angle, c.spray_angle)
			if rep == 0:
				first_ball = spec
			if rep == 1 and spec != first_ball:
				_fail("Retry changed the ball")
			if d._play.time > 0:
				_fail("Early start")
			_tap(&"pitch_primary")
			thrown = 0
			stage = 3
		3:
			if board.visible:
				if d._practice.attempts != rep + 1 or before != d.state:
					_fail("Missing score or exhibition restore")
				if rep == 0:
					first_score = d._practice.feedback
				if rep == 1 and d._practice.feedback != first_score:
					_fail("Retry changed the outcome")
				if rep == 2 and not powered:
					_fail("Missing power throw")
				if rep >= 3 and not d._practice.success:
					_fail("Seeded objective failed")
				print("[practice] ", rep, " ", d._practice.success, " ", d._practice.feedback)
				rep += 1
				stage = 4
			elif d._outcome != null:
				_tap(&"swing_contact")
			elif rep == 5:
				if d._live.jump_ready():
					Input.action_press(&"show_play")
					_tap(&"dive")
				elif d._live.jump_index >= 0:
					Input.action_release(&"show_play")
			elif rep == 2:
				if thrown == 0 and d._play.time > 1.8:
					Input.action_press(&"show_play")
					Input.action_press(&"throw_ball")
					thrown = 1
				elif thrown == 1 and d._play.time - d._charge_start > 0.28:
					_capture("power")
					Input.action_release(&"show_play")
					Input.action_release(&"throw_ball")
					_tap(&"aim_up")
					thrown = 2
				if not d._play.legs.is_empty():
					powered = d._play.legs[0].get("power", "") == "clean"
			elif d._play.time > 0.2 and thrown == 0:
				_tap([&"throw_base_1", &"throw_base_1", &"throw_base_2", &"throw_base_2", &"throw_base_4"][rep])
				thrown += 1
			elif rep == 3 and thrown == 1 and d._play.ball == LivePlay.Ball.FLIGHT:
				_tap(&"throw_base_1")
				thrown += 1
			if rep == 2 and not shot and d._phase_time > 2.14:
				_capture("chase")
				shot = true
		4:
			if rep == 4:
				_capture("score")
			stage = 1
		5:
			if board.visible or before != d.state or before.outs != 0 or d._before_drill != null:
				_fail("Practice leaked into exhibition")
			else:
				print("[practice] exhibition restored")
				root.get_node("Main").queue_free()
				stage = 6
	return false
