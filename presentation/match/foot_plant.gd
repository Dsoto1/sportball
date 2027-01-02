class_name FootPlant
extends SkeletonModifier3D
## Keeps each foot on the field's surface where it stands. The actor is
## lifted by the ground height under its own root (FieldLayout); on a
## slope (the mound) one foot is then too high or too low: this reaches
## that leg (two-bone IK, knee bending the way the animation bent it) so
## the foot lands on the surface right under it, its angle unchanged.
## A pitcher's back foot stays on the rubber and his stride foot comes
## down on the slope toward home. Visual only.

## Horizontal travel per clip cycle (skeleton metres). Y carries the
## signed bank into a turn. Replays supply the recorded vector directly.
var travel := Vector3.ZERO
var player: AnimationPlayer

const SIDES := ["l", "r"]
## Below this (m) a foot is left as the animation put it.
const TOLERANCE := 0.004
## Each foot's height over the surface under it after planting (tools read it).
var last_gap := {}
## Only the browser profile supplies a shadow. Use the final ankle
## positions so the oval follows walk-ups, strides and planted feet.
var shadow: MeshInstance3D
## Pin feet near the ground down onto it (the pitcher: his stride foot stays
## planted from landing through the follow-through, his back toe drags on
## the dirt). Off for everyone else, whose strides lift feet on purpose.
var pin := false
## A foot whose ball is lower than this over the surface is pinned (m).
const PIN_BELOW := 0.25
## The ball of a planted foot sits this far up its bone (rest height).
const BALL_REST := 0.015


func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	var xf := sk.global_transform
	if delivery >= 0.0:
		_pitch_stance(sk, xf)
		return
	if batting >= 0.0:
		_batting_stance(sk, xf)
		return
	var root_world := xf.origin
	if travel != Vector3.ZERO and player != null and player.current_animation_length > 0.0:
		_stride(sk, xf, player.current_animation_position / player.current_animation_length)
		return
	# Flat web turf: no slope or pin adjustment. Keep the live ankle
	# shadow without solving two legs or allocating target dictionaries.
	if shadow != null and not pin and root_world.distance_squared_to(FieldLayout.MOUND_CENTER) > 36.0:
		var left_at := xf * sk.get_bone_global_pose(sk.find_bone("foot_l")).origin
		var right_at := xf * sk.get_bone_global_pose(sk.find_bone("foot_r")).origin
		shadow.global_transform = shadow_transform(left_at, right_at)
		return
	var base := FieldLayout.ground_height(root_world)
	var inv := xf.basis.inverse()
	var targets := {}
	var shortfall := 0.0
	for side: String in SIDES:
		var foot := sk.find_bone("foot_" + side)
		if foot < 0:
			continue
		var at := sk.get_bone_global_pose(foot).origin
		var lift := FieldLayout.ground_height(xf * at) - base
		if pin:
			# How far the ball of the foot hangs over the ground where it is.
			var ball := xf * sk.get_bone_global_pose(sk.find_bone("ball_" + side)).origin
			var hang := ball.y - FieldLayout.ground_height(ball) - BALL_REST
			if hang > 0.0 and hang < PIN_BELOW:
				lift = -hang
			elif hang <= 0.0:
				lift = -hang
			else:
				lift = 0.0
		targets[side] = at + inv * Vector3(0.0, lift, 0.0)
		# A leg already near straight can't reach down the slope: the hips
		# come down by what it lacks (a lunge onto the downhill foot).
		var thigh := sk.get_bone_global_pose(sk.find_bone("thigh_" + side)).origin
		var calf := sk.get_bone_global_pose(sk.find_bone("calf_" + side)).origin
		var reach := (thigh.distance_to(calf) + calf.distance_to(at)) * 0.985
		shortfall = maxf(shortfall, thigh.distance_to(targets[side]) - reach)
	if shortfall > 0.0:
		var pelvis := sk.find_bone("pelvis")
		var p := sk.get_bone_pose_position(pelvis)
		var parent := sk.get_bone_global_pose(sk.get_bone_parent(pelvis)).basis
		sk.set_bone_pose_position(pelvis, p + parent.inverse() * (inv * Vector3(0.0, -shortfall * 1.05, 0.0)))
	var left := Vector3.ZERO
	for side: String in targets:
		var foot := sk.find_bone("foot_" + side)
		var now := sk.get_bone_global_pose(foot)
		if now.origin.distance_to(targets[side]) > TOLERANCE:
			_reach(sk, side, targets[side], now.basis)
		var placed := xf * sk.get_bone_global_pose(foot).origin
		if shadow != null:
			if side == "l":
				left = placed
			elif targets.has("l"):
				shadow.global_transform = shadow_transform(left, placed)
			continue
		var ball := xf * sk.get_bone_global_pose(sk.find_bone("ball_" + side)).origin
		last_gap[side] = [snappedf(placed.y - FieldLayout.ground_height(placed), 0.001), snappedf(ball.y - FieldLayout.ground_height(ball), 0.001)]


