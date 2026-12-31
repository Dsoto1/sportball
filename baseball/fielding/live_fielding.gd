class_name LiveFielding
extends RefCounted
## Steps every fielder through a ball in play, one fixed step at a time.
## One fielder may be steered by a movement intent (human); the rest run
## AI routes. Everyone uses the same rules: move at fielder speed, glove
## the ball when it is within reach and low enough. A dive commits the
## fielder to a short lunge; a miss leaves that fielder on the ground.
## The player owns a playable fly. A second defender can rescue a beaten route.
## Deterministic for a given sequence of step() calls.

var trajectory: BallTrajectory
var fielders: Array[FielderState]
var tuning: BaseballTuning
var projection: FieldingResult
var controlled: int = -1
var time: float = 0.0
var positions: PackedVector3Array = PackedVector3Array()
var result: FieldingResult = null
## Track recovery on the actual diver, even if the player switches away.
class Dive:
	const SPRINT_BONUS := 0.65
	const AIM_CONE := 27.0
	const AIM_CORRECTION := 12.0

	var extension: float
	var previous: Vector3
	var previous_time: float
	var origin: Vector3
	var direction: Vector3
	var started: float
	var missed := false


var _dives: Array[Dive] = []
var dives_missed: int = 0
## One committed leap per wall play. The flight itself remains unchanged.
var jump_started := -INF
var jump_index := -1
var jump_on_time := false
var wall_missed := false
## A planted stop or a vertical reach. Unlike the long dive, the feet
## travel less than a stride and the glove is live only around the peak.
const PLANT_TIME := 0.42
const PLANT_PEAK := 0.17
const EXTRA_HEIGHT := 0.95
var plant_index := -1
var plant_start := -INF
var leap := false
var _stride := Vector3.ZERO
## Rookie assist for the human fielder: a little quicker, a little more
## reach, and with the stick at rest he runs to the ball on his own.
var assist := false
## Times control passed automatically to a better-placed fielder.
var auto_switches: int = 0
## In practice, give the assigned defender first chance at the ball.
var switch_after := 0.0
var _sprinter := -1
var _burst_left := 0.0
var _sprint_rest := INF
var _heading := Vector2.ZERO
var _last_sprinter := -1
const PUSH_OFF_GRACE := 0.085

var _targets: PackedVector3Array = PackedVector3Array()
var _target_times: PackedFloat32Array = PackedFloat32Array()
## Committed chasers, plus the support route for everyone else.
var chasers := {}
var support: Dictionary = {}
var _first_time := 0.0
var _next_read := 0.0
var _next_route_read := 0.0
var _handoff_until := 0.0
const SECOND_CHASER_WINDOW := 0.70
const READY_STEPS := 2.5


func _init(p_trajectory: BallTrajectory, p_fielders: Array[FielderState], p_projection: FieldingResult, p_tuning: BaseballTuning, p_controlled: int) -> void:
	trajectory = p_trajectory
	fielders = p_fielders
	projection = p_projection
	tuning = p_tuning
	controlled = p_controlled
	_dives.resize(fielders.size())
	for i in fielders.size():
		positions.append(fielders[i].start)
		var candidate: Dictionary = projection.candidates[i] if i < projection.candidates.size() else {}
		var point: Vector3 = candidate.get("point", trajectory.rest_point())
		_targets.append(Vector3(point.x, 0.0, point.z))
		_target_times.append(candidate.get("time", trajectory.end_time()))
	var order := range(fielders.size())
	order.sort_custom(func(x: int, y: int) -> bool: return _target_times[x] < _target_times[y])
	var first: int = projection.fielder_index if projection.fielder_index >= 0 else (order[0] if not order.is_empty() else -1)
	if first >= 0:
		chasers[first] = true
		_first_time = _target_times[first]
	for i: int in order:
		if i != first and first >= 0 and _target_times[i] < _target_times[first] + SECOND_CHASER_WINDOW:
			chasers[i] = true
			break

	if controlled >= 0 and first >= 0:
		_assign_support(first)


