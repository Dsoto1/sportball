extends SkeletonModifier3D
## Layer posture on the captured clip before feet and bat IK. In skeleton
## space the player faces +Z. The head bone drives hair and gear too.
const HEAD_SCALE := 1.28
const MAX_BANK := 0.26
var angles := Vector3.ZERO # chest pitch, head scan, bank
var drive := Vector2.ZERO # stride amplitude, idle shoulder turn
## Chest pitch, nod, glance and arm lift, all in radians. Independent
## from the filtered running posture so a seek can restore them exactly.
var gesture := Vector4.ZERO
var gather := 0.0
var _heading := 0.0
var _running := false
var _stride_time := 0.0


## A slow rock, a double tap, a heavy coil or a looping flourish. Phase
## is player-local. Peaks have a short attack and a longer return.
static func beat(role: int, phase: float) -> float:
	var t := fposmod(phase / TAU, 1.0)
	match role:
		PlayerIdentity.SPARK:
			return _pulse(t, 0.03, 0.14, 0.36) + 0.78 * _pulse(t, 0.38, 0.50, 0.80)
		PlayerIdentity.POWER:
			return smoothstep(0.02, 0.45, t) * (1.0 - smoothstep(0.64, 0.98, t))
		PlayerIdentity.FLAIR:
			return _pulse(t, 0.02, 0.26, 0.90)
	return 0.5 - 0.5 * cos(phase)


static func _pulse(t: float, start: float, peak: float, end: float) -> float:
	return smoothstep(start, peak, t) * (1.0 - smoothstep(peak, end, t))


## The pitcher reads the sign and sets the glove. Check a runner only
## from the stretch. Both motions finish before the hands separate.
static func pitcher_set(role: int, phase: float, progress: float, stretch: bool, side: float) -> Vector4:
	var amount := 1.0 - smoothstep(0.0, 0.24, progress)
	var check := _pulse(fposmod(phase / (2.0 * TAU), 1.0), 0.56, 0.68, 0.85) if stretch else 0.0
	var lift := beat(role, phase)
	var nod := _pulse(fposmod(phase / TAU, 1.0), 0.65, 0.77, 0.99)
	return Vector4(0.088 - 0.105 * lift, 0.15 * nod, 0.46 * side * check, 0.07 + 0.38 * lift) * amount


static func read_pitch(role: int, phase: float, windup: float) -> Vector4:
	var ready := smoothstep(0.0, 0.38, windup)
	var release := 1.0 - smoothstep(0.68, 0.98, windup)
	var tap := beat(role, phase)
	var dip := _pulse(windup, 0.10, 0.58, 0.95)
	# Take the hands off the thighs as the pitcher comes forward.
	return Vector4(0.14 * dip - 0.06 * tap * (1.0 - ready), -0.09 * dip, 0.0,
			ready * (0.12 + 0.19 * tap)) * release


## Retime the captured reaction within the existing dead-ball interval.
## Spark turns out quickly, Power holds the look, Flair lingers on the
## follow-through. The derivative stays positive for every role.
static func strike_time(role: int, seconds: float) -> float:
	var t := clampf(seconds / BaseballMoves.STRIKE_TIME, 0.0, 1.0)
	var shift: float = [0.0, 0.36, -0.32, 0.12][role] * sin(PI * t) / PI
	if role == PlayerIdentity.FLAIR:
		shift += 0.36 * sin(TAU * t) / TAU
	return (t + shift) * BaseballMoves.STRIKE_TO


static func called_strike(role: int, seconds: float, side: float) -> Vector4:
	var recoil := _pulse(seconds, 0.0, 0.19, 0.54)
	var look := _pulse(seconds, 1.05, 1.63, 2.46)
	match role:
		PlayerIdentity.SPARK:
			return Vector4(-0.10 * recoil, 0.10 * look, 0.21 * sin(seconds * 12.0) * look, 0.0)
		PlayerIdentity.POWER:
			return Vector4(0.10 * look, 0.25 * look, 0.0, 0.0)
		PlayerIdentity.FLAIR:
			return Vector4(-0.13 * recoil, -0.14 * look, -0.36 * side * look, 0.0)
	return Vector4(0.0, 0.13 * recoil, 0.07 * side * look, 0.0)


