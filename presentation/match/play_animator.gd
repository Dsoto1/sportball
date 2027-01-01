class_name PlayAnimator
extends RefCounted
## Reads a LivePlay every frame and decides how each body should look:
## runs, stop-and-turns, rundown jukes, chases, tag swipes, throws, slides,
## and runners going down when they are out. Presentation only: nothing
## here feeds back into the play. Pure (no nodes), so it can be tested.

## Only react to confirmed outcomes. Replay owns the close-call verdict.
## Ignore a stale safe call if a second effort got the runner out.
static func response(result: PlayOutcome, fielding: FieldingResult, safe_runner: StringName) -> String:
	if safe_runner != &"":
		for advance in result.advances:
			if advance.runner_id == safe_runner and advance.safe:
				return "SafeCall"
	if not result.errors.is_empty():
		return "GloveSlap"
	if fielding != null and fielding.caught_in_air and (fielding.is_wall_jump or fielding.is_dive or fielding.is_leap):
		return "BackUp"
	if result.kind in [PlayOutcome.KIND_DOUBLE, PlayOutcome.KIND_TRIPLE, PlayOutcome.KIND_INSIDE_PARK_HR]:
		return "LongBall"
	return ""


const STRIDE_SPEED := 0.35
const DOWN_TIME := 0.9
const TAG_TIME := 0.36
const TAG_LEAD := 0.13
const STRETCH_LEAD := 0.35
const STRETCH_GATHER := 0.24
## A batter decelerates beyond first over about two metres.
const BRAKE_TIME := 0.5
## The throw: the arm comes through over ARM_TIME up to the ball leaving
## (set and cocked before that), then follows through.
const ARM_TIME := 0.25
const FOLLOW_TIME := 0.35
## A throw let go this soon after the thrower caught one is a relay.
const RELAY_WINDOW := 0.2
const SLIDE_DISTANCE := 4.5
const SLIDE_BALL_RANGE := 6.0
const SLIDE_RECOVERY := 0.48
const RUNDOWN_RANGE := 12.0
const JUKE_RANGE := 6.0
## The fielder making the play shows how he gets the ball this long before
## it arrives, and holds it this long after (a diver stays down until up).
const CATCH_LEAD := 0.3
const CATCH_HOLD := 0.25
const HIGH_CATCH := 1.8
const LOW_CATCH := 0.6

## How the actor holding (or who just threw) the ball is identified:
## -1 = the fielder who made the play, LivePlay.CUTOFF, or a base 1..4.
var holder_cover := -1
var holder_pose := ActorView.Pose.IDLE
var holder_progress := 0.0
var holder_speed := 0.0
var tag_target := Vector3.ZERO
## The cover extending toward a throw, including a moment to gather it.
var stretch_cover := -1
var stretch_progress := 0.0
var stretch_target := Vector3.ZERO
## Set while a throw animation plays on the actor who let it go.
var thrower_cover := -2
var thrower_progress := 0.0
var thrower_pose := ActorView.Pose.THROW
## Every pivot uses the relay clock, including a rushed transfer.
var thrower_relay: bool:
	get:
		return thrower_pose not in [ActorView.Pose.THROW, ActorView.Pose.KNEE_THROW]
## Runner the rundown is about, or &"" when none is on.
var rundown_runner: StringName = &""

var _event_cursor := 0
var _last_dir := {}
var _turn_until := {}
var _in_rundown := {}
var _slides := {}
var _first_call := INF
var _tag_at := -INF
var _stretch_at := -INF
var _now := 0.0
var _throw_release := -INF
var _arm_time := ARM_TIME
var _caught_at := -INF
var _caught_cover := -2
var _last_holder_pos := Vector3.ZERO
var _last_time := 0.0


