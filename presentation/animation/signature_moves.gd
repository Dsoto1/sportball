extends RefCounted
## Player-local wrist targets. Keep both cleats down, load the hips before
## the gesture and let the eyes lead the turn toward the dugout.
static func _pose(drop: float, sway: float, chest: Vector3, head: Vector3, right: Vector3, left: Vector3) -> Dictionary:
	return {
		"foot_l": PoseBaker.P(-0.24, 0.1, 0.11), "foot_r": PoseBaker.P(0.26, 0.1, -0.09),
		"knee_l": PoseBaker.P(-0.22, 0, 1), "knee_r": PoseBaker.P(0.25, 0, 1),
		"toe_l": 14.0, "toe_r": -17.0,
		"drop": drop, "shift": PoseBaker.P(sway, 0, 0),
		"hips": Vector3(0, chest.y * 0.32, 0), "chest": chest, "head": head,
		"hand_r": PoseBaker.P(right.x, right.y, right.z),
		"hand_l": PoseBaker.P(left.x, left.y, left.z),
		"elbow_r": PoseBaker.P(0.8, -0.6, -0.75), "elbow_l": PoseBaker.P(-0.8, -0.6, -0.75)
	}


static func moves() -> Dictionary:
	var low := Vector3(-0.34, 1.0, 0.21)
	var ready := _pose(0.07, 0.03, Vector3(12, -12, 0), Vector3(-8, 12, 0), Vector3(0.24, 1.12, 0.37), low)
	var hold := _pose(0.03, -0.04, Vector3(1, 5, 3), Vector3(0, -10, 0), Vector3(0.31, 0.95, 0.12), low)
	var tip := _pose(0.05, -0.05, Vector3(5, 12, -3), Vector3(7, -15, 0), Vector3(0.12, 1.71, 0.23), low)
	var salute := _pose(0.02, -0.06, Vector3(-2, 12, -5), Vector3(-7, -17, 0), Vector3(0.51, 1.88, 0.32), low)
	var reach := _pose(0.03, -0.05, Vector3(-5, 21, -6), Vector3(-8, -23, 0), Vector3(0.39, 2.04, 0.18), low)
	var pump := _pose(0.16, 0.06, Vector3(23, -16, 12), Vector3(-6, 14, -5), Vector3(0.33, 1.14, 0.32), Vector3(-0.44, 1.17, 0.32))
	var cross := _pose(0.11, 0.01, Vector3(14, 8, 0), Vector3(9, -9, 0), Vector3(-0.09, 1.29, 0.47), Vector3(0.05, 1.03, 0.34))
	var flex := _pose(0.05, -0.02, Vector3(-8, -6, 0), Vector3(-6, 8, 0), Vector3(0.48, 1.76, 0.26), Vector3(-0.48, 1.76, 0.26))
	var spread := _pose(0.04, -0.06, Vector3(-6, -12, -9), Vector3(-9, 22, 3), Vector3(0.91, 1.49, 0.05), Vector3(-0.91, 1.49, 0.05))
	var bank := _pose(0.04, 0.06, Vector3(-5, 14, 10), Vector3(-4, -21, -2), Vector3(0.88, 1.29, 0.03), Vector3(-0.9, 1.66, 0.07))
	# Meet on the centerline so the bare hands line up for either throwing arm.
	var load_up := _pose(0.14, -0.05, Vector3(14, -22, 4), Vector3(-8, 20, 0), Vector3(0.28, 1.26, 0.16), Vector3(-0.45, 1.12, 0.28))
	var bump := _pose(0.07, 0, Vector3(9, 13, 0), Vector3(-7, -13, 0), Vector3(0, 1.34, 0.69), Vector3(-0.39, 1.04, 0.08))
	var pull := _pose(0.04, 0.01, Vector3(-6, 2, 2), Vector3(1, -4, 0), Vector3(0.3, 1.54, 0.32), low)
	# The bare hand leads on a call. Keep the glove clear of the face
	# on the missed play and tuck the throwing arm on the long ball.
	var check := _pose(0.13, 0.08, Vector3(18, -13, 6), Vector3(17, 23, -9), Vector3(0.4, 0.8, 0.08), Vector3(-0.22, 1.16, 0.54))
	var slap := _pose(0.18, -0.07, Vector3(25, 18, -8), Vector3(8, -18, 3), Vector3(-0.09, 0.95, 0.55), Vector3(-0.21, 0.91, 0.51))
	var sink := _pose(0.11, -0.07, Vector3(18, 9, -6), Vector3(21, -28, 7), Vector3(0.39, 0.75, 0.21), Vector3(-0.46, 0.72, 0.2))
	var track := _pose(0.03, 0.07, Vector3(-7, -21, 4), Vector3(-22, 13, 0), Vector3(0.35, 1.00, 0.21), Vector3(-0.21, 1.32, 0.42))
	var exhale := _pose(0.07, -0.07, Vector3(10, 17, -4), Vector3(17, -17, 5), Vector3(0.16, 1.76, 0.28), Vector3(-0.39, 0.80, 0.16))
	var safe := _pose(0.12, 0.05, Vector3(11, 4, -4), Vector3(-19, -32, 5), Vector3(0.88, 1.24, 0.18), Vector3(-0.88, 1.42, 0.1))
	var point := _pose(0.06, -0.06, Vector3(-5, -16, 5), Vector3(-4, 21, 4), Vector3(0.16, 1.64, 0.77), Vector3(-0.44, 1.13, 0.17))
	var roar := _pose(0.035, 0.04, Vector3(-8, 13, -6), Vector3(-14, -15, 6), Vector3(0.52, 2.04, 0.12), Vector3(-0.52, 1.96, 0.25))
	return {
		"GloveSlap": {"keys": [[0.0, ready], [0.21, check], [0.31, check], [0.42, slap], [0.49, slap], [0.68, sink], [0.83, sink], [1.0, ready]]},
		"LongBall": {"keys": [[0.0, track], [0.24, track], [0.49, sink], [0.71, exhale], [0.84, exhale], [1.0, hold]]},
		"SafeCall": {"keys": [[0.0, ready], [0.14, cross], [0.29, safe], [0.46, safe], [0.61, pump], [0.81, reach], [1.0, hold]]},
		"BackUp": {"keys": [[0.0, ready], [0.22, point], [0.42, point], [0.58, pump], [0.75, roar], [0.90, roar], [1.0, hold]]},
		"Bump": {"keys": [[0.0, ready], [0.24, load_up], [0.43, bump], [0.53, bump], [0.7, pull], [0.86, reach], [1.0, hold]]},
		"Salute": {"keys": [[0.0, ready], [0.24, tip], [0.41, tip], [0.60, salute], [0.79, salute], [1.0, hold]]},
		"Pump": {"keys": [[0.0, ready], [0.24, reach], [0.32, reach], [0.46, pump], [0.58, pump], [0.78, reach], [1.0, hold]]},
		"Flex": {"keys": [[0.0, ready], [0.26, cross], [0.46, flex], [0.77, flex], [1.0, hold]]},
		"Wings": {"keys": [[0.0, ready], [0.19, cross], [0.39, spread], [0.51, spread], [0.78, bank], [1.0, hold]]},
	}
