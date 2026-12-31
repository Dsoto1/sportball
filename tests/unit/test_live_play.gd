extends TestCase
## LivePlay: live runners, throws, forces, tags, doubled off, rundowns.

const GROUNDER := [30.0, -6.0, -15.0]
const LINER := [40.0, 6.0, -15.0]


func _fielded(point: Vector3, time: float, in_air: bool = false) -> FieldingResult:
	var f := FieldingResult.new()
	f.fielder_index = 0
	f.fielder_id = &"test"
	f.secure_point = point
	f.secure_time = time
	f.ready_time = time
	f.caught_in_air = in_air
	return f


func _bases(first: StringName = &"", second: StringName = &"", third: StringName = &"") -> Array[StringName]:
	var b: Array[StringName] = [first, second, third]
	return b


func _play(bases: Array[StringName], outs: int, f: FieldingResult, flight: Array = GROUNDER) -> LivePlay:
	var traj := BallTrajectory.simulate(flight[0], flight[1], flight[2], tuning())
	return LivePlay.new(bases, &"bat", outs, flight[1], traj, f, tuning(), true)


func _run(play: LivePlay) -> PlayOutcome:
	return play.run_ai(tuning().sim_play_step)


func _step_until(play: LivePlay, t: float, offense: Dictionary = {}) -> void:
	var first := true
	while play.time < t and not play.is_done():
		play.step(tuning().sim_play_step, {}, offense if first else {})
		first = false


func _has_event(play: LivePlay, type: String) -> bool:
	return play.events.any(func(e: Dictionary) -> bool: return e["type"] == type)


func test_routine_grounder_is_force_at_first() -> void:
	var outcome := _run(_play(_bases(), 0, _fielded(Vector3(-9, 0, -34), 1.0)))
	check_eq(outcome.kind, PlayOutcome.KIND_GROUND_OUT)
	check_eq(outcome.outs[0]["kind"], PlayOutcome.OUT_FORCE, "force")
	check_eq(outcome.outs[0]["base"], 1, "at first")


func test_slow_roller_is_infield_single() -> void:
	var outcome := _run(_play(_bases(), 0, _fielded(Vector3(-2, 0, -12), 3.4)))
	check_eq(outcome.kind, PlayOutcome.KIND_SINGLE)
	check_eq(outcome.final_bases[0], &"bat", "batter on first")


func test_six_four_three_double_play() -> void:
	var outcome := _run(_play(_bases(&"r1"), 0, _fielded(Vector3(-9, 0, -34), 1.0)))
	check_eq(outcome.kind, PlayOutcome.KIND_DOUBLE_PLAY)
	check_eq(outcome.throws.map(func(l: Dictionary) -> int: return l["base"]), [2, 1], "short to second to first")
	check_eq(outcome.final_bases, _bases(), "bases empty")


func test_inning_ending_double_play_cancels_run() -> void:
	var outcome := _run(_play(_bases(&"r1", &"", &"r3"), 1, _fielded(Vector3(-9, 0, -34), 1.0)))
	check_eq(outcome.outs.size(), 2, "two outs end the inning")
	check(outcome.runs.is_empty(), "run does not count on an inning-ending force")


func test_force_becomes_tag_after_batter_is_out() -> void:
	# First baseman fields it by the bag: batter first, then the runner needs a tag.
	var outcome := _run(_play(_bases(&"r1"), 0, _fielded(Vector3(18.5, 0, -21), 0.9)))
	check_eq(outcome.outs[0]["runner_id"], &"bat", "batter out first")
	if outcome.outs.size() > 1:
		check_eq(outcome.outs[1]["kind"], PlayOutcome.OUT_TAG, "runner had to be tagged")


