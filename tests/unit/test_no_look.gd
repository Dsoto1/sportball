extends TestCase
## A grounder to short and a direct feed to second. All timing is relative
## to the simulated throw, including taps that straddle a window boundary.

const ATTEMPT := {"throw": 1, "no_look": true}


func _grounder(outs: int = 0, first: StringName = &"r1") -> LivePlay:
	var t := BaseballTuning.new()
	var traj := BallTrajectory.simulate(30.0, -6.0, -15.0, t)
	var f := FieldingResult.new()
	f.fielder_index = t.fielder_ids.find(&"ss")
	f.fielder_id = &"ss"
	f.secure_point = Vector3(-9, 0, -34)
	f.secure_time = 1.0
	f.ready_time = 1.0
	var bases: Array[StringName] = [first, &"", &""]
	var play := LivePlay.new(bases, &"bat", outs, -6.0, traj, f, t)
	play.human_defense = true
	return play


func _until(play: LivePlay, t: float) -> void:
	while play.time < t and not play.is_done():
		play.step(minf(play.tuning.sim_step, t - play.time))


func _feed(play: LivePlay, base: int = 2) -> void:
	play.step(play.tuning.sim_step, {"throw": base})
	_until(play, play.projection.secure_time)
	check_eq(play.ball, LivePlay.Ball.FLIGHT, "feed scheduled")


func _check_relay(play: LivePlay, grade: String = "", adjustment: float = 0.0) -> void:
	_until(play, play.legs[0]["arrival"])
	play.step(play.tuning.sim_step)
	check_eq(play.legs.size(), 2, "one relay")
	if play.legs.size() != 2:
		return
	var leg := play.legs[1]
	check_eq(leg["base"], 1, "relay to first")
	check(not play.legs[0].has("no_look"), "incoming throw unchanged")
	var calls := play.events.filter(func(e: Dictionary) -> bool: return e["type"] == "no_look")
	if grade.is_empty():
		check(not leg.has("no_look"), "ordinary relay")
		check(calls.is_empty(), "no trick callout on a regular relay")
	else:
		check_eq(leg.get("no_look"), grade, "timing grade on outgoing throw")
		check(calls.size() == 1 and calls[0]["timing"] == grade, "one matching callout")
	check_near(leg["release"] - play.time, play.tuning.relay_release_time + adjustment, 0.0001, "pivot windup")
	check(not play.no_look_queued(), "attempt consumed")


func test_short_feed_offers_a_late_window_only() -> void:
	var p := _grounder(1)
	check(not p.no_look_available(), "ball still loose")
	_feed(p)
	check(p.no_look_available() and not p.no_look_ready(), "offer during windup")
	_until(p, p.flight["release"])
	check(not p.no_look_ready(), "feed has more than a window to travel")
	_until(p, p.flight["arrival"] - p.tuning.no_look_window + 0.001)
	check(p.no_look_ready(), "window opens before the catch")
	_until(p, p.flight["arrival"])
	check(not p.no_look_available() and not p.no_look_ready(), "offer expires at the catch")


func test_last_tick_before_catch_is_clean() -> void:
	var p := _grounder()
	_feed(p)
	_until(p, p.flight["arrival"] - p.tuning.sim_step * 0.5)
	p.step(p.tuning.sim_step, ATTEMPT)
	_check_relay(p, "clean", -0.10)


func test_tap_just_before_window_is_early_even_if_step_enters_it() -> void:
	var p := _grounder()
	_feed(p)
	_until(p, p.flight["arrival"] - p.tuning.no_look_window - p.tuning.sim_step * 0.5)
	check(not p.no_look_ready(), "window has yet to open")
	p.step(p.tuning.sim_step, ATTEMPT)
	check(p.no_look_queued(), "early attempt committed")
	_check_relay(p, "early", 0.20)


