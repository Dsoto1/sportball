extends TestCase
## The captured batting clips (MixamoRetarget): baked onto the players'
## skeleton, the lefty clip an exact mirror of the righty one, both hands
## at a grip's distance, and no elbow or forearm inside the body.

func _rig() -> Skeleton3D:
	var model: Node3D = ActorView.BODY.instantiate()
	return model.find_child("Skeleton3D") as Skeleton3D


func _pose_at(sk: Skeleton3D, anim: Animation, t: float) -> Dictionary:
	for tr in anim.get_track_count():
		var bone := sk.find_bone(String(anim.track_get_path(tr).get_concatenated_subnames()))
		if anim.track_get_type(tr) == Animation.TYPE_ROTATION_3D:
			sk.set_bone_pose_rotation(bone, anim.rotation_track_interpolate(tr, t))
		elif anim.track_get_type(tr) == Animation.TYPE_POSITION_3D:
			sk.set_bone_pose_position(bone, anim.position_track_interpolate(tr, t))
	return MixamoRetarget._globals(sk)


func test_lefty_is_the_righty_mirrored() -> void:
	if not BaseballMoves.has_mocap():
		return
	var sk := _rig()
	var right := MixamoRetarget.bake("Baseball_Hit", sk, 1.12, 1.75)
	var left := MixamoRetarget.bake("Baseball_Hit", sk, 1.12, 1.75, false, true)
	check(right != null and left != null, "the swing bakes both ways")
	for t: float in [0.0, 0.1, 0.18, 0.3, 0.5]:
		var r := _pose_at(sk, right, t)
		var hr: Vector3 = (r[sk.find_bone("hand_r")] as Transform3D).origin
		var l := _pose_at(sk, left, t)
		var hl: Vector3 = (l[sk.find_bone("hand_l")] as Transform3D).origin
		check(hl.distance_to(Vector3(-hr.x, hr.y, hr.z)) < 0.02, "t=%.2f: the lefty's left hand mirrors the righty's right (%s vs %s)" % [t, hl, hr])
	sk.get_parent().get_parent().free()


func test_captured_swing_keeps_the_arms_off_the_body() -> void:
	if not BaseballMoves.has_mocap():
		return
	var sk := _rig()
	var swing := MixamoRetarget.bake("Baseball_Hit", sk, 0.0, 1.75)
	var t := 0.0
	while t <= swing.length:
		var g := _pose_at(sk, swing, t)
		var o := func(b: String) -> Vector3: return (g[sk.find_bone(b)] as Transform3D).origin
		var across: Vector3 = (o.call("upperarm_l") - o.call("upperarm_r")).normalized()
		var up: Vector3 = (o.call("neck_01") - o.call("spine_01")).normalized()
		var torso := [o.call("spine_01"), o.call("neck_01"), across, across.cross(up).normalized()]
		for side in ["l", "r"]:
			var e: Vector3 = o.call("lowerarm_" + side)
			var w: Vector3 = o.call("hand_" + side)
			var c := minf(PoseBaker.torso_clearance(e, torso), PoseBaker.torso_clearance((e + w) * 0.5, torso))
			check(c > 0.6, "t=%.2f: %s elbow/forearm off the body (%.2f)" % [t, side, c])
		t += 1.0 / 15.0
	sk.get_parent().get_parent().free()


## Squared to bunt, his hips and shoulders turn from side-on (stance) to
## facing the pitcher: the hip line (left minus right thigh) ends near
## 180 degrees; a lefty's, reflected left for right, near 0.
func test_bunt_squares_to_the_pitcher() -> void:
	if not BaseballMoves.has_mocap():
		return
	var sk := _rig()
	for lefty: bool in [false, true]:
		var anim := MixamoRetarget.bake("Baseball_Bunt", sk, BaseballMoves.BUNT_FROM, BaseballMoves.BUNT_TO, false, lefty, BaseballMoves.BAT_YAW)
		var g := _pose_at(sk, anim, anim.length)
		var hips: Vector3 = (g[sk.find_bone("thigh_l")] as Transform3D).origin - (g[sk.find_bone("thigh_r")] as Transform3D).origin
		var yaw := rad_to_deg(atan2(hips.x, hips.z))
		var want := 0.0 if lefty else 180.0
		check(absf(wrapf(yaw - want, -180.0, 180.0)) < 25.0, "lefty=%s: squared hip line at %.0f degrees" % [lefty, yaw])
	sk.get_parent().get_parent().free()


