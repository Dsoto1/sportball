extends RefCounted
## One defender's approach and transfer. The play owns possession,
## release, travel and errors. All times here are on that same clock.
const Pose := ActorView.Pose
const UP := Vector3.UP
const FLAT := Vector3(1, 0, 1)

var velocity := Vector3.ZERO
var _observed := -1.0
var _received := -INF
var _open := -INF
var _last_open := -INF
var _run: Array[Transform3D] = []
var _pocket: Array[Transform3D] = []
var _gather: Array[Transform3D] = []

# A frozen plan for one leg. Once the ball leaves, a new holder or a
# target change must not pull the throwing shoulder out of its finish.
var leg := -1
var release := 0.0
var windup := 0.0
var line := Vector3.ZERO
var alignment := 0.0
var speed := 0.0
var carry := Vector3.ZERO
var brace := Vector3.ZERO
var _origin := Vector3.ZERO
var _toe_in := Vector3.ZERO
var _trail_in := Vector3.ZERO
var _lead := Vector3.ZERO
var _rear := Vector3.ZERO
var _yaw := 0.0
var _turn := 0.0
var _power := 0.0
var _side := 1.0
var _pivot := 0.0
var _feed := 0.0
var _reach := 0.0
var _relay := false
var _out := Vector3.INF


func observe(t: float, step: Vector3, tracking: bool) -> void:
	# Sample the actual last two or three strides, before a holder is
	# moved to the secure point. Repeated renders of a tick don't count.
	var dt := t - _observed
	if tracking and dt > 0.0 and _observed >= 0.0:
		velocity = velocity.lerp((step * FLAT / dt).limit_length(12.0), 1.0 - exp(-dt * 21.0))
		_received = t
	_observed = t


## First reachable point on the current route. Intersect the relative
## motion of the ball and the running fielder between samples so a hard
## grounder can't move the glove a metre when the next tick is chosen.
func read_hop(live: LiveFielding, index: int, now: float, max_height: float) -> float:
	var start := live.positions[index]
	var radius := live.fielders[index].reach
	var previous := (live.trajectory.position_at(now) - start) * FLAT
	var best := INF
	var at := INF
	for tick in range(1, 6):
		var lead := 0.04 * tick
		var ball := live.trajectory.position_at(now + lead)
		var current := (ball - start - velocity * lead) * FLAT
		var step := current - previous
		var u := clampf(-previous.dot(step) / maxf(step.length_squared(), 0.00001), 0.0, 1.0)
		var gap := (previous + step * u).length()
		if gap < best and ball.y <= max_height:
			if gap <= radius:
				var advance := sqrt(maxf(0.0, radius * radius - gap * gap)) / maxf(0.001, step.length())
				return lead - 0.04 * (1.0 - maxf(0.0, u - advance))
			best = gap
			at = lead - 0.04 * (1.0 - u)
		previous = current
	return at if best < radius + 0.34 else INF


