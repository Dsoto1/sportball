extends TestCase
## Time the first throw against possession, never the projected route.


func _grounder() -> LivePlay:
	var t := BaseballTuning.new()
	var traj := BallTrajectory.simulate(30.0, -6.0, -15.0, t)
	var f := FieldingResult.new()
	f.fielder_index = t.fielder_ids.find(&"ss")
	f.fielder_id = &"ss"
	f.secure_point = Vector3(-9, 0, -34)
	f.secure_time = 1.0
	f.ready_time = 1.0
	var bases: Array[StringName] = [&"", &"", &""]
	var play := LivePlay.new(bases, &"bat", 0, -6.0, traj, f, t)
	play.human_defense = true
	return play


func _until(play: LivePlay, target: float) -> void:
	while play.time < target and not play.is_done():
		play.step(minf(play.tuning.sim_step, target - play.time))


func _check_throw(play: LivePlay, grade: String, start: float, bonus: float) -> void:
	check_eq(play.legs.size(), 1, "one throw")
	if play.legs.is_empty():
		return
	check_eq(play.flight.get("transfer", ""), grade, "transfer grade")
	check_eq(play.events.filter(func(e: Dictionary) -> bool: return e.type == "throw" and e.get("transfer", "") == grade).size(), 1, "matching HUD event")
	var windup := play.tuning.throw_release_time - bonus
	check_near(play.flight.windup, windup, 0.0001, "animation duration")
	check_near(play.flight.release, start + windup, 0.0001, "only the release time changed")
	var travel := ThrowModel.flight_time(play.holder_pos, play.covers[1], play.tuning)
	check_near(play.flight.arrival - play.flight.release, travel, 0.0001, "same flight time")


func test_prethrow_window_and_repeated_tap() -> void:
	var early := _grounder()
	var edge := 1.0 - LivePlay.PERFECT_TRANSFER_WINDOW
	_until(early, edge - early.tuning.sim_step * 0.5)
	early.step(early.tuning.sim_step, {"throw": 1})
	early.step(early.tuning.sim_step, {"throw": 1})
	_until(early, 1.0)
	_check_throw(early, "quick", 1.0, LivePlay.QUICK_TRANSFER_BONUS)
	var timed := _grounder()
	_until(timed, edge)
	timed.step(timed.tuning.sim_step, {"throw": 1})
	_until(timed, 1.0)
	_check_throw(timed, "perfect", 1.0, LivePlay.PERFECT_TRANSFER_BONUS)


func test_manual_catch_on_input_tick_saves_only_the_rise() -> void:
	var play := _grounder()
	play.auto_secure = false
	_until(play, 0.65)
	# The director advances the glove before forwarding this tick's input.
	var f := FieldingResult.new()
	f.fielder_index = play.projection.fielder_index
	f.secure_point = play.projection.secure_point
	f.is_dive = true
	f.manual_dive = true
	f.secure_time = play.time + play.tuning.sim_step
	f.ready_time = f.secure_time + play.tuning.dive_recovery + 0.05
	play.secure(f)
	play.step(play.tuning.sim_step, {"throw": 1})
	check(play.legs.is_empty(), "still on the ground")
	var start := f.ready_time - LivePlay.KNEE_SAVE
	_until(play, start - play.tuning.sim_step)
	check(play.legs.is_empty(), "still owes the pickup and knee plant")
	_until(play, start)
	_check_throw(play, "knee", start, LivePlay.PERFECT_TRANSFER_BONUS)
	var view := PlayAnimator.new()
	view.update(play)
	check_eq(view.thrower_pose, ActorView.Pose.KNEE_THROW, "fielding arm uses the knee clip")
	_until(play, play.flight.release)
	view.update(play)
	check_near(view.thrower_progress, BaseballMoves.THROW_RELEASE, 0.001, "hand meets release")


func test_post_catch_and_auto_do_not_earn_a_bonus() -> void:
	var held := _grounder()
	_until(held, 1.0)
	held.step(held.tuning.sim_step, {"throw": 1})
	_check_throw(held, "", held.time, 0.0)
	var auto := _grounder()
	_until(auto, 0.95)
	auto.step(auto.tuning.sim_step, {"throw": LivePlay.AUTO_THROW})
	_until(auto, 1.0)
	_check_throw(auto, "", 1.0, 0.0)


func test_bobble_keeps_order_but_cancels_bonus() -> void:
	var play := _grounder()
	play.rng = MatchRng.new(7)
	play.tuning.bobble_chance = 1.0
	play.tuning.throw_error_chance = 0.0
	play.tuning.throw_error_per_meter = 0.0
	_until(play, 0.95)
	play.step(play.tuning.sim_step, {"throw": 1})
	_until(play, 1.0)
	check(play.is_bobbling(), "fixture drops the ball")
	_until(play, play.busy_until)
	_check_throw(play, "", play.busy_until, 0.0)


func test_perfect_transfer_reduces_wild_throw_risk_without_immunity() -> void:
	# Same error rolls in each pair. After the bobble check, seed 11 rolls
	# 0.41 (between the two risks), and seed 9 rolls 0.085 (below both).
	for seed_value in [11, 9]:
		for timed in [false, true]:
			var play := _grounder()
			play.rng = MatchRng.new(seed_value)
			play.tuning.bobble_chance = 0.0
			play.tuning.bobble_chance_per_speed = 0.0
			play.tuning.throw_error_chance = 0.6
			play.tuning.throw_error_per_meter = 0.0
			_until(play, 0.95 if timed else 0.5)
			play.step(play.tuning.sim_step, {"throw": 1})
			_until(play, 1.0)
			check_eq(play.flight.get("wild", false), not timed or seed_value == 9, "same roll, half risk on perfect")


func test_holding_the_stick_cannot_drag_a_grounded_fielder() -> void:
	var play := _grounder()
	var f := play.projection
	f.is_dive = true
	f.manual_dive = true
	f.ready_time = f.secure_time + play.tuning.dive_recovery
	_until(play, f.secure_time)
	for i in 20:
		play.step(play.tuning.sim_step, {"move": Vector2.RIGHT})
	check_eq(play.holder_pos, f.secure_point, "no translation before recovery")
	play.step(play.tuning.sim_step, {"throw": 1})
	_until(play, f.ready_time)
	_check_throw(play, "", f.ready_time, 0.0)


func test_early_queue_does_not_skip_dive_recovery() -> void:
	var play := _grounder()
	var f := play.projection
	f.manual_dive = true
	f.is_dive = true
	f.ready_time = f.secure_time + play.tuning.dive_recovery
	play.step(play.tuning.sim_step, {"throw": 1})
	_until(play, f.ready_time)
	_check_throw(play, "quick", f.ready_time, LivePlay.QUICK_TRANSFER_BONUS)
