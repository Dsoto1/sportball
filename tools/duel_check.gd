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
var impact_seen := false
var last_swing := 0.0
var corner := -1
# Four strikes to the same left-handed batter, inside then away.
const CORNERS := [Vector2(0.19, 1.03), Vector2(-0.19, 1.03), Vector2(0.19, 0.54), Vector2(-0.19, 0.54)]


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	if OS.get_cmdline_user_args().has("--corners"):
		corner = 0
		output = "res://build/corners/"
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


# Side-on view of the final plate appearance. Keep the actual player,
# pitch and input. Hide the targeting aids that intersect the lead leg.
func _side_view() -> void:
	var view := d._view
	var actor: ActorView = view._runners.get(view._batter_id)
	if actor == null:
		return
	var cam := view._camera
	var old := cam.global_transform
	var fov := cam.fov
	d._hud.hide()
	view._timing_ring.hide()
	view._zone.hide()
	view._cursor.hide()
	view._cursor_inner.hide()
	var at := actor.global_position + Vector3(0, 1.04, -0.05)
	var side := -1.0 if view._bats_left else 1.0
	cam.global_position = at + Vector3(4.4 * side, 0.28, -1.15)
	cam.look_at(at)
	cam.fov = 32.0
	cam.force_update_transform()
	RenderingServer.force_draw()
	var prefix := "side" if corner < 0 else "zone-%d" % corner
	var path := output + prefix + "-%03d.png" % film_frame
	_check(root.get_texture().get_image().save_png(path) == OK, path)
	cam.global_transform = old
	cam.fov = fov
	film_frame += 1


func _check_impact() -> void:
	var view := d._view
	var pivot := view._bat_pivot.global_transform
	var ball := view._ball.global_position
	var nearest := Geometry3D.get_closest_point_to_segment(ball, pivot * Vector3(0, 0, -0.40), pivot * Vector3(0, 0, -BatMesh.LENGTH))
	var error := nearest.distance_to(ball)
	print("[duel] impact ", corner, " frame ", film_frame, " gap mm ", snappedf(1000.0 * error, 0.1))
	_check(is_equal_approx(view._swing_t(), view._swing_to_contact), "Skipped impact pose")
	_check(error < 0.025, "Barrel missed visible ball")
	impact_seen = true


func _process(delta: float) -> bool:
	frames += 1
	if failed or stage == 10 or frames * delta > (60.0 if corner >= 0 else 26.0):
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
	if stage == 9 and phase in [Phase.BALL_IN_PLAY, Phase.CALL] and not impact_seen:
		_check_impact()
	if stage == 9 and phase == Phase.BALL_IN_PLAY:
		var swing := d._view._swing_t()
		_check(swing >= last_swing, "Swing rewound during hit stop")
		last_swing = swing
	if (corner >= 0 or OS.get_cmdline_user_args().has("--side")) and stage == 9 and (phase != Phase.PRE_PITCH or t > 1.05):
		_side_view()
	elif OS.get_cmdline_user_args().has("--film"):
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
				_check(phase == Phase.CALL and d.state.strikes == 1, "Expected a first-pitch strike")
				stage = 6
		6:
			if phase == Phase.PRE_PITCH and t <= 0.2:
				d.debug_set_cursor(d._pitch.location)
			elif phase == Phase.PRE_PITCH:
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
				_check(d._last_pitch == null, "Read survived a new game")
				d.state.strikes = 2
				d._enter_pre_pitch()
				Input.action_press(&"aim_right")
				stage = 9
		9:
			if phase == Phase.PITCH_FLIGHT:
				if t <= delta * 2.0:
					_check(d._view._approach >= 0.45, "Batter lost the load at release")
				d._pitch.location = CORNERS[corner] if corner >= 0 else Vector2(0.235, 0.8)
				d._pitch.in_zone = true
				if d._contact == null and d._pending_swing == SwingIntent.Type.NONE and t + delta * 0.5 >= d._pitch.travel_time:
					_check(d._view._approach > 0.96, "Lead foot still moving at the plate")
					_capture("track")
					_tap(&"swing_contact")
			elif phase in [Phase.CALL, Phase.BALL_IN_PLAY] and t > 0.22:
				Input.action_release(&"aim_right")
				_check(impact_seen, "No impact")
				Input.action_release(&"aim_left")
				if corner >= 0 and corner + 1 < CORNERS.size():
					corner += 1
					d._reset_match(3575, false)
					d.user_team = MatchState.AWAY
					d.state.strikes = 2
					d._enter_pre_pitch()
					film_frame = 0
					impact_seen = false
					last_swing = 0.0
					Input.action_press(&"aim_right" if CORNERS[corner].x > 0.0 else &"aim_left")
					return false
				if corner < 0:
					_check(d._contact.squared_edge and d._contact.outcome == ContactResult.Outcome.IN_PLAY, "Missed a tracked edge")
				_capture("drive")
				stage = 10
	return false
