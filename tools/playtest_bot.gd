extends SceneTree
## Drives the real interactive scene with simulated semantic input so the
## whole director loop (pitch -> swing -> ball in play -> throw -> reset)
## is exercised end to end. Optionally saves screenshots.
##   godot --path . -s res://tools/playtest_bot.gd -- [seconds] [screenshot_dir] [home]
## Pass `home` to control the home team (field first). With `windup` (and a
## screenshot dir) it shoots the user's first pitch: the pitcher's set,
## then every few frames through the meter and his windup. `fx` also
## shoots each call (the speed popup, the timing readout). `contact`
## watches the first CONTACT_SWINGS balls the bat meets from the side at a
## tenth of the speed, a frame every few ms from the bat's way in to the
## ball leaving it (contact_<n>_<frame>.png; pass `home` so the AI bats).
## `broadcast` (with `home`) records the first BROADCAST_PLAYS swings the
## bat meets at game speed from the game's own cameras, from the swing
## through the fielding play, every 2nd frame (bc_<n>_<frame>.png; join
## with ffmpeg at 30 fps).
## Headless works for logic; screenshots need a rendering display.

const FRAME := 1.0 / 60.0

var _director: MatchDirector
var _closing := false
var _rng := RandomNumberGenerator.new()
var _pressed: Array[StringName] = []
var _sim_seconds := 120.0
var _shot_dir := ""
var _shots_taken := 0
var _windup_frames := 0
var _call_shot_at := 0
var _meter_shot_frames := 0
var _elapsed := 0.0
var _swing_offset := 0.0
var _planned_pitch: PitchResult
var _last_phase := -1
var _plays := 0
var _control_home := false
var _events_down: Array[StringName] = []
## One of each: a pitching change, a pinch hitter, a pitch-clock violation.
var _did_pitching_change := false
var _did_pinch_hit := false
var _did_clock := false
var _waiting_clock := false
var _bunt_shot := 0
var _swing_shots := 0
## With `contact`: swings watched so far, the one being watched (its start
## on the view's clock), and the side camera.
const CONTACT_SWINGS := 3
var _contacts := 0
var _watching := -1.0
var _watch_frame := 0
var _side_cam: Camera3D
## With `broadcast`: plays recorded so far, frames into the current one.
const BROADCAST_PLAYS := 3
const BROADCAST_TAIL := 1.0
var _bc_plays := 0
var _bc_frame := -1
var _bc_tail := 0.0
var _bc_tick := 0
var _bc_buffer: Array[Image] = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_sim_seconds = float(args[0])
	if args.size() > 1:
		_shot_dir = args[1]
		DirAccess.make_dir_recursive_absolute(_shot_dir)
	_control_home = args.size() > 2 and args[2] == "home"
	_rng.seed = 42
	var main: Node = load("res://app/main.tscn").instantiate()
	root.add_child(main)


func _process(delta: float) -> bool:
	if _closing:
		# Like the scripted fielding checks, give the mixer a cycle to
		# release any clips still playing when the time limit expired.
		OS.delay_msec(60)
		return true
	if _director == null:
		_director = root.get_node_or_null("Main/MatchDirector")
		if _director != null:
			# --fixed-fps runs faster than real time: judge swings on frame time.
			_director.use_wall_clock = false
			if _control_home:
				_director.user_team = MatchState.HOME
		return false
	for action in _pressed:
		Input.action_release(action)
	_pressed.clear()
	for action in _events_down:
		_send(action, false)
	_events_down.clear()
	_elapsed += delta
	if OS.get_cmdline_user_args().has("contact") and _watch_contact():
		return true
	if OS.get_cmdline_user_args().has("broadcast") and _record_broadcast(delta):
		return true
	_drive()
	if _director.state.game_over or _elapsed >= _sim_seconds:
		print("[bot] stopped after %.1fs sim, plays=%d, score=%s, inning=%d, game_over=%s" % [
			_elapsed, _plays, _director.state.score, _director.state.inning, _director.state.game_over])
		root.get_node("Main").queue_free()
		_closing = true
	return false


