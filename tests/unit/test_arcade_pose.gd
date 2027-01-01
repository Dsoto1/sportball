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