# Both run clips land left at phase zero. For a short
# stretch of each step the cleat moves back exactly as fast as the field
# moves past the player. Compute it from phase so a seek has no history.
const TOE := Vector3(0, -0.104, 0.168)
const HEEL := Vector3(0, -0.104, -0.063)


# Negative outside a captured delivery. Use the pitch clock for contact
# instead of pinning an airborne toe just because it passes near the dirt.
var delivery := -1.0


func _pitch_stance(sk: Skeleton3D, xf: Transform3D) -> void:
	var lead := _pitch_leg(sk, xf, "r" if lefty else "l", true)
	var rear := _pitch_leg(sk, xf, "l" if lefty else "r", false)
	if shadow != null:
		shadow.global_transform = shadow_transform(lead, rear)


func _pitch_leg(sk: Skeleton3D, xf: Transform3D, side: String, lead: bool) -> Vector3:
	var bone := sk.find_bone("foot_" + side)
	var ankle := sk.get_bone_global_pose(bone)
	var rest := sk.get_bone_global_rest(bone).basis
	var rot := ankle.basis * rest.inverse()
	var raw := ankle.origin + rot * TOE
	var sign_x := -1.0 if lefty else 1.0
	var planted := Vector3(-sign_x * 0.23, 0, -0.06)
	var yaw := -sign_x * 1.51
	var lift := 0.0
	var lock := 1.0
	if lead:
		var land := smoothstep(0.67, 0.85, delivery)
		lock = 1.0 - smoothstep(0.025, 0.19, delivery) + land
		planted = Vector3(-sign_x * 0.21, 0, 0.43).lerp(Vector3(sign_x * 0.026, 0, 1.12), land)
		yaw = lerpf(-1.17, 0.12, land) * sign_x
		# Close the stride toward the plate instead of sweeping outside
		# the mound. Preserve the capture's knee height.
		raw.x *= 1.0 - 0.24 * smoothstep(0.44, 0.70, delivery)
		raw.y += 0.048 * smoothstep(0.60, 0.76, delivery)
	else:
		# Roll over the studs at push-off, then let the rear leg swing
		# free around the hip. Settle it back on the dirt on recovery.
		var roll := smoothstep(0.73, 1.01, delivery)
		lift = 0.64 * roll
		lock = 1.0 - smoothstep(0.95, 1.075, delivery)
	# Use the real rubber in play, and an equivalent mark relative to
	# the actor when previewing the same motion on flat ground.
	if xf.origin.distance_squared_to(FieldLayout.MOUND_CENTER) < 9.0:
		planted.z += FieldLayout.RUBBER_FRONT_Z
	else:
		planted.z -= 0.224
		planted = xf.origin + xf.basis.orthonormalized() * planted
	planted.y = FieldLayout.ground_height(planted)
	var mount := Basis(Vector3.UP, yaw)
	# Tilt the lead sole down the slope to avoid floating the toe.
	if lead:
		var heel_at := planted + xf.basis * (mount * (HEEL - TOE))
		lift = atan2(FieldLayout.ground_height(heel_at) - planted.y, (TOE.z - HEEL.z) * xf.basis.y.length())
	mount *= Basis(Vector3.RIGHT, lift)
	rot = rot.orthonormalized().slerp(mount, lock)
	var at := raw.lerp(xf.affine_inverse() * planted, lock) - rot * TOE
	var toe := xf * (at + rot * TOE)
	var heel := xf * (at + rot * HEEL)
	var gap := minf(toe.y - FieldLayout.ground_height(toe), heel.y - FieldLayout.ground_height(heel))
	var settle := 0.0 if lead else smoothstep(1.36, 1.50, delivery)
	at.y -= minf(gap, gap * settle) / xf.basis.y.length()
	_reach(sk, side, at, rot * rest)
	var placed := xf * sk.get_bone_global_pose(bone).origin
	if shadow == null:
		var ball := xf * sk.get_bone_global_pose(sk.find_bone("ball_" + side)).origin
		last_gap[side] = [snappedf(placed.y - FieldLayout.ground_height(placed), 0.001), snappedf(ball.y - FieldLayout.ground_height(ball), 0.001)]
	return placed


