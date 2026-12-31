extends TestCase


func _setup(ev: float, la: float, spray: float) -> Dictionary:
	var traj := BallTrajectory.simulate(ev, la, spray, tuning())
	var fielders := FielderState.default_defense(tuning())
	var projection := FieldingResolver.resolve(traj, fielders, tuning())
	return {"traj": traj, "fielders": fielders, "projection": projection}


func _index(id: StringName) -> int:
	return tuning().fielder_ids.find(id)


## Steers the controlled fielder straight at a point, the way a player would.
func _steer_to(live: LiveFielding, goal: Vector3, max_time: float = 15.0) -> void:
	while not live.is_secured() and live.time < max_time:
		var p := live.positions[live.controlled]
		var d := Vector2(goal.x - p.x, -(goal.z - p.z))
		live.step(tuning().sim_step, d.normalized() if d.length() > 0.05 else Vector2.ZERO)


func test_all_ai_matches_projection() -> void:
	for spec in [[36.0, 32.0, 0.0], [30.0, -6.0, -15.0], [26.0, 70.0, 5.0], [41.0, 14.0, -24.0]]:
		var s := _setup(spec[0], spec[1], spec[2])
		var projection: FieldingResult = s["projection"]
		var live := LiveFielding.new(s["traj"], s["fielders"], projection, tuning(), -1)
		while not live.is_secured():
			live.step(tuning().sim_step)
		check_eq(live.result.fielder_id, projection.fielder_id, "same fielder for %s" % [spec])
		check_eq(live.result.caught_in_air, projection.caught_in_air, "same catch type for %s" % [spec])
		check_near(live.result.secure_time, projection.secure_time, 0.3, "similar time for %s" % [spec])


func test_steering_to_landing_spot_makes_the_catch() -> void:
	var s := _setup(36.0, 32.0, 0.0)
	var traj: BallTrajectory = s["traj"]
	var live := LiveFielding.new(traj, s["fielders"], s["projection"], tuning(), _index(&"cf"))
	_steer_to(live, traj.landing_point)
	check(live.is_secured(), "secured")
	check_eq(live.result.fielder_id, &"cf", "player-controlled CF")
	check(live.result.caught_in_air, "on the fly")


func test_standing_still_lets_the_ball_drop() -> void:
	var s := _setup(36.0, 32.0, -22.0)
	var live := LiveFielding.new(s["traj"], s["fielders"], s["projection"], tuning(), _index(&"lf"))
	while not live.is_secured() and live.time < 30.0:
		live.step(tuning().sim_step)
	check(live.is_secured(), "a teammate or the CF eventually fields it")
	check(not live.result.caught_in_air, "nobody caught it on the fly")
	var all_ai := LiveFielding.new(s["traj"], s["fielders"], s["projection"], tuning(), -1)
	while not all_ai.is_secured():
		all_ai.step(tuning().sim_step)
	check(all_ai.result.caught_in_air, "with no human, the AI makes the routine catch")


func test_misplayed_fly_lets_runners_advance() -> void:
	var state := new_match()
	state.bases = [&"r1", &"", &""]
	var contact := ContactResult.new()
	contact.exit_velocity = 36.0
	contact.launch_angle = 32.0
	var bip := BallInPlay.create(contact, state, tuning())
	check(bip.fielding.caught_in_air, "projection says routine fly")
	var live := LiveFielding.new(bip.trajectory, bip.fielders, bip.fielding, tuning(), _index(&"cf"))
	var play := bip.start_live(false)
	while not play.is_done() and play.time < 30.0:
		if not live.is_secured():
			live.step(tuning().sim_play_step, Vector2(0.0, -1.0))  # run the wrong way
			if live.is_secured():
				play.secure(live.result)
		play.step(tuning().sim_play_step)
	var outcome := play.outcome()
	check(outcome.batter_base >= 1, "batter reaches (%s)" % outcome.kind)


