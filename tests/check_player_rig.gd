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
			var low := 0.0
			for aim: Vector2 in [Vector2(0, 0.78), Vector2(-0.26, 0.48), Vector2(0.26, 0.48),
					Vector2(-0.26, 1.10), Vector2(0.26, 1.10)]:
				var label := "%s %s %s " % [style, front, aim]
				var ball := SwingPath.contact_point(profile, aim, side)
				var path := SwingPath.build(SwingPath.for_pitch(profile, aim, side), ball, side,
					Vector3(0, 2, 1), Vector3.UP, MatchView.DRIVE_SECONDS, 72.0)
				actor.track_pitch(BattingStyles.read_pitch(aim, lefty), ball)
				actor.animate(ActorView.Pose.APPROACH, 0.016, 0.0, false, 1.0)
				actor._plant._process_modification_with_delta(0.0)
				var toe := _sole(sk, front, FootPlant.TOE)
				actor.animate(ActorView.Pose.SWING, 0.016, 0.0, false, BattingStyles.CONTACT_AT)
				actor._plant._process_modification_with_delta(0.0)
				check(toe.distance_to(_sole(sk, front, FootPlant.TOE)) < 0.004, label + "brace")
				var hip := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("pelvis")).origin).y
				if aim.y < 0.5:
					low = hip
				elif aim.y > 1.0:
					check(hip > low + 0.03, label + "low pitch uses knees")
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
