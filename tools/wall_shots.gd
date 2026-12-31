extends SceneTree
## Three wall plays through MatchDirector, with real input and Rookie routing.
##   godot --path . --fixed-fps 60 --resolution 1280x720 -s res://tools/wall_shots.gd -- /absolute/out [catch|miss|carom]
## Append --rematch to catch to answer the robbery across exhibitions.
## Default runs all three. Use --headless for checks without screenshots.

var _director: MatchDirector
var _dir := ""
var _cases := PackedStringArray(["catch", "miss", "carom"])
var _case := ""
var _live: LiveFielding
var _wall := 0.0
var _lead := 0.0
var _pressed := false
var _event_start := 0
var _shots := {}
var _elapsed := 0.0
var _closing := false
var _rematch := 0
var _park_id := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 1:
		if args[1] not in _cases:
			_fail("Expected catch, miss or carom")
			return
		_cases = PackedStringArray([args[1]])
	if DisplayServer.get_name() != "headless":
		if args.is_empty() or DirAccess.make_dir_recursive_absolute(args[0]) != OK:
			_fail("Supply a writable output directory")
			return
		_dir = args[0]
	RenderingServer.render_loop_enabled = false
	root.add_child(load("res://app/main.tscn").instantiate())


func _process(delta: float) -> bool:
	if _closing:
		# Give stopped audio a mix cycle after removing the match.
		OS.delay_msec(60)
		quit()
		return false
	_elapsed += delta
	if _elapsed > 30.0:
		_fail("Timed out waiting for wall play")
		return false
	if _director == null:
		_director = root.get_node_or_null("Main/MatchDirector")
		if _director != null:
			_director.use_wall_clock = false
			_setup()
		return false
	if _rematch > 0:
		_play_rematch()
		return false
	if _live == null:
		if _director.current_phase() == MatchDirector.Phase.PRE_PITCH and _director.phase_time() > 0.1:
			_contact()
		return false
	if _director.current_phase() != MatchDirector.Phase.BALL_IN_PLAY:
		if not _check_commit():
			_fail("Incorrect result for " + _case)
		elif _case == "catch" and OS.get_cmdline_user_args().has("--rematch"):
			_new_game(MatchState.HOME)
			_rematch = 1
		elif not _cases.is_empty():
			_setup()
		else:
			root.get_node("Main").queue_free()
			_closing = true
		return false
	if _pressed and Input.is_action_pressed(&"dive"):
		Input.action_release(&"dive")
		Input.action_release(&"show_play")
	if not _pressed:
		var remaining := _wall - _live.time
		if remaining < 0.85 and not Input.is_action_pressed(&"show_play"):
			Input.action_press(&"show_play")
		if remaining <= _lead + 0.5 * delta:
			if not _live.jump_in_range() or _live.jump_ready() != (_case == "catch"):
				_fail("Unexpected jump window for " + _case)
				return false
			Input.action_press(&"dive")
			_pressed = true
	_capture()
	return false


func _new_game(side: int) -> void:
	_elapsed = 0.0
	_director.start_match(3575)
	_director.state.is_top = false
	_director.state.lineup_index[MatchState.HOME] = 3
	_director.user_team = side
	_director._hud.show_card([])
	_director._enter_pre_pitch()


## Use the same hitter and defense with the human on the other side.
## Skip the dead-ball cut, then return to the mound against the hitter.
func _play_rematch() -> void:
	var d := _director
	var state := d.state
	Input.action_release(&"swing_contact")
	match _rematch:
		1:
			if d.phase_time() < 0.6:
				return
			_shot("rematch", 0.0)
			if not d._hud.arcade.visible or d._show.points != 0:
				_fail("Missing robbery card or Show carried across exhibitions")
				return
			d._contact = ContactResult.new()
			d._contact.outcome = ContactResult.Outcome.IN_PLAY
			d._contact.swing_type = SwingIntent.Type.POWER
			d._contact.exit_velocity = 53.0
			d._contact.launch_angle = 31.0
			d._contact.spray_angle = 0.0
			d._start_ball_in_play()
			_rematch = 2
		2:
			if d.phase_time() < 0.5:
				return
			if d._outcome == null or d._outcome.kind != PlayOutcome.KIND_HOME_RUN or d._show.points != d._show.gain + 10:
				_fail("Missing home run reversal")
				return
			_shot("payback", 0.0)
			Input.action_press(&"swing_contact")
			_rematch = 3
		3:
			if d.current_phase() == MatchDirector.Phase.BALL_IN_PLAY:
				return
			if state.score != [0, 1] or state.outs != 0:
				_fail("Rivalry changed the score")
				return
			_new_game(MatchState.AWAY)
			_rematch = 4
		4:
			if d.phase_time() < 0.6:
				return
			_shot("pitcher", 0.0)
			if not d._hud.arcade.visible or d._show.points != 0:
				_fail("Expected pitcher's rematch")
				return
			d._call_team = state.fielding_team()
			d._last_call = MatchState.PitchCall.SWINGING_STRIKE
			for i in 3:
				state.apply_pitch_call(MatchState.PitchCall.SWINGING_STRIKE)
			d._set_phase(MatchDirector.Phase.CALL)
			_rematch = 5
		5:
			if state.outs != 1 or d._show.points != 10 or d._hud.arcade.visible:
				_fail("K did not answer the HR exactly once")
				return
			state.score = [1, 0]
			state._finish_game(&"regulation")
			_park_id = d._view._stadium.get_instance_id()
			d._enter_game_over()
			_rematch = 6
		6:
			if d.phase_time() < 0.5:
				return
			_shot("series", 0.0)
			Input.action_press(&"show_play")
			_rematch = 7
		7:
			Input.action_release(&"show_play")
			if d.current_phase() != MatchDirector.Phase.PRE_PITCH or d._series != [1, 0] or d._show.points != 0 or d._view._stadium.get_instance_id() != _park_id:
				_fail("Quick rematch failed")
				return
			if state.score != [0, 0] or state.outs != 0 or d.user_team != MatchState.AWAY or d._hud._final.visible:
				_fail("Quick rematch started in the wrong state")
				return
			print("[rivals] robbery, rematch homer, answering strikeout and quick rematch passed")
			root.get_node("Main").queue_free()
			_closing = true