func _drive() -> void:
	if _bunt_shot > 0:
		_bunt_shot -= 1
		if _bunt_shot == 0:
			_screenshot("bunt")
	if _meter_shot_frames > 0:
		_meter_shot_frames -= 1
		if _meter_shot_frames == 0:
			_screenshot("meter_flash")
	var phase := _director.current_phase()
	var entered := phase != _last_phase
	if entered and OS.get_cmdline_user_args().has("fx") and phase == MatchDirector.Phase.CALL:
		# Just after the ball reaches the mitt (the speed popup) or the bat.
		_call_shot_at = Time.get_ticks_msec() + 120
	if _call_shot_at > 0 and Time.get_ticks_msec() >= _call_shot_at:
		_call_shot_at = 0
		_screenshot("call")
	_last_phase = phase
	var batting := _director.user_is_batting()
	if _waiting_clock and phase != MatchDirector.Phase.PRE_PITCH:
		_waiting_clock = false
		_did_clock = true
	match phase:
		MatchDirector.Phase.PREGAME:
			if entered:
				_press(&"aim_right")  # try the next venue
			if _director.phase_time() > 0.3 and _shots_taken == 0:
				_screenshot("pregame")
			if _director.phase_time() > 0.5:
				_press(&"swing_power" if _control_home else &"swing_contact")
		MatchDirector.Phase.PRE_PITCH:
			var inning := _director.state.inning
			if _director.sub_menu_open():
				_press(&"swing_contact" if batting else &"pitch_primary")
				return
			if not batting and not _did_clock and inning >= 2:
				_waiting_clock = true
				return  # let the pitch clock run out once
			if _director.phase_time() > 0.15 and _director.phase_time() < 0.25 and inning >= 3:
				if not batting and not _did_pitching_change:
					_did_pitching_change = true
					_press(&"open_subs")
					return
				if batting and not _did_pinch_hit:
					_did_pinch_hit = true
					_press(&"open_subs")
					return
			if batting and entered and (_director.state.runner_on(1) != &"" or _director.state.runner_on(2) != &"") and _rng.randf() < 0.3:
				_press(&"runner_advance")  # steal on this pitch
			if not batting and entered and _director.state.runner_on(1) != &"" and _rng.randf() < 0.3:
				_press(&"slide_step")  # toggle the quick delivery
			if not batting and entered and _director.state.can_pickoff() and _rng.randf() < 0.15:
				_press(&"pickoff")  # throw over first
				return
			if not batting and OS.get_cmdline_user_args().has("windup") and _director.state.pitch_count == 0 and _shots_taken == 0 and _director.phase_time() > 0.2:
				_screenshot("set")
			if not batting and _director.phase_time() > 0.3:
				_director.debug_set_cursor(Vector2(_rng.randf_range(-0.3, 0.3), _rng.randf_range(0.5, 1.1)))
				_press(&"pitch_primary")
		MatchDirector.Phase.METER:
			if OS.get_cmdline_user_args().has("windup") and _director.state.pitch_count == 0:
				_windup_frames += 1
				if _windup_frames % 6 == 1:
					_screenshot("windup")
			if absf(_director.meter_value() - _director.tuning.pitch_meter_sweet_spot) < 0.03 + _rng.randf() * 0.05:
				if OS.get_cmdline_user_args().has("fx") and _director.state.pitch_count == 0:
					_screenshot("meter_press")
					_meter_shot_frames = 2
				_press(&"pitch_primary")
		MatchDirector.Phase.PITCH_FLIGHT:
			var pitch := _director.current_pitch()
			if entered:
				_planned_pitch = pitch
				_swing_offset = _rng.randfn(0.0, 0.05)
				if _shots_taken < 3 or OS.get_cmdline_user_args().has("windup"):
					_screenshot("pitch")
			if batting and pitch != null:
				if _rng.randf() < 0.5:
					_press(&"aim_up" if _rng.randf() < 0.5 else &"aim_down", _rng.randf())
				# The event is seen next frame, so press one frame ahead.
				if _director.phase_time() + FRAME >= pitch.travel_time + _swing_offset and PitchResolver.in_zone(pitch.location, _director.tuning):
					var roll := _rng.randf()
					var bunt_chance := 0.4 if _director.state.runner_on(1) != &"" else 0.08
					var swing := &"swing_bunt" if roll < bunt_chance else (&"swing_power" if roll < bunt_chance + 0.25 else &"swing_contact")
					_send(swing, true)
					if swing == &"swing_bunt":
						_bunt_shot = 3
					elif _swing_shots < 2:
						_swing_shots += 1
						_bunt_shot = 7  # mid-swing
					_events_down.append(swing)
		MatchDirector.Phase.BALL_IN_PLAY:
			if entered:
				_plays += 1
			var bip := _director.ball_in_play()
			if bip != null and bip.is_steal() and _director.phase_time() > 0.9 and _director.phase_time() < 0.95:
				_screenshot("steal")
			var live := _director.live_fielding()
			if live != null and not live.is_secured():
				_steer(live)
			if batting and _director.phase_time() > 0.3 and _rng.randf() < 0.01:
				if _rng.randf() < 0.5:
					_press(StringName("throw_base_%d" % _rng.randi_range(1, 4)))  # single runner
				_press(&"runner_advance" if _rng.randf() < 0.6 else &"runner_retreat")
			if not batting and _director.phase_time() > 0.5 and _rng.randf() < 0.02:
				if _rng.randf() < 0.5:
					_press(StringName("throw_base_%d" % _rng.randi_range(1, 4)))
				else:
					# Directional throw: hold toward a base (or nothing) and press throw.
					var dirs: Array[StringName] = [&"aim_right", &"aim_up", &"aim_left", &"aim_down"]
					if _rng.randf() < 0.8:
						_press(dirs[_rng.randi_range(0, 3)])
					_press(&"throw_ball")
			var shot_chance := 0.08 if (live != null and not live.is_secured()) else 0.01
			if _director.phase_time() > 0.8 and _shots_taken < 12 and _rng.randf() < shot_chance:
				_screenshot("field" if live != null else "play")


