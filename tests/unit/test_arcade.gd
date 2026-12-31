extends TestCase

const Show := preload("res://app/show_meter.gd")
const Rush := preload("res://app/glove_rush.gd")


func _turn() -> PlayOutcome:
	var o := PlayOutcome.new()
	o.kind = PlayOutcome.KIND_DOUBLE_PLAY
	o.throws.assign([{"base": 2, "release": 1.5}, {"base": 1, "no_look": "clean"}])
	o.outs.assign([{"base": 2, "kind": PlayOutcome.OUT_FORCE}, {"base": 1, "kind": PlayOutcome.OUT_FORCE}])
	return o


func test_crowd_only_rewards_a_completed_clean_turn_once() -> void:
	var meter := Show.new()
	var o := _turn()
	check_eq(meter.award(o, null, false), 35)
	check_eq(meter.award(o, null, false), 0)
	o = _turn()
	o.throws[1].no_look = "early"
	check_eq(meter.award(o, null, false), 0)
	o = _turn()
	o.throws[0].wild = true
	check_eq(meter.award(o, null, false), 0)
	check_eq(meter.points, 35)
	o = _turn()
	o.outs.pop_back()
	check(not Show.no_look(o), "only one force")
	o = _turn()
	o.throws[0].base = 3
	check(not Show.no_look(o), "wrong throw sequence")


func test_rush_same_card_resets_streak_and_repeats_contact_stream() -> void:
	var r := Rush.new()
	r.start(3789)
	var seeds := r._seeds.duplicate()
	var f := FieldingResult.new()
	for i in 9:
		r.deal()
		check_eq(r.deck.rep_seed, seeds[i])
		r.record(_turn(), f, true, i != 1)
		if i == 1:
			check_eq(r.rows[1].points, 0)
			check_eq(r.chain, 0)
	check(r.complete(), "nine results")
	r.record(_turn(), f, true, true)
	check_eq(r.rows.size(), 9)
	r.start(3789)
	check_eq(r.total, 0)
	check_eq(r._seeds, seeds)
	check(r.rows.is_empty(), "clear the previous card")
	r.start(3790)
	check(r._seeds != seeds, "fresh seed")


func test_rush_backup_credit_and_medals() -> void:
	var r := Rush.new()
	r.start(17)
	r.record(_turn(), FieldingResult.new(), false, true)
	check_eq(r.total, 400)
	check_eq(r.medal(), "")
	for i in Rush.CUTS.size():
		r.total = Rush.CUTS[i]
		check_eq(r.medal(), Rush.MEDALS[i + 1])


func test_exact_retry_compares_cumulative_scores() -> void:
	var r := Rush.new()
	var f := FieldingResult.new()
	r.start(10)
	for i in 9:
		r.deal()
		r.record(_turn(), f, false, true)
	r.start(10, true)
	check_eq(r.pace(), "")
	r.record(_turn(), f, false, true)
	check_eq(r.pace(), "EVEN")
	r.deal()
	r.record(_turn(), f, true, false)
	check_eq(r.pace(), "-500 VS LAST")
	r.start(11)
	check(r.previous.is_empty(), "do not compare different cards")