## The runner faces the direction he slid even after his cleat reaches
## the bag. A scorer stays in the shot long enough to see him touch home.
func runner_cue(play: LivePlay, r: LivePlay.Runner) -> Dictionary:
	var visible := maxf(play.time, _now) - r.out_time < DOWN_TIME
	var cue := {"pose": ActorView.Pose.IDLE, "speed": 0.0, "juke": false, "visible": visible, "progress": 0.0}
	if r.is_batter and r.target == FieldLayout.FIRST and is_finite(_first_call):
		# Even on a force out he runs through the bag. Coast to a stop
		# after crossing it, staying on the foul side of the first baseman.
		var elapsed := maxf(_now - _first_call, 0.0)
		var crossing := maxf(LivePlay.BASE - r.s, 0.0) / r.speed
		var braking := clampf(elapsed - crossing, 0.0, BRAKE_TIME)
		var distance := r.speed * (minf(elapsed, crossing) + braking * (1.0 - 0.5 * braking / BRAKE_TIME))
		var direction := FieldLayout.base_position(FieldLayout.FIRST).normalized()
		cue["speed"] = r.speed * (1.0 - braking / BRAKE_TIME)
		cue["pose"] = ActorView.Pose.RUN if cue["speed"] > 0.8 else ActorView.Pose.IDLE
		if braking >= BRAKE_TIME:
			cue["pose"] = ActorView.Pose.DOWN if r.state == LivePlay.State.OUT else ActorView.Pose.BEAT_IT
		cue["direction"] = direction
		cue["offset"] = direction * distance + direction.cross(Vector3.UP) * minf(0.25 * distance, 0.4)
		return cue
	if _slides.has(r.id):
		var slide: Dictionary = _slides[r.id]
		var elapsed := _now - float(slide["stop"])
		if elapsed < SLIDE_RECOVERY or r.state == LivePlay.State.OUT:
			var gap := absf(r.target * LivePlay.BASE - r.s)
			var progress := BaseballMoves.SLIDE_TOUCH * (1.0 - gap / SLIDE_DISTANCE)
			if elapsed >= 0.0:
				var rise := minf(elapsed / SLIDE_RECOVERY, 0.36 if r.state == LivePlay.State.OUT else 1.0)
				progress = lerpf(BaseballMoves.SLIDE_TOUCH, 1.0, rise)
			cue["pose"] = ActorView.Pose.SLIDE
			cue["progress"] = progress
			cue["direction"] = slide["direction"]
			return cue
	match r.state:
		LivePlay.State.SCORED:
			cue["visible"] = false
		LivePlay.State.OUT:
			cue["pose"] = ActorView.Pose.DOWN
		LivePlay.State.RUNNING:
			var paused := play.time < r.go_time
			var turning: bool = play.time < float(_turn_until.get(r.id, -INF))
			cue["speed"] = 0.0 if paused else r.speed
			if turning:
				cue["pose"] = ActorView.Pose.TURN
			elif paused and r.is_batter:
				# The batter holds his finish a beat before he drops the bat
				# and runs.
				cue["pose"] = ActorView.Pose.FINISH
			else:
				cue["pose"] = ActorView.Pose.RUN if not paused else ActorView.Pose.IDLE
			cue["juke"] = r.id == rundown_runner and play.ball == LivePlay.Ball.HELD \
				and play.holder_pos.distance_to(play.runner_position(r)) < JUKE_RANGE
	return cue