func _assign_support(first: int) -> void:
	var backup := -1
	var at := _targets[first]
	var deep := at.length() > 46.0
	var side := signf(at.x)
	# Keep the middle infielder on the ball side free for the cutoff.
	var relay := tuning.fielder_ids.find(&"ss" if side < 0 else &"2b") if deep else -1
	var bags := FieldLayout.cover_assignments(tuning, first, relay)
	for base: int in bags:
		support[bags[base]] = FieldLayout.base_position(base)
	if relay >= 0 and relay != first:
		support[relay] = at.move_toward(Vector3.ZERO, minf(32.0, at.length() * 0.45))
	var best := INF
	for i in fielders.size():
		if i == first or support.has(i):
			continue
		var f := fielders[i]
		if f.id in [&"lf", &"cf", &"rf"]:
			var gap := f.start.distance_squared_to(at)
			if gap < best:
				best = gap
				backup = i
			support[i] = f.start.move_toward(at, 16.0 if deep else 10.0)
		elif f.id == &"p":
			support[i] = Vector3(-side * 4.0, 0, 5) if deep else FieldLayout.base_position(1) + Vector3(5, 0, 2)
		else:
			support[i] = f.start.move_toward(at, 6.0)
	if backup >= 0:
		var behind := at + at.normalized() * (9.0 if deep else 18.0)
		var limit := FieldLayout.fence_distance(FieldLayout.spray_angle_of(behind), tuning)
		support[backup] = behind.limit_length(limit - FieldingResolver.WALL_INSET)


## Earliest reachable glove-height sample from the current position.
## Used on button presses and throttled loose-ball reads, never per tick.
func _intercept(i: int) -> float:
	var f := fielders[i]
	# Do not hand off a ball that the active defender can beat on a sprint.
	var speed := f.speed * (tuning.assist_fielder_speed_scale if assist and i == controlled else 1.0)
	var burst := _burst_left if sprinting(i) else 0.0
	var extra := speed * (tuning.sprint_burst_scale - tuning.sprint_hold_scale)
	if sprinting(i):
		speed *= tuning.sprint_hold_scale
	var dt := 0.0
	var end := minf(6.0, maxf(0.0, trajectory.end_time() - time))
	while dt < end:
		var p := trajectory.position_at(time + dt)
		if p.y <= tuning.catch_max_height and _gap(positions[i], p) <= f.reach + dt * speed + minf(dt, burst) * extra:
			return dt
		dt += 0.08
	var last := trajectory.position_at(time + end)
	return maxf(end, (_gap(positions[i], last) - f.reach - burst * extra) / maxf(speed, 0.1))


func _best_route(exclude: int) -> int:
	var best := -1
	var eta := INF
	for i in fielders.size():
		if i == exclude or planting(i) or is_diving(i) or is_jumping(i):
			continue
		var arrival := _intercept(i)
		if arrival < eta:
			eta = arrival
			best = i
	return best


func route_target() -> Vector3:
	if controlled >= 0 and time < _target_times[controlled]:
		return _targets[controlled]
	var p := trajectory.position_at(time + 0.25)
	return Vector3(p.x, 0, p.z)


## Remaining time to the marked play, for the closing ring on the grass.
func route_time() -> float:
	return _target_times[controlled] - time if controlled >= 0 else INF


func _read_route() -> void:
	if controlled < 0 or projection.is_wall_jump or time < _next_route_read or is_diving(controlled) or planting(controlled):
		return
	# On a good first step a would-be single can turn into a fly out.
	# Keep a steady marker once the fly is in reach. On a miss, lead the
	# rolling ball instead of pointing at its current position.
	var bounce := trajectory.first_bounce_time
	if route_time() <= 0.0 or (sprinting(controlled) and time < bounce and _target_times[controlled] >= bounce):
		_next_route_read = time + 0.12
		var eta := time + _intercept(controlled)
		if route_time() <= 0.0 or eta < bounce:
			var p := trajectory.position_at(eta)
			_targets[controlled] = Vector3(p.x, 0, p.z)
			_target_times[controlled] = eta


func _send_backup() -> void:
	if time < _next_read or time < _first_time and dives_missed == 0:
		return
	_next_read = time + 0.18
	var next := _best_route(controlled)
	if next < 0:
		return
	# One rescue route. Release the previous backup to cover his bag.
	chasers.clear()
	chasers[next] = true
	_retarget(next)