func test_pre_release_tap_cannot_start_a_no_look() -> void:
	var p := _grounder()
	_feed(p)
	_until(p, p.flight["release"] - p.tuning.sim_step * 0.5)
	p.step(p.tuning.sim_step, ATTEMPT)
	check(not p.no_look_queued(), "tap began during windup")
	_check_relay(p)


func test_ordinary_throw_replaces_pending_attempt() -> void:
	var p := _grounder()
	_feed(p)
	_until(p, p.flight["arrival"] - 0.08)
	p.step(p.tuning.sim_step, ATTEMPT)
	check(p.no_look_queued(), "attempt pending")
	p.step(p.tuning.sim_step, {"throw": 1})
	check(not p.no_look_queued(), "ordinary throw cancels the trick")
	_check_relay(p)


func test_runner_beating_the_feed_voids_the_timing_bonus() -> void:
	var p := _grounder()
	_feed(p)
	_until(p, p.flight["arrival"] - 0.08)
	var runner := p.runner(&"r1")
	# Both forces are live at the tap, but the lead runner is 40 ms from second.
	runner.s = 2 * LivePlay.BASE - runner.speed * 0.04
	p.step(p.tuning.sim_step, ATTEMPT)
	check(p.no_look_queued(), "attempt pending before the runner arrives")
	_check_relay(p)
	check(p.outs.is_empty(), "no force at second")


func test_no_offer_without_a_human_double_play() -> void:
	var cpu := _grounder()
	cpu.human_defense = false
	var cutoff := _grounder()
	cutoff.tuning.cutoff_min_throw = 5.0
	var wild := _grounder()
	wild.rng = MatchRng.new(7)
	wild.tuning.bobble_chance = 0.0
	wild.tuning.bobble_chance_per_speed = 0.0
	wild.tuning.throw_error_chance = 1.0
	var excluded := {"CPU defense": cpu, "cutoff": cutoff, "wild feed": wild,
		"two outs": _grounder(2), "first empty": _grounder(0, &"")}
	for reason in excluded:
		var p: LivePlay = excluded[reason]
		_feed(p)
		check(not p.no_look_available(), "no offer for %s" % reason)
	check_eq(cutoff.flight["base"], LivePlay.CUTOFF, "cutoff fixture")
	_until(cutoff, cutoff.flight["arrival"])
	cutoff.step(cutoff.tuning.sim_step)
	check_eq(cutoff.flight["base"], 2, "cutoff relays to second")
	check(not cutoff.no_look_available(), "the feed must come directly from the fielder")
	check(wild.flight.get("wild", false), "wild throw fixture")
	var other := _grounder()
	_feed(other, 3)
	check(not other.no_look_available(), "feed to third")


func test_offer_expires_when_the_batter_reaches_first() -> void:
	var p := _grounder()
	_feed(p)
	var batter := p.runner(&"bat")
	batter.s = LivePlay.BASE - batter.speed * p.tuning.sim_step * 0.5
	p.step(p.tuning.sim_step)
	check_eq(batter.state, LivePlay.State.ON_BASE, "batter reached first")
	check(not p.no_look_available(), "second force no longer possible")


func test_repeated_no_look_taps_keep_first_timing() -> void:
	var p := _grounder()
	_feed(p)
	_until(p, p.flight["arrival"] - p.tuning.no_look_window - 0.04)
	p.step(p.tuning.sim_step, ATTEMPT)
	_until(p, p.flight["arrival"] - 0.05)
	p.step(p.tuning.sim_step, ATTEMPT)
	_check_relay(p, "early", p.tuning.no_look_penalty)


func test_gold_opens_exactly_one_tuning_window_before_catch() -> void:
	var p := _grounder()
	p.tuning.no_look_window = 0.11
	_feed(p)
	_until(p, p.flight["arrival"] - p.tuning.no_look_window)
	check(p.no_look_ready(), "gold starts at the configured time")
	p.step(p.tuning.sim_step, ATTEMPT)
	_check_relay(p, "clean", -p.tuning.no_look_bonus)
