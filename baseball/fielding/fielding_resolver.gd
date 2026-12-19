class_name FieldingResolver
extends RefCounted
## Finds the earliest moment any fielder can reach the authoritative ball.
## A fielder reaches a sample if it is low enough to glove and within
## (run distance + reach) of where they started. Dives extend reach but
## add recovery time before a throw.

## The glove peaks at the wall. The timing windows are total widths in seconds.
const JUMP_LEAD := 0.30
const JUMP_WINDOW := 0.16
const CLIMBER_WINDOW := 0.24
const JUMP_LAND := 0.35
const JUMP_HEIGHT := 4.60
const CLIMBER_HEIGHT := 5.20
## The plant is on the warning track, allowing room for the fielder's
## raised knee and outstretched glove in front of the wall trim.
const WALL_INSET := 1.65
const EXTRA_DIVE_RECOVERY := 0.20


static func dive_recovery(fielder: FielderState, tuning: BaseballTuning) -> float:
	return tuning.dive_recovery + (EXTRA_DIVE_RECOVERY if fielder.bad_knees else 0.0)


## Even before the first turf bounce, a pickup off the wall is a live hit.
static func on_fly(traj: BallTrajectory, t: float) -> bool:
	# Sample times are packed float32, but fence_time is double precision.
	return traj.is_airborne_at(t) and t < traj.fence_time - 0.000001


static func resolve(traj: BallTrajectory, fielders: Array[FielderState], tuning: BaseballTuning) -> FieldingResult:
	var result := FieldingResult.new()
	var homer := traj.result == BallTrajectory.Result.HOME_RUN
	var wall_time := traj.end_time() if homer else traj.fence_time
	var target := _wall_target(traj, wall_time, tuning)
	if homer and target == Vector3.ZERO:
		return result
	var bounds := _sample_bounds(traj.points, tuning.catch_max_height)
	for i in fielders.size():
		var f := fielders[i]
		var candidate := _earliest_for(traj, f, tuning, bounds)
		if target != Vector3.ZERO and wall_time < candidate["time"] and _can_jump(f, target, wall_time):
			candidate = {"id": f.id, "time": wall_time, "point": target, "dive": false, "wall_jump": true}
		result.candidates.append(candidate)
		if candidate["time"] < result.secure_time:
			result.fielder_index = i
			result.fielder_id = f.id
			result.secure_time = candidate["time"]
			result.secure_point = candidate["point"]
			result.is_dive = candidate["dive"]
			result.is_wall_jump = candidate.get("wall_jump", false)
	if result.has_fielder():
		result.caught_in_air = result.is_wall_jump or on_fly(traj, result.secure_time)
		result.catch_height = result.secure_point.y
		result.secure_point.y = 0.0
		result.ready_time = result.secure_time + (JUMP_LAND if result.is_wall_jump else traj.pickup_delay(result.secure_time, tuning))
		if result.is_dive:
			result.ready_time += dive_recovery(fielders[result.fielder_index], tuning)
	return result


## Use the crossing sample for a homer, or the first contact for a rebound.
## The feet stay on the warning track even when the glove clears the fence.
static func _wall_target(traj: BallTrajectory, at: float, tuning: BaseballTuning) -> Vector3:
	if at >= traj.first_bounce_time or traj.result == BallTrajectory.Result.FOUL:
		return Vector3.ZERO
	var p := traj.position_at(at)
	if p.y <= tuning.catch_max_height or p.y > CLIMBER_HEIGHT:
		return Vector3.ZERO
	var spray := FieldLayout.spray_angle_of(p)
	var clears := p.y > FieldLayout.fence_height(spray, tuning)
	if clears != (traj.result == BallTrajectory.Result.HOME_RUN):
		return Vector3.ZERO
	var feet := FieldLayout.direction_for_spray(spray) * (FieldLayout.fence_distance(spray, tuning) - WALL_INSET)
	return Vector3(feet.x, p.y, feet.z)


static func _can_jump(f: FielderState, target: Vector3, wall_time: float) -> bool:
	if target.y > (CLIMBER_HEIGHT if f.wall_climber else JUMP_HEIGHT):
		return false
	var takeoff := wall_time - JUMP_LEAD
	var gap := Vector2(target.x - f.start.x, target.z - f.start.z).length()
	return takeoff >= f.reaction and gap <= f.coverage_at(takeoff) + f.reach


# Reject a group only when its entire catchable rectangle is outside
# the maximum reach at the last sample. Still use the exact original
# per-sample test, in time order, for every possible interception.
const BLOCK := 32


static func _sample_bounds(points: PackedVector3Array, height: float) -> PackedVector4Array:
	var boxes := PackedVector4Array()
	for first in range(0, points.size(), BLOCK):
		var box := Vector4(INF, INF, -INF, -INF)
		for i in range(first, mini(first + BLOCK, points.size())):
			var p := points[i]
			if p.y <= height:
				box.x = minf(box.x, p.x)
				box.y = minf(box.y, p.z)
				box.z = maxf(box.z, p.x)
				box.w = maxf(box.w, p.z)
		boxes.append(box)
	return boxes


static func _earliest_for(traj: BallTrajectory, fielder: FielderState, tuning: BaseballTuning, bounds: PackedVector4Array) -> Dictionary:
	var normal_index := -1
	var dive_index := -1
	var start := fielder.start
	var points := traj.points
	var times := traj.times
	for k in bounds.size():
		var box := bounds[k]
		var end := mini((k + 1) * BLOCK, points.size())
		if box.x == INF or times[end - 1] <= fielder.reaction:
			continue
		var radius := fielder.coverage_at(times[end - 1]) + fielder.reach + maxf(0.0, fielder.dive_reach) + 0.001
		if start.x < box.x - radius or start.x > box.z + radius or start.z < box.y - radius or start.z > box.w + radius:
			continue
		for i in range(k * BLOCK, end):
			var t := times[i]
			var p := points[i]
			if t <= fielder.reaction or p.y > tuning.catch_max_height:
				continue
			var gap := Vector2(p.x - start.x, p.z - start.z).length()
			var run := fielder.coverage_at(t)
			if gap <= run + fielder.reach:
				normal_index = i
				break
			if dive_index < 0 and gap <= run + fielder.reach + fielder.dive_reach and on_fly(traj, t):
				dive_index = i
		if normal_index >= 0:
			break
	# Prefer a routine catch on the fly; dive only when that is impossible.
	if normal_index >= 0 and on_fly(traj, traj.times[normal_index]):
		return _candidate(fielder, traj, normal_index, false)
	if dive_index >= 0:
		return _candidate(fielder, traj, dive_index, true)
	if normal_index >= 0:
		return _candidate(fielder, traj, normal_index, false)
	# Nobody intercepted it in flight: run it down where it stops.
	var rest := traj.rest_point()
	if traj.result == BallTrajectory.Result.HOME_RUN:
		return {"id": fielder.id, "time": INF, "point": rest, "dive": false}
	var gap_rest := maxf(Vector2(rest.x - fielder.start.x, rest.z - fielder.start.z).length() - fielder.reach, 0.0)
	var t_rest := maxf(traj.end_time(), fielder.reaction + gap_rest / fielder.speed)
	return {"id": fielder.id, "time": t_rest, "point": rest, "dive": false}


static func _candidate(fielder: FielderState, traj: BallTrajectory, index: int, dive: bool) -> Dictionary:
	return {"id": fielder.id, "time": traj.times[index], "point": traj.points[index], "dive": dive}