func test_runner_doubled_off_after_catch() -> void:
	# Runner breaks on contact; the second baseman catches it and fires to first.
	var play := _play(_bases(&"r1"), 0, _fielded(Vector3(9, 0, -37), 1.6, true), [26.0, 70.0, 5.0])
	_step_until(play, 0.02, {"advance": true})
	var outcome := _run(play)
	check_eq(outcome.kind, PlayOutcome.KIND_DOUBLE_PLAY, "caught, runner doubled off")
	check(not play.runner(&"r1").tag_queued, "no advance after being doubled off")
	if outcome.outs.size() > 1:
		check_eq(outcome.outs[1]["kind"], PlayOutcome.OUT_DOUBLED_OFF)


func test_runner_who_stays_retouches_safely() -> void:
	var outcome := _run(_play(_bases(&"r1"), 0, _fielded(Vector3(-9, 0, -34), 0.55, true), LINER))
	check_eq(outcome.outs.size(), 1, "only the catch")
	check_eq(outcome.final_bases[0], &"r1", "runner back on first")


func test_sac_fly_and_trail_runner_moves_up_on_a_direct_throw() -> void:
	var no_cutoff := tuning().duplicate() as BaseballTuning
	no_cutoff.cutoff_min_throw = 1000.0  # a direct throw home, nobody cutting it off
	var traj := BallTrajectory.simulate(40.0, 35.0, 0.0, no_cutoff)
	# The faster arm now holds a tag at 95 m. Use deep center so the
	# runner on third still has a legitimate chance to score.
	var play := LivePlay.new(_bases(&"r1", &"", &"r3"), &"bat", 0, 35.0, traj, _fielded(Vector3(0, 0, -110), 4.0, true), no_cutoff, true)
	play.human_defense = true
	while play.runner(&"r1").state != LivePlay.State.ON_BASE and play.time < 8.0:
		play.step(tuning().sim_play_step)
	play.step(tuning().sim_play_step, {"throw": 4})  # throw home on the tag-up
	var outcome := _run(play)
	check(outcome.runs.has(&"r3") or play.runner(&"r3").state == LivePlay.State.OUT, "runner tagged from third")
	check(play.events.any(func(e: Dictionary) -> bool: return e["type"] == "advance" and e["runner"] == &"r1"), "trail runner reacts to the throw")
	check_eq(outcome.final_bases[1], &"r1", "takes second on the throw home")


func test_rundown_happens_and_ends() -> void:
	var play := _play(_bases(&"", &"r2"), 0, _fielded(Vector3(-9, 0, -34), 1.0))
	_step_until(play, 0.3)
	# The runner wrongly breaks for third on a grounder to short; then the AI
	# runner has to get himself out of it.
	play._set_target(play.runner(&"r2"), 3, 0.0)
	var outcome := _run(play)
	check(_has_event(play, "rundown"), "runner gets hung up")
	check(play.time < tuning().max_play_time - 1.0, "rundown resolves on its own (%.1fs)" % play.time)
	var r2 := play.runner(&"r2")
	check(r2.state == LivePlay.State.OUT or outcome.final_bases.has(&"r2"), "runner tagged or safe on a bag")


func test_human_retreat_sends_runner_back() -> void:
	var play := _play(_bases(&"r1"), 0, _fielded(Vector3(0, 0, -86), 3.4, true), [36.0, 32.0, 0.0])
	_step_until(play, 1.0, {"advance": true})
	check_eq(play.runner(&"r1").target, 2, "running")
	play.step(tuning().sim_play_step, {}, {"retreat": true})
	check_eq(play.runner(&"r1").target, 1, "heading back")


