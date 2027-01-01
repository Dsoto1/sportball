extends TestCase
## Presentation cues for live plays.


func _fielded(point: Vector3, time: float, in_air: bool = false) -> FieldingResult:
	var f := FieldingResult.new()
	f.fielder_index = 0
	f.fielder_id = &"test"
	f.secure_point = point
	f.secure_time = time
	f.ready_time = time
	f.caught_in_air = in_air
	return f


func _rundown_play() -> LivePlay:
	var traj := BallTrajectory.simulate(30.0, -6.0, -15.0, tuning())
	var bases: Array[StringName] = [&"", &"r2", &""]
	var play := LivePlay.new(bases, &"bat", 0, -6.0, traj, _fielded(Vector3(-9, 0, -34), 1.0), tuning(), true)
	while play.time < 0.3:
		play.step(tuning().sim_play_step)
	play._set_target(play.runner(&"r2"), 3, 0.0)
	return play


func test_rundown_gets_turns_jukes_and_a_finish() -> void:
	var play := _rundown_play()
	var anim := PlayAnimator.new()
	var saw := {"turn": false, "juke": false, "rundown": false, "chase": false, "tag": false, "down": false}
	while not play.is_done():
		play.step(tuning().sim_play_step)
		anim.update(play)
		var cue := anim.runner_cue(play, play.runner(&"r2"))
		saw["turn"] = saw["turn"] or cue["pose"] == ActorView.Pose.TURN
		saw["juke"] = saw["juke"] or cue["juke"]
		saw["rundown"] = saw["rundown"] or anim.rundown_active()
		saw["chase"] = saw["chase"] or anim.holder_pose == ActorView.Pose.CHASE
		saw["tag"] = saw["tag"] or anim.holder_pose == ActorView.Pose.TAG
		saw["down"] = saw["down"] or (cue["pose"] == ActorView.Pose.DOWN and cue["visible"])
	check(saw["turn"], "runner plants and turns")
	check(saw["rundown"], "rundown is recognised")
	check(saw["chase"] or saw["juke"], "someone chases or the runner jukes")
	if play.runner(&"r2").state == LivePlay.State.OUT:
		check(saw["down"], "tagged runner goes down before leaving")


func test_out_runner_disappears_after_going_down() -> void:
	var play := _rundown_play()
	var anim := PlayAnimator.new()
	play.run_ai(tuning().sim_play_step)
	anim.update(play)
	var out: LivePlay.Runner = null
	for r in play.runners:
		if r.state == LivePlay.State.OUT:
			out = r
	if out == null:
		return  # nobody was put out on this play
	var later := play.time
	play.time = out.out_time + 0.1
	check(anim.runner_cue(play, out)["visible"], "still visible right after the out")
	play.time = out.out_time + PlayAnimator.DOWN_TIME + 0.1
	check(not anim.runner_cue(play, out)["visible"], "gone once the fall has played")
	play.time = later


func test_throw_sets_a_short_throw_cue() -> void:
	var traj := BallTrajectory.simulate(30.0, -6.0, -15.0, tuning())
	var bases: Array[StringName] = ["", "", ""]
	var play := LivePlay.new(bases, &"bat", 0, -6.0, traj, _fielded(Vector3(-9, 0, -34), 1.0), tuning(), true)
	var anim := PlayAnimator.new()
	var seen_throw := false
	while not play.is_done():
		play.step(tuning().sim_play_step)
		anim.update(play)
		if anim.thrower_cover == -1:
			seen_throw = true
			check(anim.thrower_progress >= 0.0 and anim.thrower_progress <= 1.0, "progress in range")
	check(seen_throw, "the shortstop's throw is animated on him")
	check_eq(anim.thrower_cover, -2, "throw cue clears afterwards")