func test_dive_extends_reach_and_miss_costs_time() -> void:
	var s := _setup(36.0, 32.0, 0.0)
	var traj: BallTrajectory = s["traj"]
	var cf := _index(&"cf")
	# Arrive short of the ball by more than reach but within dive range.
	var live := LiveFielding.new(traj, s["fielders"], s["projection"], tuning(), cf)
	var short := traj.landing_point + Vector3(tuning().catch_reach + tuning().dive_reach * 0.5, 0.0, 0.0)
	_steer_to(live, short, traj.first_bounce_time - 0.03)
	check(not live.is_secured(), "not caught without diving")
	live.step(tuning().sim_step, Vector2.ZERO, true)
	check(live.is_secured() and live.result.is_dive, "dive makes the catch")
	# Diving far too early whiffs and pins the fielder down.
	var early := LiveFielding.new(traj, s["fielders"], s["projection"], tuning(), cf)
	early.step(tuning().sim_step, Vector2.ZERO, true)
	check(not early.is_secured(), "early dive misses")
	# The fielder lunges before going down, then stays there to recover.
	while early.time < tuning().dive_lunge_time + 2.0 * tuning().sim_step:
		early.step(tuning().sim_step)
	check_eq(early.dives_missed, 1, "miss recorded")
	var p := early.positions[cf]
	early.step(tuning().sim_step, Vector2(1.0, 0.0))
	check_eq(early.positions[cf], p, "cannot move while down")
	early.switch_to_nearest()
	var teammate := early.controlled
	var before := early.positions[teammate]
	early.step(tuning().sim_step, Vector2.RIGHT)
	check(early.positions[teammate].x > before.x, "switching does not transfer the recovery")
	check_eq(early.positions[cf], p, "diver stays down after switching")


## A liner crosses the pitcher's left at about 0.1 s. Isolate the intercept
## by moving him up the line. At push-off the ball is well out of reach.
func _dive_at_liner(direction: Vector2, ahead: float, lateral: float, assist: bool = false) -> LiveFielding:
	var s := _setup(38.0, 3.0, 0.0)
	var i := _index(&"p")
	var live := LiveFielding.new(s["traj"], s["fielders"], s["projection"], tuning(), i)
	live.positions[i] = Vector3(lateral, 0.0, -ahead)
	live.assist = assist
	live.step(tuning().sim_step, direction, true)
	check(not live.is_secured(), "no early catch before the liner reaches the glove")
	while not live.is_secured() and live.time < tuning().dive_lunge_time + 2.0 * tuning().sim_step:
		live.step(tuning().sim_step, -direction)  # no steering once committed
	return live


func test_dive_intercepts_incoming_liner_only_with_good_timing_and_direction() -> void:
	var good := _dive_at_liner(Vector2.LEFT, 4.0, 1.5)
	check(good.is_secured() and good.result.manual_dive and good.result.caught_in_air, "aimed into the path")
	var wrong := _dive_at_liner(Vector2.RIGHT, 4.0, 1.5)
	check(not wrong.is_secured() and wrong.dives_missed == 1, "diving away misses even at the same distance")
	var early := _dive_at_liner(Vector2.LEFT, 14.0, 1.5)
	check(not early.is_secured() and early.dives_missed == 1, "no lingering glove after full extension")


func test_assist_adds_reach_to_dives() -> void:
	var beyond := tuning().dive_reach + tuning().manual_dive_bonus + tuning().catch_reach + tuning().assist_reach_bonus * 0.5
	check(not _dive_at_liner(Vector2.LEFT, 4.0, beyond).is_secured(), "outside the ordinary glove")
	check(_dive_at_liner(Vector2.LEFT, 4.0, beyond, true).is_secured(), "Rookie glove reaches farther")


