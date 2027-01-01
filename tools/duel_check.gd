extends SceneTree
## Run with --fixed-fps 30, 60 or 120. Uses the real input path, a fixed
## matchup and a controlled location on the last pitch. Add --shots for HUD
## stills or --film for a continuous pitch and swing at the chosen rate.
const Phase := MatchDirector.Phase
var d: MatchDirector
var stage := 0
var frames := 0
var failed := false
var film_frame := 0
var output := "res://build/duel/"


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.add_child(load("res://app/main.tscn").instantiate())


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true


func _tap(action: StringName) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	Input.parse_input_event(e)
	var up := InputEventAction.new()
	up.action = action
	Input.parse_input_event(up)
	Input.flush_buffered_events()


func _capture(label: String) -> void:
	if OS.get_cmdline_user_args().has("--shots"):
		RenderingServer.force_draw()
		RenderingServer.force_draw()
		_check(root.get_texture().get_image().save_png(output + label + ".png") == OK, label)


func _process(delta: float) -> bool:
	frames += 1
	if failed or stage == 10 or frames * delta > 26.0:
		if root.has_node("Main"):
			root.get_node("Main").queue_free()
			return false
		# Allow the audio mixer to release the impact sounds before teardown.
		OS.delay_msec(80)
		var passed := stage == 10 and not failed
		print("[duel] ", "passed" if passed else "failed", " at stage ", stage)
		quit(0 if passed else 1)
		return false
	if d == null:
		d = root.get_node_or_null("Main/MatchDirector")
		if d != null:
			d.use_wall_clock = false
		return false
	var phase := d.current_phase()
	var t := d.phase_time()
	if OS.get_cmdline_user_args().has("--film"):
		var delivery := stage in [2, 3, 4, 5]
		var swing := stage == 9 and (phase != Phase.PRE_PITCH or t > 1.05)
		if delivery or swing:
			RenderingServer.force_draw()
			RenderingServer.force_draw()
			var path := output + "play-%03d.png" % film_frame
			_check(root.get_texture().get_image().save_png(path) == OK, path)
			film_frame += 1
	match stage:
		0:
			d.start_match(3575)
			d.user_team = MatchState.HOME
			d._hud.show_card([])
			d._enter_pre_pitch()
			stage = 1
		1:
			if phase == Phase.PRE_PITCH and t > 0.2:
				d.debug_set_cursor(Vector2(0.16, 0.98))
				_tap(&"pitch_primary")
				stage = 2
		2:
			if phase == Phase.METER and d.meter_value() >= 0.67:
				_capture("windup")
				stage = 3
		3:
			if d.meter_value() + delta * 0.5 / d.tuning.pitch_meter_sweep_time >= d.tuning.pitch_meter_sweet_spot:
				_tap(&"swing_power")
				stage = 4
		4:
			if phase == Phase.PITCH_FLIGHT and t > 0.09:
				_check(d._power_stop and d._pitch.meter_error == 0, "Missed a timed power delivery")
				_capture("release")
				stage = 5
		5:
			if phase in [Phase.CALL, Phase.BALL_IN_PLAY] and t > 0.38:
				_capture("call")
				d._reset_match(3575, false)
				d.user_team = MatchState.HOME
				d._enter_pre_pitch()
				d.state.strikes = 1
				d._last_pair = [d.state.pitcher(d.state.fielding_team()), d.state.current_batter()]
				d._last_pitch = d._pitch
				d.debug_set_cursor(d._pitch.location)
				stage = 6
		6:
			if phase == Phase.PRE_PITCH and t > 0.2:
				_capture("repeat")
				_tap(&"pitch_primary")
				stage = 7
		7:
			if phase == Phase.METER and d.meter_value() >= 0.84:
				_tap(&"pitch_primary")
				stage = 8
		8:
			if phase == Phase.PITCH_FLIGHT:
				_check(d._release_grade == "PAINT" and d._read == &"repeat", "Command or read failed")
				d._reset_match(3575, false)
				d.user_team = MatchState.AWAY
				d.state.strikes = 2
				d._enter_pre_pitch()
				Input.action_press(&"aim_right")
				stage = 9
		9:
			if phase == Phase.PITCH_FLIGHT:
				d._pitch.location = Vector2(0.235, 0.8)
				d._pitch.in_zone = true
				if d._pending_swing == SwingIntent.Type.NONE and t + delta * 0.5 >= d._pitch.travel_time:
					_capture("track")
					_tap(&"swing_contact")
			elif phase in [Phase.CALL, Phase.BALL_IN_PLAY] and t > 0.22:
				Input.action_release(&"aim_right")
				_check(d._contact.squared_edge and d._contact.outcome == ContactResult.Outcome.IN_PLAY, "Missed a tracked edge")
				_capture("drive")
				stage = 10
	return false
