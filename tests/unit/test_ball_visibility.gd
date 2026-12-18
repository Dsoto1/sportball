extends TestCase

const Cue := preload("res://presentation/match/field_ball_cue.gd")


func test_trail_follows_play_time_and_never_joins_separate_throws() -> void:
	var cue := Cue.new()
	cue.track(0.0, Vector3.ZERO, 0.1, 0)
	cue.track(0.05, Vector3.LEFT, 0.1, 0)
	cue.track(0.05, Vector3.LEFT, 0.1, 0)
	check_eq(cue._points.size(), 2, "frozen play clock leaves the streak alone")
	cue.track(0.1, Vector3.LEFT * 2.0, 0.1, 0)
	check_eq(cue._points.front(), Vector3.LEFT, "old tail falls away")
	cue.track(0.12, Vector3.RIGHT, 0.1, 1)
	check_eq(cue._points.size(), 1, "relay starts a new streak")
	cue.track(0.02, Vector3.BACK, 0.1, 1)
	check_eq(cue._points.size(), 1, "rewinding a replay drops the old throw")
	cue.clear()
	check(not cue.visible and cue._points.is_empty(), "no cue between plays")
	cue.free()


func test_cue_distinguishes_a_bobble_and_a_release_from_a_held_ball() -> void:
	var t := tuning().duplicate() as BaseballTuning
	t.bobble_chance = 1.0
	t.throw_error_chance = 0.0
	t.throw_error_per_meter = 0.0
	var traj := BallTrajectory.simulate(30.0, -6.0, -15.0, t)
	var f := FieldingResolver.resolve(traj, FielderState.default_defense(t), t)
	var play := LivePlay.new([&"", &"", &""], &"bat", 0, -6.0, traj, f, t)
	play.rng = MatchRng.new(1)
	play.human_defense = true
	check(Cue.tracks(play), "grounder")
	play.time = f.secure_time
	play.secure(f)
	check(play.is_bobbling() and Cue.tracks(play), "misplayed ball is still loose")
	play.time = play.busy_until
	check(not Cue.tracks(play), "picked up")
	play.step(t.sim_step, {"throw": 1})
	check(play.ball == LivePlay.Ball.FLIGHT and not Cue.tracks(play), "throw is still in the hand")
	play.time = play.flight["release"]
	check(Cue.tracks(play), "throw has left the hand")
