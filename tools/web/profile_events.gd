extends "res://tools/playtest_bot.gd"
## Adjacent frame intervals including event handling. Headless runs isolate
## logic, UI preparation and animation from GPU work. Groups may overlap.
## godot --headless --path . --fixed-fps 60 -s res://tools/web/profile_events.gd -- 600 "" away --web-playtest --seed=3575
var _tick := 0
var _previous_phase := -1
var _camera_mode := -1
var _last_entry := 0
var _last_half := -1
var _groups := {}


func _add(label: String, us: int) -> void:
	if not _groups.has(label):
		_groups[label] = []
	_groups[label].append(us)


func _process(delta: float) -> bool:
	var now := Time.get_ticks_usec()
	if _director != null and not _closing:
		var us := now - _tick
		var phase := _director.current_phase()
		var state := _director.state
		var half := state.inning * 2 + int(not state.is_top)
		if half != _last_half and _last_half >= 0:
			_add("half inning", us)
		_last_half = half
		if phase != _previous_phase:
			_add("enter " + MatchDirector.Phase.keys()[phase], us)
			if _previous_phase == MatchDirector.Phase.PITCH_FLIGHT and _director._contact != null:
				_add("impact " + ContactResult.Outcome.keys()[_director._contact.outcome], us)
			_previous_phase = phase
		if _camera_mode != _director._view._camera_mode:
			_camera_mode = _director._view._camera_mode
			_add("camera " + MatchView.CameraMode.keys()[_camera_mode], us)
		while _last_entry < _director._input_log.size():
			var entry: Dictionary = _director._input_log[_last_entry]
			_last_entry += 1
			if entry.has("outcome"):
				_add("result " + str(entry.outcome), us)
			elif entry.has("throw"):
				_add("throw", us)
			elif entry.has("fielded"):
				_add("dive" if entry.get("dive", false) else "fielded", us)
		if phase == MatchDirector.Phase.BALL_IN_PLAY:
			_add("live frames", us)
	_tick = now
	var done := super._process(delta)
	if done:
		for label in _groups:
			var times: Array = _groups[label]
			times.sort()
			var n := times.size()
			print("[frames] %s n=%d median=%.2f p95=%.2f max=%.2f ms" % [label, n, times[n / 2] / 1000.0, times[ceili(n * 0.95)-1] / 1000.0, times.back() / 1000.0])
	return done
