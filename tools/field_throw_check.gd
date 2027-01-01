extends SceneTree
## Scripted shortstop grounders with the real movement and base buttons.
## Run at --fixed-fps 30, 60 or 120 with -- --web-playtest --seed=3575.
## Add --out=build/throws to capture closeups in a graphical run.
## Use --side with a separate output directory to see the plant from above.
## The charge goes almost straight through to first. The second grounder
## requires a reversal and a throw behind the runner for a force at second.
const Phase := MatchDirector.Phase
const NAMES := ["charge", "pivot"]
const ACTIONS := [&"aim_left", &"aim_right", &"aim_down", &"throw_base_1", &"throw_base_2"]
var d: MatchDirector
var output := ""
var side := false
var rep := 0
var frame := 0
var elapsed := 0.0
var pressed := false
var moving := false
var released := false
var met := false
var incoming := Vector3.ZERO
var wrist_gap := INF
var failed := false


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	side = OS.get_cmdline_user_args().has("--side")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			output = arg.trim_prefix("--out=")
	if output != "" and DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output)) != OK:
		push_error("Cannot create " + output)
		quit(1)
		return
	root.add_child(load("res://app/main.tscn").instantiate())


func _setup() -> void:
	for action: StringName in ACTIONS:
		Input.action_release(action)
	pressed = false
	moving = false
	released = false
	met = false
	incoming = Vector3.ZERO
	wrist_gap = INF
	frame = 0
	d._reset_match(3575, false)
	d.user_team = MatchState.AWAY
	d.state.is_top = false
	if rep == 1:
		d.state.bases[0] = &"nhg_who"
	d.state.lineup_index[MatchState.HOME] = 3
	d.tuning.rookie_assist = false
	d._hud.show_card([])
	d._enter_pre_pitch()


func _grounder() -> void:
	var c := ContactResult.new()
	c.outcome = ContactResult.Outcome.IN_PLAY
	c.swing_type = SwingIntent.Type.CONTACT
	c.exit_velocity = 40.0
	c.launch_angle = -9.0
	c.spray_angle = -9.0 if rep == 0 else -23.0
	d._contact = c
	d.rng = MatchRng.new(42)
	d._hud.show_pitching(false)
	d._start_ball_in_play()


func _capture(actor: ActorView) -> void:
	var view := d._view
	var cam := view._camera
	var old := cam.global_transform
	var fov := cam.fov
	d._hud.hide()
	view._control_ring.hide()
	view._throw_target.hide()
	view._field_ball_cue.hide()
	for defender: ActorView in view._fielders:
		defender.set_tag_visible(false)
	for runner: ActorView in view._runners.values():
		runner.set_tag_visible(false)
	var center := actor.global_position + Vector3.UP * 1.05
	cam.global_position = center + Vector3(-1.3 if rep == 0 else 1.5, 0.60, 5.1)
	if side:
		cam.global_position = center + Vector3(-3.3, 3.8, 2.0)
	cam.look_at(center)
	cam.fov = 33.0
	cam.force_update_transform()
	RenderingServer.force_draw()
	var path := output.path_join("%s-%03d.png" % [NAMES[rep], frame])
	_check(root.get_texture().get_image().save_png(path) == OK, path)
	cam.global_transform = old
	cam.fov = fov


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error("%s %s" % [NAMES[rep], message])
		failed = true


func _process(delta: float) -> bool:
	elapsed += delta
	if failed or rep == NAMES.size() or elapsed > 18.0:
		if root.has_node("Main"):
			root.get_node("Main").queue_free()
			return false
		if output != "":
			RenderingServer.force_draw()
		OS.delay_msec(80)
		var ok := rep == NAMES.size() and not failed
		print("[field throw] ", "passed" if ok else "failed", " after ", rep, " plays")
		quit(0 if ok else 1)
		return false
	if d == null:
		d = root.get_node_or_null("Main/MatchDirector")
		if d != null:
			d.use_wall_clock = false
			_setup()
		return false
	if d.current_phase() == Phase.PRE_PITCH and d.phase_time() > 0.15:
		_grounder()
		return false
	if d.current_phase() != Phase.BALL_IN_PLAY:
		return false
	var play := d._play
	var live := d.live_fielding()
	var i := d.tuning.fielder_ids.find(&"ss")
	var actor: ActorView = d._view._fielders[i]
	var ball := d._view.field_ball_position()
	_check(ball.is_finite() and actor.global_position.is_finite(), "non-finite field position")
	if not moving and play.time > 0.14:
		moving = true
		Input.action_press(&"aim_right" if rep == 0 else &"aim_left", 0.86 if rep == 0 else 0.71)
		Input.action_press(&"aim_down", 0.51 if rep == 0 else 0.71)
	if not pressed and play.time > 0.70:
		pressed = true
		Input.action_press(&"throw_base_1" if rep == 0 else &"throw_base_2")
	elif pressed:
		Input.action_release(&"throw_base_1")
		Input.action_release(&"throw_base_2")
	if not live.is_secured():
		var step: Vector3 = actor.position - d._view._last_actor_pos.get(actor, actor.position)
		if step.length() > 0.001:
			incoming = step / delta
		_check(play.time < 1.3, "missed the grounder")
	elif not met:
		met = true
		for action: StringName in ACTIONS:
			Input.action_release(action)
		var f := live.result
		var target := FieldLayout.base_position(rep + 1) - f.secure_point
		var alignment := target.normalized().dot(incoming.normalized())
		print("[field throw] %s frame %d pickup %.3f by %s at %s incoming %s dot %.2f" % [
			NAMES[rep], frame, f.secure_time, f.fielder_id, f.secure_point, incoming, alignment])
		print("[field throw] glove to ball on first secured frame %.3f m" % actor.glove_position().distance_to(ball))
		_check(actor.glove_position().distance_to(ball) < 0.035, "ball missed the glove at pickup")
		_check(f.fielder_index == i and not f.caught_in_air and not f.is_dive, "wrong pickup")
		_check(incoming.length() > 2.0, "stationary pickup")
		_check(alignment > 0.85 if rep == 0 else alignment < -0.50, "wrong approach direction")
	if not play.legs.is_empty():
		var leg := play.legs[0]
		var release := float(leg["release"])
		if play.time < release:
			wrist_gap = actor.ball_position().distance_to(ball)
		elif not released:
			released = true
			print("[field throw] %s frame %d release %.3f to %d, arrival %.3f" % [
				NAMES[rep], frame, release, leg["base"], leg["arrival"]])
			print("[field throw] palm to ball on last held frame %.3f m" % wrist_gap)
			_check(wrist_gap < 0.015, "ball did not follow the throwing hand before release")
			_check(leg["base"] == rep + 1 and release > live.result.secure_time, "wrong throw")
			_check(actor._pose == ActorView.Pose.THROW, "throw missing at release")
		if play.time >= release + 0.43:
			_check(met and released, "missing transfer")
			rep += 1
			if rep < NAMES.size():
				_setup()
			return false
	if play.time >= 0.60:
		if output != "":
			_capture(actor)
		frame += 1
	return false