## Runs the controlled fielder at the landing spot (or the ball once down),
## with some sloppiness, and dives when the ball is just out of reach.
func _steer(live: LiveFielding) -> void:
	var traj := live.trajectory
	var goal := traj.landing_point if traj.is_airborne_at(live.time) else traj.position_at(live.time + 0.8)
	var me := live.positions[live.controlled]
	var d := Vector2(goal.x - me.x, -(goal.z - me.z))
	if d.length() < 0.3:
		return
	d = (d.normalized() + Vector2(_rng.randfn(0, 0.25), _rng.randfn(0, 0.25))).normalized()
	_press(&"aim_right" if d.x > 0 else &"aim_left", absf(d.x))
	_press(&"aim_up" if d.y > 0 else &"aim_down", absf(d.y))
	var ball := traj.position_at(live.time)
	var gap := Vector2(ball.x - me.x, ball.z - me.z).length()
	if traj.is_airborne_at(live.time) and ball.y < 2.0 and gap > live.fielders[live.controlled].reach and gap < 2.0 and _rng.randf() < 0.3:
		_press(&"dive")


## Watches bat meet ball from the side, slowed; true once done.
func _watch_contact() -> bool:
	var view: MatchView = _director._view
	var c: ContactResult = _director._contact
	var met := c != null and (c.outcome == ContactResult.Outcome.IN_PLAY or c.outcome == ContactResult.Outcome.FOUL)
	if _watching < 0.0 and met and view._bat_swing_start >= 0.0 and _director.current_phase() == MatchDirector.Phase.PITCH_FLIGHT:
		_watching = view._bat_swing_start
		_watch_frame = 0
		_contacts += 1
		if _side_cam == null:
			_side_cam = Camera3D.new()
			_side_cam.fov = 38.0
			view.add_child(_side_cam)
	# Only the watched swings are drawn (the rest of the match runs undrawn,
	# much faster).
	RenderingServer.render_loop_enabled = _watching >= 0.0
	if _watching < 0.0:
		return false
	Engine.time_scale = 0.1
	var spot := view._contact_spot(_director._pitch.location)
	var batter_side := 1.0 if view._bats_left else -1.0
	# From the pitcher's side, a little toward the batter: at contact the bat
	# runs across the plate, so it's seen full length (from the other box it
	# points straight at the camera and reads as hanging down).
	_side_cam.position = spot + Vector3(0.9 * batter_side, 0.4, -3.0)
	_side_cam.look_at(spot + Vector3(0.45 * batter_side, 0.1, 0.0))
	_side_cam.make_current()
	var t := view._view_clock - _watching
	var at := view._swing_to_contact
	# Every 3rd frame through contact, then sparser through the follow-through
	# and the bat toss.
	var every := 3 if t < at + 0.09 else 12
	if t > at - 0.045 and _watch_frame % every == 0 and _shot_dir != "":
		root.get_texture().get_image().save_png(_shot_dir.path_join("contact_%d_%04d.png" % [_contacts, _watch_frame]))
		var bat := view._bat_pivot.global_transform.basis * Vector3.FORWARD
		print("CONTACT %d_%04d  %+.0f ms  bat %.0f deg from level, dir %s" % [_contacts, _watch_frame, (t - at) * 1000.0, rad_to_deg(asin(bat.y)), bat.snapped(Vector3.ONE * 0.01)])
	_watch_frame += 1
	if t > at + 0.4:
		_watching = -1.0
		Engine.time_scale = 1.0
		view._camera.make_current()
		return _contacts >= CONTACT_SWINGS
	return false