func _retarget(i: int) -> void:
	if projection.is_wall_jump:
		return
	var arrival := time + _intercept(i)
	var p := trajectory.position_at(arrival)
	_targets[i] = Vector3(p.x, 0, p.z)
	_target_times[i] = arrival


func is_secured() -> bool:
	return result != null


func jump_window() -> float:
	var i := jump_index if jump_index >= 0 else controlled
	return FieldingResolver.CLIMBER_WINDOW if i >= 0 and fielders[i].wall_climber else FieldingResolver.JUMP_WINDOW


func jump_available() -> bool:
	if not projection.is_wall_jump or controlled < 0 or jump_index >= 0 or is_diving(controlled):
		return false
	if is_secured() or time >= projection.secure_time:
		return false
	if controlled == projection.fielder_index:
		return true
	return controlled < projection.candidates.size() and projection.candidates[controlled].get("wall_jump", false)


func jump_in_range() -> bool:
	if not jump_available():
		return false
	var reach := fielders[controlled].reach + (tuning.assist_reach_bonus if assist else 0.0)
	return _gap(positions[controlled], projection.secure_point) <= reach


func jump_ready() -> bool:
	var center := projection.secure_time - FieldingResolver.JUMP_LEAD
	var half := jump_window() * 0.5
	return jump_in_range() and time >= center - half and time <= center + half


func is_jumping(i: int) -> bool:
	if i < 0 or i != jump_index:
		return false
	var peak := projection.secure_time if jump_on_time else jump_started + FieldingResolver.JUMP_LEAD
	return time < peak + FieldingResolver.JUMP_LAND


func _step_jump(dt: float) -> void:
	if not jump_on_time:
		return
	# Close the final glove's reach over the ascent, then land before throwing.
	var target := projection.secure_point
	var fraction := dt / maxf(projection.secure_time - time + dt, dt)
	positions[jump_index] = positions[jump_index].lerp(target, fraction)
	if time >= projection.secure_time:
		_secure(jump_index, target + Vector3.UP * projection.catch_height, true, false)
		result.is_wall_jump = true
		result.secure_time = projection.secure_time
		result.ready_time = projection.ready_time


func planting(i: int) -> bool:
	return i >= 0 and i == plant_index and time < plant_start + PLANT_TIME


func _plant(move: Vector2) -> void:
	plant_index = controlled
	plant_start = time
	leap = trajectory.position_at(time + PLANT_PEAK).y > 1.0
	_stride = Vector3(move.x, 0, -move.y).limit_length(1.0) * fielders[controlled].speed * 0.64


func _step_plant(dt: float, ball: Vector3, airborne: bool) -> void:
	var age := time - plant_start
	var i := plant_index
	positions[i] += _stride * dt * maxf(0.0, 1.0 - age / 0.22)
	var window := absf(age - PLANT_PEAK)
	if window > 0.11:
		return
	var lift := 1.0 - pow(window / 0.11, 2)
	if leap:
		if not airborne or ball.y < 1.0 or ball.y > tuning.catch_max_height + EXTRA_HEIGHT * lift:
			return
	elif ball.y > 1.0:
		return
	var reach := fielders[i].reach + (0.25 if leap else 0.95) * lift
	if _gap(positions[i], ball) <= reach:
		_secure(i, ball, airborne, false)
		result.is_leap = leap
		result.is_block = not leap
		result.ready_time = maxf(result.ready_time, plant_start + (PLANT_TIME if leap else 0.31))


func sprinting(i: int) -> bool:
	return i >= 0 and i == controlled and i == _sprinter and not is_secured()


func bursting(i: int) -> bool:
	return sprinting(i) and _burst_left > 0.0


## A sharp cut ends the burst. Releasing sprint immediately restores
## normal handling. Switching or feathering the button cannot refill it.
func _sprint_step(dt: float, move: Vector2, held: bool) -> void:
	if not held or controlled < 0 or move.length_squared() < 0.25 or is_diving(controlled) or is_jumping(controlled) or planting(controlled):
		_sprinter = -1
		_burst_left = 0.0
		_sprint_rest += dt
		return
	var heading := move.normalized()
	if _sprinter != controlled:
		_burst_left = tuning.sprint_burst_time if _sprint_rest >= tuning.sprint_reset_time else 0.0
	elif heading.dot(_heading) < 0.5:
		_burst_left = 0.0
	else:
		_burst_left = maxf(_burst_left - dt, 0.0)
	_sprinter = controlled
	_last_sprinter = controlled
	_heading = heading
	_sprint_rest = 0.0


