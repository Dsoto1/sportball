extends TestCase

const Practice := preload("res://app/field_practice.gd")


func test_mixed_rotation_and_exact_retries() -> void:
	var practice := Practice.new(42)
	var seen := {}
	for i in 5:
		practice.next()
		seen[practice.mode] = true
		var a := new_match()
		var b := new_match()
		var c := practice.prepare(a, tuning())
		var retry := practice.prepare(b, tuning())
		check_eq([c.exit_velocity, c.launch_angle, c.spray_angle], [retry.exit_velocity, retry.launch_angle, retry.spray_angle])
		check_eq(a.bases, b.bases)
		check_eq(a.bases.count(&""), 2 if practice.mode in [Practice.HOME, Practice.TURN] else 3)
	check_eq(seen.size(), 5, "every drill exactly once")


func test_practice_needs_the_requested_out() -> void:
	var practice := Practice.new(1)
	var outcome := PlayOutcome.new()
	outcome.kind = PlayOutcome.KIND_FIELDERS_CHOICE
	outcome.outs.append({"kind": PlayOutcome.OUT_TAG, "base": 4})
	practice.mode = Practice.HOME
	practice.score(outcome, FieldingResult.new())
	check_eq(practice.streak, 1)
	practice.mode = Practice.TURN
	practice.score(outcome, FieldingResult.new())
	check_eq(practice.streak, 0)
	check_eq(practice.made, 1)
	check_eq(practice.attempts, 2)
