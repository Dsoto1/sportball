extends TestCase
## The same clock and eligibility checks drive the catch and its HUD.


func _field() -> MatchHud.MiniField:
	var t := tuning()
	var f := FieldingResult.new()
	f.fielder_index = 7
	f.fielder_id = &"cf"
	f.secure_point = Vector3(0, 0, -110)
	f.secure_time = 4.0
	f.ready_time = f.secure_time + FieldingResolver.JUMP_LAND
	f.catch_height = 4.45
	f.caught_in_air = true
	f.is_wall_jump = true
	var traj := BallTrajectory.simulate(40, 35, 0, t)
	var play := LivePlay.new([&"", &"", &""], &"bat", 0, 35, traj, f, t, false)
	play.human_defense = true
	var chase := LiveFielding.new(traj, FielderState.default_defense(t), f, t, 7)
	var field := MatchHud.MiniField.new()
	field.set_live(true)
	field.set_play(play, chase, play.ball_position(), 0, &"")
	return field


func test_wall_distance_position_and_climber_window() -> void:
	var field := _field()
	var chase := field.chase
	check_eq(field.order_label(), "WALL JUMP  ·  CF")
	chase.positions[7] = chase.projection.secure_point + Vector3.BACK * 3.0
	check_eq(field._jump_status(), "10 FT TO GO")
	chase.time = chase.projection.secure_time - FieldingResolver.JUMP_LEAD - 0.10
	chase.positions[7] = chase.projection.secure_point
	check_eq(field._jump_status(), "HOLD POSITION")
	chase.fielders[7].wall_climber = true
	check_eq(field.order_label(), "WALL CLIMBER  ·  CF")
	check_eq(field._jump_status(), "JUMP NOW", "inside the extended window only")
	chase.positions[7] += Vector3.BACK * 3.0
	check_eq(field._jump_status(), "10 FT TO GO", "timing alone does not cue a jump")
	field.free()


func test_one_tap_locks_feedback_through_wall_contact() -> void:
	for offset: float in [-0.15, 0.0, 0.15]:
		var field := _field()
		var chase := field.chase
		chase.positions[7] = chase.projection.secure_point
		chase.time = chase.projection.secure_time - FieldingResolver.JUMP_LEAD + offset
		chase.step(tuning().sim_play_step, Vector2.ZERO, false, true)
		chase.time = chase.projection.secure_time - 0.01
		check(field._wall_play(), "feedback stays visible during the jump")
		check_eq(field._jump_status(), "EARLY" if offset < 0 else ("ON TIME" if offset == 0 else "LATE"))
		chase.time = chase.projection.secure_time
		check(not field._wall_play(), "no stale feedback after the crossing")
		field.free()


func test_only_show_wall_cue_for_live_human_defense() -> void:
	var field := _field()
	field.play.human_defense = false
	check(not field._wall_play(), "no cue when batting")
	field.play.human_defense = true
	field.chase.projection.is_wall_jump = false
	check(not field._wall_play(), "ordinary fly ball")
	field.chase.projection.is_wall_jump = true
	field.play.secure(field.chase.projection)
	check_eq(field.order_label(), "BALL IN HAND")
	field.free()
