extends TestCase
## The same drive to center at the Halo Dome, with a few tenths of a
## meter/second separating a carom, a robbable homer and a clean homer.


func _drive(speed: float = 44.1, climber: bool = false) -> LiveFielding:
	var t := content().tuning_for(content().team(&"glitterati").stadium_def)
	var fielders := FielderState.default_defense(t)
	var cf := t.fielder_ids.find(&"cf")
	fielders[cf].wall_climber = climber
	var traj := BallTrajectory.simulate(speed, 45.0, 0.0, t)
	var projection := FieldingResolver.resolve(traj, fielders, t)
	var live := LiveFielding.new(traj, fielders, projection, t, cf)
	live.assist = true
	return live


func _until(live: LiveFielding, t: float) -> void:
	while live.time < minf(t, 15.0) and not live.is_secured() and not live.wall_missed:
		live.step(minf(live.tuning.sim_step, t - live.time))


func _tap(live: LiveFielding, lead: float) -> void:
	_until(live, live.projection.secure_time - lead)
	live.step(live.tuning.sim_step, Vector2.ZERO, false, true)


func test_projection_reaches_the_fence_before_leaping() -> void:
	var live := _drive()
	var f := live.projection
	var traj := live.trajectory
	check_eq(traj.result, BallTrajectory.Result.HOME_RUN, "clears the fence")
	check(f.is_wall_jump and f.caught_in_air and not f.is_dive, "leap on the fly")
	check_eq(f.fielder_id, &"cf", "center fielder gets there")
	check_eq(f.secure_time, traj.end_time(), "at the crossing")
	check_near(f.catch_height, traj.rest_point().y, 0.001, "actual glove height")
	check_near(f.secure_point.length(), FieldLayout.fence_distance(0.0, live.tuning) - FieldingResolver.WALL_INSET, 0.001, "inside the wall")
	check_eq(f.secure_point.y, 0.0, "feet on the turf")
	check_near(f.ready_time - f.secure_time, FieldingResolver.JUMP_LAND, 0.001, "land before throwing")
	live.fielders[live.controlled].speed = 2.0
	check(not FieldingResolver.resolve(traj, live.fielders, live.tuning).has_fielder(), "too slow to get there")


func test_timed_leap_robs_a_home_run_and_locks_out_a_dive() -> void:
	var live := _drive()
	check(live.jump_available() and not live.jump_in_range(), "the route matters")
	var contact := live.projection.secure_time
	_until(live, contact - FieldingResolver.JUMP_LEAD)
	check(live.jump_ready(), "in the takeoff window")
	var i := live.controlled
	live.step(live.tuning.sim_step, Vector2.ZERO, true, true)
	live.switch_to_nearest()
	check(live.controlled == i and live.is_jumping(i) and not live.is_diving(i), "committed to the leap")
	check(not live.is_secured(), "cannot claim the catch at takeoff")
	_until(live, contact + 0.1)
	check(live.is_secured() and live.result.is_wall_jump and live.result.caught_in_air, "robbed it")
	check(not live.wall_missed, "no home run")
	check_eq(live.trajectory.result, BallTrajectory.Result.HOME_RUN, "preserve the original flight")


func test_wrong_timing_or_position_leaves_the_homer_alone() -> void:
	for lead in [0.50, 0.10]:
		var live := _drive()
		_tap(live, lead)
		check(live.jump_index == live.controlled and not live.jump_on_time, "mistimed attempt")
		_tap(live, 0.30)
		_until(live, live.trajectory.end_time() + 0.1)
		check(live.wall_missed and not live.is_secured(), "no second chance")
	var waiting := _drive()
	_until(waiting, waiting.trajectory.end_time() + 0.1)
	check(waiting.wall_missed and not waiting.is_secured(), "Rookie routes but never jumps")
	var away := _drive()
	away.assist = false
	_tap(away, 0.30)
	_until(away, away.trajectory.end_time() + 0.1)
	check(away.wall_missed and away.jump_index < 0, "correct timing from the wrong spot")


func test_running_to_the_fence_manually_and_diving_too_soon() -> void:
	var live := _drive()
	live.assist = false
	while live.time < live.trajectory.end_time() - 0.50:
		live.step(live.tuning.sim_step, Vector2(0, 1))
	check(live.jump_in_range(), "holding toward center stops at the wall")
	live.step(live.tuning.sim_step, Vector2(0, 1), true)
	_tap(live, 0.30)
	check(live.jump_index < 0, "cannot leap while down from a missed dive")
	_until(live, live.trajectory.end_time() + 0.1)
	check(live.wall_missed, "a dive cannot rob the homer")


func test_climber_has_a_higher_glove_and_wider_window() -> void:
	var normal := _drive(44.17)
	var climber := _drive(44.17, true)
	check(not normal.projection.has_fielder(), "above a normal leap")
	check(climber.projection.is_wall_jump, "climber reaches %.3f m" % climber.trajectory.rest_point().y)
	_tap(climber, 0.40)
	_until(climber, climber.trajectory.end_time() + 0.1)
	check(climber.is_secured(), "climber can take off 100 ms before the ideal time")
	var ordinary := _drive()
	_tap(ordinary, 0.40)
	check(not ordinary.jump_on_time, "same timing misses without the trait")
	check(not _drive(44.5, true).projection.has_fielder(), "even the climber has a ceiling")


func test_wall_ball_is_a_catch_before_the_rebound_and_a_hit_after_it() -> void:
	var caught := _drive(44.0)
	check_eq(caught.trajectory.result, BallTrajectory.Result.IN_PLAY, "stays in the park")
	check_eq(caught.projection.secure_time, caught.trajectory.fence_time, "at the first wall touch")
	_tap(caught, 0.30)
	_until(caught, 8.0)
	check(caught.is_secured() and caught.result.is_wall_jump and caught.result.caught_in_air, "caught cleanly")
	for early in [false, true]:
		var miss := _drive(44.0)
		if early:
			_tap(miss, 0.50)
		_until(miss, 10.0)
		check(miss.is_secured() and not miss.wall_missed, "still playable off the wall")
		if miss.is_secured():
			check(not miss.result.caught_in_air and not miss.result.is_wall_jump, "rebound cannot retire the batter")
			check_near(miss.result.ready_time - miss.result.secure_time, miss.tuning.wall_carom_delay, 0.001, "pickup delay")


func test_bad_knees_cost_recovery_on_both_projected_and_live_dives() -> void:
	var t := BaseballTuning.new()
	var traj := BallTrajectory.simulate(36.0, 32.0, 0.0, t)
	var f := FielderState.default_defense(t)[t.fielder_ids.find(&"cf")]
	f.start = traj.landing_point + Vector3(1.6, 0, 0)
	f.speed = 0.01  # within dive reach, outside an ordinary catch
	f.bad_knees = true
	var projection := FieldingResolver.resolve(traj, [f], t)
	check(projection.is_dive, "a diving catch")
	check_near(projection.ready_time - projection.secure_time, t.dive_recovery + 0.20, 0.001, "AI recovery")
	var live := LiveFielding.new(traj, [f], projection, t, 0)
	_until(live, projection.secure_time)
	live.step(t.sim_step, Vector2.ZERO, true)
	check(live.is_secured() and live.result.is_dive, "live dive reached the ball")
	if live.is_secured():
		check_near(live.result.ready_time - live.result.secure_time, t.dive_recovery + 0.20, 0.001, "human recovery")