## A glove follows the reachable side of the hop. The bare hand shadows
## it on a grounder and the upper body gives with a high catch.
func receive(actor: ActorView, pose: int, point: Vector3, since: float, t: float, delta: float) -> void:
	if t - _last_open > 0.13 or not actor.field_adjusted:
		_run = actor.field_pose()
		_open = t
	_last_open = t
	var gather := smoothstep(0.0, 0.20, since)
	var load := smoothstep(-0.22, -0.015, since)
	var blend := maxf(smoothstep(0.0, 0.105, t - _open), smoothstep(-0.086, 0.0, since))
	var clock := PlayAnimator.glove_clock(pose, minf(since, 0.0))
	actor.animate(pose, delta, 0.0, false, 0.0, clock)
	if blend < 1.0:
		actor.blend_field_pose(_run, blend)
	if gather > 0.0:
		var caught := actor.field_pose()
		actor._scrub("Scoop", 0.55, 1.2)
		actor.blend_field_pose(caught, gather)
	var sk := actor._skeleton
	var reach := load * (1.0 - gather)
	var grounder := pose == Pose.SCOOP
	var moving := smoothstep(1.0, 7.0, velocity.length())
	var target := point + velocity * minf(0.0, since)
	# A dirt ball sits inside the pocket, just above the turf.
	target.y = maxf(target.y, FieldLayout.ground_height(point) + 0.081)
	var offset := (target - actor.glove_position()) * FLAT
	var local := sk.global_basis.inverse() * offset
	var across := clampf(local.x * 2.5, -1.0, 1.0) * reach
	var hand := -1.0 if actor.glove_on_right() else 1.0
	var backhand := maxf(0.0, -across * hand)
	var hip := sk.find_bone("pelvis")
	var hips := sk.get_bone_global_pose(hip)
	hips.origin.x += 0.085 * across
	hips.origin.y -= 0.042 * moving * reach if not grounder else 0.019 * backhand
	hips.basis = Basis(UP, 0.27 * across) * hips.basis
	sk.set_bone_global_pose(hip, hips)
	_rotate(sk, "spine_01", Basis(Vector3.BACK, -0.13 * across) * Basis(UP, 0.20 * across))
	_rotate(sk, "neck_01", Basis(UP, -0.22 * across))
	# Keep the ball out in front even on an AI route that finishes
	# directly over it. Never change the simulation's fielding radius.
	var shift := ((target - actor.glove_position()) * FLAT).limit_length(0.53) * reach
	actor._model.global_position += shift
	if reach > 0.0:
		var correction := (target - actor.glove_position()).limit_length(0.55) * reach
		_reach_hand(actor, actor._hand.bone_idx, correction)
		if grounder:
			_reach_hand(actor, actor._grip.bone_idx, correction * (0.85 - 0.43 * backhand))
	# A charge narrows the split and takes the glove foot forward.
	for foot: String in FootPlant.SIDES:
		var lead := (foot == "l") != actor.glove_on_right()
		var sign_x := 1.0 if foot == "l" else -1.0
		var width := (0.41 if grounder else 0.30) - 0.135 * moving
		var stride := 0.065 + moving * 0.175
		var ankle := Vector3(sign_x * width + 0.073 * across, 0.0, stride if lead else -stride)
		var at := sk.global_transform * ankle
		# Meet the dirt in staggered steps, carrying the body over the
		# planted glove-side cleat on the last fraction of a stride.
		var support := 0.045 if lead else 0.085
		at += velocity * minf(maxf(-since, 0.0), support) * load
		var lift := (0.08 if lead else 0.045) * moving * (1.0 - smoothstep(-0.13, -support, since))
		_plant(actor, foot, at, actor.rotation.y + PI + 0.17 * sign_x, lift, 0.0, load * blend)
	actor.field_adjusted = true


func _reach_hand(actor: ActorView, wrist: int, shift: Vector3) -> void:
	var sk := actor._skeleton
	var lower := sk.get_bone_parent(wrist)
	var upper := sk.get_bone_parent(lower)
	var a := sk.get_bone_global_pose(upper).origin
	var b := sk.get_bone_global_pose(lower).origin
	var hand := sk.get_bone_global_pose(wrist)
	var goal := hand.origin + sk.global_basis.inverse() * shift
	var elbow := PoseBaker.bend(a, goal, a.distance_to(b), b.distance_to(hand.origin), b - a)
	actor._aim_segment(upper, lower, elbow - a, 1.0)
	actor._aim_segment(lower, wrist, goal - elbow, 1.0)
	sk.set_bone_global_pose(wrist, Transform3D(hand.basis, sk.get_bone_global_pose(wrist).origin))


func _rotate(sk: Skeleton3D, joint: StringName, rotation: Basis) -> void:
	var index := sk.find_bone(joint)
	var bone := sk.get_bone_global_pose(index)
	bone.basis = rotation * bone.basis
	sk.set_bone_global_pose(index, bone)


func _start(actor: ActorView, play: LivePlay, relay: bool) -> void:
	leg = play.legs.size()
	_out = Vector3.INF
	release = play.flight.release
	windup = maxf(0.01, play.flight.windup)
	_relay = relay
	_side = -1.0 if actor.glove_on_right() else 1.0
	var gap: Vector3 = (play.flight.to - play.flight.from) * FLAT
	var distance := gap.length()
	line = gap.normalized() if distance > 0.01 else -actor.global_basis.z
	var start := release - windup
	var incoming := velocity * (1.0 - smoothstep(0.05, 0.32, start - _received))
	speed = smoothstep(0.4, 7.0, incoming.length())
	alignment = incoming.normalized().dot(line)
	_power = 1.0 if play.flight.has("power") else 0.0
	_yaw = actor.rotation.y
	_turn = wrapf(atan2(-line.x, -line.z) - _yaw, -PI, PI)
	# Turn glove shoulder first on a near reversal. The chest is
	# already coiling the other way as the hips open to the target.
	if absf(_turn) > 2.47 and _turn * _side < 0.0:
		_turn += TAU * _side
	_pivot = maxf(speed * maxf(-alignment, 0.0), smoothstep(0.80, 2.9, absf(_turn)))
	_feed = (1.0 - smoothstep(5.0, 21.0, distance)) * (1.0 - _power)
	_reach = smoothstep(19.0, 53.0, distance)
	_origin = actor._model.global_position * FLAT
	_pocket = actor.field_pose()
	var sk := actor._skeleton
	var front := "r" if actor.glove_on_right() else "l"
	var back := "l" if actor.glove_on_right() else "r"
	_toe_in = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("foot_" + front)).origin * FLAT
	_trail_in = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("foot_" + back)).origin * FLAT
	actor._scrub("Scoop", 0.55, 1.2)
	_gather = actor.field_pose()
	var stride := clampf(windup / 0.25, 0.55, 1.0)
	carry = incoming.limit_length(8.0) * (0.079 - 0.045 * _pivot) * stride
	var drive := (0.11 + 0.20 * _reach + 0.085 * _power) * stride
	brace = _origin + carry + line * drive
	var across := line.cross(UP) * _side
	var width := 0.085 + 0.13 * _pivot + 0.09 * _feed
	_lead = brace + line * (0.36 + 0.068 * _reach - 0.081 * _feed) - across * width
	_rear = brace - line * (0.31 - 0.08 * _feed) + across * width


