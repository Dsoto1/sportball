extends SceneTree
## Run with --fixed-fps 30 -s res://tools/reaction_check.gd -- --web-playtest.
## Add --shots or --film to render the real match rigs and broadcast cameras.
const SHOTS := ["error", "safe", "catch", "homer"]
const FRAMES := 30
var director: MatchDirector
var frame := -1
var start := {}
var output := "res://build/reactions/"
var failed := false


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.add_child(load("res://app/main.tscn").instantiate())


func _require(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		push_error(message)


func _stage(i: int) -> void:
	var d := director
	var v := d._view
	var f := FieldingResult.new()
	f.fielder_index = d.tuning.fielder_ids.find(&"cf")
	var outcome := PlayOutcome.new()
	var id := d.state.current_batter()
	match i:
		0:
			f.fielder_index = d.tuning.fielder_ids.find(&"ss")
			outcome.errors.append({"type": "bobble"})
		1:
			var runner: ActorView = v._runners[id]
			runner.position = FieldLayout.base_position(2)
			v._replay.safe_runner = id
			outcome.advances.append({"runner_id": id, "safe": true})
		2:
			f.is_wall_jump = true
			f.caught_in_air = true
			v._fielders[f.fielder_index].position = Vector3(0.0, 0.0, -113.0)
		3:
			d._contact = ContactResult.new()
			d._contact.outcome = ContactResult.Outcome.IN_PLAY
			d._contact.swing_type = SwingIntent.Type.POWER
			d._contact.exit_velocity = 53.0
			d._contact.launch_angle = 31.0
			d._contact.spray_angle = 0.0
			d._start_ball_in_play()
			_require(v._flight_hr, "Expected a home run")
			return
	start.clear()
	for actor: ActorView in v._fielders + v._runners.values():
		start[actor] = actor.transform
	var bases: Array[StringName] = [&"", &"", &""]
	var trajectory := BallTrajectory.simulate(30.0, -6.0, -15.0, d.tuning)
	d._bip = BallInPlay.new()
	d._bip.fielding = f
	d._play = LivePlay.new(bases, id, 0, -6.0, trajectory, f, d.tuning, true)
	d._outcome = outcome
	d._play_done_at = 1.0
	d._phase_time = 3.0 if i == 1 else 1.0
	_require(d._try_response(i == 1), "Missing response")
	_require(d._response_at == d._phase_time, "Wrong response timing")
	_require(v._support.size() == (2 if i == 2 else 0), "Wrong teammates")


func _process(_delta: float) -> bool:
	if director == null and frame < 0:
		director = root.get_node_or_null("Main/MatchDirector")
		if director != null:
			director.use_wall_clock = false
		return false
	if frame == -1:
		director.set_process(false)
		director.start_match(3575)
		director._hud.show_card([])
		director._enter_pre_pitch()
		director._hud.hide()
		frame = 0
		return false
	if frame >= SHOTS.size() * FRAMES or failed:
		if root.has_node("Main"):
			root.get_node("Main").queue_free()
			return false
		print("[reactions] ", "failed" if failed else "glove, safe call, team catch and home run passed")
		quit(1 if failed else 0)
		return false
	var i := frame / FRAMES
	var tick := frame % FRAMES
	var v := director._view
	if tick == 0:
		_stage(i)
		if failed:
			return false
	var u := float(tick) / (FRAMES - 1)
	if i == 3:
		var t := v._flight_land_t + 2.21 + u * 1.23
		v.show_play(director._bip, t, null, director._outcome)
		v._flight_camera(1.0 / 30.0, 0.0)
		_require(v._flight_shot == 5, "Missing pitcher cut")
		var pitcher := v._fielders[director.tuning.fielder_ids.find(&"p")]
		_require(not pitcher._tag.visible, "Tag on pitcher close-up")
		if tick == FRAMES - 1:
			v.show_play(director._bip, t + 0.1, null, director._outcome)
			v._flight_camera(1.0 / 30.0, 0.0)
			_require(v._flight_shot == 3 and pitcher._tag.visible, "Missing trot or tags")
			v.show_play(director._bip, t, null, director._outcome)
			v._flight_camera(1.0 / 30.0, 0.0)
	else:
		v.spotlight_frame(u)
	if OS.get_cmdline_user_args().has("--film") or (OS.get_cmdline_user_args().has("--shots") and tick in [7, 11, 16, 21, 25]):
		RenderingServer.force_draw()
		RenderingServer.force_draw()
		var err := root.get_texture().get_image().save_png(output + "%03d.png" % frame)
		_require(err == OK, "Image write failed")
	if tick == FRAMES - 1 and i < 3:
		director._end_field()
		_require(director._response_at < 0.0, "Director kept an old reaction")
		for actor: ActorView in start:
			_require(actor.transform == start[actor], "Cut changed a live transform")
		_require(v._support.is_empty() and v._featured == null, "Cut state survived")
	frame += 1
	return false