## Where the captured swing will have the bat (BatGrip.captured_bat, read
## from the clip's tracks) is where posing the clip puts it.
func test_captured_bat_read_from_the_clip_matches_the_posed_hands() -> void:
	if not BaseballMoves.has_mocap():
		return
	var sk := _rig()
	for lefty: bool in [false, true]:
		var swing := MixamoRetarget.bake("Baseball_Hit", sk, 1.12, 1.75, false, lefty)
		for t: float in [0.1, 0.29, 0.4]:
			var line := BatGrip.captured_bat(sk, swing, t, lefty)
			var g := _pose_at(sk, swing, t)
			var top := "l" if lefty else "r"
			var bottom := "r" if lefty else "l"
			var gb := BatGrip._grip_point_of(sk, bottom, g[sk.find_bone("hand_" + bottom)])
			var gt := BatGrip._grip_point_of(sk, top, g[sk.find_bone("hand_" + top)])
			var d: Vector3 = line["d"]
			var b: Vector3 = line["bottom"]
			var off := func(q: Vector3) -> float: return ((q - b) - d * d.dot(q - b)).length()
			check(off.call(gb) < 0.06 and off.call(gt) < 0.06, "lefty=%s t=%.2f: the bat runs through both posed grips (%.3f, %.3f)" % [lefty, t, off.call(gb), off.call(gt)])
	sk.get_parent().get_parent().free()


## Steered, the captured bat's sweet spot lands on the ball wherever it is
## round the capture's own contact, the bat turned no more than allowed.
func test_steer_puts_the_sweet_spot_on_the_ball() -> void:
	if not BaseballMoves.has_mocap():
		return
	var sk := _rig()
	var swing := MixamoRetarget.bake("Baseball_Hit", sk, 1.12, 1.75)
	var line := BatGrip.captured_bat(sk, swing, 0.29, false)
	var bottom: Vector3 = line["bottom"]
	var d: Vector3 = line["d"]
	var reach := 0.8
	var sweet := bottom + d * reach
	for off: Vector3 in [Vector3.ZERO, Vector3(0.3, 0, 0), Vector3(-0.3, 0, 0), Vector3(0, 0.25, 0), Vector3(0, -0.25, 0), Vector3(0, 0, 0.3), Vector3(0.25, -0.2, 0.1)]:
		var ball := sweet + off
		var steer := BatGrip.steer_for(line, ball, reach, 35.0)
		var q: Quaternion = steer["turn"]
		var landed: Vector3 = bottom + (steer["shift"] as Vector3) + (q * d) * reach
		check(landed.distance_to(ball) < 0.001, "%s: the sweet spot lands on the ball (%.4f m off)" % [off, landed.distance_to(ball)])
		check(rad_to_deg(q.get_angle()) <= 35.01, "%s: the bat turns %.1f deg (35 at most)" % [off, rad_to_deg(q.get_angle())])
	check((BatGrip.steer_for(line, sweet, reach, 35.0)["shift"] as Vector3).length() < 0.001, "a ball already on the sweet spot needs no steer")
	sk.get_parent().get_parent().free()


## With the slide capped, the bat still meets the ball (its line runs
## through it) while the hands move no more than the cap along the bat.
func test_capped_steer_keeps_the_ball_on_the_bat() -> void:
	if not BaseballMoves.has_mocap():
		return
	var sk := _rig()
	var swing := MixamoRetarget.bake("Baseball_Hit", sk, 1.12, 1.75)
	var line := BatGrip.captured_bat(sk, swing, 0.29, false)
	var bottom: Vector3 = line["bottom"]
	var d: Vector3 = line["d"]
	var reach := 0.8
	for off: Vector3 in [Vector3(0.3, 0, 0), Vector3(-0.3, -0.1, 0.1), Vector3(0, -0.2, 0)]:
		var ball := bottom + d * reach + off
		var steer := BatGrip.steer_for(line, ball, reach, 35.0, 0.08)
		var q: Quaternion = steer["turn"]
		var shift: Vector3 = steer["shift"]
		var d2 := q * d
		var b2 := bottom + shift
		var miss := ((ball - b2) - d2 * d2.dot(ball - b2)).length()
		check(miss < 0.001, "%s: the bat's line runs through the ball (%.4f m off)" % [off, miss])
		check(absf(shift.dot(d2)) <= 0.0801, "%s: the hands slide %.3f m along the bat (0.08 at most)" % [off, absf(shift.dot(d2))])
		check(d2.dot(ball - b2) > 0.45, "%s: met on the bat, %.2f m up it" % [off, d2.dot(ball - b2)])
	sk.get_parent().get_parent().free()