func test_clean_manual_dive_avoids_ai_drop_roll() -> void:
	var live := _dive_at_liner(Vector2.LEFT, 4.0, 1.5)
	check(live.is_secured(), "gloved")
	if not live.is_secured():
		return
	var t := tuning().duplicate() as BaseballTuning
	t.dive_drop_chance = 1.0
	var play := LivePlay.new([&"", &"", &""], &"bat", 0, 3.0, live.trajectory, live.projection, t, false)
	play.rng = MatchRng.new(123)
	play.secure(live.result)
	check(play.fielding.caught_in_air and play.errors.is_empty(), "the timed dive sticks even with a forced AI drop")
	check_eq(play.outs.size(), 1, "catch counts")
	check_near(play.busy_until, live.time + t.dive_recovery, 0.001, "still recovers before throwing")


func test_switch_picks_nearest_other_fielder() -> void:
	var s := _setup(30.0, -6.0, -15.0)
	var manual: BaseballTuning = tuning().duplicate()
	manual.auto_switch_min_gap = INF  # only the button switches here
	var live := LiveFielding.new(s["traj"], s["fielders"], s["projection"], manual, _index(&"rf"))
	for i in 60:
		live.step(tuning().sim_step)
	live.switch_to_nearest()
	check(live.controlled in [_index(&"ss"), _index(&"3b"), _index(&"p")], "switched to an infielder near the grounder (%d)" % live.controlled)


func test_live_fielding_is_deterministic() -> void:
	var a_setup := _setup(41.0, 14.0, -24.0)
	var b_setup := _setup(41.0, 14.0, -24.0)
	var a := LiveFielding.new(a_setup["traj"], a_setup["fielders"], a_setup["projection"], tuning(), _index(&"lf"))
	var b := LiveFielding.new(b_setup["traj"], b_setup["fielders"], b_setup["projection"], tuning(), _index(&"lf"))
	for i in 2000:
		var move := Vector2(sin(i * 0.01), cos(i * 0.013))
		a.step(tuning().sim_step, move)
		b.step(tuning().sim_step, move)
	check(a.is_secured() and b.is_secured(), "both finished")
	check_eq(a.result.secure_time, b.result.secure_time, "same time")
	check_eq(a.result.fielder_id, b.result.fielder_id, "same fielder")


func test_rookie_assist_runs_to_the_ball_with_no_input() -> void:
	var s := _setup(36.0, 32.0, -22.0)  # fly into the left-center gap
	var plain := LiveFielding.new(s["traj"], s["fielders"], s["projection"], tuning(), _index(&"lf"))
	var helped := LiveFielding.new(s["traj"], s["fielders"], s["projection"], tuning(), _index(&"lf"))
	helped.assist = true
	while not plain.is_secured() and plain.time < 30.0:
		plain.step(tuning().sim_step)
	while not helped.is_secured() and helped.time < 30.0:
		helped.step(tuning().sim_step)
	check(not plain.result.caught_in_air, "standing still drops it")
	check(helped.result.caught_in_air, "assist auto-routes to the catch")


func test_rookie_holds_shortstop_on_grounder_past_mound() -> void:
	# Vandermeer off Hollerith (seed 25). This used to switch to the
	# pitcher, switch back, and leave a routine grounder for the CF.
	var away := content().team(&"gearheads")
	var home := content().team(&"glitterati")
	var t := content().tuning_for(home.stadium_def)
	var state := MatchState.from_teams(away, home, content().rules)
	state.is_top = false
	state.bases[0] = &"nhg_who"
	state.lineup_index[MatchState.HOME] = 3
	var contact := ContactResult.new()
	contact.exit_velocity = 42.357809
	contact.launch_angle = -4.388516
	contact.spray_angle = -8.233
	var bip := BallInPlay.create(contact, state, t, MatchRoster.new(away, home))
	var live := LiveFielding.new(bip.trajectory, bip.fielders, bip.fielding, t, bip.fielding.fielder_index)
	live.assist = true
	while not live.is_secured() and live.time < bip.fielding.secure_time + 0.1:
		live.step(t.sim_step)
	check_eq(live.auto_switches, 0, "shortstop keeps control as the grounder crosses the mound")
	check(live.is_secured() and live.result.fielder_id == &"ss", "neutral stick fields it at the projected intercept")