# Capture phase in the box. 0..1 is the approach, 1..2 the swing.
# Negative disables the solve for other plays.
var batting := -1.0
var stride_read := Vector2.ZERO
var swing_read := Vector2.ZERO
var lefty := false
var settle := 0.0
var recover := 0.0
var style: StringName = &"classic"


func _batting_stance(sk: Skeleton3D, xf: Transform3D) -> void:
	# In this skeleton +Z faces the plate, +X the pitcher for a righty.
	# Compress into a low pitch and cover the outside corner with the
	# hips and shoulders. Leave the stance neutral until the ball moves.
	var coil := maxf(smoothstep(0.06, 0.58, batting), smoothstep(0.0, 1.0, recover))
	var land := smoothstep(0.74, 1.04, batting)
	var drive := smoothstep(0.95, 1.0 + BattingStyles.CONTACT_AT, batting)
	var press := lerpf(0.022 + 0.018 * settle, 0.056, coil) + 0.005 * land
	var side := -1.0 if lefty else 1.0
	var shift := Vector3(-side * 0.028 * coil * (1.0 - land) * (1.0 - recover), -press, 0) * (1.0 - drive)
	var read := stride_read.lerp(swing_read, smoothstep(1.05, 1.18, batting))
	var carry := 1.0 - smoothstep(1.24, 1.88, batting)
	var load := maxf(smoothstep(0.50, 0.95, batting), smoothstep(0.0, 1.0, recover))
	var reach := read * carry * (0.50 * load + 0.50 * drive)
	# Set the legs as the stride lands. The hands can follow a late
	# break faster than the hips, so leave some weight in the plant.
	var brace := smoothstep(1.05, 1.22, batting)
	var height := lerpf(stride_read.y, swing_read.y, 0.75 * brace) * load * carry
	var high := maxf(height, 0.0)
	var low := maxf(-height, 0.0)
	var slap := style == &"slap"
	var squat := low * lerpf(0.150 if slap else 0.115, 0.134, brace)
	# Sit before driving up to the high ball. Ease off as the lead
	# leg straightens so the heel stays down through extension.
	var extend := 1.0 - smoothstep(1.0 + BattingStyles.CONTACT_AT, 1.39, batting)
	var rise := high * lerpf(-0.020, 0.012 * extend, brace)
	# The slap capture sinks through contact. Help the front leg
	# extend, then hand the finish back to the capture as it rises.
	if slap:
		rise += (0.052 * high + 0.035 * low) * brace * (1.0 - smoothstep(1.24, 1.60, batting))
	shift += Vector3(-side * 0.033 * reach.x, rise - squat, 0.054 * reach.x - 0.018 * low)
	var pelvis := sk.find_bone("pelvis")
	var parent := sk.get_bone_global_pose(sk.get_bone_parent(pelvis)).basis
	sk.set_bone_pose_position(pelvis, sk.get_bone_pose_position(pelvis) + parent.inverse() * shift)
	if not reach.is_zero_approx():
		_turn_batter(sk, side, read.x, reach, drive, carry)
	var front := _batting_leg(sk, "r" if lefty else "l", side, true, shift, height)
	var back := _batting_leg(sk, "l" if lefty else "r", side, false, shift, height)
	if shadow != null:
		shadow.global_transform = shadow_transform(xf * front, xf * back)


