extends SceneTree
## This check needs the live tree for AnimationPlayer.seek. The ordinary
## input tests need to run during initialization, before the first frame.


func _initialize() -> void:
	call_deferred("_check")


func _check() -> void:
	var suite := RigCheck.new()
	suite.begin("player rig")
	suite.run()
	for failure in suite.failures:
		printerr("FAIL ", failure)
	if suite.failures.is_empty():
		print("ok   player rig, swing, release and recovery replay")
	quit(0 if suite.failures.is_empty() else 1)


class RigCheck extends TestCase:
	func run() -> void:
		var actor := ActorView.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(actor)
		actor.setup(Color.WHITE, "")
		var sk := actor._skeleton
		for lefty in [false, true]:
			actor.set_lefty(lefty)
			_check_fielding(actor, lefty)
			if BaseballMoves.has_mocap():
				_check_swing(actor, lefty)
				_check_zone(actor, lefty)
			for full in [false, true]:
				actor.full_windup = full
				if BaseballMoves.has_mocap():
					_check_delivery(actor, lefty)
				actor.animate(ActorView.Pose.PITCH, 0.05)
				var set_frame := actor.replay_sample()
				if BaseballMoves.has_mocap():
					actor._posture._gather_hands(sk)
					var glove := sk.get_bone_global_pose(sk.find_bone("hand_l")).origin
					var throwing := sk.get_bone_global_pose(sk.find_bone("hand_r")).origin
					check_near(glove.distance_to(throwing), 0.19, 0.01, "both wrists frame the pocket")
				actor.animate(ActorView.Pose.PITCH, 0.05, 0.0, false, BaseballMoves.PITCH_RELEASE)
				check_eq(actor._posture.gesture, Vector4.ZERO, "clean contact")
				check_eq(actor._posture.gather, 0.0, "hands free at release")
				actor.apply_replay_sample(set_frame, set_frame, 0.5)
				check_eq(actor._posture.gesture, set_frame["gesture"], "set restored")
				check_eq(actor._posture.gather, set_frame["gather"], "pocket restored")
			actor.animate(ActorView.Pose.RUN, 0.05, 7.2)
			actor.animate(ActorView.Pose.IDLE, 0.1)
			var stop := actor.replay_sample()
			check(actor._posture.gesture.x > 0.08, "momentum reaches the shoulders")
			actor.animate(ActorView.Pose.THROW, 0.01)
			check_eq(actor._posture.gesture, Vector4.ZERO, "throw interrupts recovery")
			actor.apply_replay_sample(stop, actor.replay_sample(), 0.8)
			check_eq(actor._posture.gesture, Vector4.ZERO, "no blend across throws")
			actor.reset_pose()
			check_eq(actor._posture.gather, 0.0, "next player starts fresh")
		actor.free()


	func _check_fielding(actor: ActorView, lefty: bool) -> void:
		var front := "r" if lefty else "l"
		var sk := actor._skeleton
		var spot := Vector3(-10, 0, -36)
		var speed := 6.4
		var dt := 1.0 / 60.0
		for target: Vector3 in [Vector3(0, 0, 8), Vector3(5, 0, -22), Vector3(-45, 0, 21)]:
			var line := target.normalized()
			var label := "field %s %s " % [front, target]
			var motion := MatchView.FieldMotion.new()
			var f := FieldingResult.new()
			f.fielder_index = 1
			f.secure_time = 1.0
			f.ready_time = 1.0
			f.secure_point = spot
			f.catch_height = 1.98 if target.length() > 30.0 else 0.0
			f.caught_in_air = f.catch_height > 0.0
			var bases: Array[StringName] = ["", "", ""]
			var traj := BallTrajectory.simulate(33.0, -5.0, -10.0, tuning())
			var play := LivePlay.new(bases, &"bat", 0, -5.0, traj, f, tuning())
			play.time = f.secure_time
			play.secure(f)
			play.ball = LivePlay.Ball.FLIGHT
			var windup := 0.15 if target.z < 0.0 else 0.29
			play.flight = {"from": spot, "to": spot + target, "base": 1, "release": play.time + windup,
				"windup": windup, "arrival": play.time + windup + 0.6}
			play.legs.append(play.flight)
			actor.reset_pose()
			actor.position = spot - Vector3.BACK * 0.60
			actor.face(spot)
			for tick in 15:
				motion.observe(tick * dt + 0.75, Vector3.BACK * speed * dt, true)
			var toe := Vector3.ZERO
			var palm := Vector3.ZERO
			var frame: Dictionary
			for u: float in [0.0, 0.25, 0.5, 0.72, 0.9, 1.0, 1.25]:
				play.time = 1.0 + windup * u
				motion.deliver(actor, play, ActorView.Pose.THROW, 0.0, play.time, dt)
				var ball := motion.thrown_ball(actor, play, spot + Vector3.UP * 1.6, ActorView.Pose.THROW)
				if u == 0.0:
					check_near(motion.alignment, line.z, 0.001, label + "approach")
					check(ball.distance_to(actor.glove_position()) < 0.005, label + "ball in mitt")
					check(ball.distance_to(spot + Vector3.UP * f.catch_height) < 0.15, label + "reach")
				if u == 0.72:
					toe = _sole(sk, front, FootPlant.TOE)
					check_near(toe.y, 0.0, 0.005, label + "lead cleat grounded")
				if u >= 0.72:
					check(toe.distance_to(_sole(sk, front, FootPlant.TOE)) < 0.008, label + "brace")
				if u == 1.0:
					frame = actor.replay_sample()
					palm = actor.ball_position()
					check(palm.distance_to(ball) < 0.005, label + "release from palm")
					check((-actor.global_basis.z).dot(line) > 0.999, label + "facing target")
					var shoulder := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("upperarm_" + ("l" if lefty else "r"))).origin
					check((palm - shoulder).dot(line) > 0.40, label + "throw out front")
			actor.apply_replay_sample(frame, frame, 0.5)
			check(actor.ball_position().distance_to(palm) < 0.005, label + "replay release")
			check(_sole(sk, front, FootPlant.TOE).distance_to(toe) < 0.008, label + "replay plant")
		actor.reset_pose()
		check(not actor.replay_sample().has("field"), "stance cleared for next play")
		actor.position = Vector3.ZERO


	func _check_delivery(actor: ActorView, lefty: bool) -> void:
		var sk := actor._skeleton
		var lead := "r" if lefty else "l"
		var rear := "l" if lefty else "r"
		var rubber := Vector3.ZERO
		var plant := Vector3.ZERO
		var cocked := Vector3.ZERO
		var release := Vector3.ZERO
		var frame: Dictionary
		var label := "delivery %s %s " % [rear, actor.full_windup]
		actor.position = Vector3(0.0, 0.0, -18.0)
		actor.face(Vector3.ZERO)
		for phase: float in [0.0, 0.45, 0.70, 0.85, 0.92, 1.0, 1.12, 1.30, 1.50]:
			actor.animate(ActorView.Pose.PITCH, 0.016, 0.0, false, phase)
			actor._plant._process_modification_with_delta(0.0)
			var toe := _sole(sk, lead, FootPlant.TOE)
			var back := _sole(sk, rear, FootPlant.TOE)
			if phase == 0.0:
				rubber = back
				check_near(rubber.z, FieldLayout.RUBBER_FRONT_Z - 0.06, 0.005, label + "rubber")
			if phase <= 0.92:
				check(rubber.distance_to(back) < 0.004, label + "drive foot slipped")
			if phase == 0.70:
				check(toe.y > FieldLayout.ground_height(toe) + 0.05, label + "stride stays in air")
			if phase == 0.85:
				plant = toe
				check(plant.z > rubber.z + 1.0, label + "stride length")
			if phase >= 0.85:
				var heel := _sole(sk, lead, FootPlant.HEEL)
				check(plant.distance_to(toe) < 0.004, label + "front foot slipped")
				check_near(toe.y, FieldLayout.ground_height(toe), 0.004, label + "front toe")
				check_near(heel.y, FieldLayout.ground_height(heel), 0.004, label + "front heel")
			if phase == 0.92:
				cocked = actor.ball_position()
			if phase == 1.0:
				release = actor.ball_position()
				frame = actor.replay_sample()
				check(_sole(sk, rear, FootPlant.HEEL).y > back.y + 0.09, label + "push off")
				var joint := sk.get_bone_global_pose(sk.find_bone("upperarm_" + rear))
				var shoulder := sk.global_transform * joint.origin
				check(release.z > shoulder.z + 0.42, label + "throw out in front")
				check(release.z > cocked.z + 0.5, label + "arm comes through")
				check(release.x * (-1.0 if lefty else 1.0) < 0.0, label + "throwing side")
		actor.apply_replay_sample(frame, frame, 0.5)
		check(actor.ball_position().distance_to(release) < 0.004, label + "replay release")
		actor.position = Vector3.ZERO
		actor.reset_pose()
		check_eq(actor._plant.delivery, -1.0, label + "free to field")


	func _sole(sk: Skeleton3D, leg: String, point: Vector3) -> Vector3:
		var bone := sk.find_bone("foot_" + leg)
		var ankle := sk.get_bone_global_pose(bone)
		var turn := ankle.basis * sk.get_bone_global_rest(bone).basis.inverse()
		return sk.global_transform * (ankle.origin + turn * point)


	func _check_swing(actor: ActorView, lefty: bool) -> void:
		actor.face(Vector3.LEFT if lefty else Vector3.RIGHT)
		var front := "r" if lefty else "l"
		var back := "l" if lefty else "r"
		var sk := actor._skeleton
		var hips := sk.find_bone("pelvis")
		for style: StringName in BattingStyles.ORDER:
			actor.style = style
			var label := "%s %s" % [style, front]
			actor.animate(ActorView.Pose.APPROACH, 0.016, 0.0, false, 0.5)
			actor._plant._process_modification_with_delta(0.0)
			var load := sk.global_transform * sk.get_bone_global_pose(hips).origin
			var pivot := _sole(sk, back, FootPlant.TOE)
			check(_sole(sk, front, FootPlant.TOE).y > 0.02, label + " stride clears dirt")
			actor.animate(ActorView.Pose.APPROACH, 0.016, 0.0, false, 1.0)
			actor._plant._process_modification_with_delta(0.0)
			var plant := _sole(sk, front, FootPlant.TOE)
			var brace := sk.global_transform * sk.get_bone_global_pose(hips).origin
			check(load.z - brace.z > 0.10, label + " weight travels toward pitcher")
			check_near(plant.y, 0.0, 0.003, label + " landed before press")
			var start := actor._player.current_animation_position
			for p: float in [0.0, 0.1, BattingStyles.CONTACT_AT, 0.4, 0.6, 0.8, 1.0]:
				actor.animate(ActorView.Pose.SWING, 0.016, 0.0, false, p)
				actor._plant._process_modification_with_delta(0.0)
				check(_sole(sk, front, FootPlant.TOE).distance_to(plant) < 0.004, label + " front toe")
				check(_sole(sk, back, FootPlant.TOE).distance_to(pivot) < 0.004, label + " rear pivot")
				check_near(_sole(sk, front, FootPlant.HEEL).y, 0.0, 0.004, label + " lead heel")
				if p == 0.0:
					check_near(actor._player.current_animation_position, start, 0.001, label + " seamless press")
				if p == BattingStyles.CONTACT_AT:
					check(_sole(sk, back, FootPlant.HEEL).y > 0.06, label + " heel turns")
					check_near(actor._player.current_animation_position, BaseballMoves.swing_for(style)[2], 0.001, label + " contact key")
			_check_barrel(actor, label)
		actor.animate(ActorView.Pose.APPROACH, 0.016, 0.0, false, 0.76)
		var early := actor._plant.batting
		actor.animate(ActorView.Pose.SWING, 0.016)
		check_near(actor._plant.batting, early, 0.001, "early press keeps stride")
		actor.animate(ActorView.Pose.APPROACH, 0.016, 0.0, false, 1.0)
		actor.animate(ActorView.Pose.BAT_STANCE, 0.016)
		check(actor._plant.recover > 0.8, "take steps back")
		actor.animate(ActorView.Pose.BAT_STANCE, ActorView.TAKE_BLEND)
		check_eq(actor._plant.recover, 0.0, "back in stance")
		actor.reset_pose()
		check_eq(actor._plant.batting, -1.0, "release legs for running")


	func _knee_angle(sk: Skeleton3D, leg: String) -> float:
		var hip := sk.get_bone_global_pose(sk.find_bone("thigh_" + leg)).origin
		var knee := sk.get_bone_global_pose(sk.find_bone("calf_" + leg)).origin
		var ankle := sk.get_bone_global_pose(sk.find_bone("foot_" + leg)).origin
		return rad_to_deg((hip - knee).angle_to(ankle - knee))


	func _check_zone(actor: ActorView, lefty: bool) -> void:
		var bat := Node3D.new()
		actor.get_parent().add_child(bat)
		var sk := actor._skeleton
		var side := -1.0 if lefty else 1.0
		var front := "r" if lefty else "l"
		var back := "l" if lefty else "r"
		var profile := {"tilt": 32.0, "attack_lift": 10.0, "attack_yaw": 0.0}
		for style: StringName in BattingStyles.ORDER:
			actor.style = style
			var choke := float(BattingStyles.BAT[style]["choke"])
			actor.position = MatchView.BATTER_SPOT
			actor.position.x = (actor.position.x - BattingStyles.off_plate(style)) * side
			actor.face(actor.position + Vector3.RIGHT * side)
			var low_hip := 0.0
			var middle_heel := 0.0
			var middle_plant := 0.0
			var neutral_hips := Vector3.ZERO
			var neutral_shoulder := Vector3.ZERO
			for aim: Vector2 in [Vector2(0, 0.79), Vector2(-side * 0.235, 0.79), Vector2(side * 0.235, 0.79),
					Vector2(0.0, 0.505), Vector2(0.0, 1.075),
					Vector2(-0.26, 0.48), Vector2(0.26, 0.48),
					Vector2(-0.26, 1.10), Vector2(0.26, 1.10)]:
				var label := "%s %s %s " % [style, front, aim]
				var ball := SwingPath.contact_point(profile, aim, side)
				var path := SwingPath.build(SwingPath.for_pitch(profile, aim, side), ball, side,
					Vector3(0, 2, 1), Vector3.UP, MatchView.DRIVE_SECONDS, 72.0)
				actor.track_pitch(BattingStyles.read_pitch(aim, lefty), ball)
				actor.animate(ActorView.Pose.APPROACH, 0.016, 0.0, false, 1.0)
				actor._plant._process_modification_with_delta(0.0)
				var toe := _sole(sk, front, FootPlant.TOE)
				var pivot := _sole(sk, back, FootPlant.TOE)
				var planted := _knee_angle(sk, front)
				actor.animate(ActorView.Pose.SWING, 0.016, 0.0, false, BattingStyles.CONTACT_AT)
				actor._plant._process_modification_with_delta(0.0)
				check(toe.distance_to(_sole(sk, front, FootPlant.TOE)) < 0.004, label + "brace")
				check(pivot.distance_to(_sole(sk, back, FootPlant.TOE)) < 0.004, label + "rear pivot")
				var knee := _knee_angle(sk, front)
				var heel := _sole(sk, back, FootPlant.HEEL).y
				var hip := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("pelvis")).origin).y
				if aim.y < 0.55:
					low_hip = maxf(low_hip, hip)
					check(planted < middle_plant - 8.0, label + "sit before the low swing")
					check(knee < 130.0 and knee > planted - 3.0, label + "stay low without collapsing")
					check(heel < middle_heel - 0.01, label + "lower rear heel")
				elif aim.y > 1.0:
					check(hip > low_hip + 0.08, label + "raise hips for high pitch")
					check(knee > planted + 12.0 and knee < 170.0, label + "extend without locking")
					check(heel > middle_heel + 0.01, label + "push off rear cleat")
				if is_equal_approx(aim.y, 0.79):
					# Measure the belt line in the box and the shoulder relative
					# to the chest. A whole-body lean can't substitute for reach.
					var left := sk.get_bone_global_pose(sk.find_bone("thigh_l")).origin
					var right := sk.get_bone_global_pose(sk.find_bone("thigh_r")).origin
					var hips := (left - right).slide(Vector3.UP).normalized()
					var chest := sk.find_bone("spine_03")
					var shoulder := sk.get_bone_global_pose(sk.find_bone("upperarm_" + front)).origin
					var local := sk.get_bone_global_pose(chest).affine_inverse() * shoulder
					if is_zero_approx(aim.x):
						middle_plant = planted
						middle_heel = heel
						neutral_hips = hips
						neutral_shoulder = local
					else:
						var turn := side * rad_to_deg(neutral_hips.signed_angle_to(hips, Vector3.UP))
						if aim.x * side < 0.0:
							check(turn > 5.0 and turn < 16.0, label + "hips clear inside")
						else:
							check(turn < -3.0 and turn > -12.0, label + "hips stay closed away")
							var reach := sk.get_bone_global_rest(chest).basis * (local - neutral_shoulder)
							check(reach.z > 0.012 and reach.z < 0.05, label + "lead shoulder reaches away")
				var fit := path.through_zone(path.to_contact, side, choke)
				actor.grip_bat(bat, -fit.basis.z, MatchView.SWING_GRIP, false, choke, fit.origin, 1.0)
				actor._grip_ik._process_modification_with_delta(0.0)
				var axis := -bat.global_basis.z
				var knob := bat.global_position
				var hit := Geometry3D.get_closest_point_to_segment(ball,
					knob + axis * 0.40, knob + axis * BatMesh.LENGTH)
				check(hit.distance_to(ball) < 0.01, label + "barrel at ball")
				var grip := knob + axis * (choke + BatGrip.KNOB_ROOM)
				var bottom := sk.global_transform * actor._grip_ik._grip_point(sk, front)
				var top := sk.global_transform * actor._grip_ik._grip_point(sk, back)
				check(bottom.distance_to(grip) < 0.03, label + "bottom hand")
				check(top.distance_to(grip + axis * MatchView.SWING_GRIP) < 0.03, label + "top hand")
				actor.grip_bat(null)
				# Check the actual cleats after the turn, when a straightening
				# knee can pull a foot away from its target.
				actor.animate(ActorView.Pose.SWING, 0.016, 0.0, false, 0.30)
				actor._plant._process_modification_with_delta(0.0)
				check(toe.distance_to(_sole(sk, front, FootPlant.TOE)) < 0.004, label + "front toe at extension")
				check(pivot.distance_to(_sole(sk, back, FootPlant.TOE)) < 0.004, label + "rear toe at extension")
				check_near(_sole(sk, front, FootPlant.HEEL).y, 0.0, 0.004, label + "front heel at extension")
				actor.reset_pose()
		actor.position = Vector3.ZERO
		bat.free()


	# A separating top hand used to switch the bat to a bunt grip for
	# one frame, reversing the barrel partway through the finish.
	func _check_barrel(actor: ActorView, label: String) -> void:
		var bat := Node3D.new()
		actor.add_child(bat)
		var previous := Vector3.ZERO
		for step in range(20, 101, 2):
			var p := step * 0.01
			actor.animate(ActorView.Pose.SWING, 0.016, 0.0, false, p)
			var solo := bool(BattingStyles.BAT[actor.style]["one_hand"]) and p > BattingStyles.ONE_HAND_RELEASE
			actor.grip_bat(bat, Vector3.FORWARD, MatchView.SWING_GRIP, solo)
			actor._grip_ik._process_modification_with_delta(0.0)
			var axis := -bat.global_basis.z.normalized()
			if previous != Vector3.ZERO:
				check(axis.dot(previous) > 0.75, label + " barrel reversal at " + str(step))
			previous = axis
		actor.grip_bat(null)
		bat.free()