func test_ai_plays_always_finish_cleanly() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 150:
		var bases := _bases(&"r1" if rng.randf() < 0.5 else &"", &"r2" if rng.randf() < 0.4 else &"", &"r3" if rng.randf() < 0.3 else &"")
		var outs := rng.randi_range(0, 2)
		var ev := rng.randf_range(25.0, 48.0)
		var la := rng.randf_range(-15.0, 45.0)
		var spray := rng.randf_range(-40.0, 40.0)
		var traj := BallTrajectory.simulate(ev, la, spray, tuning())
		if traj.result != BallTrajectory.Result.IN_PLAY:
			continue
		var f := FieldingResolver.resolve(traj, FielderState.default_defense(tuning()), tuning())
		var play := LivePlay.new(bases, &"bat", outs, la, traj, f, tuning(), true)
		var outcome := play.run_ai(tuning().sim_play_step)
		check(play.is_done(), "case %d finished" % i)
		check(play.time < tuning().max_play_time, "case %d did not time out (%.1fs)" % [i, play.time])
		var seen := {}
		for id in outcome.final_bases:
			if id != &"":
				check(not seen.has(id), "case %d runner on two bases" % i)
				seen[id] = true
		var occupied := outcome.final_bases.filter(func(id: StringName) -> bool: return id != &"").size()
		var accounted := occupied + outcome.runs.size() + outcome.outs.size()
		var people := bases.filter(func(id: StringName) -> bool: return id != &"").size() + 1
		if not play.inning_over():
			check_eq(accounted, people, "case %d every runner accounted for" % i)


func test_live_play_is_deterministic() -> void:
	var a := _run(_play(_bases(&"r1", &"r2"), 1, _fielded(Vector3(-30, 0, -55), 2.2)))
	var b := _run(_play(_bases(&"r1", &"r2"), 1, _fielded(Vector3(-30, 0, -55), 2.2)))
	check_eq(a.kind, b.kind, "kind")
	check_eq(a.runs, b.runs, "runs")
	check_eq(a.final_bases, b.final_bases, "bases")


func _deep_fly_play(bases: Array[StringName]) -> LivePlay:
	var play := _play(bases, 0, _fielded(Vector3(0, 0, -95), 4.0, true), [40.0, 35.0, 0.0])
	play.human_defense = true
	while play.ball != LivePlay.Ball.HELD and play.time < 8.0:
		play.step(tuning().sim_play_step)
	return play


func test_advance_during_return_tags_before_scoring() -> void:
	var play := _deep_fly_play(_bases(&"", &"", &"r3"))
	var r := play.runner(&"r3")
	var dt := tuning().sim_play_step
	play.step(dt, {}, {"advance": true, "base": 3})
	check(r.must_retouch and r.tag_queued, "advance queued while returning")
	check_eq(r.target, 3, "still heading back to third")
	while r.must_retouch and play.time < 5.0:
		play.step(dt)
	check_eq(r.state, LivePlay.State.ON_BASE, "safe on third before taking off")
	check_near(r.s, 3 * LivePlay.BASE, 0.001, "touched the bag")
	play.step(dt)
	check(not r.tag_queued and r.target == 4, "one press sends him home after the tag")
	check_eq(_run(play).runs, [&"r3"], "legal sacrifice fly counts once")


func test_retreat_cancels_the_queued_tag() -> void:
	var play := _deep_fly_play(_bases(&"", &"", &"r3"))
	play.step(tuning().sim_play_step, {}, {"advance": true})
	play.step(tuning().sim_play_step, {}, {"retreat": true})
	var r := play.runner(&"r3")
	check(r.must_retouch and not r.tag_queued, "cancel keeps the mandatory return")
	check_eq(_run(play).final_bases[2], &"r3", "stays on third despite a deep catch")


func test_faster_trailing_runner_waits_for_the_lead_tag() -> void:
	var play := _deep_fly_play(_bases(&"", &"r2", &"r3"))
	var trail := play.runner(&"r2")
	trail.speed = 10.0
	_step_until(play, 4.45, {"advance": true})
	check(trail.tag_queued and trail.state == LivePlay.State.ON_BASE, "third is still occupied")
	_step_until(play, 4.6)
	check_eq(play.runner(&"r3").target, 4, "lead runner leaves third first")
	check_eq(trail.target, 3, "trailing runner follows on the same order")


