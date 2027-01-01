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
