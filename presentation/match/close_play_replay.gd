extends RefCounted
## A rolling camera take, recorded from the actors after animation. Playing
## it back never steps a simulation, advances its RNG, or re-fires events.

const MARGIN := 0.24  # A stride either side of the call.
const LEAD := 0.46
const FOLLOW := 0.14
const SPEED := 0.5
const MAX_AGE := 1.5  # Don't cut away to an earlier leg of a long play.

## Give a no-look transfer a short shot of its own, then cut to first.
const TURN_SECONDS := 1.0
const FINISH_LEAD := 0.30

var active := false
var label := ""
var safe_runner: StringName = &""
var actors: Array[ActorView] = []
var _frames: Array[Dictionary] = []
var _events_seen := 0
var _at := -INF
var _base := 0
var _cursor := 0
var _turn_from := INF
var _turn_to := INF
var _turn_camera: Camera3D
var _wall_view: Camera3D
var _wall: FieldingResult


func clear() -> void:
	active = false
	label = ""
	safe_runner = &""
	actors.clear()
	_frames.clear()
	_events_seen = 0
	_at = -INF
	_cursor = 0
	_turn_from = INF
	_turn_to = INF
	_turn_camera = null
	_wall = null
	_wall_view = null


## Find the last race at a bag. A tag in the middle of a rundown or a
## wild throw past a runner isn't a photo finish.
static func close_call(play: LivePlay, event: Dictionary) -> bool:
	if event["type"] not in ["out", "safe"]:
		return false
	var base: int = event["base"]
	if base < 1 or base > LivePlay.HOME_PLATE:
		return false
	if event["type"] == "out":
		var runner := play.runner(event["runner"])
		return event["kind"] != PlayOutcome.OUT_CATCH and runner != null \
			and absf(runner.s - base * LivePlay.BASE) <= MARGIN * runner.speed
	var throw := play.flight
	return throw.get("base", -1) == base and not throw.get("wild", false) \
		and absf(throw["arrival"] - play.time) <= MARGIN


func record(t: float, play: LivePlay, ball: Vector3, tracking: bool) -> void:
	# Keep the wall grab even if a long relay or tag-up follows.
	if _wall != null and t > _at + FieldingResolver.JUMP_LAND + 0.1:
		return
	while _events_seen < play.events.size():
		var event := play.events[_events_seen]
		_events_seen += 1
		if event["type"] == "catch" and play.fielding != null and play.fielding.is_wall_jump:
			_wall = play.fielding
			safe_runner = &""
			_at = _wall.secure_time
			label = "HOME RUN ROBBERY" if play.trajectory.result == BallTrajectory.Result.HOME_RUN else "WALL CATCH"
		if _wall != null:
			continue
		if event["type"] == "no_look" and not play.flight.get("wild", false):
			_turn_from = t - 0.14
			_turn_to = t + (play.flight["release"] - play.time) + 0.09
		if close_call(play, event):
			_at = t
			_base = event["base"]
			safe_runner = event["runner"] if event["type"] == "safe" else &""
			label = "%s AT %s" % ["OUT" if event["type"] == "out" else "SAFE", FieldLayout.base_name(_base).to_upper()]
	if not _frames.is_empty() and t - _frames[-1]["t"] < 1.0 / 60.0 - 0.00001:
		return
	var history := MAX_AGE + LEAD + 0.1
	if is_finite(_turn_from):
		history += TURN_SECONDS
	while not _frames.is_empty() and t - _frames[0]["t"] > history:
		_frames.pop_front()
	var poses: Array[Dictionary] = []
	for actor in actors:
		poses.append(actor.replay_sample())
	_frames.append({"t": t, "ball": ball, "tracking": tracking, "leg": play.legs.size(), "poses": poses})


func begin(camera: Camera3D) -> bool:
	if _frames.size() < 3 or _frames[-1]["t"] - _at > MAX_AGE or _frames[0]["t"] > _at - 0.2:
		return false
	active = true
	for actor in actors:
		actor.set_tag_visible(false)
	if _wall != null:
		_wall_view = camera
		_frame_wall(-LEAD)
	elif is_finite(_turn_from) and _base == FieldLayout.FIRST and _turn_to < _at - FINISH_LEAD and _turn_from >= _frames[0]["t"]:
		_turn_camera = camera
		var center := FieldLayout.base_position(FieldLayout.SECOND) + Vector3.UP * 1.0
		camera.fov = 34.0
		camera.position = center + Vector3(-0.5, 1.2, 4.8)
		camera.transform = camera.transform.looking_at(center)
	else:
		_turn_from = INF
		_frame_bag(camera)
	return true


## Start wide for the run-up, truck along the padding and rise with the
## glove. Drive the move from replay time, never from render frame count.
func _frame_wall(offset: float) -> void:
	var turf := _wall.secure_point
	var radial := turf.normalized()
	# Keep the glove in profile on both sides of the diamond.
	var fielder := _wall.fielder_index
	var mirrored := fielder >= 0 and fielder < actors.size() and actors[fielder].glove_on_right()
	var side := radial.cross(Vector3.UP) * (-1.0 if mirrored else 1.0)
	var lift := smoothstep(-LEAD, -0.01, offset) * (1.0 - smoothstep(0.04, FieldingResolver.JUMP_LAND, offset))
	var center := turf + Vector3.UP * lerpf(1.48, _wall.catch_height - 0.95, lift)
	_wall_view.fov = lerpf(49.0, 39.0, lift)
	_wall_view.position = turf - radial * lerpf(5.8, 3.38, lift) + side * (-2.71 - offset * 1.48) + Vector3.UP * lerpf(1.4, 2.08, lift)
	_wall_view.transform = _wall_view.transform.looking_at(center)


func wall_fielder() -> int:
	return _wall.fielder_index if _wall != null else -1


func wall_offset(time: float) -> float:
	return time - _at


func _frame_bag(camera: Camera3D) -> void:
	var bag := FieldLayout.base_position(_base)
	var path := bag.direction_to(FieldLayout.base_position(_base - 1))
	var center := bag + path * 0.85 + Vector3.UP * 0.8
	camera.fov = 33.0
	camera.position = center + path.cross(Vector3.UP) * 7.0 + Vector3.UP * 2.5 + path * 1.4
	camera.transform = camera.transform.looking_at(center)


func sample(elapsed: float) -> Dictionary:
	var t := _at - LEAD + elapsed * SPEED
	if is_finite(_turn_from):
		if elapsed < TURN_SECONDS:
			t = lerpf(_turn_from, _turn_to, elapsed / TURN_SECONDS)
		else:
			if _turn_camera != null:
				_frame_bag(_turn_camera)
				_turn_camera = null
			t = _at - FINISH_LEAD + (elapsed - TURN_SECONDS) * SPEED
	if t > _at + (FieldingResolver.JUMP_LAND if _wall != null else FOLLOW):
		return {}
	if _wall_view != null:
		_frame_wall(t - _at)
	while _cursor + 2 < _frames.size() and _frames[_cursor + 1]["t"] < t:
		_cursor += 1
	var a := _frames[_cursor]
	var b := _frames[_cursor + 1]
	var weight := clampf(inverse_lerp(a["t"], b["t"], t), 0.0, 1.0)
	for i in actors.size():
		actors[i].apply_replay_sample(a["poses"][i], b["poses"][i], weight)
	var cue := a if weight < 0.5 else b
	return {"t": t, "ball": (a["ball"] as Vector3).lerp(b["ball"], weight), "tracking": cue["tracking"], "leg": cue["leg"]}