## After the final out the sim stops but the glove and runner finish the
## move. Only those follow-throughs read the view's clock.
func update(play: LivePlay, view_time: float = 0.0) -> void:
	_now = maxf(play.time, view_time) if play.is_done() else play.time
	var dt := maxf(play.time - _last_time, 0.0)
	_last_time = play.time
	while _event_cursor < play.events.size():
		var e: Dictionary = play.events[_event_cursor]
		_event_cursor += 1
		if e["type"] in ["out", "safe"] and e["runner"] == play.batter_id and e["base"] == FieldLayout.FIRST:
			if e["type"] == "safe" or e["kind"] == PlayOutcome.OUT_FORCE:
				_first_call = play.time
		match e["type"]:
			"throw_caught":
				_caught_at = play.time
				_caught_cover = e["base"]
				holder_cover = e["base"]
			"throw":
				_tag_at = -INF
				stretch_cover = -1
				thrower_cover = holder_cover
				_throw_release = play.flight.get("release", play.time) if play.ball == LivePlay.Ball.FLIGHT else play.time
				_arm_time = minf(ARM_TIME, play.flight.get("windup", ARM_TIME))
				thrower_pose = ActorView.Pose.THROW
				if e.get("transfer", "") == "knee":
					thrower_pose = ActorView.Pose.KNEE_THROW
				elif thrower_cover == -1 and play.fielding != null and play.fielding.is_wall_jump:
					# The landing ends with both hands together at the chest.
					_caught_at = play.time
					thrower_pose = ActorView.Pose.WALL_RETURN
				elif thrower_cover == _caught_cover and play.time - _caught_at < RELAY_WINDOW:
					match play.flight.get("no_look", ""):
						"clean": thrower_pose = ActorView.Pose.NO_LOOK_RELAY
						"early": thrower_pose = ActorView.Pose.FUMBLE_RELAY
						_: thrower_pose = ActorView.Pose.RELAY
			"out":
				if e["kind"] == PlayOutcome.OUT_TAG:
					var tagged := play.runner(e["runner"])
					tag_target = play.runner_position(tagged)
					_tag_at = tagged.out_time
			"rundown":
				_in_rundown[e["runner"]] = true
	for r in play.runners:
		if r.is_batter and r.target != FieldLayout.FIRST:
			_first_call = INF
		var s := r.s
		var dir := signf(r.target * LivePlay.BASE - s)
		var last_dir: float = _last_dir.get(r.id, dir)
		if r.state == LivePlay.State.RUNNING and dir != 0.0 and last_dir != 0.0 and dir != last_dir:
			_turn_until[r.id] = play.time + play.tuning.runner_reverse_time
		if dir != 0.0:
			_last_dir[r.id] = dir
		if _slides.has(r.id):
			var slide: Dictionary = _slides[r.id]
			if slide["base"] != r.target or (r.state == LivePlay.State.RUNNING and is_finite(slide["stop"])):
				_slides.erase(r.id)
			elif r.state != LivePlay.State.RUNNING and not is_finite(slide["stop"]):
				slide["stop"] = play.time
		if r.state == LivePlay.State.RUNNING and play.time >= r.go_time and not _slides.has(r.id) and _sliding(play, r):
			var dir_to_base := play.runner_position(r).direction_to(FieldLayout.base_position(r.target))
			_slides[r.id] = {"base": r.target, "direction": dir_to_base, "stop": INF}
		if r.state != LivePlay.State.RUNNING:
			_in_rundown.erase(r.id)
	rundown_runner = &""
	var ball := play.ball_position()
	ball.y = 0.0
	for id: StringName in _in_rundown:
		var r := play.runner(id)
		if r != null and ball.distance_to(play.runner_position(r)) < RUNDOWN_RANGE:
			rundown_runner = id
			break
	# The holder: tag swipe, then chase when moving with the ball, else ready.
	holder_cover = play.holder_cover if play.ball == LivePlay.Ball.HELD else holder_cover
	holder_speed = 0.0 if dt <= 0.0 else play.holder_pos.distance_to(_last_holder_pos) / dt
	_last_holder_pos = play.holder_pos
	holder_progress = 0.0
	_prepare_receive(play)
	if _now - _tag_at < TAG_TIME:
		holder_pose = ActorView.Pose.TAG
		if _now < _tag_at:
			holder_progress = BaseballMoves.TAG_TOUCH * clampf(1.0 + (_now - _tag_at) / TAG_LEAD, 0.0, 1.0)
		else:
			holder_progress = lerpf(BaseballMoves.TAG_TOUCH, 1.0, (_now - _tag_at) / TAG_TIME)
	elif _anticipate_tag(play):
		holder_pose = ActorView.Pose.TAG
	elif play.ball == LivePlay.Ball.HELD and holder_speed > 0.5:
		holder_pose = ActorView.Pose.CHASE
	else:
		holder_pose = ActorView.Pose.IDLE
	if thrower_relay:
		thrower_progress = relay_progress(_now - _throw_release, _throw_release - _caught_at)
	else:
		thrower_progress = throw_progress(_now - _throw_release, _arm_time)
	if _now - _throw_release > FOLLOW_TIME:
		thrower_cover = -2