func test_cutoff_man_pivots_and_throws_in_one_motion() -> void:
	var traj := BallTrajectory.simulate(40.0, 35.0, 0.0, tuning())
	var bases: Array[StringName] = [&"", &"", &"r3"]
	var play := LivePlay.new(bases, &"bat", 0, 35.0, traj, _fielded(Vector3(0, 0, -95), 4.0, true), tuning(), true)
	play.human_defense = true
	var anim := PlayAnimator.new()
	while play.ball != LivePlay.Ball.HELD and play.time < 8.0:
		play.step(tuning().sim_play_step)
		anim.update(play)
	play.step(tuning().sim_play_step, {"throw": 4})
	anim.update(play)
	check(not anim.thrower_relay, "the outfielder's own throw is a plain throw")
	var relayed := false
	var last := -1.0
	while not play.is_done() and play.time < 15.0:
		play.step(tuning().sim_play_step)
		anim.update(play)
		if anim.thrower_cover == LivePlay.CUTOFF:
			relayed = true
			check(anim.thrower_relay, "the cutoff man relays it")
			check(anim.thrower_progress >= last - 0.001, "the relay only moves forward")
			last = anim.thrower_progress
	check(relayed, "the cutoff man threw it on")
	check(last > 0.9, "into the follow-through")
	check_near(PlayAnimator.relay_progress(-1.0, 0.3), 0.0, 0.001, "glove up before the catch")
	check_near(PlayAnimator.relay_progress(0.0, 0.3), BaseballMoves.RELAY_RELEASE, 0.001, "out of the hand on the release")


func test_double_play_shows_the_requested_pivot_on_its_release_clock() -> void:
	var poses := {"": ActorView.Pose.RELAY, "early": ActorView.Pose.FUMBLE_RELAY, "clean": ActorView.Pose.NO_LOOK_RELAY}
	for timing: String in poses:
		var traj := BallTrajectory.simulate(30.0, -6.0, -15.0, tuning())
		var fielded := _fielded(Vector3(-16, 0, -28), 0.8)
		var play := LivePlay.new([&"r1", &"", &""], &"bat", 0, -6.0, traj, fielded, tuning(), true)
		play.human_defense = true
		var anim := PlayAnimator.new()
		var dt := tuning().sim_play_step
		play.step(dt, {"throw": 2})
		while not play.is_done() and (play.ball != LivePlay.Ball.FLIGHT or play.time < play.flight["release"]):
			play.step(dt)
			anim.update(play)
		check_eq(anim.thrower_pose, ActorView.Pose.THROW, "plain feed to second")
		while timing == "clean" and play.no_look_available() and not play.no_look_ready():
			play.step(dt)
			anim.update(play)
		play.step(dt, {"throw": 1, "no_look": timing != ""})
		anim.update(play)
		while not play.is_done() and play.legs.size() < 2:
			play.step(dt)
			anim.update(play)
		check_eq(anim.thrower_cover, 2, "the cover at second makes the turn")
		check_eq(anim.thrower_pose, poses[timing], "pivot for '%s'" % timing)
		check(anim.thrower_progress < BaseballMoves.RELAY_RELEASE, "transfer before release")
		play.step(play.flight["release"] - play.time)
		anim.update(play)
		check_near(anim.thrower_progress, BaseballMoves.RELAY_RELEASE, 0.001, "release matches the throw")


func test_runner_slides_into_a_close_play() -> void:
	var traj := BallTrajectory.simulate(30.0, -6.0, -15.0, tuning())
	var bases: Array[StringName] = [&"r1", &"", &""]
	# Shortstop gets to it late in the hole: a bang-bang force at second.
	var play := LivePlay.new(bases, &"bat", 0, -6.0, traj, _fielded(Vector3(-14, 0, -40), 2.20), tuning(), true)
	var anim := PlayAnimator.new()
	var slid := false
	while not play.is_done():
		play.step(tuning().sim_play_step)
		anim.update(play)
		var r := play.runner(&"r1")
		if r.state == LivePlay.State.RUNNING and anim.runner_cue(play, r)["pose"] == ActorView.Pose.SLIDE:
			slid = true
	check(slid, "runner from first slides into second on a close play")


func test_force_stretches_to_the_throw_and_gathers_after_contact() -> void:
	var traj := BallTrajectory.simulate(30.0, -6.0, -15.0, tuning())
	var start := Vector3(-9, 0, -34)
	var play := LivePlay.new([&"", &"", &""], &"bat", 2, -6.0, traj, _fielded(start, 1.0), tuning(), true)
	var anim := PlayAnimator.new()
	var reached := false
	while not play.is_done():
		play.step(tuning().sim_play_step)
		anim.update(play)
		if play.ball == LivePlay.Ball.FLIGHT and anim.stretch_cover == 1:
			reached = true
			check_eq(anim.stretch_target, start, "extends toward the shortstop")
			check(anim.stretch_progress < BaseballMoves.STRETCH_CATCH, "still reaching before contact")
		check(anim.runner_cue(play, play.runner(&"bat"))["pose"] != ActorView.Pose.SLIDE, "batter runs through first")
	check(reached, "first baseman stretches for a force")
	check_near(anim.stretch_progress, BaseballMoves.STRETCH_CATCH, 0.04, "fully extended on the catch")
	anim.update(play, play.time + 0.15)
	check(anim.stretch_progress > BaseballMoves.STRETCH_CATCH, "gathers even when the inning has ended")
	anim.update(play, play.time + PlayAnimator.STRETCH_GATHER + 0.1)
	check_eq(anim.stretch_cover, -1, "back to ready")


