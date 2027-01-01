extends TestCase
const Posture := preload("res://presentation/match/arcade_pose.gd")


func test_bank_tracks_the_turn_and_clears_on_contact() -> void:
	var layer := Posture.new()
	layer.step(PI - 0.01, 0.016, true, 0, 0, false)
	check_near(layer.angles.z, 0.0, 0.001, "first stride starts straight")
	layer.step(-PI + 0.01, 0.016, true, 0, 0, false)
	check(layer.angles.z < 0.0, "crossing pi still leans into the turn")
	layer.step(0.0, 0.03, true, 0, 0, false)
	check(absf(layer.angles.z) <= Posture.MAX_BANK, "abrupt reversal stays bounded")
	layer.step(0.0, 0.016, false, 0, 0, false)
	check_eq(layer.angles, Vector3.ZERO, "no leftover tilt in a catch or swing")
	check_eq(layer.drive, Vector2.ZERO, "stride twist clears on contact")
	layer.free()


func test_ready_scan_leaves_hitter_focused() -> void:
	var layer := Posture.new()
	layer.step(0, 0.2, false, 1, 2, false)
	check_near(layer.angles.y, 0.0, 0.001, "hitter watches the mound")
	check(layer.angles.x > 0.0, "chest moves over the front foot")
	layer.step(0, 0.2, false, 1, 2, true)
	check(layer.angles.y > 0.0, "fielder scans")
	layer.free()


func test_first_stride_drives_low_then_settles_at_each_frame_rate() -> void:
	for fps in [30, 60, 120]:
		var layer := Posture.new()
		for frame in fps:
			layer.step(0, 1.0 / fps, true, 0, 0, false, 8.0)
			if frame == roundi(fps * 0.15):
				check(layer.angles.x > 0.26, "launch lean at %d FPS" % fps)
		check_near(layer.angles.x, 0.18, 0.002, "settles at sprint speed")
		check_near(layer.drive.x, 0.145, 0.001, "full stride drives the shoulders")
		layer.free()


func test_contact_tracks_ground_speed_through_toe_off() -> void:
	for cycle in [Vector3(0, 0, 1.3), Vector3(0, 0, 2.92), Vector3(0, 0, 4.174), Vector3(1.8, 0.72, 2.6)]:
		for side in [-1, 1]:
			var start := FootPlant.planted_foot(0.06, side, cycle)
			var forward := Vector3(cycle.x, 0, cycle.z)
			for p: float in [0.06, 0.10, 0.13, 0.16, 0.19]:
				var step := FootPlant.planted_foot(p, side, cycle)
				var toe := step * FootPlant.TOE + forward * (p - 0.06)
				check(toe.distance_to(start * FootPlant.TOE) < 0.001, "front studs hold during push")
				check_near(toe.y, 0.0, 0.001, "forefoot on the surface")
				check((step * FootPlant.HEEL).y >= 0.0, "heel clears the field")


func test_cut_loads_the_outside_foot_and_moves_the_hips_inside() -> void:
	var left := FootPlant.weight_shift(0.60, 1.0)
	var right := FootPlant.weight_shift(0.10, -1.0)
	var straight := FootPlant.weight_shift(0.60, 0.0)
	check(left.x > 0.0 and right.x < 0.0, "weight moves toward the turn")
	check(left.y < straight.y - 0.05, "deeper compression on a cut")
	check_near(left.y, right.y, 0.001, "same load in both directions")
	check_near(left.x, -right.x, 0.001, "balance mirrors")
	var brace := FootPlant.planted_foot(0.1, -1, Vector3(0, 1, 4))
	var inside := FootPlant.planted_foot(0.1, 1, Vector3(0, 1, 4))
	check(absf(brace.origin.x) > inside.origin.x + 0.06, "outside leg steps wider")


func test_signature_beats_repeat_without_sharing_a_cadence() -> void:
	var patterns := []
	for role in 4:
		var pattern := PackedFloat32Array()
		for i in 60:
			var phase := TAU * i / 60.0
			var beat := Posture.beat(role, phase)
			check(beat >= 0.0 and beat <= 1.0, "bounded bat rhythm")
			check_near(beat, Posture.beat(role, phase + TAU), 0.00001, "same rhythm next cycle")
			pattern.append(beat)
		check(not patterns.has(pattern), "distinct role")
		patterns.append(pattern)


func test_glove_and_glance_clear_before_delivery() -> void:
	var phase := 1.36 * TAU
	for role in 4:
		var pitch := Posture.pitcher_set(role, phase, 0.0, false, 1.0)
		check_near(pitch.z, 0.0, 0.001, "no runner to check")
		check(pitch.w > 0.0, "hands move while waiting")
		for side in [-1.0, 1.0]:
			var stretch := Posture.pitcher_set(role, phase, 0.0, true, side)
			check(stretch.z * side > 0.4, "checks runner over the shoulder")
			check_eq(Posture.pitcher_set(role, phase, 0.24, true, side), Vector4.ZERO, "hands break cleanly")
			check_eq(Posture.called_strike(role, 1.4, side), Vector4.ZERO, "settled before stepping back in")
		check(Posture.read_pitch(role, phase, 0.58).w > 0.0, "defender raises glove")
		check_eq(Posture.read_pitch(role, phase, 1.0), Vector4.ZERO, "free to break at release")


func test_stop_absorbs_momentum_then_rebounds() -> void:
	for fps in [30, 60, 120]:
		var layer := Posture.settle(roundf(fps * 0.105) / fps, 1.0, 1.0)
		check(layer.x > 0.14 and layer.w > 0.18, "braces on a hard stop")
		check_eq(Posture.settle(0.1, 0.0, 1.0), Vector4.ZERO, "no bounce when stationary")
		check(Posture.settle(0.32, 1.0, 1.0).x < 0.0, "chest rises on recovery")
		check_eq(Posture.settle(0.55, 1.0, 1.0), Vector4.ZERO, "back to rest")


func test_set_and_stop_replay_on_both_sides_without_moving_the_release() -> void:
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
