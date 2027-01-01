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
		print("ok   player rig, release and recovery replay")
	quit(0 if suite.failures.is_empty() else 1)


class RigCheck extends TestCase:
	func run() -> void:
		var actor := ActorView.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(actor)
		actor.setup(Color.WHITE, "")
		var sk := actor._skeleton
		for lefty in [false, true]:
			actor.set_lefty(lefty)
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