func deliver(actor: ActorView, play: LivePlay, pose: int, progress: float, now: float, delta: float) -> void:
	var flight := play.ball == LivePlay.Ball.FLIGHT
	var regular := pose in [Pose.THROW, Pose.RELAY] and not play.is_pickoff and not play.is_steal
	if flight and leg != play.legs.size():
		if regular:
			var f := play.fielding
			if play.legs.size() == 1 and f != null and not f.is_dive and not f.is_wall_jump and now - f.secure_time < 0.07:
				# A queued throw can start on the pickup tick, skipping HELD.
				var at := f.secure_point + UP * f.catch_height
				receive(actor, PlayAnimator.catch_pose(f.secure_time, f), at, 0.0, now, 0.0)
			_start(actor, play, pose == Pose.RELAY)
		else:
			leg = play.legs.size()
			release = play.flight.release
			_out = Vector3.INF
	if not regular or leg < 0:
		if flight:
			actor.turn_toward(play.flight.to, delta, ActorView.TURN_RATE * 2.0)
		actor.animate(pose, delta, 0.0, false, progress)
		if now >= release and _out == Vector3.INF:
			_out = actor.ball_position()
		return
	# Sample the release once even when a frame crosses it. The pose on
	# screen can continue into its finish while the ball starts there.
	if now >= release and _out == Vector3.INF:
		_pose(actor, pose, 0.0, 0.0)
		_out = actor.ball_position()
	_pose(actor, pose, now - release, delta)