func _setup() -> void:
	_case = _cases[0]
	_cases.remove_at(0)
	_elapsed = 0.0
	_live = null
	_pressed = false
	_lead = FieldingResolver.JUMP_LEAD if _case == "catch" else 0.50
	var state := _director.state
	_event_start = state.events.size()
	state.is_top = false
	state.inning = 4
	state.outs = 1
	state.score = [3, 2]
	state.bases = [&"nhg_who", &"", &""]
	state.lineup_index[MatchState.HOME] = 3  # Roxy Vandermeer
	_director.user_team = MatchState.AWAY
	_director.tuning.rookie_assist = true
	_director._hud.show_card([])
	_director._enter_pre_pitch()


func _contact() -> void:
	# Same drive to straightaway center at Halo Dome. A tenth of a meter
	# per second separates clearing the wall from striking it on the fly.
	var c := ContactResult.new()
	c.outcome = ContactResult.Outcome.IN_PLAY
	c.swing_type = SwingIntent.Type.POWER
	c.exit_velocity = 44.00 if _case == "carom" else 44.10
	c.launch_angle = 45.0
	c.spray_angle = 0.0
	_director._contact = c
	_director.rng = MatchRng.new(42)
	_director._hud.show_pitching(false)
	_director._start_ball_in_play()
	_live = _director.live_fielding()
	if _live == null or not _live.jump_available() or _live.projection.fielder_id != &"cf":
		_fail("Expected a playable wall jump in center")
		return
	_wall = _live.projection.secure_time
	var clears := _live.trajectory.result == BallTrajectory.Result.HOME_RUN
	if clears != (_case != "carom") or _wall >= _live.trajectory.first_bounce_time:
		_fail("Unexpected trajectory for " + _case)


func _capture() -> void:
	if _case == "catch":
		_shot("approach", 2.0)
		_shot("cue", _wall - 0.58)
		_shot("window", _wall - 0.34)
	_shot("jump", _wall - (0.14 if _case == "catch" else 0.21))
	_shot("peak", _wall)
	_shot("landing", _wall + 0.34)
	if _case == "miss":
		_shot("homer", _wall + 1.0)
	elif _case == "carom":
		_shot("pickup", _wall + 0.18)
	elif _director._replay_start >= 0.0:
		_shot("replay", _director._replay_start + 0.87)
		_shot("replay_peak", _director._replay_start + 0.92)
		_shot("replay_land", _director._replay_start + 1.05)


func _check_commit() -> bool:
	var state := _director.state
	var events := state.events.slice(_event_start)
	var contacts := events.filter(func(e: DomainEvent) -> bool: return e.type == DomainEvent.BALL_CONTACTED)
	var outs := events.filter(func(e: DomainEvent) -> bool: return e.type == DomainEvent.OUT_RECORDED)
	if contacts.size() != 1 or state.lineup_index[MatchState.HOME] != 4:
		return false
	var kind: StringName = contacts[0].data["kind"]
	var lead := _wall - _live.jump_started
	print("[wall] %s jump %.3f s before fence, %s, score %s, bases %s, outs %d" % [
		_case, lead, kind, state.score, state.bases, state.outs])
	if absf(lead - _lead) > 1.0 / 60.0 or _live.jump_index != _live.projection.fielder_index:
		return false
	if _case == "catch":
		var defense: Dictionary = state.defense[MatchState.AWAY]
		var rival := _director._rivals.matchup(&"nhg_vandermeer", state.pitcher(MatchState.AWAY), defense)
		if rival.get("opponent") != defense[&"cf"]:
			return false
		return _shots.has("catch_replay_peak") and _live.is_secured() and _live.result.is_wall_jump \
			and _live.result.caught_in_air and is_equal_approx(_live.result.secure_time, _wall) \
			and outs.size() == 1 and outs[0].data["kind"] == PlayOutcome.OUT_CATCH \
			and kind == PlayOutcome.KIND_FLY_OUT and state.outs == 2 \
			and state.score == [3, 2] and state.bases == [&"nhg_who", &"", &""]
	if _case == "miss":
		return _live.wall_missed and not _live.is_secured() and kind == PlayOutcome.KIND_HOME_RUN \
			and state.outs == 1 and state.score == [3, 4] and state.bases == [&"", &"", &""]
	# The ball off the wall is a live hit. Who tries for third on the
	# double, and the relay gets him there.
	return _live.is_secured() and not _live.result.caught_in_air and _live.result.secure_time > _wall \
		and outs.size() == 1 and outs[0].data["kind"] == PlayOutcome.OUT_TAG \
		and outs[0].data["runner"] == &"nhg_who" and outs[0].data["base"] == FieldLayout.THIRD \
		and kind == PlayOutcome.KIND_DOUBLE and state.outs == 2 \
		and state.score == [3, 2] and state.bases == [&"", &"nhg_vandermeer", &""]


func _shot(name: String, at: float) -> void:
	var tag := _case + "_" + name
	if _shots.has(tag) or _director.phase_time() < at:
		return
	_shots[tag] = true
	print("[wall] %s at %.3f s" % [tag, _director.phase_time()])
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