func test_batter_sprints_past_first_whether_safe_or_out() -> void:
	for margin: float in [-0.08, 0.08]:
		var traj := BallTrajectory.simulate(30.0, -6.0, -15.0, tuning())
		var f := _fielded(Vector3(-9, 0, -34), 1.0)
		var play := LivePlay.new([&"", &"", &""], &"bat", 2, -6.0, traj, f, tuning(), true)
		var anim := PlayAnimator.new()
		var r := play.runner(&"bat")
		var dt := tuning().sim_play_step
		while play.ball != LivePlay.Ball.FLIGHT and not play.is_done():
			play.step(dt)
		r.s = LivePlay.BASE - r.speed * (play.flight["arrival"] - play.time + margin)
		while r.state == LivePlay.State.RUNNING and not play.is_done():
			play.step(dt)
			anim.update(play)
		check_eq(r.state, LivePlay.State.OUT if margin > 0.0 else LivePlay.State.ON_BASE, "close first-base call")
		var at_call := anim.runner_cue(play, r)
		check_eq(at_call["pose"], ActorView.Pose.RUN, "stride continues through the call")
		var called_at := play.time
		while not play.is_done() and play.time < called_at + 0.2:
			play.step(dt)
			anim.update(play)
		anim.update(play, called_at + 0.2)
		var after := anim.runner_cue(play, r)
		var pos := play.runner_position(r) + (after["offset"] as Vector3)
		check(pos.length() > LivePlay.BASE, "runs through first")
		check(after["speed"] > 0.0 and after["speed"] < r.speed, "eases up beyond the bag")
		while not play.is_done():
			play.step(dt)
		anim.update(play, called_at + 0.7)
		var reaction := anim.runner_cue(play, r)
		check_eq(reaction["pose"], ActorView.Pose.DOWN if margin > 0 else ActorView.Pose.BEAT_IT, "react after braking")


func test_steal_synchronises_a_slide_and_swipe_on_both_sides_of_the_call() -> void:
	for margin: float in [-0.08, 0.08]:
		var play := LivePlay.steal_play([&"r1", &"", &""], {1: 3.0}, 2, tuning())
		play.human_defense = true
		var anim := PlayAnimator.new()
		var dt := tuning().sim_play_step
		play.step(dt, {"throw": 2})
		while play.ball != LivePlay.Ball.FLIGHT and not play.is_done():
			play.step(dt)
		var r := play.runner(&"r1")
		# Put the foot just ahead of, then just behind, the catch.
		r.s = 2.0 * LivePlay.BASE - r.speed * (play.flight["arrival"] - play.time + margin)
		var lowering := false
		var direction := FieldLayout.base_position(1).direction_to(FieldLayout.base_position(2))
		while play.ball == LivePlay.Ball.FLIGHT:
			play.step(dt)
			anim.update(play)
			check_eq(anim.stretch_cover, -1, "a steal requires a tag")
			if anim.holder_pose == ActorView.Pose.TAG and anim.holder_progress > 0.0 and anim.holder_progress < BaseballMoves.TAG_TOUCH:
				lowering = true
		check(lowering, "glove drops toward the incoming runner")
		check_near(anim.holder_progress, BaseballMoves.TAG_TOUCH, 0.04, "swipe meets the throw")
		check_eq(r.state, LivePlay.State.OUT if margin > 0.0 else LivePlay.State.ON_BASE, "call from the sim")
		var cue := anim.runner_cue(play, r)
		check(cue["visible"] and cue["pose"] == ActorView.Pose.SLIDE, "slide continues through the call")
		check((cue["direction"] as Vector3).dot(direction) > 0.99, "stays feet first after stopping")
		check(cue["progress"] >= BaseballMoves.SLIDE_TOUCH, "cleat extended")
		while not play.is_done():
			play.step(dt)
			anim.update(play)
		anim.update(play, play.time + PlayAnimator.DOWN_TIME + 0.1)
		check(anim.holder_pose != ActorView.Pose.TAG, "swipe finishes after the call")
		cue = anim.runner_cue(play, r)
		if margin < 0.0:
			check(cue["visible"] and cue["pose"] == ActorView.Pose.IDLE, "safe runner stands")
		else:
			check(not cue["visible"], "out runner leaves")