func _pose(actor: ActorView, pose: int, since: float, delta: float) -> void:
	var u := clampf(1.0 + since / windup, 0.0, 1.0)
	var follow := smoothstep(0.0, 0.24, since)
	var recover := smoothstep(0.14, PlayAnimator.FOLLOW_TIME, since)
	var plant := smoothstep(0.19, 0.55 + _pivot * 0.12, u)
	var turn := smoothstep(0.025, 0.80, u)
	var drive := smoothstep(0.38, 1.0, u)
	var compact := maxf(_feed, speed * maxf(alignment, 0.0) * 0.65)
	var late := _pivot * sin(PI * u)
	var arc := _side * (-0.095 * _pivot + 0.065 * compact) * sin(PI * u)
	actor.rotation.y = _yaw + _turn * turn + arc
	var arm := clampf((u - 0.30) / 0.70, 0.0, 1.0)
	var p := PlayAnimator.throw_progress(since, windup)
	if since < 0.0:
		p = BaseballMoves.THROW_RELEASE * pow(arm, 1.32)
	if _relay:
		p = PlayAnimator.relay_progress(since, windup)
	actor.animate(pose, delta, 0.0, false, p)
	if u < 0.56:
		var tuck := smoothstep(0.0, 0.32, u)
		var separate := smoothstep(0.20, 0.56, u)
		var cocked := actor.field_pose()
		actor.blend_field_pose(_pocket, tuck, _gather)
		actor.blend_field_pose(actor.field_pose(), separate, cocked)
	# Move to the plant in world space. A running feed carries through,
	# a reversal loads the outside leg before redirecting the hips.
	var center := _origin + carry * (1.0 - pow(1.0 - u, 2.8))
	center += (brace - _origin - carry) * plant
	center += line * (0.045 + 0.115 * maxf(0.0, alignment) * speed) * follow
	center = center.lerp(actor.position * FLAT, recover)
	center.y = FieldLayout.ground_height(center)
	actor._model.global_position = center
	var sk := actor._skeleton
	var hips := sk.find_bone("pelvis")
	var hip := sk.get_bone_global_pose(hips)
	var load := smoothstep(0.03, 0.46, u) * (1.0 - smoothstep(0.46, 0.99, u))
	hip.origin.y -= (0.027 + 0.039 * _pivot + 0.018 * speed) * load
	hip.origin.z += 0.042 * drive - 0.04 * load
	hip.basis = Basis(UP, _side * (0.17 * load + 0.095 * compact * drive)) * hip.basis
	sk.set_bone_global_pose(hips, hip)
	var roll := _side * (0.25 * compact - 0.105 * _reach + 0.13 * late)
	_rotate(sk, "spine_01", Basis(Vector3.BACK, roll * smoothstep(0.24, 0.85, u) * (1.0 - follow)) * Basis(UP, -0.14 * _side * load))
	_rotate(sk, "neck_01", Basis(UP, clampf(_turn, -1.25, 1.25) * 0.40 * sin(PI * u)))
	# Keep the elbow out on a long throw. A short feed comes from a
	# lower slot, then the forearm folds across the opposite knee.
	var whip := smoothstep(0.65, 1.0, u) * (1.0 - smoothstep(0.0, 0.115, since))
	if whip > 0.0:
		var side := "l" if actor.glove_on_right() else "r"
		var down := smoothstep(0.0, 0.13, since)
		var elevation := 0.30 + 0.22 * _reach - 0.54 * compact
		var upper := sk.find_bone("upperarm_" + side)
		var lower := sk.find_bone("lowerarm_" + side)
		var wrist := sk.find_bone("hand_" + side)
		actor._aim_segment(upper, lower, Vector3(-_side * (0.45 + compact * 0.21), elevation - down, 0.78), whip)
		actor._aim_segment(lower, wrist, Vector3(_side * (0.25 + 0.70 * down), elevation - 1.32 * down, 1.0), whip)
	var front := "r" if actor.glove_on_right() else "l"
	var back := "l" if actor.glove_on_right() else "r"
	var back_step := smoothstep(0.0, 0.32 + 0.12 * _pivot, u)
	var yaw := _yaw + _turn + PI
	var kick := smoothstep(0.0, 0.20, since)
	var pivot := smoothstep(0.48, 1.0, u)
	var lead := _toe_in.lerp(_lead, plant)
	# Take the long way around the support leg on a full pivot.
	lead -= line.cross(UP) * _side * _pivot * sin(PI * plant) * 0.17
	var rear := _trail_in.lerp(_rear, back_step) + line * kick * (0.23 + 0.29 * speed)
	rear += line.cross(UP) * _side * _pivot * sin(PI * back_step) * 0.13
	var weight := smoothstep(0.0, 0.19, u) * (1.0 - recover)
	_plant(actor, front, lead, lerp_angle(_yaw + PI, yaw - 0.20 * _side, plant),
		(0.095 + 0.075 * _pivot) * sin(PI * plant), 0.0, weight)
	_plant(actor, back, rear, lerp_angle(_yaw + PI, yaw - _side * (1.15 - 0.63 * pivot), back_step),
		0.075 * sin(PI * back_step) + 0.14 * kick, 0.62 * pivot + 0.32 * kick, weight)
	actor.field_adjusted = true


## Heel rolls around the cleat's studs. Once the lead heel drops,
## the foot stays on its spot even while the torso is still turning.
func _plant(actor: ActorView, side: String, ground: Vector3, yaw: float, height: float, roll: float, weight: float) -> void:
	if weight <= 0.0:
		return
	var sk := actor._skeleton
	var xf := sk.global_transform
	var foot := sk.find_bone("foot_" + side)
	var flat := xf.basis.orthonormalized().inverse() * Basis(UP, yaw)
	var rotation := flat * Basis(Vector3.RIGHT, roll)
	var target := xf.affine_inverse() * Vector3(ground.x, FieldLayout.ground_height(ground) + height, ground.z)
	target += flat * Vector3(0.0, 0.0, FootPlant.TOE.z) - rotation * FootPlant.TOE
	var basis := rotation * sk.get_bone_global_rest(foot).basis
	if weight < 1.0:
		var ankle := sk.get_bone_global_pose(foot)
		target = ankle.origin.lerp(target, weight)
		basis = ankle.basis.orthonormalized().slerp(basis.orthonormalized(), weight)
	actor._plant._reach(sk, side, target, basis)


func thrown_ball(actor: ActorView, play: LivePlay, ball: Vector3, pose: int) -> Vector3:
	var since := play.time - float(play.flight.release)
	if since < 0.0:
		if pose not in [Pose.THROW, Pose.RELAY] or play.is_pickoff or play.is_steal:
			return actor.ball_position()
		var u := 1.0 + since / windup
		return actor.glove_position().lerp(actor.ball_position(), smoothstep(0.17, 0.39, u))
	if _out == Vector3.INF:
		return ball
	var duration := float(play.flight.arrival) - float(play.flight.release)
	var blend := minf(0.18, duration * 0.47)
	var start := ThrowModel.position_at(play.flight.from, play.flight.to, 0.0, play.tuning)
	return ball + (_out - start) * (1.0 - smoothstep(0.0, maxf(blend, 0.001), since))