## A force or retouch is a race to the bag. Stay anchored and stretch
## toward a clean throw. On a close tag play, lower the glove to receive
## it on the runner's side, even when the throw will be a fraction late.
func _prepare_receive(play: LivePlay) -> void:
	if play.ball == LivePlay.Ball.FLIGHT:
		var base: int = play.flight["base"]
		var arrival: float = play.flight["arrival"]
		if base == LivePlay.CUTOFF or play.flight.get("wild", false) or arrival - play.time > STRETCH_LEAD:
			return
		for r in play.runners:
			if r.target != base or r.state != LivePlay.State.RUNNING:
				continue
			if r.must_retouch or play.forced_now(r, base):
				stretch_cover = base
				stretch_target = play.flight["from"]
				_stretch_at = arrival
				break
			var to_bag := play.runner_eta(r, base)
			if absf(to_bag - (arrival - play.time)) <= play.tuning.tag_reach / r.speed:
				tag_target = play.runner_position(r)
				_tag_at = arrival
				break
	if stretch_cover < 0:
		return
	var since := _now - _stretch_at
	if since > STRETCH_GATHER or (play.ball == LivePlay.Ball.HELD and holder_speed > 0.5 and _caught_at < play.time):
		stretch_cover = -1
	elif since < 0.0:
		stretch_progress = BaseballMoves.STRETCH_CATCH * clampf(1.0 + since / STRETCH_LEAD, 0.0, 1.0)
	else:
		stretch_progress = lerpf(BaseballMoves.STRETCH_CATCH, 1.0, since / STRETCH_GATHER)


## With the ball already in hand, start reaching before the runner is
## in range. A tag right on the catch goes straight to the contact key.
func _anticipate_tag(play: LivePlay) -> bool:
	if play.ball != LivePlay.Ball.HELD or play.is_done() or play.time < play.busy_until:
		return false
	for r in play.runners:
		if r.state != LivePlay.State.RUNNING or play.forced_now(r, r.target) or r.must_retouch:
			continue
		var at := play.runner_position(r)
		var reach := play.tuning.tag_reach
		var remaining := at.distance_to(play.holder_pos) - reach
		if remaining > r.speed * TAG_LEAD or (play.holder_pos - at).dot(FieldLayout.base_position(r.target) - at) <= 0.0:
			continue
		tag_target = at
		holder_progress = BaseballMoves.TAG_TOUCH * clampf(1.0 - remaining / (r.speed * TAG_LEAD), 0.0, 1.0)
		return true
	return false


## The tap starts the motion. A correctly timed leap peaks on the
## crossing, an early or late attempt peaks on its own clock.
static func jump_progress(t: float, started: float, crossing: float, on_time: bool) -> float:
	var peak := crossing if on_time else started + FieldingResolver.JUMP_LEAD
	if not is_finite(started) or t < started or t > peak + FieldingResolver.JUMP_LAND:
		return -1.0
	if t < peak:
		return BaseballMoves.WALL_CATCH * inverse_lerp(started, peak, t)
	return lerpf(BaseballMoves.WALL_CATCH, 1.0, (t - peak) / FieldingResolver.JUMP_LAND)


## Parabolic ascent and descent, with the load and landing on the ground.
static func jump_lift(progress: float) -> float:
	var apex := BaseballMoves.WALL_CATCH
	var u := inverse_lerp(apex, BaseballMoves.WALL_PUSH if progress < apex else BaseballMoves.WALL_TOUCHDOWN, progress)
	return maxf(0.0, 1.0 - u * u)


## How the fielder making the play takes the ball: dive, high catch or
## scoop around the moment he secures it (time is contact-relative), else -1 (run or stand as usual).
static func catch_pose(time: float, fielding: FieldingResult) -> int:
	if fielding == null or fielding.is_wall_jump or fielding.fielder_index < 0 or not is_finite(fielding.secure_time):
		return -1
	var until := fielding.ready_time if fielding.is_dive else fielding.secure_time + CATCH_HOLD
	if time < fielding.secure_time - CATCH_LEAD or time > until:
		return -1
	if fielding.is_dive:
		return ActorView.Pose.DIVE
	if fielding.catch_height > HIGH_CATCH:
		return ActorView.Pose.CATCH_HIGH
	if fielding.catch_height < LOW_CATCH and not fielding.caught_in_air:
		return ActorView.Pose.SCOOP
	return ActorView.Pose.CATCH