func _turn_batter(sk: Skeleton3D, side: float, across: float, reach: Vector2, drive: float, carry: float) -> void:
	# The belt starts the turn as the stride lands. Clear space for a
	# tight pitch, or stay closed and let the ball travel deeper away.
	var inside := maxf(-across, 0.0)
	var away := maxf(across, 0.0)
	var hip_drive := smoothstep(0.93, 1.16, batting) * (1.0 - smoothstep(1.33, 1.86, batting))
	var yaw := side * (0.21 * inside - 0.14 * away) * hip_drive
	# On a low pitch drive the back knee under the lifted front hip.
	var tilt := side * 0.16 * maxf(-reach.y, 0.0) * drive
	var hips := Basis(Vector3.BACK, tilt) * Basis(Vector3.UP, yaw)
	if not is_zero_approx(yaw) or not is_zero_approx(tilt):
		_turn_bone(sk, "pelvis", hips)
	# The chest follows the hips. Subtract their turn so the shoulders
	# still meet the pitch and the eyes stay steady over the front side.
	var pull := inside * smoothstep(1.14, 1.31, batting) * carry
	var turn := Basis(Vector3.UP, side * (0.09 * pull - reach.x * (0.09 + 0.16 * drive)))
	var lean := 0.04 * maxf(reach.x, 0.0) * drive
	var hinge := Basis(Vector3.RIGHT, 0.13 * reach.x - 0.18 * reach.y + lean)
	var rotation := turn * hinge * Basis(Vector3.BACK, -side * 0.15 * maxf(-reach.y, 0.0))
	_turn_bone(sk, "spine_01", rotation * hips.inverse())
	_turn_bone(sk, "neck_01", Basis.IDENTITY.slerp(rotation.inverse(), 0.74))
	# Keep the rear shoulder back as the hips clear an inside pitch.
	# Higher hands need more room. Release it into the follow-through.
	var axis := Vector3(0, 1, 0.34).normalized()
	if inside > 0.0 and batting > 1.08 and batting < 1.35:
		var contact := 1.0 + BattingStyles.CONTACT_AT
		var hold := smoothstep(1.08, contact, batting) * (1.0 - smoothstep(contact, 1.35, batting))
		var tuck := inside * (0.10 + 0.13 * maxf(reach.y, 0.0)) * hold
		_turn_bone(sk, "clavicle_l" if lefty else "clavicle_r", Basis(axis, -side * tuck))
	# Reach around the ribs on an outside pitch, with the back
	# shoulder following the lead through extension.
	if away > 0.0 and batting > 1.04 and batting < 1.62:
		var extend := away * (1.0 - smoothstep(1.29, 1.62, batting))
		var lead := 0.20 * extend * smoothstep(1.04, 1.23, batting)
		var trail := 0.32 * extend * smoothstep(1.10, 1.25, batting)
		# The lower rear shoulder rolls forward as the arms unfold.
		_turn_bone(sk, "clavicle_r" if lefty else "clavicle_l", Basis(Vector3.UP, -side * lead))
		_turn_bone(sk, "clavicle_l" if lefty else "clavicle_r", Basis(axis, side * trail))


func _turn_bone(sk: Skeleton3D, bone: String, turn: Basis) -> void:
	var index := sk.find_bone(bone)
	var parent := sk.get_bone_global_pose(sk.get_bone_parent(index)).basis
	var basis := parent.inverse() * turn * sk.get_bone_global_pose(index).basis
	sk.set_bone_pose_rotation(index, basis.orthonormalized().get_rotation_quaternion())