## move: stick direction, +Y = toward center field, +X = toward right field.
func step(dt: float, move: Vector2 = Vector2.ZERO, dive: bool = false, jump: bool = false, sprint: bool = false) -> void:
	if result != null or wall_missed:
		return
	# Judge a tap against the position and clock at the start of this step.
	if jump and not projection.is_wall_jump and controlled >= 0 and not is_diving(controlled) and not planting(controlled):
		_plant(move)
	elif jump and jump_in_range():
		jump_on_time = jump_ready()
		jump_started = time
		jump_index = controlled
	elif controlled < 0 and projection.is_wall_jump and jump_index < 0 and time >= projection.secure_time - FieldingResolver.JUMP_LEAD:
		jump_on_time = true
		jump_started = time
		jump_index = projection.fielder_index
	_sprint_step(dt, move, sprint)
	time += dt
	var ball := trajectory.position_at(time)
	var airborne := FieldingResolver.on_fly(trajectory, time)
	if not airborne and controlled >= 0:
		_send_backup()
	for i in fielders.size():
		var f := fielders[i]
		if planting(i):
			_step_plant(dt, ball, airborne)
			if is_secured():
				return
			continue
		if is_jumping(i):
			_step_jump(dt)
			if is_secured():
				return
			continue
		if i == controlled and dive and not is_diving(i):
			_begin_dive(i, ball, move)
		if is_diving(i):
			_step_dive(i, ball, airborne)
			if result != null:
				return
			continue
		var human := i == controlled
		var speed := f.speed * (tuning.assist_fielder_speed_scale if human and assist else 1.0)
		if human and not (assist and move.length() < 0.2):
			if sprinting(i):
				speed *= tuning.sprint_burst_scale if bursting(i) else tuning.sprint_hold_scale
			var dir := Vector3(move.x, 0.0, -move.y)
			if dir.length() > 1.0:
				dir = dir.normalized()
			positions[i] = _inside_wall(positions[i] + dir * speed * dt)
		elif human or (time > (f.reaction * 0.48 if controlled >= 0 else f.reaction) and chasers.has(i)):
			# Rookie with the stick released follows the same intercept as a
			# teammate. Once that moment has passed, chase the loose ball.
			var goal := _targets[i] if time < _target_times[i] else Vector3(ball.x, 0.0, ball.z)
			positions[i] = positions[i].move_toward(goal, speed * dt)
		elif controlled >= 0 and time > f.reaction * 0.48 and support.has(i):
			positions[i] = positions[i].move_toward(support[i], speed * dt)
		elif time > f.reaction:
			# Not his ball: a few ready steps toward the play, then hold.
			var ready := f.start.move_toward(Vector3(ball.x, 0.0, ball.z), READY_STEPS)
			positions[i] = positions[i].move_toward(ready, f.speed * 0.5 * dt)
	if trajectory.result == BallTrajectory.Result.HOME_RUN and time >= trajectory.end_time():
		wall_missed = true
		return
	if not airborne:
		_auto_switch(ball)
	_read_route()
	if ball.y > tuning.catch_max_height:
		return
	var best := -1
	var best_gap := INF
	for i in fielders.size():
		if planting(i) or is_diving(i) or is_jumping(i):
			continue
		if airborne and controlled >= 0 and i != controlled:
			# No poaching a reachable catch or substituting for a wall jump.
			if projection.is_wall_jump or not chasers.has(i):
				continue
			if not planting(controlled) and not is_diving(controlled) and _gap(positions[controlled], ball) <= fielders[controlled].reach + 0.45:
				continue
		var gap := _gap(positions[i], ball)
		var reach := fielders[i].reach + (tuning.assist_reach_bonus if assist and i == controlled else 0.0)
		if gap <= reach and gap < best_gap:
			best = i
			best_gap = gap
	if best >= 0:
		_secure(best, ball, airborne, false)
	elif time > trajectory.end_time() + tuning.max_flight_time:
		_secure(_nearest(ball), ball, false, false)  # safety net: never stall a play