func test_breaking_early_cannot_score_or_claim_a_base_under_a_fly() -> void:
	var play := _play(_bases(&"r1", &"", &"r3"), 0, _fielded(Vector3(0, 0, -75), 4.0, true), [36.0, 65.0, 0.0])
	_step_until(play, 3.5, {"advance": true})
	check_near(play.runner(&"r3").s, 4 * LivePlay.BASE, 0.001, "already at home")
	check(not _has_event(play, "run") and not _has_event(play, "safe"), "ball still in the air")
	_step_until(play, 4.1)
	for id in [&"r1", &"r3"]:
		var r := play.runner(id)
		check(r.must_retouch and r.tag_queued, "early break must come back before advancing")
		check_eq(r.target, r.start_base, "return to original bag")
	check(not _has_event(play, "run"), "no run on the catch")


func test_early_break_counts_once_the_fly_drops() -> void:
	var play := _play(_bases(&"", &"", &"r3"), 0, _fielded(Vector3(0, 0, -75), 7.0), [36.0, 65.0, 0.0])
	_step_until(play, 3.5, {"advance": true, "base": 3})
	check(not _has_event(play, "run"), "still waiting for the fly to drop")
	check_eq(_run(play).runs, [&"r3"], "no retouch on an uncaught ball")


func test_third_out_catch_ends_the_play_without_a_tag_up() -> void:
	var play := _play(_bases(&"", &"", &"r3"), 2, _fielded(Vector3(0, 0, -75), 4.0, true), [36.0, 65.0, 0.0])
	_step_until(play, 3.5, {"advance": true, "base": 3})
	var outcome := _run(play)
	check(outcome.runs.is_empty() and not _has_event(play, "run"), "no premature score")
	check(not play.runner(&"r3").tag_queued, "third out ends the order")


func test_long_throw_home_goes_through_cutoff() -> void:
	var play := _deep_fly_play(_bases(&"", &"", &"r3"))
	play.step(tuning().sim_play_step, {"throw": 4})
	_run(play)
	check(play.legs.size() >= 2, "two legs")
	check_eq(play.legs[0]["base"], LivePlay.CUTOFF, "first to the cutoff man")
	check_eq(play.legs[1]["base"], 4, "then relayed home")
	var spot: Vector3 = play.legs[0]["to"]
	check_near(spot.length(), tuning().cutoff_distance_from_base, 0.5, "lined up in front of the plate")
	check(absf(spot.x) < 0.5, "on the line from center field")


func test_human_can_redirect_the_cutoff() -> void:
	var play := _deep_fly_play(_bases(&"r1", &"", &"r3"))
	play.step(tuning().sim_play_step, {"throw": 4})
	check_eq(play.queued_throw_base(), 4, "relay destination while the ball is in flight")
	play.step(tuning().sim_play_step, {"throw": 2})  # cut it: go to second instead
	check_eq(play.queued_throw_base(), 2, "new order takes priority over the relay")
	_run(play)
	check_eq(play.queued_throw_base(), -1, "no queued throw after the play")
	check_eq(play.legs[0]["base"], LivePlay.CUTOFF, "to the cutoff")
	check_eq(play.legs[1]["base"], 2, "redirected to second")


func test_ai_hits_cutoff_and_holds_on_a_single() -> void:
	var outcome := _run(_play(_bases(), 0, _fielded(Vector3(-45, 0, -62), 2.2), [36.0, 18.0, -30.0]))
	check_eq(outcome.kind, PlayOutcome.KIND_SINGLE)
	check(not outcome.throws.is_empty() and outcome.throws[0]["base"] == LivePlay.CUTOFF, "ball goes in to the cutoff")
	check_eq(outcome.throws.size(), 1, "cutoff holds it")


func test_cutoff_keeps_trail_runner_honest() -> void:
	# Same deep fly: a direct throw home lets the runner on first take second;
	# through the cutoff the ball is never far enough away.
	var play := _deep_fly_play(_bases(&"r1", &"", &""))
	play.step(tuning().sim_play_step, {"throw": 4})
	var outcome := _run(play)
	check_eq(outcome.final_bases[0], &"r1", "runner stays at first")