func _batting_leg(sk: Skeleton3D, side: String, direction: float, lead: bool, shift: Vector3, height: float) -> Vector3:
	var foot := sk.find_bone("foot_" + side)
	var ankle := sk.get_bone_global_pose(foot)
	var rest := sk.get_bone_global_rest(foot).basis
	var rot := ankle.basis * rest.inverse()
	# Keep the captured toe-out. Roll over the rear studs as the hips
	# clear, leaving the front sole flat through extension.
	var flat := Basis.looking_at(-rot.z.slide(Vector3.UP).normalized(), Vector3.UP)
	# The big power capture carries the hips farther toward the pitcher.
	# Set its pivot closer in so the back leg can reach through the finish.
	var power := style in [&"wrap", &"leg_kick"]
	var rear := 0.205 if power else 0.295
	var toe := Vector3(direction * -rear, 0.0, 0.19)
	if lead:
		var lift := smoothstep(0.14, 0.42, batting)
		var land := maxf(smoothstep(0.80, 1.025, batting), smoothstep(0.15, 0.85, recover))
		var free := lift * (1.0 - land)
		var captured := ankle.origin - shift + rot * TOE
		var feet: Dictionary = BattingStyles.FEET[style]
		var open := deg_to_rad(float(feet["open"]))
		var width := float(feet["width"]) / sk.global_basis.x.length()
		var stride := float(feet["stride"]) * 0.5
		var start := width * cos(open) - rear
		var forward := 0.224 - 0.5 * width * sin(open)
		toe = Vector3(direction * lerpf(start, minf(start + stride, 0.49), land), 0.0, lerpf(forward, 0.224, land))
		toe.z += 0.056 * stride_read.x * land
		toe.x -= direction * 0.028 * stride_read.y * land
		toe = toe.lerp(captured, free)
		toe.y = free * (0.042 + maxf(captured.y, 0.0)) + 0.036 * sin(PI * recover)
		rot = flat.slerp(rot, free)
		var pivot := Basis(Vector3.UP, direction * deg_to_rad(BattingStyles.LEAD_TOE - stride_read.x * 10.0))
		rot = rot.slerp(pivot, land)
	else:
		var roll := smoothstep(1.025, 1.24, batting)
		var finish := smoothstep(1.21, 1.70, batting)
		# Push off the rear studs on high pitches. Stay closer to the
		# dirt down low, then roll through the same finish.
		var pivot := (0.74 if power else 0.50) + 0.13 * height * (1.0 - finish)
		rot = flat * Basis(Vector3.RIGHT, pivot * roll + 0.31 * finish)
	var target := toe - rot * TOE
	_reach(sk, side, target, rot * rest)
	return target


static func planted_foot(phase: float, side: float, cycle: Vector3) -> Transform3D:
	var outside := maxf(0.0, -side * cycle.y)
	var yaw := side * (0.055 + 0.12 * outside)
	var roll := -0.12 * (1.0 - smoothstep(-0.025, 0.04, phase)) + 0.75 * smoothstep(0.056, 0.236, phase)
	var rotation := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, roll)
	var toe := rotation * TOE
	var heel := rotation * HEEL
	# During heel strike hold the heel, then pivot about the toe.
	var lever := TOE if roll >= 0.0 else HEEL
	var flat := Basis(Vector3.UP, yaw) * lever
	var at := Vector3(side * (0.092 + 0.075 * outside), 0, -0.046)
	at += Vector3(cycle.x, 0, cycle.z) * (0.098 - phase)
	at += flat - rotation * lever
	at.y = -minf(toe.y, heel.y)
	return Transform3D(rotation, at)


static func weight_shift(phase: float, bank: float) -> Vector3:
	var support := cos(TAU * (phase - 0.10))
	var load := pow(maxf(0.0, (absf(support) - 0.52) / 0.48), 2.0)
	# Sink into the outside leg, then push the hips into the cut.
	return Vector3(0.025 * support + 0.047 * bank, -0.025 * load - absf(bank) * (0.025 + 0.041 * load), 0)


func _stride(sk: Skeleton3D, xf: Transform3D, phase: float) -> void:
	var pelvis := sk.find_bone("pelvis")
	# The right foot hits one source frame later in the 24-frame
	# sprint. Follow the captured phase into recovery on that side.
	var lag := 1.0 / 24.0 if player.current_animation == "Sprint" else 0.0
	var hip := sk.get_bone_global_pose(pelvis)
	hip.origin += weight_shift(phase - lag * 0.5, travel.y)
	sk.set_bone_global_pose(pelvis, hip)
	var left := _step_leg(sk, xf, "l", 1.0, fposmod(phase + 0.25, 1.0) - 0.25)
	var right := _step_leg(sk, xf, "r", -1.0, fposmod(phase + 0.75 - lag, 1.0) - 0.25)
	if shadow != null:
		shadow.global_transform = shadow_transform(left, right)


