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