func test_fielders_take_a_first_step_then_run_flat_out() -> void:
	var speed := 6.2
	check_eq(MatchView._run_distance(0.0, speed), 0.0, "not before his first step")
	var early := MatchView._run_distance(MatchView.FIRST_STEP * 0.5, speed)
	check(early < speed * MatchView.FIRST_STEP * 0.5, "slower than flat out at first (%.2f m)" % early)
	var a := MatchView._run_distance(2.0, speed)
	var b := MatchView._run_distance(3.0, speed)
	check_near(b - a, speed, 0.001, "flat out after the first step")


func test_catch_pose_matches_how_the_ball_is_taken() -> void:
	var f := FieldingResult.new()
	f.fielder_index = 5
	f.secure_time = 2.0
	f.ready_time = 2.8
	f.secure_point = Vector3(0, 0.0, -30)
	f.catch_height = 0.2
	var t := 1.0
	check_eq(PlayAnimator.catch_pose(t, f), -1, "still running to it")
	t = 1.9
	check_eq(PlayAnimator.catch_pose(t, f), ActorView.Pose.SCOOP, "scoops a grounder")
	f.catch_height = 1.2
	f.caught_in_air = true
	check_eq(PlayAnimator.catch_pose(t, f), ActorView.Pose.CATCH, "gloves a routine one at the chest")
	f.catch_height = 2.2
	check_eq(PlayAnimator.catch_pose(t, f), ActorView.Pose.CATCH_HIGH, "reaches up for a high one")
	f.is_dive = true
	t = 2.6
	check_eq(PlayAnimator.catch_pose(t, f), ActorView.Pose.DIVE, "stays down until he is up")
	t = 3.0
	check_eq(PlayAnimator.catch_pose(t, f), -1, "back up after the dive")


func test_wall_jump_peaks_on_a_good_tap_and_lands_on_the_track() -> void:
	var f := _fielded(Vector3(0, 0, -120), 5.0, true)
	f.is_wall_jump = true
	f.catch_height = 4.4
	f.ready_time += FieldingResolver.JUMP_LAND
	var at := f.secure_time
	check_eq(PlayAnimator.catch_pose(at, f), -1, "no automatic standing catch at the wall")
	check_eq(PlayAnimator.jump_progress(at, -INF, at, false), -1.0, "human must tap to jump")
	for offset: float in [-0.1, 0.0, 0.1]:
		var tap := at - FieldingResolver.JUMP_LEAD + offset
		check_near(PlayAnimator.jump_progress(tap, tap, at, true), 0.0, 0.001, "plant on the tap")
		var peak := PlayAnimator.jump_progress(at, tap, at, true)
		check_near(peak, BaseballMoves.WALL_CATCH, 0.001, "glove up at the wall")
		check_near(PlayAnimator.jump_lift(peak), 1.0, 0.001, "full height")
		var land := PlayAnimator.jump_progress(f.ready_time, tap, at, true)
		check_near(land, 1.0, 0.001, "ready to throw after landing")
		check_eq(PlayAnimator.jump_lift(land), 0.0, "feet back on the ground")
		if offset != 0.0:
			var miss := PlayAnimator.jump_progress(at, tap, at, false)
			check(PlayAnimator.jump_lift(miss) < 1.0, "mistimed attempt doesn't magically align")


func test_wall_catch_finishes_landing_before_the_return_throw() -> void:
	var traj := BallTrajectory.simulate(40.0, 35.0, 0.0, tuning())
	var f := _fielded(Vector3(0, 0, -110), 4.0, true)
	f.is_wall_jump = true
	f.ready_time += FieldingResolver.JUMP_LAND
	var play := LivePlay.new([&"", &"", &"r3"], &"bat", 0, 35.0, traj, f, tuning(), true)
	play.human_defense = true
	var anim := PlayAnimator.new()
	var dt := tuning().sim_play_step
	play.step(dt, {"throw": 4})
	while play.legs.is_empty() and not play.is_done():
		play.step(dt)
		anim.update(play)
	check(play.time >= f.ready_time, "the leap lands before the throw begins")
	check_eq(anim.thrower_pose, ActorView.Pose.WALL_RETURN, "starts with the ball at the chest")
	check_near(anim.thrower_progress, 0.0, 0.001, "begins at the gather")
	play.step(play.flight["release"] - play.time)
	anim.update(play)
	check_near(anim.thrower_progress, BaseballMoves.RELAY_RELEASE, 0.001, "arm releases with the ball")