func test_base_button_orders_one_runner() -> void:
	# Fly ball in the air: both runners are frozen near their bags.
	var play := _play(_bases(&"r1", &"r2"), 0, _fielded(Vector3(0, 0, -86), 3.4, true), [36.0, 32.0, 0.0])
	_step_until(play, 0.5)
	play.step(tuning().sim_play_step, {}, {"advance": true, "base": 2})
	check_eq(play.runner(&"r2").target, 3, "runner on second goes")
	check_eq(play.runner(&"r1").target, 1, "runner on first stays")
	check(play.runner(&"r2").human, "ordered runner is the player's")
	check(not play.runner(&"r1").human, "the other is still AI-run")
	_step_until(play, 1.2)
	play.step(tuning().sim_play_step, {}, {"retreat": true, "base": 3})
	check_eq(play.runner(&"r2").target, 2, "runner heading to third sent back")


func test_runner_for_base_lookup() -> void:
	var play := _play(_bases(&"r1", &"", &"r3"), 0, _fielded(Vector3(-9, 0, -34), 1.0))
	check_eq(play.runner_for_base(1).id, &"r1", "standing on first")
	check_eq(play.runner_for_base(3).id, &"r3", "standing on third")
	check_eq(play.runner_for_base(1).id, &"r1", "batter is not on first yet")
	check(play.runner_for_base(2) == null, "nobody at second")
	_step_until(play, 0.8)
	check_eq(play.runner_for_base(2).id, &"r1", "forced runner heading to second")


func test_no_base_orders_everyone() -> void:
	var play := _play(_bases(&"r1", &"r2"), 0, _fielded(Vector3(0, 0, -86), 3.4, true), [36.0, 32.0, 0.0])
	_step_until(play, 0.5)
	play.step(tuning().sim_play_step, {}, {"advance": true})
	check_eq(play.runner(&"r2").target, 3, "lead runner goes")
	check_eq(play.runner(&"r1").target, 2, "trail runner goes")


# --- Errors ----------------------------------------------------------------

## A LivePlay with errors enabled; `chances` overrides tuning error values.
func _error_play(bases: Array[StringName], f: FieldingResult, chances: Dictionary, flight: Array = GROUNDER) -> LivePlay:
	var t: BaseballTuning = tuning().duplicate()
	for key in ["bobble_chance", "bobble_chance_per_speed", "dive_drop_chance", "throw_error_chance", "throw_error_per_meter"]:
		t.set(key, 0.0)
	for key in chances:
		t.set(key, chances[key])
	var traj := BallTrajectory.simulate(flight[0], flight[1], flight[2], t)
	var play := LivePlay.new(bases, &"bat", 0, flight[1], traj, f, t, true)
	play.rng = MatchRng.new(7)
	return play


func test_no_rng_means_no_errors() -> void:
	var play := _play(_bases(), 0, _fielded(Vector3(-9, 0, -34), 1.0))
	var outcome := _run(play)
	check(outcome.errors.is_empty(), "error-free without an rng")


func test_zero_chances_play_clean_with_rng() -> void:
	var outcome := _run(_error_play(_bases(), _fielded(Vector3(-9, 0, -34), 1.0), {}))
	check_eq(outcome.kind, PlayOutcome.KIND_GROUND_OUT)
	check(outcome.errors.is_empty(), "no errors at zero chance")


func test_bobble_lets_batter_reach_on_error() -> void:
	var play := _error_play(_bases(), _fielded(Vector3(-9, 0, -34), 1.0), {"bobble_chance": 1.0, "bobble_time": 1.5})
	var outcome := _run(play)
	check_eq(outcome.errors.size(), 1, "one bobble")
	check_eq(outcome.errors[0]["type"], "bobble")
	check_eq(outcome.kind, PlayOutcome.KIND_REACHED_ON_ERROR)
	check(not outcome.is_hit(), "an error is not a hit")
	check(_has_event(play, "error"), "error event for presentation")


