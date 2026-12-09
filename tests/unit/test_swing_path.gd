extends TestCase
## The bat's way into contact (SwingPath) measured as Baseball Savant
## measures a swing: the sweet spot's tilt, attack angle and direction and
## speed at contact, and where contact happens.


func _measure(path: SwingPath, side: float) -> Dictionary:
	var dt := 0.0005
	var a: Vector3 = path.at(path.to_contact - dt)["sweet"]
	var b: Vector3 = path.at(path.to_contact + dt)["sweet"]
	var v := (b - a) / (2.0 * dt)
	var flat := Vector2(v.x, v.z).length()
	# Tilt from three points across the last 40 ms.
	var p0: Vector3 = path.at(path.to_contact - 0.04)["sweet"]
	var p1: Vector3 = path.at(path.to_contact - 0.02)["sweet"]
	var p2: Vector3 = path.at(path.to_contact)["sweet"]
	var n := (p1 - p0).cross(p2 - p1).normalized()
	return {
		"attack": rad_to_deg(atan2(v.y, flat)),
		"direction": rad_to_deg(atan2(v.x * side, -v.z)),
		"mph": v.length() / 0.44704,
		"tilt": rad_to_deg(acos(absf(n.y))),
	}


func test_path_matches_the_hitters_numbers() -> void:
	for side: float in [1.0, -1.0]:
		for profile: Dictionary in [
				{"tilt": 32.0, "attack_lift": 10.0, "attack_yaw": -2.0},
				{"tilt": 44.0, "attack_lift": 18.0, "attack_yaw": -14.0},
				{"tilt": 24.0, "attack_lift": 3.0, "attack_yaw": 9.0}]:
			var at := SwingPath.contact_point(profile)
			var path := SwingPath.build(profile, at, side, at + Vector3(-0.3 * side, 0.7, 0.8), Vector3.UP, 0.06, 74.0)
			var m := _measure(path, side)
			var label := "%s side %d" % [profile, side]
			check_near(m["tilt"], profile["tilt"], 1.0, "tilt " + label)
			check_near(m["attack"], profile["attack_lift"], 0.5, "attack angle " + label)
			check_near(m["direction"], profile["attack_yaw"], 0.5, "attack direction " + label)
			check_near(m["mph"], 74.0, 1.0, "bat speed " + label)
			check_near(path.at(path.to_contact)["sweet"].distance_to(at), 0.0, 0.01, "meets the ball " + label)


func test_contact_depth_follows_savant() -> void:
	# League average: about 3 in in front of the plate's front edge.
	var league := SwingPath.contact_depth({"attack_yaw": -2.0, "attack_lift": 10.2}) / 0.0254
	check_near(league, 3.0, 0.5, "league depth (in)")
	# Pull and uppercut swings meet it farther out front.
	check(SwingPath.contact_depth({"attack_yaw": -12.0, "attack_lift": 15.0}) > SwingPath.contact_depth({"attack_yaw": 8.0, "attack_lift": 4.0}), "pull hitters out front")


func test_pitch_location_moves_the_swing_like_savant() -> void:
	var league := {"tilt": 32.0, "attack_lift": 10.0, "attack_yaw": -2.0}
	var middle := Vector2(0.0, SwingPath.DEFAULT_HEIGHT)
	for side: float in [1.0, -1.0]:
		# 6 in inside (toward him: -x for a righty) and 6 in low.
		var inside := Vector2(-0.1524 * side, SwingPath.DEFAULT_HEIGHT)
		var outside := Vector2(0.1524 * side, SwingPath.DEFAULT_HEIGHT)
		var low := Vector2(0.0, SwingPath.DEFAULT_HEIGHT - 0.1524)
		var label := "side %d" % side
		check_near(SwingPath.for_pitch(league, middle, side)["tilt"], 32.0, 0.001, "middle unchanged " + label)
		check_near(SwingPath.location_inches(inside, side).x, 6.0, 0.01, "inside counted inside " + label)
		var depth := func(at: Vector2) -> float: return (SwingPath.PLATE_FRONT_Z - SwingPath.contact_point(league, at, side).z) / 0.0254
		check_near(depth.call(inside) - depth.call(middle), 6.0 * 0.265, 0.05, "inside met farther out " + label)
		check(depth.call(outside) < depth.call(middle), "outside met deeper " + label)
		check_near(depth.call(low) - depth.call(middle), 6.0 * 0.502, 0.05, "low met farther out " + label)
		check(SwingPath.for_pitch(league, inside, side)["attack_yaw"] < -2.0, "inside pulled " + label)
		check(SwingPath.for_pitch(league, low, side)["tilt"] > 32.0, "low steeper " + label)
		check(SwingPath.for_pitch(league, low, side)["attack_lift"] > 10.0, "low more lift " + label)
		# The path really swings at the moved numbers, to the moved contact.
		for at: Vector2 in [inside, low]:
			var p := SwingPath.for_pitch(league, at, side)
			var contact := SwingPath.contact_point(league, at, side)
			var path := SwingPath.build(p, contact, side, contact + Vector3(-0.3 * side, 0.7, 0.8), Vector3.UP, 0.06, 74.0)
			var m := _measure(path, side)
			check_near(m["tilt"], p["tilt"], 1.0, "tilt at %s %s" % [at, label])
			check_near(m["attack"], p["attack_lift"], 0.5, "attack at %s %s" % [at, label])
			check_near(m["direction"], p["attack_yaw"], 0.5, "direction at %s %s" % [at, label])
	# Way out of the zone counts only as far as LOC_LIMIT.
	check_near(SwingPath.location_inches(Vector2(0.0, 3.0), 1.0).y, SwingPath.LOC_LIMIT, 0.001, "clamped")