func test_wall_camera_keeps_the_reach_and_the_marker_in_frame() -> void:
	for angle: float in [-43.0, 0.0, 43.0]:
		var dir := FieldLayout.direction_for_spray(angle)
		var turf := dir * 112.0
		for t: float in [3.35, MatchView.WALL_SHOT_LEAD, 0.7, 0.3, 0.0]:
			var feet := turf - dir * 6.0 * t
			var high := turf + dir * (FieldingResolver.WALL_INSET - 14.0 * t) + Vector3.UP * (5.2 + 18.0 * t - 2.6 * t * t)
			var camera := MatchView.wall_camera(turf, feet, high)
			check(camera.origin.length() < turf.length(), "camera on the field side of the fence")
			for point: Vector3 in [feet, turf, high]:
				var p := camera.inverse() * point
				var half := -p.z * tan(deg_to_rad(MatchView.WALL_FOV * 0.5))
				check(p.z < 0.0 and absf(p.x) < half * 1.25, "in front of the camera and clear of the edges")
				check(p.y >= -half * 0.59 and p.y < half * 0.71, "room for the cue and ball")


func test_long_throws_get_a_crow_hop_toward_the_target() -> void:
	var traj := BallTrajectory.simulate(30.0, -6.0, -15.0, tuning())
	var bases: Array[StringName] = ["", "", ""]
	var play := LivePlay.new(bases, &"bat", 0, -6.0, traj, _fielded(Vector3(-9, 0, -34), 1.0), tuning(), true)
	play.ball = LivePlay.Ball.FLIGHT
	play.flight = {"from": Vector3(-30, 0, -70), "to": Vector3(0, 0, 0), "release": 2.0}
	play.time = 1.0
	check_eq(MatchView._crow_hop(play), Vector3.ZERO, "set, not hopping yet")
	play.time = 2.0
	var hop := MatchView._crow_hop(play)
	check_near(hop.length(), MatchView.CROW_HOP, 0.001, "hopped by the release")
	check(hop.normalized().dot(Vector3(30, 0, 70).normalized()) > 0.99, "toward the target")
	play.flight = {"from": Vector3(-9, 0, -20), "to": Vector3(-19, 0, -19), "release": 2.0}
	check_eq(MatchView._crow_hop(play), Vector3.ZERO, "no hop on a short throw")


func test_ai_fielder_reaches_the_ball_and_a_diver_lunges_the_last_of_it() -> void:
	var view := MatchView.new()
	view.tuning = tuning()
	var start := Vector3(0, 0, -40)
	var f := _fielded(Vector3(12, 0, -40), 1.8)
	var since := f.secure_time - tuning().fielder_reaction
	check(view._chase_position(start, f, since, 6.2).distance_to(f.secure_point) < 0.01, "at the ball when he gloves it")
	f.is_dive = true
	var before := view._chase_position(start, f, since - MatchView.DIVE_LUNGE_TIME - 0.02, 6.2)
	check(before.distance_to(f.secure_point) > tuning().dive_reach - 0.05, "still a dive away before he leaves his feet")
	check(view._chase_position(start, f, since, 6.2).distance_to(f.secure_point) < 0.01, "lunged onto it")
	view.free()


func test_runner_turns_through_every_intermediate_bag() -> void:
	for bag in [1, 2, 3]:
		var at: float = bag * LivePlay.BASE
		var base := FieldLayout.base_position(bag)
		var incoming := FieldLayout.base_position(bag - 1).direction_to(base)
		var outgoing := base.direction_to(FieldLayout.base_position(bag + 1))
		check(PlayAnimator.base_path(at, 0, 4).distance_to(base) < 0.001, "touch the bag on time")
		var before := PlayAnimator.base_path(at - 3.0, 0, 4)
		var after := PlayAnimator.base_path(at + 3.0, 0, 4)
		check((before - base).dot(outgoing) < -0.5, "flare outside before the turn")
		check((after - base).dot(incoming) > 0.5, "carry momentum past the bag")
		var facing := PlayAnimator.running_direction(at, 0, 4)
		check(facing.dot((incoming + outgoing).normalized()) > 0.999, "bisect the corner")
		check(PlayAnimator.running_direction(at - 0.02, 0, 4).dot(PlayAnimator.running_direction(at + 0.02, 0, 4)) > 0.999, "no snap at the bag")


