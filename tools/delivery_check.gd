extends SceneTree
## One uninterrupted delivery from the throwing side. Run with
## --fixed-fps 30 -s tools/delivery_check.gd -- --web-playtest --seed=3575
## Pass --out=build/delivery/side to change the PNG sequence directory.
const Phase := MatchDirector.Phase
var director: MatchDirector
var output := "build/delivery/side"
var stage := 0
var frames := 0
var sample := 0
var release := -1
var failed := false


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			output = arg.trim_prefix("--out=")
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output)) != OK:
		push_error("Cannot create " + output)
		quit(1)
		return
	root.add_child(load("res://app/main.tscn").instantiate())


func _tap(action: StringName) -> void:
	for down in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = down
		Input.parse_input_event(event)
	Input.flush_buffered_events()


func _capture() -> void:
	var view := director._view
	var pitcher: ActorView = view._fielders[director.tuning.fielder_ids.find(&"p")]
	var cam := view._camera
	var old := cam.global_transform
	var fov := cam.fov
	director._hud.hide()
	# Fixed frame through the stride so the mound and pivot stay readable.
	var target := pitcher.global_position + Vector3(0, 1.30, 0.72)
	var side := 1.0 if pitcher.glove_on_right() else -1.0
	cam.global_position = target + Vector3(side * 4.2, 0.32, 1.88)
	cam.look_at(target)
	cam.fov = 33.0
	cam.force_update_transform()
	RenderingServer.force_draw()
	var path := output.path_join("pitch-%03d.png" % sample)
	if root.get_texture().get_image().save_png(path) != OK:
		push_error("Cannot save " + path)
		failed = true
	cam.global_transform = old
	cam.fov = fov
	sample += 1


func _process(delta: float) -> bool:
	frames += 1
	if failed or stage == 4 or frames * delta > 10.0:
		if root.has_node("Main"):
			root.get_node("Main").queue_free()
			return false
		RenderingServer.force_draw()
		var ok := stage == 4 and release >= 0 and not failed
		print("[delivery] ", "passed" if ok else "failed", " at stage ", stage, ", ", sample, " frames")
		quit(0 if ok else 1)
		return false
	if director == null:
		director = root.get_node_or_null("Main/MatchDirector")
		if director != null:
			director.use_wall_clock = false
		return false
	var phase := director.current_phase()
	var t := director.phase_time()
	# Walking to the box pauses the pitch clock. Skip the walk-up so the
	# sequence starts with a brief set before the first tap.
	if stage > 0 and (phase != Phase.PRE_PITCH or t > 0.0):
		_capture()
	match stage:
		0:
			director.start_match(3575)
			director.user_team = MatchState.HOME
			director._hud.show_card([])
			director._enter_pre_pitch()
			stage = 1
		1:
			if phase == Phase.PRE_PITCH and t > 0.2:
				director.debug_set_cursor(Vector2(0.16, 0.98))
				_tap(&"pitch_primary")
				stage = 2
		2:
			var meter := director.meter_value() + delta * 0.5 / director.tuning.pitch_meter_sweep_time
			if phase == Phase.METER and meter >= director.tuning.pitch_meter_sweet_spot:
				_tap(&"swing_power")
				stage = 3
		3:
			if phase == Phase.PITCH_FLIGHT and release < 0:
				release = sample - 1
				print("[delivery] release at frame ", release)
			if phase in [Phase.CALL, Phase.BALL_IN_PLAY] and t >= 0.18:
				failed = not director._power_stop or director._pitch.meter_error != 0
				stage = 4
	return false
