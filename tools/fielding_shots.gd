extends SceneTree
## Scripted plays through MatchDirector, including Rookie assist,
## queued throws and close-play replays. Headless checks the plays without PNGs.
##   godot --path . --fixed-fps 60 --resolution 1280x720 -s res://tools/fielding_shots.gd -- /absolute/out [double|home|clean|early] [--encore]
## Defaults to double and home. Clean and early try a no-look turn on the
## same grounder as double. Only the requested frames are drawn.

var _director: MatchDirector
var _dir := ""
var _home := false
var _both := true
var _no_look := ""
var _held := &""
var _thrown := 0
var _shots := {}
var _elapsed := 0.0
var _finishing := false
var _closing := false
var _encore := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 1:
		_both = false
		_home = args[1] == "home"
		if args[1] in ["clean", "early"]:
			_no_look = args[1]
			_encore = _no_look == "clean" and args.has("--encore")
		elif not _home and args[1] != "double":
			_fail("Expected double, home, clean or early")
			return
	if DisplayServer.get_name() != "headless":
		if args.is_empty() or DirAccess.make_dir_recursive_absolute(args[0]) != OK:
			_fail("Supply a writable output directory")
			return
		_dir = args[0]
	RenderingServer.render_loop_enabled = false
	root.add_child(load("res://app/main.tscn").instantiate())


func _process(delta: float) -> bool:
	if _closing:
		# Fixed-fps runs can outpace the audio thread. Give stopped audio
		# a mix cycle after removing the match before shutting down.
		OS.delay_msec(60)
		quit()
		return false
	if _held != &"":
		if _held == &"throw_base_1" and _no_look != "":
			Input.action_release(&"show_play")
		Input.action_release(_held)
		_held = &""
	_elapsed += delta
	if _elapsed > 30.0:
		_fail("Timed out waiting for the fielding play")
		return false
	if _director == null:
		_director = root.get_node_or_null("Main/MatchDirector")
		if _director != null:
			_director.use_wall_clock = false
			_setup()
		return false
	if _finishing:
		if _director.current_phase() == MatchDirector.Phase.BALL_IN_PLAY:
			if _encore and _director._feature_at >= 0.0:
				if _director._view._teammate == null or _director._shared_turns != 1:
					_fail("Missing double play duo")
					return false
				if not _director._view._teammate._cap.visible or _director._view._featured._helmet.visible:
					_fail("Wrong headwear on fielders")
					return false
				_shot("duo", _director._feature_at + _director.FEATURE_TIME * 0.49)
				var tap := _director._feature_at + _director.FEATURE_TIME * 0.50
				if _director.phase_time() >= tap and _director._show.encore.is_empty():
					_press(&"show_play")
				_shot("encore", tap + 0.10)
			return false
		if _encore and (_director._show.encore != "ENCORE" or _director._view._teammate != null):
			_fail("Missing encore on a clean turn")
			return false
		# The early relay costs the out at first. A replay must still
		# advance the order exactly once, including when skipped.
		var state := _director.state
		var expected_outs := 1 if _no_look == "early" else 2
		if state.outs != expected_outs or state.lineup_index[MatchState.HOME] != 4 or state.score != [3, 2]:
			_fail("Bad result after replay")
			return false
		if _no_look == "early" and state.runner_on(1) != &"nhg_vandermeer":
			_fail("Expected Vandermeer safe at first")
			return false
		if _no_look != "" and _director._show.points != (35 + _director._show.charisma_bonus + (15 if _encore else 0) if _no_look == "clean" else 0):
			_fail("Incorrect Show award after replay")
			return false
		if _home:
			var defense: Dictionary = state.defense[MatchState.AWAY]
			var rival := _director._rivals.matchup(&"nhg_who", state.pitcher(MatchState.AWAY), defense)
			if rival.get("opponent") != defense[&"c"]:
				_fail("Missing plate rivalry")
				return false
		print("[fielding] committed once after ", "skip" if _home else "full replay")
		if _both and not _home:
			_home = true
			_setup()
			return false
		root.get_node("Main").queue_free()
		_closing = true
		return false
	if _director.current_phase() == MatchDirector.Phase.PRE_PITCH:
		if _director.phase_time() > 0.1:
			_contact()
		return false
	if _director.current_phase() != MatchDirector.Phase.BALL_IN_PLAY:
		return false
	var play := _director._play
	var live := _director.live_fielding()
	# Keep the stick neutral. Queue the throw before the scoop, then the
	# relay while the first throw is still in flight.
	if _thrown == 0 and play.time >= 0.65:
		_press(&"throw_base_4" if _home else &"throw_base_2")
		_thrown += 1
	elif not _home and _thrown == 1 and play.ball == LivePlay.Ball.FLIGHT:
		_relay(play, delta)

	if _no_look != "":
		_no_look_shots(play)
	elif _home:
		_shot("home_throw", 2.40)
		_shot("home_close", 2.88)
		_shot("home_tag", 2.94)
	else:
		_shot("double_approach", 0.55)
		_shot("double_queued", 0.91)
		_shot("double_feed", 2.35)
		_shot("double_turn", 2.65)
		_shot("double_close", 3.51)
		_shot("double_out", 3.59)
	if _director._outcome == null:
		return false
	var start := _director._replay_start
	if start < 0.0:
		if _director.phase_time() > play.time + 0.8:
			_fail("Expected a close-play replay")
		return false
	var prefix := _no_look if _no_look != "" else ("home" if _home else "double")
	if _no_look != "":
		_shot(prefix + "_replay", start + (0.65 if _no_look == "clean" else 0.36))
		_shot(prefix + "_replay_call", start + 1.64)
	else:
		_shot(prefix + "_replay", start + 0.80)
		_shot(prefix + "_replay_call", start + 0.96)
	if _director.phase_time() - start < (1.7 if _no_look != "" else 1.0):
		return false
	var outs := _director._outcome.outs
	print("[fielding] ", live.result.fielder_id, " fielded at ", live.result.secure_time, ", outs ", outs)
	var ok: bool = outs.size() == 2 and outs[0]["base"] == 2 and outs[1]["base"] == 1
	if _home:
		ok = outs.size() == 1 and outs[0]["base"] == 4 and outs[0]["kind"] == PlayOutcome.OUT_TAG
	elif _no_look == "early":
		ok = outs.size() == 1 and outs[0]["base"] == 2
	if live.result.fielder_id != &"ss" or not ok:
		_fail("Unexpected result for %s" % prefix)
		return false
	if _no_look != "" and not _check_relay(play):
		_fail("Expected a %s no-look relay" % _no_look)
		return false
	_finishing = true
	if _home:
		_press(&"swing_contact")
	return false