## Sample the authored extension on contact, even when the simulation
## advances several ticks at once. A miss stays down through its penalty.
static func dive_clock(now: float, start: float, meet: float, ready: float, knee: bool) -> float:
	if now < meet:
		return 0.32 * clampf((now - start) / maxf(0.001, meet - start), 0.0, 1.0)
	var u := clampf((now - meet) / maxf(0.001, ready - meet), 0.0, 1.0)
	if u < 0.26:
		return lerpf(0.32, 0.70, u / 0.26)
	return lerpf(0.70, 0.95 if knee else 1.20, (u - 0.26) / 0.74)


static func glove_clock(pose: int, since: float) -> float:
	var meet := 0.22 if pose == ActorView.Pose.CATCH else 0.25
	return clampf(meet + since, 0.0, 0.55)


## The throw clip's progress (0..1, the ball out at BaseballMoves'
## THROW_RELEASE) `since` seconds after the ball leaves the hand (< 0 =
## before): cocked while he sets, the arm through on the release, then the
## follow-through.
static func throw_progress(since: float, arm_time: float = ARM_TIME) -> float:
	var release := BaseballMoves.THROW_RELEASE
	if since < 0.0:
		return release * clampf(1.0 + since / maxf(0.01, arm_time), 0.0, 1.0)
	return lerpf(release, 1.0, clampf(since / FOLLOW_TIME, 0.0, 1.0))


## The relay move's progress `since` seconds after the release, for a
## catch `windup` seconds before it: catch to release spread over the
## windup, then the follow-through.
static func relay_progress(since: float, windup: float) -> float:
	var release := BaseballMoves.RELAY_RELEASE
	if since < 0.0:
		return release * clampf(1.0 + since / maxf(windup, 0.01), 0.0, 1.0)
	return lerpf(release, 1.0, clampf(since / FOLLOW_TIME, 0.0, 1.0))


func rundown_active() -> bool:
	return rundown_runner != &""


## Runners slide when the ball is about to beat them to a close bag.
func _sliding(play: LivePlay, r: LivePlay.Runner) -> bool:
	var to_bag := absf(r.target * LivePlay.BASE - r.s)
	# The batter runs through first. A pickoff or a retouch goes back in low.
	if to_bag > SLIDE_DISTANCE or (r.is_batter and r.target == FieldLayout.FIRST):
		return false
	var bag := FieldLayout.base_position(r.target)
	match play.ball:
		LivePlay.Ball.HELD:
			return play.holder_pos.distance_to(bag) < SLIDE_BALL_RANGE
		LivePlay.Ball.FLIGHT:
			return play.flight["base"] == r.target and not play.flight.get("wild", false)
	return false


## Visual path only. The simulation owns the distance, bag touches and calls.
## Flare outside the baseline on either side of a through-bag. The cubic
## offset is zero at the bag, with a common diagonal tangent there, and
## rejoins each straight leg with zero offset and slope.
static func base_path(meters: float, start: int, target: int) -> Vector3:
	const TURN := 8.0
	var s := clampf(meters, 0.0, 4.0 * LivePlay.BASE)
	var leg := mini(floori(s / LivePlay.BASE), 3)
	var a := FieldLayout.base_position(leg)
	var b := FieldLayout.base_position(leg + 1)
	var axis := a.direction_to(b)
	var straight := a + axis * (s - leg * LivePlay.BASE)
	var bag := roundi(s / LivePlay.BASE)
	var distance := s - bag * LivePlay.BASE
	if bag <= start or bag >= target or absf(distance) >= TURN:
		return straight
	var tangent := FieldLayout.base_position(bag - 1).direction_to(FieldLayout.base_position(bag + 1))
	var falloff := 1.0 - absf(distance) / TURN
	return straight + (tangent - axis) * distance * falloff * falloff


static func running_direction(meters: float, start: int, target: int) -> Vector3:
	var before := base_path(meters - 0.05, start, target)
	var after := base_path(meters + 0.05, start, target)
	var forward := before.direction_to(after)
	return -forward if meters > target * LivePlay.BASE else forward


## Use the speed of the rendered player, including the last few catch-up
## steps when the simulated ball holder has already reached the bag.
static func stride_pose(speed: float, holding: bool) -> ActorView.Pose:
	if speed <= STRIDE_SPEED:
		return ActorView.Pose.IDLE
	return ActorView.Pose.CHASE if holding else ActorView.Pose.RUN