## Draws each pitch from the moment it is thrown (the rest of the match
## runs undrawn, much faster), keeping its frames only if the bat puts the
## ball in play, then records through the play's end; true once
## BROADCAST_PLAYS are done.
func _record_broadcast(delta: float) -> bool:
	var c: ContactResult = _director._contact
	var phase := _director.current_phase()
	var live := phase == MatchDirector.Phase.PITCH_FLIGHT or phase == MatchDirector.Phase.CALL \
		or phase == MatchDirector.Phase.BALL_IN_PLAY
	if _bc_frame < 0:
		# Not recording yet: draw the pitch, buffer it.
		# From the pitch leaving the hand (each drawn frame is slow here, so
		# not the windup) to the call.
		var drawn := phase == MatchDirector.Phase.PITCH_FLIGHT or (phase == MatchDirector.Phase.CALL and c != null and c.outcome == ContactResult.Outcome.IN_PLAY)
		RenderingServer.render_loop_enabled = drawn
		if not drawn:
			_bc_buffer.clear()
			return false
		_bc_tick += 1
		if _bc_tick % 2 == 0:
			_bc_buffer.append(root.get_texture().get_image())
			if _bc_buffer.size() > 60:
				_bc_buffer.pop_front()
		if c != null and c.outcome == ContactResult.Outcome.IN_PLAY and phase != MatchDirector.Phase.CALL:
			_bc_plays += 1
			_bc_frame = 0
			_bc_tail = BROADCAST_TAIL
			for image in _bc_buffer:
				image.save_png(_shot_dir.path_join("bc_%d_%04d.png" % [_bc_plays, _bc_frame / 2]))
				_bc_frame += 2
			_bc_buffer.clear()
		elif c != null and c.outcome != ContactResult.Outcome.IN_PLAY and phase == MatchDirector.Phase.CALL:
			_bc_buffer.clear()
		return false
	if not live:
		_bc_tail -= delta
	if _bc_frame % 2 == 0:
		root.get_texture().get_image().save_png(_shot_dir.path_join("bc_%d_%04d.png" % [_bc_plays, _bc_frame / 2]))
	_bc_frame += 1
	if _bc_tail <= 0.0 or _bc_frame > 60 * 20:
		print("[bot] broadcast play %d: %d frames" % [_bc_plays, _bc_frame / 2])
		_bc_frame = -1
		_bc_buffer.clear()
		return _bc_plays >= BROADCAST_PLAYS
	return false


## Swings go through the event path (_input), like a real key press.
func _send(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)


func _press(action: StringName, strength: float = 1.0) -> void:
	Input.action_press(action, strength)
	_pressed.append(action)


func _screenshot(tag: String) -> void:
	if _shot_dir == "" or _shots_taken >= 12 or DisplayServer.get_name() == "headless":
		return
	var image := root.get_texture().get_image()
	var path := _shot_dir.path_join("%02d_%s.png" % [_shots_taken, tag])
	image.save_png(path)
	_shots_taken += 1
	print("[bot] screenshot ", path)