func test_runner_faces_current_leg_and_stops_straight() -> void:
	var first := FieldLayout.base_position(1)
	var toward := first.normalized()
	check(PlayAnimator.running_direction(6.0, 0, 3).dot(toward) > 0.999, "a triple starts toward first")
	check(PlayAnimator.running_direction(6.0, 0, 0).dot(-toward) > 0.999, "turn back on a retreat")
	check(PlayAnimator.base_path(LivePlay.BASE - 2.0, 0, 1).distance_to(first - toward * 2.0) < 0.001, "direct line into a final bag")


func test_fielder_keeps_stepping_until_stopped() -> void:
	check_eq(PlayAnimator.stride_pose(0.0, false), ActorView.Pose.IDLE)
	check_eq(PlayAnimator.stride_pose(0.6, false), ActorView.Pose.RUN, "short adjustment steps")
	check_eq(PlayAnimator.stride_pose(3.0, true), ActorView.Pose.CHASE, "holder catching up")
	check_eq(PlayAnimator.stride_pose(0.0, true), ActorView.Pose.IDLE)


func test_quick_throw_starts_at_gather_and_meets_release() -> void:
	for bonus: float in [LivePlay.QUICK_TRANSFER_BONUS, LivePlay.PERFECT_TRANSFER_BONUS]:
		var arm := tuning().throw_release_time - bonus
		check_near(PlayAnimator.throw_progress(-arm, arm), 0.0, 0.001, "windup starts at gather")
		check_near(PlayAnimator.throw_progress(0.0, arm), BaseballMoves.THROW_RELEASE, 0.001, "ball leaves with hand")


func test_dive_extension_and_recovery_use_contact_time() -> void:
	for lead in [0.0, 0.08, 0.28]:
		check_near(PlayAnimator.dive_clock(lead, 0, lead, lead + 0.4, false), 0.32, 0.001, "extension when caught")
		check_near(PlayAnimator.dive_clock(lead + 0.3, 0, lead, lead + 0.3, true), 0.95, 0.001, "knee plant")
		check_near(PlayAnimator.dive_clock(lead + 0.4, 0, lead, lead + 0.4, false), 1.2, 0.001, "standing")
	check_near(PlayAnimator.glove_clock(ActorView.Pose.SCOOP, 0), 0.25, 0.001, "scoop at ball")


func test_reactions_use_the_final_verdict_and_do_not_change_it() -> void:
	var result := PlayOutcome.new()
	result.kind = PlayOutcome.KIND_SINGLE
	result.advances.append({"runner_id": &"bat", "safe": true})
	var f := _fielded(Vector3.ZERO, 0.7)
	check_eq(PlayAnimator.response(result, f, &""), "", "routine single")
	check_eq(PlayAnimator.response(result, f, &"bat"), "SafeCall")
	check_eq(PlayAnimator.response(result, f, &"other"), "", "wrong runner")
	result.advances[0].safe = false
	check_eq(PlayAnimator.response(result, f, &"bat"), "", "out on the next effort")
	result.errors.append({"type": "bobble"})
	check_eq(PlayAnimator.response(result, f, &""), "GloveSlap")
	check_eq(result.errors.size(), 1, "no second error")
	check_eq(result.kind, PlayOutcome.KIND_SINGLE)


func test_highlights_require_a_secured_catch_or_an_extra_base_hit() -> void:
	var result := PlayOutcome.new()
	var f := _fielded(Vector3.ZERO, 1.5)
	f.is_dive = true
	check_eq(PlayAnimator.response(result, f, &""), "", "dive without a catch")
	f.caught_in_air = true
	check_eq(PlayAnimator.response(result, f, &""), "BackUp")
	f.is_dive = false
	check_eq(PlayAnimator.response(result, f, &""), "", "routine catch")
	f.is_wall_jump = true
	check_eq(PlayAnimator.response(result, f, &""), "BackUp")
	for hit in [PlayOutcome.KIND_DOUBLE, PlayOutcome.KIND_TRIPLE]:
		result.kind = hit
		check_eq(PlayAnimator.response(result, null, &""), "LongBall")
	result.kind = PlayOutcome.KIND_HOME_RUN
	check_eq(PlayAnimator.response(result, null, &""), "", "trot owns the home run shot")
