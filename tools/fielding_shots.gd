extends SceneTree
## Two scripted plays through MatchDirector, including Rookie assist,
## queued throws and close-play replays. Headless checks the plays without PNGs.
##   godot --path . --fixed-fps 60 --resolution 1280x720 -s res://tools/fielding_shots.gd -- /absolute/out [double|home]
## With no play specified, captures both. Only the requested frames are drawn.

var _director: MatchDirector
var _dir := ""
var _home := false
var _both := true
var _held := &""
var _thrown := 0
var _shots := {}
var _elapsed := 0.0
var _finishing := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 1:
		_both = false
		_home = args[1] == "home"
		if not _home and args[1] != "double":
			_fail("Expected double or home")
			return
	if DisplayServer.get_name() != "headless":
		if args.is_empty() or DirAccess.make_dir_recursive_absolute(args[0]) != OK:
			_fail("Supply a writable output directory")
			return
		_dir = args[0]
	RenderingServer.render_loop_enabled = false
	root.add_child(load("res://app/main.tscn").instantiate())


func _process(delta: float) -> bool:
	if _held != &"":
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
			return false
		# Both plays should leave two outs. Neither replay can eat an out
		# or apply the same result twice.
		var state := _director.state
		if state.outs != 2 or state.lineup_index[MatchState.HOME] != 4 or state.score != [3, 2]:
			_fail("Bad result after replay")
			return false
		print("[fielding] committed once after ", "skip" if _home else "full replay")
		if _both and not _home:
			_home = true
			_setup()
			return false
		root.get_node("Main").queue_free()
		quit()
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
		_press(&"throw_base_1")
		_thrown += 1

	if _home:
		_shot("home_throw", 2.40)
		_shot("home_close", 2.88)
		_shot("home_tag", 2.94)
	else:
		_shot("double_approach", 0.55)
		_shot("double_queued", 0.91)
		_shot("double_feed", 1.90)
		_shot("double_turn", 2.35)
		_shot("double_close", 3.51)
		_shot("double_out", 3.59)
	if _director._outcome == null:
		return false
	var start := _director._replay_start
	if start < 0.0:
		if _director.phase_time() > play.time + 0.8:
			_fail("Expected a close-play replay")
		return false
	var prefix := "home" if _home else "double"
	_shot(prefix + "_replay", start + 0.80)
	_shot(prefix + "_replay_call", start + 0.96)
	if _director.phase_time() - start < 1.0:
		return false
	var outs := _director._outcome.outs
	print("[fielding] ", live.result.fielder_id, " fielded at ", live.result.secure_time, ", outs ", outs)
	var ok: bool = outs.size() == 2 and outs[0]["base"] == 2 and outs[1]["base"] == 1
	if _home:
		ok = outs.size() == 1 and outs[0]["base"] == 4 and outs[0]["kind"] == PlayOutcome.OUT_TAG
	if live.result.fielder_id != &"ss" or not ok:
		_fail("Expected a tag at home" if _home else "Expected a 6-4-3 double play")
		return false
	_finishing = true
	if _home:
		_press(&"swing_contact")
	return false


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
	# 64). Fix just the contact so pitch or AI tuning won't move the shots.
	var c := ContactResult.new()
	c.outcome = ContactResult.Outcome.IN_PLAY
	c.swing_type = SwingIntent.Type.CONTACT
	c.exit_velocity = 42.357809 if _home else 37.537375
	c.launch_angle = -4.388516 if _home else -17.246520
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
