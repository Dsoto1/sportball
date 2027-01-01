extends TestCase
const Duel := preload("res://baseball/pitch/pitch_duel.gd")


func _pitch(id: StringName, offset: float, power: bool) -> PitchResult:
	var family := content().pitch(id)
	var intent := Duel.release(family, PitchResolver.zone_center(tuning()), offset, power, tuning())
	return PitchResolver.resolve(intent, family, tuning(), MatchRng.new(42))


func test_command_and_power_trade_control_for_stuff() -> void:
	var dot := _pitch(&"fastball", 0.0, false)
	var heat := _pitch(&"fastball", 0.0, true)
	check(heat.speed > dot.speed and heat.travel_time < dot.travel_time, "heat gets there quicker")
	check(dot.location.distance_to(dot.aim) < heat.location.distance_to(heat.aim), "command paints a smaller target")
	var sharp := _pitch(&"slider", 0.0, true)
	var ordinary := _pitch(&"slider", 0.0, false)
	check(sharp.break_amount.length() > ordinary.break_amount.length(), "slider bites harder")
	check_eq(sharp.speed, ordinary.speed, "breaking ball keeps its pace")
	check_near(sharp.position_at(sharp.travel_time).z, 0, 0.001, "break still reaches the plate")


func test_both_sides_of_the_meter_and_timeout() -> void:
	for sign_value in [-1.0, 1.0]:
		var offset: float = sign_value * (Duel.POWER + 0.002)
		var hung := _pitch(&"slider", offset, true)
		var safe := _pitch(&"slider", offset, false)
		check(hung.meter_error >= 0.2 and hung.break_amount.length() < safe.break_amount.length(), "missing gold hangs a slider")
		check_eq(safe.meter_error, 0.0)
		check(_pitch(&"slider", sign_value * (Duel.COMMAND + 0.005), false).meter_error > 0, "outside white loses accuracy")
	check(_pitch(&"fastball", 0.132, false).meter_error > 0.49, "running out of meter is costly")


func test_reads_require_location_and_speed_changes() -> void:
	var last := _pitch(&"fastball", 0.0, false)
	check_eq(Duel.read(null, last.family_id, last.location, last.speed), &"")
	check_eq(Duel.read(last, last.family_id, last.location, last.speed), Duel.REPEAT)
	check_eq(Duel.read(last, last.family_id, last.location + Vector2(0.3, 0), last.speed), &"")
	check_eq(Duel.read(last, &"changeup", last.location, last.speed - 6.0), Duel.CHANGE)
	check_eq(Duel.read(last, &"changeup", last.location, last.speed - 2.0), &"")
	check_eq(Duel.read(last, &"changeup", last.location + Vector2(0, 0.6), last.speed - 6.0), &"")


func test_sitting_on_heat_and_reversing_it() -> void:
	var fast := _pitch(&"fastball", 0.0, false)
	var slow := _pitch(&"changeup", 0.0, false)
	var swing := SwingIntent.swing(SwingIntent.Type.CONTACT, 0.0)
	Duel.adjust(swing, fast, slow, Duel.CHANGE)
	check(swing.timing_offset < -0.02, "fooled early")
	Duel.adjust(swing, slow, fast, Duel.CHANGE)
	check_near(swing.timing_offset, 0.0, 0.0001)
	swing.timing_offset = -0.04
	Duel.adjust(swing, fast, fast, Duel.REPEAT)
	check(swing.timing_offset > -0.04 and swing.power_scale > 1.0, "sitting on a repeat")
	var take := SwingIntent.take()
	Duel.adjust(take, fast, slow, Duel.CHANGE)
	check_eq(take.timing_offset, 0.0)


func _hit(at: Vector2, stick: Vector2, time := 0.0, power := false, protect := false) -> ContactResult:
	var p := _pitch(&"fastball", 0.0, false)
	p.location = PitchResolver.zone_center(tuning()) + at
	p.in_zone = PitchResolver.in_zone(p.location, tuning())
	var swing := SwingIntent.swing(SwingIntent.Type.POWER if power else SwingIntent.Type.CONTACT, time, stick)
	swing.track_zone = true
	swing.protect = protect
	return ContactResolver.resolve(p, swing, tuning(), MatchRng.new(44))


func test_tracking_the_edge_is_earned_and_never_extends_reach() -> void:
	for side in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var edge: Vector2 = side * 0.25
		var matched := _hit(edge, side)
		var neutral := _hit(edge, Vector2.ZERO)
		check(matched.squared_edge and matched.quality > neutral.quality, "drive the corner")
		check_eq(_hit(edge, -side).quality, neutral.quality)
		check_eq(_hit(side * 0.38, side).quality, _hit(side * 0.38, Vector2.ZERO).quality)
		check_eq(_hit(side, side).outcome, ContactResult.Outcome.WHIFF)


func test_barrel_timing_preserves_the_risk_of_power() -> void:
	check(_hit(Vector2.ZERO, Vector2.ZERO, 0.011).quality > 0.92, "a centered read carries")
	check_eq(_hit(Vector2.ZERO, Vector2.ZERO, 0.055, true).outcome, ContactResult.Outcome.FOUL)
	check_eq(_hit(Vector2.ZERO, Vector2.ZERO, 0.055).outcome, ContactResult.Outcome.IN_PLAY)


func test_protection_requires_two_strike_contact_on_a_strike() -> void:
	var save := _hit(Vector2.ZERO, Vector2.ZERO, -0.128, false, true)
	check(save.fought_off and save.outcome == ContactResult.Outcome.FOUL, "fight off a close pitch")
	check_eq(_hit(Vector2.ZERO, Vector2.ZERO, -0.128).outcome, ContactResult.Outcome.WHIFF)
	check_eq(_hit(Vector2.ZERO, Vector2.ZERO, 0.128, true, true).outcome, ContactResult.Outcome.WHIFF)
	check_eq(_hit(Vector2(0.3, 0), Vector2.ZERO, 0.128, false, true).outcome, ContactResult.Outcome.WHIFF)
	check_eq(_hit(Vector2.ZERO, Vector2.ZERO, 0.165, false, true).outcome, ContactResult.Outcome.WHIFF)


func test_stalled_meter_shows_the_target_without_granting_an_auto_stop() -> void:
	var sweet := 0.968
	var shown := Duel.meter_time(0.84, 1.18, sweet, false)
	check(shown < sweet and sweet - shown < Duel.POWER, "one visible gold frame")
	check_eq(Duel.meter_time(shown, 1.25, sweet, true), shown, "read the displayed stop through a hitch")
	check_eq(Duel.meter_time(shown, 1.25, sweet, false), 1.25, "still times out")
	check_eq(Duel.meter_time(0.84, 1.18, sweet, true), 1.18, "no free stop from outside gold")
	for rate: int in [30, 60, 120]:
		for i in range(1, rate + 1):
			var now := float(i) / rate
			check_eq(Duel.meter_time(now - 1.0 / rate, now, sweet, true), now, "normal input clock")
			check_eq(Duel.meter_time(now - 1.0 / rate, now, sweet, false), now, "normal sweep clock")
