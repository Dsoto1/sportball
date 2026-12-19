extends TestCase
## Button presses are sampled on render frames. A paused or slow frame
## can finish before LivePlay has accumulated even one fixed step.

class SilentHud extends MatchHud:
	func show_callout(_text: String, _detail: String = "", _seconds: float = 1.4) -> void:
		pass


func _director(team: int) -> MatchDirector:
	var d := MatchDirector.new()
	d.tuning = tuning()
	d.state = new_match()
	d.user_team = team
	d._phase = MatchDirector.Phase.BALL_IN_PLAY
	var bases: Array[StringName] = [&"r1", &"r2", &""]
	var traj := BallTrajectory.simulate(36.0, 32.0, 0.0, d.tuning)
	var fielders := FielderState.default_defense(d.tuning)
	var f := FieldingResolver.resolve(traj, fielders, d.tuning)
	d._play = LivePlay.new(bases, &"bat", 0, 32.0, traj, f, d.tuning, false, fielders)
	d._play.human_defense = not d.user_is_batting()
	if d._play.human_defense:
		d._live = LiveFielding.new(traj, fielders, f, d.tuning, f.fielder_index)
	return d


func test_base_button_tap_survives_a_short_frame() -> void:
	var d := _director(MatchState.HOME)
	var dt := d.tuning.sim_step
	Input.action_press(&"throw_base_2")
	d._step_play(dt * 0.5)
	Input.action_release(&"throw_base_2")
	check_eq(d._play.queued_throw_base(), -1, "no simulation step yet")
	d._advance_play(dt, Vector2.ZERO)
	check_eq(d._play.queued_throw_base(), 2, "direct throw reached the first simulation step")
	d.free()


func test_directional_throw_keeps_aim_through_hit_pause() -> void:
	var d := _director(MatchState.HOME)
	var dt := d.tuning.sim_step
	Input.action_press(&"aim_left")
	Input.action_press(&"throw_ball")
	d._step_play(0.0)
	Input.action_release(&"throw_ball")
	Input.action_release(&"aim_left")
	d._advance_play(dt * 0.5, Vector2.RIGHT)
	check_eq(d._play.queued_throw_base(), -1, "no simulation step yet")
	d._advance_play(dt, Vector2.RIGHT)
	check_eq(d._play.queued_throw_base(), 3, "throw to third despite later movement toward first")
	check_eq(d._throw_requested, -1, "director handed off the tap once")
	d.free()


func test_runner_taps_keep_each_selected_base_in_order() -> void:
	var d := _director(MatchState.AWAY)
	var dt := d.tuning.sim_step
	for selector in [&"throw_base_2", &"throw_base_1"]:
		Input.action_press(selector)
		Input.action_press(&"runner_advance")
		d._step_play(dt * 0.5)
		Input.action_release(&"runner_advance")
		Input.action_release(selector)
	check(not d._play.runner(&"r2").human, "order waits for a simulation step")
	d._advance_play(dt, Vector2.ZERO)
	check_eq(d._play.runner(&"r2").target, 3, "runner from second advances")
	check(not d._play.runner(&"r1").human, "releasing the selector did not send everyone")
	d._advance_play(dt * 3.0, Vector2.ZERO)
	check_eq(d._play.runner(&"r1").target, 2, "second tap sends the trailing runner")
	check_eq(d._play.runner(&"r2").target, 3, "one press did not send him on home")
	d.free()


func test_dive_uses_the_direction_at_the_tap() -> void:
	var d := _director(MatchState.HOME)
	var i := d._live.controlled
	var start := d._live.positions[i]
	Input.action_press(&"dive")
	d._sample_play_input(Vector2.LEFT)
	Input.action_release(&"dive")
	d._advance_play(0.0, Vector2.ZERO)
	check(not d._live.is_diving(i), "no movement during hit pause")
	d._advance_play(d.tuning.sim_step * 3.0, Vector2.RIGHT)
	check(d._live.is_diving(i) and d._live.positions[i].x < start.x, "dove left after stick changed")
	d.free()


func test_side_switch_discards_unconsumed_orders() -> void:
	for team in [MatchState.AWAY, MatchState.HOME]:
		var d := _director(team)
		d._hud = SilentHud.new()
		d.roster = MatchRoster.new(content().teams[0], content().teams[1])
		var actions := [&"runner_advance"] if d.user_is_batting() else [&"throw_ball", &"dive"]
		for action in actions:
			Input.action_press(action)
		d._step_play(0.0)
		for action in actions:
			Input.action_release(action)
		if d.user_is_batting():
			check(not d._runner_requests.is_empty(), "runner tap buffered")
		else:
			check(d._throw_requested == ThrowAim.AUTO and d._dive_requested, "defensive inputs buffered")
		Input.action_press(&"switch_side")
		d._handle_global_input()
		Input.action_release(&"switch_side")
		check(d.user_team != team, "sides switched")
		check(d._runner_requests.is_empty(), "old runner tap cleared")
		check(d._throw_requested == -1 and not d._dive_requested, "old throw and dive cleared")
		d._hud.free()
		d.free()


func test_no_look_modifier_belongs_to_the_tap_even_on_a_paused_frame() -> void:
	var d := _director(MatchState.HOME)
	# Model an incoming force throw with 90 ms left on the screen.
	var play := d._play
	d._live = null
	play.ball = LivePlay.Ball.FLIGHT
	play.flight = {"base": 2, "release": 0.0, "arrival": 0.09}
	var lead := play.runner(&"r1")
	lead.forced = true
	lead.target = 2
	lead.state = LivePlay.State.RUNNING
	Input.action_press(&"show_play")
	Input.action_press(&"throw_ball")
	d._sample_play_input(Vector2.RIGHT)
	d._advance_play(0.0, Vector2.ZERO)
	Input.action_release(&"throw_ball")
	Input.action_release(&"show_play")
	d._advance_play(d.tuning.sim_step, Vector2.ZERO)
	check_eq(play.queued_throw_base(), 1, "relay queued to first")
	check(play.no_look_queued(), "kept the modifier after release")
	check(not d._no_look_requested, "next tap starts fresh")
	d.free()


func test_impact_pause_uses_real_time_and_preserves_partial_ticks() -> void:
	for scale_now: float in [1.0, 0.3]:
		var d := MatchDirector.new()
		d._hit_stop = 0.05
		check_near(d._after_impact(0.02 * scale_now, scale_now), 0.0, 0.00001, "first tick holds")
		check_near(d._after_impact(0.06 * scale_now, scale_now), 0.03 * scale_now, 0.00001, "remaining tick advances play")
		check_near(d._hit_stop, 0.0, 0.00001, "50 ms total at either speed")
		d.free()
