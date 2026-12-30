extends TestCase


## One defender to isolate the glove from AI backup and handoffs.
func _liner(gap: float) -> LiveFielding:
	var ball := BallTrajectory.simulate(38.0, 3.0, 0.0, tuning())
	var f := FielderState.default_defense(tuning())[0]
	f.start = Vector3(gap, 0.0, -5.0)
	return LiveFielding.new(ball, [f], FieldingResult.new(), tuning(), 0)


func _finish_lunge(live: LiveFielding) -> void:
	while not live.is_secured() and live.time < tuning().dive_lunge_time + 2.0 * tuning().sim_step:
		live.step(tuning().sim_step, Vector2.RIGHT)


func test_neutral_dive_leads_a_crossing_ball() -> void:
	var live := _liner(2.0)
	live.step(tuning().sim_step, Vector2.ZERO, true)
	check(live.dive_direction(0).dot(Vector3.LEFT) > 0.99, "met the liner across the lane instead of lunging toward home")
	check(not live.is_secured(), "prediction cannot catch the ball early")
	_finish_lunge(live)
	check(live.is_secured() and live.result.caught_in_air, "held the line through reversed input")


func test_correction_is_limited_and_does_not_rescue_wrong_way_dives() -> void:
	var live := _liner(2.4)
	var aim := Vector2.LEFT.rotated(deg_to_rad(23.0))
	live.step(tuning().sim_step, aim, true)
	var angle := rad_to_deg(live.dive_direction(0).angle_to(Vector3.LEFT))
	check_near(angle, 11.0, 0.01, "only twelve degrees of correction")
	var wrong := _liner(2.4)
	wrong.step(tuning().sim_step, Vector2.RIGHT, true, false, true)
	_finish_lunge(wrong)
	check(not wrong.is_secured() and wrong.dives_missed == 1, "sprint cannot rescue a wrong read")


func test_sprint_extends_the_committed_dive() -> void:
	var gap := tuning().dive_reach + tuning().manual_dive_bonus + tuning().catch_reach + 0.35
	var standard := _liner(gap)
	standard.step(tuning().sim_step, Vector2.LEFT, true)
	_finish_lunge(standard)
	check(not standard.is_secured(), "beyond standing dive")
	var sprint := _liner(gap)
	sprint.step(tuning().sim_step, Vector2.LEFT, true, false, true)
	_finish_lunge(sprint)
	check(sprint.is_secured() and sprint.result.manual_dive, "sprint at push-off carries through the dive")


func test_swept_glove_catches_a_liner_between_steps_and_respects_short_hops() -> void:
	for hop in [false, true]:
		var live := _liner(2.0)
		# Coarse stepping crosses the whole catching lane in a single tick.
		live.step(0.10, Vector2.LEFT, true)
		check(not live.is_secured(), "outside the lane before crossing")
		if hop:
			live.trajectory.first_bounce_time = 0.12
		live.step(0.07)
		check(live.is_secured(), "crossing cannot tunnel through the glove")
		if live.is_secured():
			check_eq(live.result.caught_in_air, not hop, "short hop remains a pickup")


func test_centered_dive_keeps_only_recent_forward_momentum() -> void:
	for direction: Vector2 in [Vector2.LEFT, Vector2.RIGHT]:
		var live := _liner(3.50)
		live.step(tuning().sim_step, direction, false, false, true)
		live.step(tuning().sim_step, Vector2.ZERO)
		live.step(tuning().sim_step, Vector2.ZERO, true)
		_finish_lunge(live)
		check_eq(live.is_secured(), direction == Vector2.LEFT, "last stride must be toward the play")