func _relay(play: LivePlay, delta: float) -> void:
	if _no_look != "":
		if play.time < play.flight["release"]:
			return
		if not Input.is_action_pressed(&"show_play"):
			Input.action_press(&"show_play")
		var remaining: float = play.flight["arrival"] - play.time
		# Tap on the frame nearest the intended lead.
		var lead := 0.08 if _no_look == "clean" else 0.32
		if remaining > lead + 0.5 * delta:
			return
		print("[fielding] %s tap %.3f s before catch" % [_no_look, remaining])
	_press(&"throw_base_1")
	_thrown += 1


func _no_look_shots(play: LivePlay) -> void:
	if play.legs.is_empty():
		return
	var catch_at: float = play.legs[0]["arrival"]
	_shot(_no_look + "_cue", catch_at - 0.28)
	_shot(_no_look + "_window", catch_at - 0.14)
	if play.legs.size() >= 2:
		var turn := play.legs[1]
		_shot(_no_look + "_pivot", lerpf(catch_at, turn["release"], 0.55))
		_shot(_no_look + "_close", turn["arrival"] - (0.12 if _no_look == "early" else 0.03))


func _check_relay(play: LivePlay) -> bool:
	if play.legs.size() != 2:
		return false
	var turn := play.legs[1]
	# A queued relay begins on the first simulation tick after the force.
	var dt := play.tuning.sim_step
	var normal: float = play.outs[0]["time"] + dt + play.tuning.relay_release_time
	var expected := normal + (-play.tuning.no_look_bonus if _no_look == "clean" else play.tuning.no_look_penalty)
	var flight := ThrowModel.flight_time(turn["from"], turn["to"], play.tuning, play._team_arm())
	print("[fielding] %s release %.3f s, arrival %.3f s, change %+.3f s" % [
		turn.get("no_look", ""), turn["release"], turn["arrival"], turn["release"] - normal])
	return turn.get("no_look", "") == _no_look and turn["base"] == 1 \
		and absf(turn["release"] - expected) <= dt and absf(turn["arrival"] - expected - flight) <= dt


func _setup() -> void:
	_finishing = false
	_thrown = 0
	var state := _director.state
	state.is_top = false
	state.inning = 6
	state.outs = 1 if _home else 0
	state.score = [3, 2]
	state.bases = [&"", &"", &""]
	state.bases[2 if _home else 0] = &"nhg_who"
	state.lineup_index[MatchState.HOME] = 3  # Roxy Vandermeer
	_director.user_team = MatchState.AWAY
	_director.tuning.rookie_assist = true
	_director._hud.show_card([])
	_director._enter_pre_pitch()


func _contact() -> void:
	# Grounders off Otis Hollerith's sinker to Vandermeer (seeds 25 and
	# 64). Use a slower chopper for the race at first with the faster arms.
	var c := ContactResult.new()
	c.outcome = ContactResult.Outcome.IN_PLAY
	c.swing_type = SwingIntent.Type.CONTACT
	c.exit_velocity = 42.357809 if _home else 20.0
	c.launch_angle = -4.388516 if _home else -23.0
	c.spray_angle = -8.233000 if _home else -19.487094
	_director._contact = c
	_director.rng = MatchRng.new(42)
	_director._hud.show_pitching(false)
	_director._start_ball_in_play()
	if _home:
		# The third-base coach sends Who on contact.
		_director._runner_requests.append({"base": 3, "advance": true})


func _press(action: StringName) -> void:
	Input.action_press(action)
	_held = action


func _shot(tag: String, at: float) -> void:
	if _shots.has(tag) or _director.phase_time() < at:
		return
	_shots[tag] = true
	print("[fielding] %s at %.3f s" % [tag, _director.phase_time()])
	if _dir.is_empty():
		return
	RenderingServer.force_draw(false, 0.0167)
	RenderingServer.force_draw(false, 0.0167)
	var path := _dir.path_join(tag + ".png")
	if root.get_texture().get_image().save_png(path) != OK:
		_fail("Could not save " + path)


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