## Select the next reachable play instead of the nearest body at this instant.
func switch_to_nearest() -> void:
	if planting(controlled) or (is_jumping(controlled) and time < projection.secure_time):
		return
	var best := _best_route(controlled)
	if best >= 0:
		_last_sprinter = -1
		controlled = best
		_retarget(best)
		_handoff_until = time + 0.45


func _auto_switch(ball: Vector3) -> void:
	if controlled < 0 or time < maxf(switch_after, _handoff_until) or is_jumping(controlled) or planting(controlled):
		return
	if is_diving(controlled) and not _dives[controlled].missed:
		return
	if controlled == projection.fielder_index and time < _first_time and not is_diving(controlled):
		return
	if _gap(positions[controlled], ball) < tuning.auto_switch_min_gap:
		return
	_handoff_until = time + 0.10
	var best := _best_route(controlled)
	if best < 0:
		return
	var mine := _intercept(controlled)
	var other := _intercept(best)
	if other + 0.28 < mine and other < mine * tuning.auto_switch_ratio:
		_last_sprinter = -1
		controlled = best
		_retarget(best)
		auto_switches += 1
		_handoff_until = time + 0.42


## Includes recovery. The view uses this to show an actual dive, including a miss.
func is_diving(i: int) -> bool:
	return time < dive_end(i)


func dive_start(i: int) -> float:
	return _dives[i].started if i >= 0 and i < _dives.size() and _dives[i] != null else -INF


func dive_end(i: int) -> float:
	if dive_start(i) == -INF:
		return -INF
	var recovery := FieldingResolver.dive_recovery(fielders[i], tuning)
	if _dives[i].missed:
		recovery += maxf(0.0, tuning.dive_miss_recovery - tuning.dive_recovery)
	return _dives[i].started + maxf(recovery, tuning.dive_lunge_time + tuning.sim_step)


## Holding the stick toward the fence plants the fielder there instead
## of running past the takeoff point into the stands.
func _inside_wall(p: Vector3) -> Vector3:
	if not projection.is_wall_jump:
		return p
	var fence := FieldLayout.fence_distance(FieldLayout.spray_angle_of(p), tuning)
	return p.limit_length(fence - FieldingResolver.WALL_INSET)


## The pose faces the same direction the glove committed to at push-off.
func dive_direction(i: int) -> Vector3:
	return _dives[i].direction if dive_start(i) != -INF else Vector3.ZERO


func _begin_dive(i: int, ball: Vector3, move: Vector2) -> void:
	var d := Dive.new()
	d.origin = positions[i]
	d.started = time
	d.previous = ball
	d.previous_time = time
	d.extension = fielders[i].dive_reach + tuning.manual_dive_bonus
	if sprinting(i):
		d.extension += Dive.SPRINT_BONUS
	# Read only the upcoming lunge. A crossing liner should be met on its
	# path, not chased toward the spot it occupied when the button went down.
	var target := Vector3(ball.x, 0.0, ball.z) - d.origin
	var best := INF
	var steps := maxi(1, ceili(tuning.dive_lunge_time / tuning.sim_step))
	for k in steps + 1:
		var ahead := k * tuning.dive_lunge_time / steps
		var sample := trajectory.position_at(time + ahead)
		if sample.y > tuning.catch_max_height:
			continue
		sample.y = 0.0
		var offset := sample - d.origin
		var gap := offset.length_squared()
		if gap < best and gap > 0.0001:
			best = gap
			target = offset
			# With a neutral stick, take an immediate play rather than
			# steering past a catchable ball toward a later bounce.
			if k == 0 and move.length() < 0.2 and gap <= pow(d.extension + fielders[i].reach, 2):
				break
	var dir := Vector3(move.x, 0.0, -move.y)
	if dir.length() < 0.2:
		dir = target
	elif best < INF:
		# Small aim errors get a wrist adjustment. Never reverse a player's
		# stick, and never retarget after the dive has begun.
		var angle := dir.signed_angle_to(target, Vector3.UP)
		if absf(angle) <= deg_to_rad(Dive.AIM_CONE):
			var limit := deg_to_rad(Dive.AIM_CORRECTION)
			dir = dir.rotated(Vector3.UP, clampf(angle, -limit, limit))
	d.direction = dir.normalized()
	# Releasing the stick to lead a liner should not kill a running leap.
	# Carry the last stride only along the original line, never across a switch.
	if not sprinting(i) and i == _last_sprinter and _sprint_rest <= PUSH_OFF_GRACE:
		if d.direction.dot(Vector3(_heading.x, 0, -_heading.y)) >= 0.8:
			d.extension += Dive.SPRINT_BONUS
	_last_sprinter = -1
	_dives[i] = d


