extends TestCase

const Replay := preload("res://presentation/match/close_play_replay.gd")


func _play() -> LivePlay:
	var bases: Array[StringName] = [&"", &"", &""]
	var flight := BallTrajectory.simulate(34.0, -6.0, -12.0, tuning())
	var fielding := FieldingResolver.resolve(flight, FielderState.default_defense(tuning()), tuning())
	return LivePlay.new(bases, &"bat", 0, -6.0, flight, fielding, tuning())


func test_replays_only_contested_bags() -> void:
	var play := _play()
	var out := {"type": "out", "kind": PlayOutcome.OUT_FORCE, "runner": &"bat", "base": 1}
	check(not Replay.close_call(play, out), "routine force")
	play.runner(&"bat").s = LivePlay.BASE - 0.5
	check(Replay.close_call(play, out), "out by half a meter")
	out["kind"] = PlayOutcome.OUT_CATCH
	check(not Replay.close_call(play, out), "fly out")
	var safe := {"type": "safe", "base": 1}
	play.flight = {"base": 1, "arrival": play.time + 0.1}
	check(Replay.close_call(play, safe), "throw a tenth late")
	play.flight["wild"] = true
	check(not Replay.close_call(play, safe), "throw got away")
	play.flight = {"base": 2, "arrival": play.time + 0.1}
	check(not Replay.close_call(play, safe), "throw to another base")


func test_half_speed_replay_samples_without_replaying_events() -> void:
	var camera := Camera3D.new()
	var play := _play()
	var replay := Replay.new()
	play.runner(&"bat").s = LivePlay.BASE - 0.5
	for i in 13:
		if i == 8:
			play.events.append({"type": "out", "kind": PlayOutcome.OUT_FORCE, "base": 1, "runner": &"bat"})
		replay.record(i * 0.1, play, Vector3(i, 0, 0), i < 8)
	check(replay.begin(camera), "show close finish")
	check_eq(replay.label, "OUT AT 1ST")
	var first := replay.sample(0.0)
	var second := replay.sample(0.4)
	check_near(second["ball"].x - first["ball"].x, 2.0, 0.001, "interpolated at half speed")
	check(not replay.sample(1.0)["tracking"], "no trail on a held ball")
	check(replay.sample(1.21).is_empty(), "short clip")
	check_eq(play.time, 0.0, "live time unchanged")
	check_eq(play.events.size(), 1, "no new events")
	replay.clear()
	check(not replay.active and not replay.begin(camera), "cannot carry replay to another pitch")
	camera.free()


func test_throw_home_frames_the_plate_instead_of_the_middle_infield() -> void:
	var director := MatchDirector.new()
	director._play = _play()
	var play := director._play
	play.ball = LivePlay.Ball.FLIGHT
	play.flight = {"base": 4, "from": Vector3(-9, 0, -33), "to": Vector3.ZERO, "release": 1.0, "arrival": 2.0}
	play.time = 1.95
	var focus := director._field_focus(play.time)
	check(Vector2(focus.x, focus.z).length() < 2.0, "camera on home as the tag comes down")
	director.free()


func test_show_turn_replay_cuts_from_second_to_first_and_resets() -> void:
	var camera := Camera3D.new()
	var play := _play()
	var replay := Replay.new()
	play.runner(&"bat").s = LivePlay.BASE - 0.5
	for i in 26:
		play.time = i * 0.1
		if i == 4:
			play.flight = {"release": play.time + 0.35}
			play.events.append({"type": "no_look", "timing": "clean"})
		if i == 18:
			play.events.append({"type": "out", "kind": PlayOutcome.OUT_FORCE, "base": 1, "runner": &"bat"})
		replay.record(play.time, play, Vector3(i, 0, 0), false)
	check(replay.begin(camera), "replay available after a close no-look turn")
	var pivot := replay.sample(0.6)
	check(camera.position.distance_to(FieldLayout.base_position(2)) < 7.0, "turn at second")
	var finish := replay.sample(Replay.TURN_SECONDS + 0.5)
	check(camera.position.distance_to(FieldLayout.base_position(1)) < 9.0, "force at first")
	check(finish["t"] > pivot["t"], "cut goes forward in play time")
	check(replay.sample(2.0).is_empty(), "both shots under two seconds")
	replay.clear()
	check(not replay.begin(camera), "no residual camera cut")
	play.events.clear()
	for i in 25:
		if i == 18:
			play.events.append({"type": "out", "kind": PlayOutcome.OUT_FORCE, "base": 1, "runner": &"bat"})
		replay.record(i * 0.1, play, Vector3.ZERO, false)
	check(replay.begin(camera), "subsequent ordinary close play")
	check(camera.position.distance_to(FieldLayout.base_position(1)) < 9.0, "ordinary call opens at first")
	camera.free()


func test_wall_camera_follows_glove_side_and_resets() -> void:
	var replay := Replay.new()
	var actor := ActorView.new()
	actor.setup(Color.WHITE, "CF")
	replay.actors.append(actor)
	var camera := Camera3D.new()
	replay._wall_view = camera
	replay._wall = FieldingResult.new()
	replay._wall.fielder_index = 0
	replay._wall.catch_height = 4.5
	for angle in [-37.0, 0.0, 37.0]:
		var outward := FieldLayout.direction_for_spray(angle)
		var at := outward * 110.0
		replay._wall.secure_point = at
		for mirrored in [false, true]:
			actor.set_lefty(mirrored)
			replay._frame_wall(-Replay.LEAD)
			var start := camera.position
			replay._frame_wall(0.0)
			var peak := camera.transform
			check(camera.position.y > start.y and camera.position.length() < at.length(), "rises inside the fence")
			check(((camera.position - at).dot(outward.cross(Vector3.UP)) > 0.0) == mirrored, "camera follows glove")
			var glove := peak.inverse() * (at + outward * MatchView.WALL_REACH + Vector3.UP * 4.5)
			check(absf(glove.y) < -glove.z * tan(deg_to_rad(camera.fov * 0.5)) * 0.82, "glove below the score")
			replay._frame_wall(-0.05)
			replay._frame_wall(0.0)
			check(camera.transform.is_equal_approx(peak), "peak independent of sample rate")
	replay.clear()
	check(replay._wall_view == null and replay.wall_fielder() < 0, "no wall framing on the next play")
	camera.free()
	actor.free()


func test_safe_reaction_tracks_the_last_close_call_and_clears_between_plays() -> void:
	var play := _play()
	var replay := Replay.new()
	play.flight = {"base": 1, "arrival": play.time + 0.07}
	play.events.append({"type": "safe", "kind": "", "base": 1, "runner": &"bat"})
	replay.record(0.0, play, Vector3.ZERO, false)
	check_eq(replay.safe_runner, &"bat")
	play.runner(&"bat").s = LivePlay.BASE * 2 - 0.3
	play.events.append({"type": "out", "kind": PlayOutcome.OUT_TAG, "base": 2, "runner": &"bat"})
	replay.record(0.1, play, Vector3.ZERO, false)
	check_eq(replay.safe_runner, &"", "tag overrides the earlier safe call")
	replay.safe_runner = &"bat"
	replay.clear()
	check_eq(replay.safe_runner, &"", "no stale celebration")