func test_stick_input_overrides_the_assist() -> void:
	var s := _setup(36.0, 32.0, -22.0)
	var live := LiveFielding.new(s["traj"], s["fielders"], s["projection"], tuning(), _index(&"lf"))
	live.assist = true
	while not live.is_secured() and live.time < 30.0:
		live.step(tuning().sim_step, Vector2(0.0, -1.0))  # run the wrong way on purpose
	check(not live.result.caught_in_air, "the player can still misplay it")


func test_grounder_through_the_hole_switches_to_outfielder() -> void:
	# A hard grounder past a third baseman who never moves: the left fielder takes over.
	var s := _setup(40.0, -3.0, -32.0)
	var live := LiveFielding.new(s["traj"], s["fielders"], s["projection"], tuning(), _index(&"3b"))
	while not live.is_secured() and live.time < 15.0:
		live.step(tuning().sim_step)
	check(live.auto_switches >= 1, "control passed on")
	check(live.controlled != _index(&"3b"), "no longer the third baseman")
	check(live.is_secured(), "someone fields it")


func test_no_auto_switch_while_still_close() -> void:
	var s := _setup(36.0, 32.0, 0.0)
	var traj: BallTrajectory = s["traj"]
	var live := LiveFielding.new(traj, s["fielders"], s["projection"], tuning(), _index(&"cf"))
	_steer_to(live, traj.landing_point)
	check_eq(live.auto_switches, 0, "a fielder on the ball keeps control")


func test_coverage_starts_before_possession() -> void:
	var s := _setup(36.0, 32.0, -22.0)
	var live := LiveFielding.new(s.traj, s.fielders, s.projection, tuning(), s.projection.fielder_index)
	var first := _index(&"1b")
	var relay := _index(&"ss")
	var bag := FieldLayout.base_position(FieldLayout.FIRST)
	check_eq(live.support[first], bag, "first baseman covers")
	check(live.support[relay].length() > 40, "short goes out for the cutoff")
	var start := live.positions[first].distance_to(bag)
	for i in 60:
		live.step(tuning().sim_step)
	check(live.positions[first].distance_to(bag) < start, "moving while ball is loose")
	check(not live.is_secured(), "still airborne")


func test_teammate_rescues_beaten_fly_without_taking_a_playable_one() -> void:
	var s := _setup(36.0, 32.0, -22.0)
	for beaten in [false, true]:
		var live := LiveFielding.new(s.traj, s.fielders, s.projection, tuning(), _index(&"lf"))
		var other := _index(&"cf")
		live.chasers[other] = true
		live.time = live.trajectory.first_bounce_time - 0.05
		var p := live.trajectory.position_at(live.time + tuning().sim_step)
		p.y = 0.0
		live.positions[other] = p
		live.positions[live.controlled] = p + Vector3.RIGHT * (7.0 if beaten else 0.6)
		live.step(tuning().sim_step)
		check_eq(live.result.fielder_index, other if beaten else live.controlled, "catch priority")


func test_plant_window_handles_high_and_low_catches() -> void:
	for high in [true, false]:
		var t := BallTrajectory.new()
		t.step = 0.4
		t.first_bounce_time = INF if high else 0.0
		var height := tuning().catch_max_height + 0.75 if high else 0.10
		t.points = PackedVector3Array([Vector3(0, height, 0), Vector3(0, height, -16)])
		t.times = PackedFloat32Array([0.0, 0.4])
		var f := FielderState.default_defense(tuning())[0]
		f.start = Vector3(0 if high else f.reach + 0.65, 0, -6.8)
		for timely in [false, true]:
			var live := LiveFielding.new(t, [f], FieldingResult.new(), tuning(), 0)
			live.step(tuning().sim_step, Vector2.ZERO, false, timely)
			while live.time < 0.32 and not live.is_secured():
				live.step(tuning().sim_step)
			check_eq(live.is_secured(), timely, "out of ordinary reach")
			if timely and live.is_secured():
				check_eq(live.result.is_leap, high)
				check_eq(live.result.is_block, not high)
				check(live.result.ready_time > live.time, "must land before releasing")