## Post-impact only. Let the shoulders carry the hands through contact,
## then have the eyes pick up the ball as the arms extend. Both pulses
## return to the captured finish before the bat is dropped.
func follow_contact(feel: int, tier: int, elapsed: float, side: float) -> void:
	if elapsed <= 0.0 or elapsed >= 0.25 or tier == ContactFeedback.Tier.MISS:
		return
	var through := _pulse(elapsed, 0.0, 0.115, 0.25)
	var watch := _pulse(elapsed, 0.045, 0.175, 0.25)
	match feel:
		ContactFeedback.Feel.JAMMED:
			# Hands forced in at the ribs. Check the turn and recoil.
			var check := _pulse(elapsed, 0.0, 0.075, 0.21)
			drive.y = -side * 0.19 * check
			gesture = Vector4(-0.088 * check, 0.08 * watch, -side * 0.10 * watch, -0.048 * check)
		ContactFeedback.Feel.REACH:
			drive.y = -side * 0.11 * through
			gesture = Vector4(0.155 * through, 0.02 * watch, -side * 0.16 * watch, 0.0)
		ContactFeedback.Feel.UNDER:
			angles.z = side * 0.10 * through
			gesture = Vector4(-0.08 * through, -0.24 * watch, 0.0, 0.075 * through)
		ContactFeedback.Feel.TOPPED:
			angles.z = -side * 0.072 * through
			gesture = Vector4(0.13 * through, 0.21 * watch, 0.0, -0.068 * through)
		ContactFeedback.Feel.BARREL:
			drive.y = side * 0.15 * through
			gesture = Vector4(-0.062 * through, -0.11 * watch, 0.0, 0.055 * through)
		_:
			# A firmer hit carries the turn a little farther.
			drive.y = side * 0.026 * (tier - ContactFeedback.Tier.OK) * through


## Carry momentum into a stop, then rock back into the ready pose.
## Start and finish at zero, so stopping for a frame never adds a pop.
static func settle(time: float, momentum: float, energy: float) -> Vector4:
	var dip := _pulse(time, 0.0, 0.105, 0.30)
	var rebound := _pulse(time, 0.16, 0.32, 0.55)
	return Vector4(0.145 * dip - 0.066 * rebound, -0.05 * dip, 0.0,
			0.19 * dip + 0.08 * rebound) * momentum * energy


func step(heading: float, delta: float, running: bool, ready: float, phase: float, scan: bool, speed: float = 0.0) -> void:
	gesture = Vector4.ZERO
	gather = 0.0
	var target := Vector3.ZERO
	if running:
		# Lean into the turn, including across the +/- PI seam. Filter the
		# response so a sudden change of direction never snaps the spine.
		if _running and delta > 0.0:
			var rate := angle_difference(_heading, heading) / delta
			target.z = clampf(-rate * 0.14, -MAX_BANK, MAX_BANK)
		# Push out of the first step and drive the chest lower at full speed.
		target.x = lerpf(0.052, 0.18, smoothstep(2.0, 8.0, speed))
		# Sustain the drive for one stride, independent of render frequency.
		_stride_time = _stride_time + delta if _running else 0.0
		target.x += 0.17 * smoothstep(3.0, 6.0, speed) * (1.0 - smoothstep(0.08, 0.36, _stride_time))
	elif ready > 0.0:
		target.x = ready * (0.036 + 0.035 * sin(phase))
		target.z = ready * 0.046 * cos(phase * 0.5)
		if scan:
			target.y = 0.16 * sin(phase * 0.7) * smoothstep(-0.5, 0.8, sin(phase * 0.42))
	# Keep the captured contact frames clean. During locomotion the phase
	# comes from the legs themselves, including a mid-stride speed change.
	if running:
		drive = Vector2(lerpf(0.036, 0.145, smoothstep(2.0, 8.0, speed)), 0.0)
	else:
		drive = Vector2(0.0, ready * 0.047 * sin(phase + 0.72))
	_heading = heading
	_running = running
	# Contact, throwing, dives and tags use the authored poses exactly.
	angles = angles.lerp(target, 1.0 - exp(-delta * 13.0)) if running or ready > 0.0 else Vector3.ZERO


