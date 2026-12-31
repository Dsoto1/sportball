extends TestCase
const Show := preload("res://app/show_meter.gd")


func test_personality_is_stable_and_independent_of_charisma() -> void:
	var seen := {}
	for team in content().teams:
		for p in team.roster:
			var kind := PlayerIdentity.role(p)
			seen[kind] = true
			var copy := p.duplicate() as PlayerDef
			check_eq(PlayerIdentity.charisma(copy), PlayerIdentity.charisma(p))
			copy.charisma = 100
			check_eq(PlayerIdentity.role(copy), kind)
	check_eq(seen.size(), 4)


func test_counts_control_pitch_selection_and_two_strike_protection() -> void:
	var p := PlayerDef.new()
	p.id = &"nhg_tomorrow"
	var state := new_match()
	state.strikes = 2
	var slider := content().pitch(&"slider")
	var lively := AiPitcher.weight(slider, state, &"", p, null)
	p.id = &"rwg_hollerith"
	check(lively > 2 * AiPitcher.weight(slider, state, &"", p, null), "two strike breaking ball")
	state.balls = 3
	var full := AiPitcher.weight(slider, state, &"", p, null)
	p.id = &"nhg_tomorrow"
	check_eq(full, AiPitcher.weight(slider, state, &"", p, null))
	for i in 4:
		check_eq(PlayerIdentity.swing_scale(i, false, 1, 2), 1.0)


func test_opening_pitch_decisions_change_for_equal_ratings() -> void:
	var p := PlayerDef.new()
	var s := new_match()
	var pitch := PitchResult.new()
	pitch.location = PitchResolver.zone_center(tuning())
	var swings := [0, 0]
	for j in 2:
		p.id = [&"rwg_brightwater", &"nhg_who"][j]
		for i in 150:
			var ai := AiBatter.decide(pitch, content().pitch(&"fastball"), s, tuning(), MatchRng.new(i), null, p)
			swings[j] += int(ai.type != SwingIntent.Type.NONE)
	check(swings[1] > swings[0], "first-pitch aggression")


func test_one_encore_per_play_and_personal_totals() -> void:
	var p := PlayerDef.new()
	p.id = &"star"
	p.charisma = 100
	var meter := Show.new()
	var o := PlayOutcome.new()
	o.kind = PlayOutcome.KIND_HOME_RUN
	check_eq(meter.award(o, null, true, p), 30)
	check(meter.try_encore(Show.OPEN), "inclusive window")
	check(not meter.try_encore(0.52), "no double dip")
	check_eq(meter.award(o, null, true, p), 0)
	check_eq(meter.points, 40)
	var other := PlayerDef.new()
	other.id = &"other"
	other.charisma = 0
	o = PlayOutcome.new()
	o.kind = PlayOutcome.KIND_DOUBLE
	check_eq(meter.award(o, null, true, other), 10)
	check(not meter.try_encore(0.22), "early")
	check(not meter.try_encore(0.55), "no retry")
	check_eq(meter.tap_at, 0.22)
	check_eq(meter.leader, p)
	check_eq(meter.scores[p.id], 40)
	check_eq(meter.points, 50)
	o = PlayOutcome.new()
	o.kind = PlayOutcome.KIND_SINGLE
	check_eq(meter.award(o, null, true, other), 0)
	check(not meter.try_encore(0.5), "no award for ordinary singles")
	check_eq(meter.tap_at, -1.0)
	o = PlayOutcome.new()
	o.kind = PlayOutcome.KIND_DOUBLE
	meter.award(o, null, true, other)
	check(not meter.try_encore(0.9), "late")
	check_eq(meter.encore, "LATE")


func test_signature_moves_are_baked_for_both_hands() -> void:
	var body := ActorView.BODY.instantiate()
	var lib := BaseballMoves.library(body.find_child("Skeleton3D"), body.find_child("AnimationPlayer"))
	for name in PlayerIdentity.MOVES + ["Bump"]:
		for suffix in ["", "_L"]:
			var clip := lib.get_animation(name + suffix)
			check_eq(clip.length, 1.0)
			check(clip.get_track_count() >= PoseBaker.BODY_BONES.size(), name)
	body.free()