func test_wild_throw_to_first_gives_batter_second() -> void:
	var play := _error_play(_bases(), _fielded(Vector3(-9, 0, -34), 1.0), {"throw_error_chance": 1.0, "wild_throw_past_min": 30.0, "wild_throw_past_max": 30.0})
	var outcome := _run(play)
	check(outcome.errors.any(func(e: Dictionary) -> bool: return e["type"] == "wild_throw" and e["on_batter"]), "wild throw on the batter")
	check(outcome.outs.is_empty(), "nobody out")
	check_eq(outcome.kind, PlayOutcome.KIND_REACHED_ON_ERROR)
	check(outcome.batter_base >= FieldLayout.SECOND, "batter takes second on the throw (got %d)" % outcome.batter_base)


func test_failed_dive_turns_catch_into_hit() -> void:
	var f := _fielded(Vector3(-30, 0, -75), 3.0, true)
	f.is_dive = true
	f.ready_time = 3.0 + tuning().dive_recovery
	var play := _error_play(_bases(), f, {"dive_drop_chance": 1.0}, [36.0, 22.0, -20.0])
	var outcome := _run(play)
	check(outcome.outs.is_empty(), "no catch")
	check(outcome.is_hit(), "a missed dive is a hit, not an error (got %s)" % outcome.kind)
	check(not play.fielding.caught_in_air, "play's fielding records the drop")


func test_misplayed_ball_rolls_to_fielder() -> void:
	var play := _error_play(_bases(), _fielded(Vector3(-9, 0, -34), 1.0), {"bobble_chance": 1.0})
	_step_until(play, 1.1)
	check(play.is_bobbling(), "still retrieving the loose ball")
	var early := play.ball_position()
	check(early.y < 0.5, "ball on the ground while it gets away")
	_step_until(play, 2.0)
	check(not play.is_bobbling(), "bobble resolved")
	check(play.ball_position().y > 1.0, "back in the glove after the bobble")


# --- Directional throws -----------------------------------------------------

func test_direction_picks_base() -> void:
	check_eq(ThrowAim.base_for(Vector2(1, 0)), 1, "right = first")
	check_eq(ThrowAim.base_for(Vector2(0, 1)), 2, "up = second")
	check_eq(ThrowAim.base_for(Vector2(-1, 0)), 3, "left = third")
	check_eq(ThrowAim.base_for(Vector2(0, -1)), 4, "down = home")
	check_eq(ThrowAim.base_for(Vector2(0.7, 0.4)), 1, "mostly right")
	check_eq(ThrowAim.base_for(Vector2(0.1, 0.2)), ThrowAim.AUTO, "centered = best play")


## Steps a human-defense play, pressing `throw` once at `press_time`.
func _human_throw(f: FieldingResult, throw: int, press_time: float) -> LivePlay:
	var play := _play(_bases(), 0, f)
	play.human_defense = true
	var pressed := false
	while not play.is_done() and play.time < 15.0:
		var defense := {}
		if not pressed and play.time >= press_time:
			defense["throw"] = throw
			pressed = true
		play.step(tuning().sim_play_step, defense)
	return play


func test_best_play_throw_goes_to_first() -> void:
	var play := _human_throw(_fielded(Vector3(-9, 0, -34), 1.0), ThrowAim.AUTO, 1.05)
	check(not play.legs.is_empty(), "a throw was made")
	check_eq(play.legs[0]["base"], 1, "best play is first")
	check(play.legs[0]["release"] < 1.05 + tuning().throw_release_time + 0.05, "thrown right away (released %.2f), not on the AI timeout" % play.legs[0]["release"])


func test_throw_pressed_before_the_catch_is_kept() -> void:
	var play := _human_throw(_fielded(Vector3(-9, 0, -34), 1.0), 3, 0.5)
	check(not play.legs.is_empty() and play.legs[0]["base"] == 3, "buffered throw to third")


