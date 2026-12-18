extends TestCase
## Exercise the live HUD with the same play and orders as the director.


func _fly() -> LivePlay:
	var f := FieldingResult.new()
	f.fielder_index = 7
	f.fielder_id = &"cf"
	f.secure_point = Vector3(0, 0, -95)
	f.secure_time = 4.0
	f.ready_time = 4.0
	f.caught_in_air = true
	var traj := BallTrajectory.simulate(40, 35, 0, tuning())
	return LivePlay.new([&"", &"", &"r3"], &"bat", 0, 35, traj, f, tuning())


func _field(play: LivePlay) -> MatchHud.MiniField:
	var field := MatchHud.MiniField.new()
	field.set_live(true)
	field.set_play(play, null, play.ball_position(), 0, &"")
	return field


func test_live_map_lines_up_with_bases_basepaths_and_fence() -> void:
	var field := _field(_fly())
	var home := field.project(Vector3.ZERO)
	var half := MatchHud.MiniField.HALF
	var first := FieldLayout.base_position(1)
	var second := FieldLayout.base_position(2)
	check(field.project(first).is_equal_approx(home + Vector2(half, -half)), "first on the right")
	check(field.project(second).is_equal_approx(home + Vector2(0, -2 * half)), "second at the top")
	check(field.project(first.lerp(second, 0.5)).is_equal_approx(home + Vector2(half * 0.5, -half * 1.5)), "midway to second")
	for angle in [-45.0, 0.0, 45.0]:
		var wall := FieldLayout.direction_for_spray(angle) * FieldLayout.fence_distance(angle, tuning())
		check_near(field.project(wall).distance_to(home), MatchHud.MiniField.REACH, 0.01, "fence at %s" % angle)
	field.free()


func test_map_follows_throw_buffer_cutoff_and_redirect() -> void:
	var play := _fly()
	play.human_defense = true
	var field := _field(play)
	var dt := tuning().sim_play_step
	play.step(dt, {"throw": LivePlay.AUTO_THROW})
	check_eq(field.order_label(), "AUTO THROW")
	play.step(dt, {"throw": 4})
	check_eq(field.order_label(), "QUEUED  HOME")
	while play.ball == LivePlay.Ball.LOOSE and play.time < 5.0:
		play.step(dt)
	check_eq(field.order_label(), "RELAY  HOME")
	play.step(dt, {"throw": 2})
	check_eq(field.order_label(), "RELAY  2B")
	while play.legs.size() < 2 and play.time < 9.0:
		play.step(dt)
	check_eq(field.order_label(), "THROW  2B")
	field.free()


func test_control_passes_from_chaser_to_holder_and_aim() -> void:
	var play := _fly()
	play.human_defense = true
	var chase := LiveFielding.new(play.trajectory, FielderState.default_defense(tuning()), play.projection, tuning(), 7)
	var field := _field(play)
	field.set_play(play, chase, play.ball_position(), 0, &"")
	check_eq(field.order_label(), "FIELDING  ·  CF")
	play.secure(play.projection)
	check_eq(field.order_label(), "BALL IN HAND")
	field.set_play(play, chase, play.ball_position(), 1, &"")
	check_eq(field.order_label(), "AIM  1B")
	field.free()


func test_no_look_cue_tracks_the_catch_and_first_base_throw() -> void:
	var f := FieldingResult.new()
	f.fielder_index = 5
	f.fielder_id = &"ss"
	f.secure_point = Vector3(-9, 0, -34)
	f.secure_time = 1.0
	f.ready_time = 1.0
	var traj := BallTrajectory.simulate(30, -6, -15, tuning())
	var dt := tuning().sim_play_step
	for clean in [false, true]:
		var play := LivePlay.new([&"r1", &"", &""], &"bat", 0, -6, traj, f, tuning())
		play.human_defense = true
		play.step(dt, {"throw": 2})
		while not play.is_done() and play.ball != LivePlay.Ball.FLIGHT and play.time < 2.0:
			play.step(dt)
		if play.ball != LivePlay.Ball.FLIGHT:
			fail("expected incoming force throw")
			return
		var field := _field(play)
		check_eq(field.order_label(), "THROW  2B", "wait through the windup")
		while not play.is_done() and play.time < play.flight["release"]:
			play.step(dt)
		if clean:
			while play.no_look_available() and not play.no_look_ready():
				play.step(dt)
			check_eq(field.order_label(), "THROW  2B  ·  NOW")
		play.step(dt, {"throw": 1, "no_look": true})
		check_eq(field.order_label(), "NEXT  1B  ·  NO LOOK", "one attempt removes the timing cue")
		while not play.is_done() and play.legs.size() < 2 and play.time < 4.0:
			play.step(dt)
		check_eq(field.order_label(), "THROW  1B  ·  " + ("CLEAN" if clean else "EARLY"))
		field.free()


func test_tag_up_order_visible_until_cancelled() -> void:
	var play := _fly()
	var field := _field(play)
	var dt := tuning().sim_play_step
	play.secure(play.projection)
	field.set_play(play, null, play.ball_position(), 0, &"r3")
	play.step(dt, {}, {"advance": true, "base": 3})
	check_eq(field.order_label(), "TAG UP  ·  HOME")
	play.step(dt, {}, {"retreat": true})
	check_eq(field.order_label(), "TO  3B", "still has to retouch")
	field.free()


func test_live_replay_and_pitch_hud_transitions() -> void:
	var hud := MatchHud.new()
	hud._ready()
	hud.show_batting(true)
	hud.show_speed(95)
	hud.show_timing("EARLY", false)
	hud.set_clock(2)
	hud.set_live_field(true)
	var play := _fly()
	hud.update_live_field(play, null, play.ball_position(), 0, &"r3")
	hud.show_state(new_match(), MatchState.HOME)
	check(hud._bug.visible and hud._field.visible and hud._prompt.visible, "keep score and controls")
	check(not hud._pitcher_card["panel"].visible and not hud._batter_card["panel"].visible, "hide player stats")
	check(not hud._clock.visible and not hud._swing_box.visible, "clear setup panels")
	check(hud._speed_left == 0.0 and hud._timing_left == 0.0, "no pitch popups during play")
	hud.show_callout("OUT")
	hud.show_field_replay("DOUBLE PLAY  ·  OUT AT FIRST")
	hud.show_field_replay("OUT AT FIRST")
	check_near(hud._replay.get_rect().end.x, hud.size.x - 24.0, 0.01, "badge stays right aligned")
	hud.update_live_field(play, null, play.ball_position(), 0, &"")
	check(hud._replay.visible and not hud._field.visible and hud._callout_timer == 0.0, "replay replaces map and call")
	check_eq(hud._replay_label.text, "OUT AT FIRST")
	hud.set_live_field(false)
	check(not hud._replay.visible and hud._field.visible and hud._field.play == null, "back to base occupancy")
	check(hud._pitcher_card["panel"].visible and hud._batter_card["panel"].visible, "player stats restored")
	hud.set_live_field(true)
	hud.update_live_field(null, null, Vector3.ZERO, 0, &"")
	check(not hud._field.visible, "no stale runner positions on a home run")
	hud.free()