## Sweep the ball between steps against the remaining forward glove line.
## Check the real height and ground/fence status at the intercept, even
## when the end of this tick is on the other side of a short hop.
func _step_dive(i: int, ball: Vector3, airborne: bool) -> void:
	var d := _dives[i]
	if d.missed:
		return
	var duration := maxf(tuning.dive_lunge_time, tuning.sim_step)
	var until := minf(time, d.started + duration)
	if until < time:
		ball = trajectory.position_at(until)
	var u := clampf((until - d.started) / duration, 0.0, 1.0)
	var end := _inside_wall(d.origin + d.direction * d.extension)
	var start := positions[i]
	positions[i] = d.origin.lerp(end, u)
	var reach := fielders[i].reach + (tuning.assist_reach_bonus if assist else 0.0)
	var flat := Vector3(ball.x, 0.0, ball.z)
	var from := Vector3(d.previous.x, 0.0, d.previous.z)
	# A moving ball may pass through the outer edge between two samples.
	# Use the current sample as well, e.g. when descending into glove height.
	if not from.is_equal_approx(flat) and minf(d.previous.y, ball.y) <= tuning.catch_max_height:
		var closest := Geometry3D.get_closest_points_between_segments(from, flat, start, end)
		var fraction := clampf((closest[0] - from).dot(flat - from) / from.distance_squared_to(flat), 0.0, 1.0)
		var at := d.previous.lerp(ball, fraction)
		var glove := start.lerp(positions[i], fraction)
		if _within_dive(d, at, glove, end, reach):
			var caught_at := lerpf(d.previous_time, until, fraction)
			_secure(i, at, FieldingResolver.on_fly(trajectory, caught_at), true)
			result.manual_dive = true
			return
	if _within_dive(d, ball, positions[i], end, reach):
		_secure(i, ball, airborne if until == time else FieldingResolver.on_fly(trajectory, until), true)
		result.manual_dive = true
	elif until >= d.started + duration:
		d.missed = true
		dives_missed += 1
	d.previous = ball
	d.previous_time = until


func _within_dive(d: Dive, at: Vector3, glove: Vector3, end: Vector3, reach: float) -> bool:
	var flat := Vector3(at.x, 0.0, at.z)
	if at.y > tuning.catch_max_height or (flat - d.origin).dot(d.direction) < 0.0:
		return false
	var nearest := Geometry3D.get_closest_point_to_segment(flat, glove, end)
	return flat.distance_squared_to(nearest) <= reach * reach


func _secure(i: int, ball: Vector3, airborne: bool, dive: bool) -> void:
	result = FieldingResult.new()
	result.fielder_index = i
	result.fielder_id = fielders[i].id
	result.secure_time = time
	result.secure_point = Vector3(ball.x, 0.0, ball.z)
	result.catch_height = ball.y
	result.caught_in_air = airborne
	result.is_dive = dive
	result.ready_time = time + (FieldingResolver.dive_recovery(fielders[i], tuning) if dive else 0.0) + trajectory.pickup_delay(time, tuning)
	result.candidates = projection.candidates.duplicate()
	positions[i] = Vector3(positions[i].x, 0.0, positions[i].z)


func _nearest(ball: Vector3) -> int:
	var best := 0
	for i in fielders.size():
		if _gap(positions[i], ball) < _gap(positions[best], ball):
			best = i
	return best


static func _gap(p: Vector3, ball: Vector3) -> float:
	return Vector2(ball.x - p.x, ball.z - p.z).length()