func _step_leg(sk: Skeleton3D, xf: Transform3D, side: String, sign_x: float, phase: float) -> Vector3:
	var foot := sk.find_bone("foot_" + side)
	var ankle := sk.get_bone_global_pose(foot)
	var blend := smoothstep(-0.115, 0.014, phase) * (1.0 - smoothstep(0.192, 0.30, phase))
	var at := ankle.origin
	var stride := Vector2(travel.x, travel.z).length()
	var extension := smoothstep(0.15, 3.5, stride)
	# Don't kick a full metre behind the hips during a slow shuffle.
	at.z *= lerpf(0.43, 1.0, extension)
	at.y = lerpf(0.22, at.y, 0.60 + 0.40 * extension)
	if blend > 0.0:
		var step := planted_foot(phase, sign_x, travel)
		var rest := sk.get_bone_global_rest(foot).basis
		# Captured ankles can inherit a small amount of scale. Blend
		# rotations only so the cleat stays stable through toe-off.
		var from := ankle.basis.orthonormalized()
		var rotation := from.slerp((step.basis * rest).orthonormalized(), blend)
		at = at.lerp(step.origin, blend)
		# Meet the mound at the supporting end of the sole, even
		# during the ease into heel strike and out of toe-off.
		var basis := rotation * rest.inverse()
		var toe := xf * (at + basis * TOE)
		var heel := xf * (at + basis * HEEL)
		var gap := minf(toe.y - FieldLayout.ground_height(toe), heel.y - FieldLayout.ground_height(heel))
		at.y -= minf(gap, gap * blend) / xf.basis.y.length()
		_reach(sk, side, at, rotation)
		# Project the shadow toward the front studs at push-off.
		return xf * (at + basis * TOE * blend * (0.40 + 0.52 * smoothstep(0.06, 0.19, phase)))
	else:
		# Fold the heel on recovery and bring the knee through faster
		# during a cut. A short shuffle keeps the feet under the hips.
		var lift := smoothstep(0.30, 0.54, phase) * (1.0 - smoothstep(0.60, 0.75, phase))
		at.y += lift * (0.041 + 0.041 * absf(travel.y))
		at.z += 0.065 * lift * extension
		_reach(sk, side, at, ankle.basis)
	return xf * sk.get_bone_global_pose(foot).origin


static func shadow_transform(left: Vector3, right: Vector3) -> Transform3D:
	var middle := (left + right) * 0.5
	var height := FieldLayout.ground_height(middle)
	var up := FieldLayout.ground_normal(middle) if height > 0.0 else Vector3.UP
	middle.y = height + 0.034  # clear the warning track
	var across := (left - right).slide(up)
	var spread := across.length()
	across = across / spread if spread > 0.01 else Vector3.RIGHT
	var depth := across.cross(up).normalized()
	return Transform3D(Basis(across * (spread + 0.86), up, depth * 0.8), middle)


func _reach(sk: Skeleton3D, side: String, target: Vector3, foot_basis: Basis) -> void:
	var thigh := sk.find_bone("thigh_" + side)
	var calf := sk.find_bone("calf_" + side)
	var foot := sk.find_bone("foot_" + side)
	var gt := sk.get_bone_global_pose(thigh)
	var gc := sk.get_bone_global_pose(calf)
	var gf := sk.get_bone_global_pose(foot)
	var s := gt.origin
	var a := s.distance_to(gc.origin)
	var b := gc.origin.distance_to(gf.origin)
	var to := target - s
	var d := clampf(to.length(), absf(a - b) + 0.001, a + b - 0.001)
	var u := to.normalized()
	# The knee bends where the animation had it bend.
	var bend := (gc.origin - s) - u * (gc.origin - s).dot(u)
	if bend.length() < 0.001:
		bend = Vector3(0, 0, 1) - u * u.z
	bend = bend.normalized()
	var cos_a := clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)
	var knee := s + u * a * cos_a + bend * a * sqrt(1.0 - cos_a * cos_a)
	var parent_g := sk.get_bone_global_pose(sk.get_bone_parent(thigh))
	var new_thigh := Basis(Quaternion((gc.origin - s).normalized(), (knee - s).normalized())) * gt.basis
	sk.set_bone_pose_rotation(thigh, (parent_g.basis.inverse() * new_thigh).get_rotation_quaternion())
	var calf_t := Transform3D(new_thigh, s) * sk.get_bone_pose(calf)
	var foot_at := calf_t * sk.get_bone_pose(foot).origin
	var new_calf := Basis(Quaternion((foot_at - calf_t.origin).normalized(), (s + u * d - calf_t.origin).normalized())) * calf_t.basis
	sk.set_bone_pose_rotation(calf, (new_thigh.inverse() * new_calf).get_rotation_quaternion())
	sk.set_bone_pose_rotation(foot, (new_calf.inverse() * foot_basis).get_rotation_quaternion())
