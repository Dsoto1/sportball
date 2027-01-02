extends TestCase

const Cage := preload("res://app/batting_cage.gd")


func _barrel() -> ContactResult:
	var hit := ContactResult.new()
	hit.outcome = ContactResult.Outcome.IN_PLAY
	hit.quality = 1.0
	hit.swing_type = SwingIntent.Type.CONTACT
	hit.exit_velocity = 41.0
	return hit


func test_every_pitch_repeats_its_exact_break_and_speed() -> void:
	var cage := Cage.new(content(), 0)
	cage.start(3575, false)
	for family in content().pitches.size():
		cage.family = family
		for spot in 9:
			cage.target = spot
			cage.mph = Cage.MIN_MPH if spot % 2 else Cage.MAX_MPH
			var pitch := cage.next_pitch(tuning(), true)
			check_eq(pitch.family_id, content().pitches[family].id)
			check(absf(pitch.speed * ContactFeedback.MPH - cage.mph) < 0.01, "exact speed")
			check(pitch.in_zone and pitch.location.is_equal_approx(pitch.aim), "fixed spot")
			var sample := pitch.position_at(pitch.travel_time * 0.63)
			var again := cage.next_pitch(tuning(), true, true)
			check_eq(again.position_at(again.travel_time * 0.63), sample, "including knuckle wobble")


func test_tour_visits_each_spot_and_remembers_only_matching_records() -> void:
	var cage := Cage.new(content(), 0)
	cage.mode = Cage.Mode.TOUR
	cage.start(1, false)
	var seen := {}
	for i in Cage.COUNT:
		var pitch := cage.next_pitch(tuning(), false)
		seen[pitch.location] = true
		var hit := _barrel()
		hit.squared_edge = cage.location != Cage.CENTER
		cage.record(hit)
		check_eq(cage.bonus, 100 * mini(i, 5) + (250 if hit.squared_edge else 0))
	check_eq(seen.size(), 9)
	check(cage.complete() and cage.longest == 10 and cage.fair == 10, "completed perfect set")
	cage.record(_barrel())
	check_eq(cage.results.size(), 10)
	var score := cage.score
	cage.start(1, false)
	check_eq(cage.best, score)
	check(cage.results.is_empty() and cage.reps == 0 and cage.score == 0, "clean restart")
	cage.start(1, true)
	check_eq(cage.best, 0, "assist has a separate record")
	cage.change(Cage.Option.SPEED, 1)
	cage.start(1, false)
	check_eq(cage.best, 0, "new speed has a separate record")


func test_only_fair_swings_earn_points_and_perfect_timing_chains() -> void:
	var cage := Cage.new(content(), 0)
	cage.start(2, false)
	for outcome in [ContactResult.Outcome.FOUL, ContactResult.Outcome.WHIFF, ContactResult.Outcome.TAKE]:
		cage.record(_barrel())
		var off := _barrel()
		off.outcome = outcome
		cage.record(off)
		check_eq(cage.chain, 0)
		check_eq(cage.last_points, 0)
	var bunt := _barrel()
	bunt.is_bunt = true
	cage.record(bunt)
	check_eq(cage.score, 3000)
	var late := _barrel()
	late.timing_norm = 0.18
	cage.record(late)
	check_eq(cage.score, 4000)
	check_eq(cage.perfects, 3)
	for i in 12:
		cage.record(_barrel())
	check(not cage.complete() and cage.results.is_empty(), "free swings stay open without storing every rep")