func test_queued_throw_distinguishes_auto_from_no_throw() -> void:
	var play := _play(_bases(), 0, _fielded(Vector3(-9, 0, -34), 1.0))
	play.human_defense = true
	check_eq(play.queued_throw_base(), -1, "no throw yet")
	play.step(tuning().sim_play_step, {"throw": ThrowAim.AUTO})
	check_eq(play.queued_throw_base(), 0, "automatic choice pending")
	play.step(tuning().sim_play_step, {"throw": 1})
	check_eq(play.queued_throw_base(), 1, "explicit base replaces auto")
	_step_until(play, 1.1)
	check_eq(play.queued_throw_base(), -1, "direct throw consumed its order")


func test_charged_throw_changes_only_the_ordered_leg() -> void:
	var baseline := 0.0
	for grade in ["", "clean", "late"]:
		var play := _play(_bases(), 0, _fielded(Vector3(-10, 0, -28), 0.30))
		play.human_defense = true
		play.step(tuning().sim_step, {"throw": 1, "power": grade})
		_step_until(play, 0.4)
		var leg := play.legs[0]
		var duration: float = leg.arrival - leg.release
		if grade == "":
			baseline = duration
		var multiplier := 1.20 if grade == "clean" else (1.08 if grade == "late" else 1.0)
		check_near(duration * multiplier, baseline, 0.00001, grade)
		check_eq(leg.get("power", ""), grade)
		check_eq(play._pending_power, "", "no charge on a later relay")
	check_eq(LivePlay.release_grade(0.15), "")
	check_eq(LivePlay.release_grade(0.28), "clean")
	check_eq(LivePlay.release_grade(0.48), "late")


func test_read_a_turn_before_throwing_to_first() -> void:
	var pick := Vector3(13, 0, -25)
	var early := _play(_bases(&"r1"), 0, _fielded(pick, 0.80))
	var outcome := _run(early)
	check_eq(outcome.throws[0].base, 2, "force at second keeps the turn alive")
	check_eq(outcome.outs.size(), 2)
	var late := _play(_bases(&"r1"), 2, _fielded(pick, 0.80))
	var last := _run(late)
	check_eq(last.outs[0].base, 1, "nearest force ends the frame")


func test_catcher_keeps_the_tag_on_an_early_throw_home() -> void:
	var play := _play(_bases(&"", &"", &"r3"), 1, _fielded(Vector3(-6, 0, -29), 0.9))
	play.human_defense = true
	var dt := tuning().sim_play_step
	play.step(dt, {"throw": 4, "power": "clean"}, {"advance": true, "base": 3})
	_step_until(play, 6.0)
	check_eq(play.legs[0].base, 4)
	check_eq(play.outs[0].base, 4, "hold for the tag before any throw to first")
	check_eq(play.outs[0].kind, PlayOutcome.OUT_TAG)


func test_empty_base_fly_cancels_buffered_relay() -> void:
	var play := _play(_bases(), 0, _fielded(Vector3(0, 0, -89), 2.0, true), [37.0, 29.0, 0.0])
	play.human_defense = true
	play.step(0.01, {"throw": 2})
	_step_until(play, 2.2)
	check(play.is_done(), "no runner left to throw out")
	check(play.legs.is_empty(), "do not start a relay")
	check_eq(play.outs.size(), 1)


func test_direct_cannon_requires_both_timing_windows_and_range() -> void:
	for spec in [[60, 0.90, "clean", true], [60, 0.60, "clean", false], [60, 0.90, "late", false], [80, 0.90, "clean", false]]:
		var play := _play(_bases(), 0, _fielded(Vector3(0, 0, -spec[0]), 1.0))
		play.human_defense = true
		_step_until(play, spec[1])
		play.step(0.01, {"throw": 4, "power": spec[2]})
		_step_until(play, 1.1)
		check_eq(play.flight.get("cannon", false), spec[3], str(spec))
		check_eq(play.flight.base, 4 if spec[3] else LivePlay.CUTOFF, str(spec))