## The pitcher stands side-on. Build the pocket from shoulder landmarks
## so mirrored deliveries and both captures share the same glove position.
func _gather_hands(sk: Skeleton3D) -> void:
	var left := sk.get_bone_global_pose(sk.find_bone("upperarm_l")).origin
	var right := sk.get_bone_global_pose(sk.find_bone("upperarm_r")).origin
	var across := (left - right).normalized()
	var front := across.cross(Vector3.UP).normalized()
	var pocket := (left + right) * 0.5 + front * 0.34 - Vector3.UP * (0.31 - gesture.w * 0.53)
	for side in FootPlant.SIDES:
		var upper := sk.find_bone("upperarm_" + side)
		var lower := sk.find_bone("lowerarm_" + side)
		var wrist := sk.find_bone("hand_" + side)
		var arm := sk.get_bone_global_pose(upper)
		var forearm := sk.get_bone_global_pose(lower)
		var hand := sk.get_bone_global_pose(wrist)
		var out := across if side == "l" else -across
		var target := pocket + out * 0.095
		var a := arm.origin.distance_to(forearm.origin)
		var b := forearm.origin.distance_to(hand.origin)
		var elbow := PoseBaker.bend(arm.origin, target, a, b, Vector3.DOWN + out * 0.42)
		var shoulder_turn := Quaternion((forearm.origin - arm.origin).normalized(), (elbow - arm.origin).normalized())
		var forearm_turn := Quaternion((hand.origin - forearm.origin).normalized(), (target - elbow).normalized())
		arm.basis = Basis(Quaternion.IDENTITY.slerp(shoulder_turn, gather)) * arm.basis
		sk.set_bone_global_pose(upper, arm)
		forearm.origin = sk.get_bone_global_pose(lower).origin
		forearm.basis = Basis(Quaternion.IDENTITY.slerp(forearm_turn, gather)) * forearm.basis
		sk.set_bone_global_pose(lower, forearm)


func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	var head := sk.find_bone("Head")
	if head < 0:
		return
	var lean := angles.x + gesture.x
	if angles != Vector3.ZERO or lean != 0.0:
		var spine := sk.find_bone("spine_01")
		var chest := sk.get_bone_global_pose(spine)
		chest.basis = Basis(Vector3.BACK, angles.z) * Basis(Vector3.RIGHT, lean) * chest.basis
		sk.set_bone_global_pose(spine, chest)
	var turn := drive.y
	if drive.x > 0.0:
		var left := sk.get_bone_global_pose(sk.find_bone("calf_l")).origin
		var right := sk.get_bone_global_pose(sk.find_bone("calf_r")).origin
		# +X is the player's left. When that knee comes forward the
		# opposite shoulder leads. Roll into the high arm on each stride.
		turn = drive.x * clampf((left.z - right.z) / 0.47, -1.0, 1.0)
	if turn != 0.0:
		var upper := sk.find_bone("spine_03")
		var shoulders := sk.get_bone_global_pose(upper)
		shoulders.basis = Basis(Vector3.UP, turn) * Basis(Vector3.BACK, -turn * 0.32) * shoulders.basis
		sk.set_bone_global_pose(upper, shoulders)
	if gather > 0.0:
		_gather_hands(sk)
	elif gesture.w != 0.0:
		# Swing both arms from the shoulder and fold at the elbows.
		# Preserve the captured wrist rotations and finger curl.
		for side in FootPlant.SIDES:
			for joint in ["upperarm_", "lowerarm_"]:
				var idx := sk.find_bone(joint + side)
				var arm := sk.get_bone_global_pose(idx)
				var lift := gesture.w * (0.58 if joint == "upperarm_" else 1.0)
				arm.basis = Basis(Vector3.RIGHT, -lift) * arm.basis
				sk.set_bone_global_pose(idx, arm)
	var face := sk.get_bone_global_pose(head)
	# Counter the lean to keep the eyes near level.
	face.basis = Basis(Vector3.BACK, turn * 0.32) * Basis(Vector3.UP, angles.y + gesture.z - turn) * face.basis
	face.basis = Basis(Vector3.BACK, -angles.z * 0.65) * Basis(Vector3.RIGHT, gesture.y - lean * 0.7) * face.basis.scaled(Vector3.ONE * HEAD_SCALE)
	sk.set_bone_global_pose(head, face)
