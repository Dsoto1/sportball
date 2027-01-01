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
			for full in [false, true]:
				actor.full_windup = full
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
