extends SceneTree
## godot --headless --fixed-fps 60 -s res://tools/cage_check.gd -- --web-playtest --seed=3575
## With a display, omit --headless and add --shots for build/cage/test.

const Phase := MatchDirector.Phase
const OUTPUT := "res://build/cage/test/"
var d: MatchDirector
var stage := 0
var elapsed := 0.0
var failed := false
var before: MatchState
var snapshot: Dictionary
var delivery: Array
var earned := 0
var pitches := 0
var recap_time := 0.0


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	root.add_child(load("res://app/main.tscn").instantiate())


func _check(ok: bool, reason: String) -> void:
	if not ok:
		push_error("[cage] %s at stage %d" % [reason, stage])
		failed = true


func _tap(action: StringName) -> void:
	# Route the press through _input so SwingTiming sees the delivery stamp.
	for down in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = down
		Input.parse_input_event(event)
	Input.flush_buffered_events()


func _capture(label: String) -> void:
	if OS.get_cmdline_user_args().has("--shots"):
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
		RenderingServer.force_draw()
		RenderingServer.force_draw()
		_check(root.get_texture().get_image().save_png(OUTPUT + label + ".png") == OK, label)


func _delivery(pitch: PitchResult) -> Array:
	# Snapshot the values, even if the same object is reused for the repeat.
	return [pitch.family_id, pitch.speed, pitch.location, pitch.travel_time,
		pitch.release_point, pitch.break_amount, pitch.position_at(0.7 * pitch.travel_time)]


func _check_setup() -> void:
	_check(d.in_cage() and d._cage.panel and not d._cage.active, "Expected setup")
	_check(before == d.state and before.snapshot() == snapshot and before.pitch_count == 0
		and before.events.is_empty(), "Cage affected exhibition")


func _process(delta: float) -> bool:
	elapsed += delta
	if elapsed > 80.0:
		_check(false, "Timeout")
	if failed or stage == 14:
		if root.has_node("Main"):
			root.get_node("Main").queue_free()
			return false
		OS.delay_msec(80)
		print("[cage] ", "failed" if failed else "passed", " at stage ", stage)
		quit(1 if failed else 0)
		return false
	if d == null:
		d = root.get_node_or_null("Main/MatchDirector")
		if d != null:
			d.use_wall_clock = false
		return false
	if d.loading:
		return false
	var phase := d.current_phase()
	var t := d.phase_time()
	match stage:
		0:
			before = d.state
			snapshot = before.snapshot()
			d.open_cage()
		1:
			_check_setup()
			_capture("setup")
			_tap(&"aim_down")
		2:
			_tap(&"aim_left")  # Mix pitch families in free practice.
		3:
			_check(d._cage.family == d.content.pitches.size(), "Mix not selected")
			_tap(&"pitch_primary")
		4:
			if phase != Phase.PITCH_FLIGHT or t + delta * 0.5 < d.current_pitch().travel_time:
				return false
			delivery = _delivery(d.current_pitch())
			_tap(&"swing_contact")
		5:
			if phase != Phase.CALL:
				return false
			_check(d._contact.outcome == ContactResult.Outcome.IN_PLAY and d._cage.reps == 1, "Timed hit missing")
			earned = d._cage.score
			_check(earned > 0, "Hit earned no points")
			_capture("impact")
		6:
			if t < 0.45:
				return false
			_tap(&"show_play")
		7:
			if phase != Phase.PITCH_FLIGHT:
				return false
			_check(delivery == _delivery(d.current_pitch()), "Repeat changed pitch")
		8:
			if phase != Phase.CALL:
				return false
			_check(d._contact.outcome == ContactResult.Outcome.TAKE and d._cage.reps == 2, "Take missing")
			_check(d._cage.score == earned and d._cage.chain == 0, "Take changed score or kept streak")
			_tap(&"switch_fielder")
		9:
			_check_setup()
			_tap(&"aim_right")
		10:
			_check(d._cage.mode == 1, "Challenge selection failed")
			_tap(&"pitch_primary")
		11:
			# Count actual pitch releases rather than trusting the results card.
			if phase == Phase.PITCH_FLIGHT and t == 0.0:
				pitches += 1
			if not d._cage.complete():
				return false
			recap_time += delta
			if recap_time < 1.5:
				return false
			_check(pitches == 10 and d._cage.reps == 10 and d._cage.score == 0, "Invalid ten-take result")
			_capture("results")
			_tap(&"pitch_primary")
		12:
			if phase != Phase.PITCH_FLIGHT:
				return false
			_check(d._cage.reps == 0 and not d._cage.complete(), "Challenge did not reset")
			_tap(&"switch_fielder")
		13:
			_check_setup()
	stage += 1
	return false
