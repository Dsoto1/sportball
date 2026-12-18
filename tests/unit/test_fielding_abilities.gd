extends TestCase
## Real roster and park plays that cross the boundary between the stat
## card, the chase, the runners and the replay.

const Replay = preload("res://presentation/match/close_play_replay.gd")


func _drive(speed: float, outs: int = 1) -> BallInPlay:
	var away := content().team(&"gearheads")
	var home := content().team(&"glitterati")
	var state := MatchState.from_teams(away, home, content().rules)
	state.is_top = false
	state.outs = outs
	state.bases[0] = &"nhg_who"
	state.lineup_index[MatchState.HOME] = 3
	var c := ContactResult.new()
	c.exit_velocity = speed
	c.launch_angle = 45.0
	c.outcome = ContactResult.Outcome.IN_PLAY
	return BallInPlay.create(c, state, content().tuning_for(home.stadium_def), MatchRoster.new(away, home, 17))


func test_climber_robs_the_third_out_without_awarding_a_run() -> void:
	var bip := _drive(44.17, 2)
	check_eq(bip.trajectory.result, BallTrajectory.Result.HOME_RUN, "over the top")
	check(bip.fielding.is_wall_jump and not bip.is_home_run(), "still playable")
	var out := bip.resolve_ai()
	check_eq(out.kind, PlayOutcome.KIND_FLY_OUT)
	check(out.outs.size() == 1 and out.outs[0]["kind"] == PlayOutcome.OUT_CATCH, "third out at the wall")
	check_eq(out.runs.size(), 0)
	var deep := _drive(44.5, 2)
	check(deep.is_home_run() and not deep.fielding.has_fielder(), "too high to reach")
	check_eq(deep.resolve_ai().runs.size(), 2, "both runners score")


func test_runner_cannot_retreat_behind_the_batter_after_a_rebound() -> void:
	var bip := _drive(44.0)
	var play := bip.start_live(false)
	var live := LiveFielding.new(bip.trajectory, bip.fielders, bip.fielding, bip.tuning, bip.fielding.fielder_index)
	live.assist = true
	while not play.is_done() and play.time < 25.0:
		var dt := bip.tuning.sim_step
		if not live.is_secured():
			live.step(dt)
			if live.is_secured():
				play.secure(live.result)
		play.step(dt)
		if play.time > bip.trajectory.fence_time and play.runner(&"nhg_who").state == LivePlay.State.RUNNING:
			check(play.runner(&"nhg_who").target > play.runner(bip.batter_id).target, "lead runner stays ahead")
	check(play.is_done() and live.is_secured() and not live.result.caught_in_air, "miss stays live")
	var result := play.outcome()
	check_eq(result.kind, PlayOutcome.KIND_DOUBLE)
	check_eq(result.final_bases[1], bip.batter_id, "double stands")
	check_eq(result.final_bases[0], &"", "first vacated")


func test_cannon_arm_speeds_up_only_the_long_leg() -> void:
	var t := tuning()
	var fielders := FielderState.default_defense(t)
	var cf := t.fielder_ids.find(&"cf")
	var f := fielders[cf]
	f.cannon_arm = true
	check_eq(f.arm_for_throw(Vector3.ZERO, Vector3(27, 0, 0)), f.arm, "short toss")
	var bip := _drive(44.1)
	bip.fielders = fielders
	var play := bip.start_live(true)
	play.human_defense = true
	while play.time < bip.fielding.ready_time + 0.05 and not play.is_done():
		play.step(t.sim_step, {"throw": 4} if play.time == 0.0 else {})
	check_eq(play.legs.size(), 1, "throw released after landing")
	if not play.legs.is_empty():
		var leg := play.legs[0]
		var normal := ThrowModel.flight_time(leg["from"], leg["to"], t, f.arm)
		check_near(leg["arrival"] - leg["release"], normal / 1.10, 0.001, "boost to the cutoff")


func test_artist_bonus_belongs_to_the_receiver_at_second() -> void:
	var t := tuning()
	for from_short in [true, false]:
		var fielders := FielderState.default_defense(t)
		fielders[t.fielder_ids.find(&"2b")].double_play_artist = true
		var f := FieldingResult.new()
		f.fielder_id = &"ss" if from_short else &"2b"
		f.fielder_index = t.fielder_ids.find(f.fielder_id)
		f.secure_point = Vector3(-9, 0, -34)
		f.secure_time = 1.0
		f.ready_time = 1.0
		var traj := BallTrajectory.simulate(30.0, -6.0, -15.0, t)
		var play := LivePlay.new([&"r1", &"", &""], &"bat", 0, -6, traj, f, t, true, fielders)
		play.human_defense = true
		play.step(1.0, {"throw": 2})
		play.step(play.flight["arrival"] - play.time - 0.18)
		check_eq(play.no_look_ready(), from_short, "180 ms requires the artist on the bag")


func test_replay_keeps_the_wall_grab_through_the_return_throw() -> void:
	var bip := _drive(44.1)
	var play := bip.start_live()
	var replay := Replay.new()
	var camera := Camera3D.new()
	var at := bip.fielding.secure_time
	for i in 220:
		var t := at - 0.6 + i / 60.0
		if i == 36:
			play.secure(bip.fielding)
		replay.record(t, play, bip.trajectory.position_at(t), i < 36)
	check(replay.begin(camera), "wall replay available after a long play")
	check_eq(replay.label, "HOME RUN ROBBERY")
	check(camera.position.distance_to(bip.fielding.secure_point) < 9.0, "camera at wall")
	check_near(replay.sample(0.92)["t"], at, 0.001, "peak at the catch")
	check(not replay.sample(1.5).is_empty() and replay.sample(1.7).is_empty(), "plays through landing")
	replay.clear()
	check(not replay.begin(camera), "cleared for the next play")
	camera.free()
