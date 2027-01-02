extends SceneTree
## Sample the final posed wrists, after the feet, arm IK and grip have all
## taken effect. Run with -s tests/check_wrist_fit.gd [-- --web-playtest].
const DRIVE_STEPS := 50

var _worst_bend := 0.0
var _worst_side := 0.0
var _worst_grip := 0.0
var _samples := 0
var _max_retreat := 0.0
var _min_drive := 180.0
var _min_contact := 180.0
var _min_inside := 180.0


func _initialize() -> void:
	call_deferred("_check")


func _check() -> void:
	var actor := ActorView.new()
	root.add_child(actor)
	actor.setup(Color.WHITE, "")
	var bat := Node3D.new()
	root.add_child(bat)
	for lefty: bool in [false, true]:
		var side := -1.0 if lefty else 1.0
		actor.set_lefty(lefty)
		for style: StringName in BattingStyles.ORDER:
			actor.style = style
			actor.position = MatchView.BATTER_SPOT
			actor.position.x = (actor.position.x - BattingStyles.off_plate(style)) * side
			actor.face(actor.position + Vector3.RIGHT * side)
			for aim: Vector2 in [Vector2(0, 0.78), Vector2(-side * 0.235, 0.80),
					Vector2(-0.26, 0.48), Vector2(0.26, 0.48),
					Vector2(-0.26, 1.10), Vector2(0.26, 1.10)]:
				_check_swing(actor, bat, aim, side)
			# An early press used to fold the arm while reaching away.
			_check_swing(actor, bat, Vector2(side * 0.26, 1.10), side, 0.80)
	actor.free()
	bat.free()
	print("Wrist samples %d, max bend %.1f deg, deviation %.1f deg, grip error at contact %.2f mm" %
		[_samples, _worst_bend, _worst_side, _worst_grip * 1000.0])
	print("Minimum elbow angles in degrees, drive %.2f, contact %.1f, inside slap swing %.1f" %
		[_min_drive, _min_contact, _min_inside])
	print("Maximum rearward elbow travel during drive %.1f cm" % (_max_retreat * 100.0))
	var grips := _worst_bend < 50.0 and _worst_side < 32.5 and _worst_grip < 0.015
	var elbows := _min_drive > 37.0 and _min_contact > 58.0 and _min_inside > 50.0 and _min_inside < 180.0
	quit(0 if _samples == 84 * 2 * (11 + DRIVE_STEPS + 1 + 20) and grips and elbows and _max_retreat < 0.06 else 1)


func _check_swing(actor: ActorView, bat: Node3D, aim: Vector2, side: float, approach := 1.0) -> void:
	var profile := {"tilt": 32.0, "attack_lift": 10.0, "attack_yaw": 0.0}
	var ball := SwingPath.contact_point(profile, aim, side)
	var path := SwingPath.build(SwingPath.for_pitch(profile, aim, side), ball, side,
		Vector3(0, 2, 1), Vector3.UP, MatchView.DRIVE_SECONDS, 72.0)
	var choke := float(BattingStyles.BAT[actor.style]["choke"])
	var front := "r" if side < 0 else "l"
	var sk := actor._skeleton
	# On an early press allow the elbow to drop while the front foot
	# is still striding. Compare travel once the hitter has planted.
	var planted_at := 0.4 if approach < 1.0 else 0.2
	var forward_peak := -INF
	actor.track_pitch(BattingStyles.read_pitch(aim, side < 0), ball)
	# Sample the drive finely enough to catch a reversal just before
	# contact. Keep the original approach and follow-through cadence.
	for i in range(-11, DRIVE_STEPS + 21):
		var u := clampf(float(i) / DRIVE_STEPS, 0.0, 1.0) + maxi(0, i - DRIVE_STEPS) / 10.0
		var elapsed := (u - 1.0) * path.to_contact
		var finish := 1.0 - BattingStyles.CONTACT_AT
		var v := clampf(elapsed / (MatchView.SWING_TIME * finish), 0.0, 1.0)
		var p := BattingStyles.CONTACT_AT * minf(u, 1.0) + finish * v * (0.5 + 0.5 * v)
		if i == -11:
			actor.animate(ActorView.Pose.BAT_STANCE, 0.016)
		elif i < 0:
			actor.animate(ActorView.Pose.APPROACH, 0.016, 0.0, false, approach * (i + 11) / 10.0)
		else:
			actor.animate(ActorView.Pose.SWING, 0.016, 0.0, false, p)
		actor._plant._process_modification_with_delta(0.0)
		var fit := path.through_zone(u * path.to_contact, side, choke)
		var w := smoothstep(0.24, 0.94, u) * (1.0 - smoothstep(0, MatchView.PATH_RELEASE, elapsed))
		var solo := bool(BattingStyles.BAT[actor.style]["one_hand"]) and p > BattingStyles.ONE_HAND_RELEASE
		actor.grip_bat(bat, -fit.basis.z, MatchView.SWING_GRIP, solo, choke, fit.origin, w)
		actor._grip_ik._process_modification_with_delta(0.0)
		for arm: String in ["l", "r"]:
			var hand := sk.find_bone("hand_" + arm)
			var g := sk.get_bone_global_pose(hand)
			var elbow := sk.get_bone_global_pose(sk.find_bone("lowerarm_" + arm)).origin
			# A good grip can still double the arm back on itself.
			# Measure the interior angle at the elbow during the drive.
			if u >= 0.4 and u <= 1.0:
				var shoulder := sk.get_bone_global_pose(sk.find_bone("upperarm_" + arm)).origin
				var angle := rad_to_deg((shoulder - elbow).angle_to(g.origin - elbow))
				_min_drive = minf(_min_drive, angle)
				if i == DRIVE_STEPS:
					_min_contact = minf(_min_contact, angle)
				if actor.style == &"slap" and arm != front and is_equal_approx(aim.x * side, -0.235):
					_min_inside = minf(_min_inside, angle)
			# During the turn the elbow can reach toward an outside pitch,
			# but it shouldn't slide back past the rotating shoulder.
			if arm != front and u >= planted_at and u <= 1.0:
				var shoulder := sk.get_bone_global_pose(sk.find_bone("upperarm_" + arm)).origin
				var other := sk.get_bone_global_pose(sk.find_bone("upperarm_" + front)).origin
				var neck := sk.get_bone_global_pose(sk.find_bone("neck_01")).origin
				var spine := sk.get_bone_global_pose(sk.find_bone("spine_01")).origin
				var forward := ((other - shoulder) * side).cross(neck - spine).normalized()
				var depth := (elbow - shoulder).dot(forward)
				forward_peak = maxf(forward_peak, depth)
				_max_retreat = maxf(_max_retreat, forward_peak - depth)
			var bend := rad_to_deg(g.basis.y.angle_to(g.origin - elbow))
			var f := sk.get_bone_rest(hand).basis.orthonormalized().inverse() * Basis(sk.get_bone_pose_rotation(hand)).y
			_worst_side = maxf(_worst_side, absf(rad_to_deg(atan2(f.z, f.y))))
			_worst_bend = maxf(_worst_bend, bend)
			_samples += 1
			if i == DRIVE_STEPS:
				var grip := choke + BatGrip.KNOB_ROOM + (0.0 if arm == front else MatchView.SWING_GRIP)
				var palm := sk.global_transform * actor._grip_ik._grip_point(sk, arm)
				_worst_grip = maxf(_worst_grip, palm.distance_to(bat.global_position - bat.global_basis.z * grip))
	actor.grip_bat(null)
	actor.reset_pose()
