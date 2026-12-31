extends TestCase
const Book := preload("res://app/rival_book.gd")


func test_duels_follow_players_and_reverse_once() -> void:
	var book := Book.new()
	check(not book.duel(&"a", &"p", false), "first K")
	check(not book.duel(&"a", &"p", false), "second K")
	check_eq(book.matchup(&"a", &"p", {}).count, -2)
	check(book.matchup(&"b", &"p", {}).is_empty(), "pinch hitter")
	check(book.matchup(&"a", &"q", {}).is_empty(), "reliever")
	check(book.duel(&"a", &"p", true), "hitter answers")
	check(not book.duel(&"a", &"p", true), "already answered")
	check(book.duel(&"a", &"p", false), "pitcher answers")


func test_fielders_must_be_in_game_to_answer_a_robbery_or_tag() -> void:
	var b := Book.new()
	var defense := {&"cf": &"fly", &"c": &"mitt"}
	b.deny(Book.WALL, &"a", &"fly")
	b.deny(Book.PLATE, &"a", &"mitt")
	check(not b.reply(Book.WALL, &"a", {&"cf": &"sub"}), "absent rival")
	check(not b.reply(Book.WALL, &"b", defense), "different hitter")
	check_eq(b.matchup(&"a", &"p", defense).opponent, &"fly")
	check(b.reply(Book.WALL, &"a", defense), "extra bases")
	check_eq(b.matchup(&"a", &"p", defense).opponent, &"mitt")
	check(b.reply(Book.PLATE, &"a", defense), "scored")
	check(not b.reply(Book.PLATE, &"a", defense), "one reply")
	check(b.matchup(&"a", &"p", defense).is_empty(), "cleared")


func test_pair_and_rival_history_survive_reload() -> void:
	var file := "user://duo-test-%d.cfg" % OS.get_process_id()
	var b := Book.new(file)
	check_eq(b.turn(&"a", &"b"), 1)
	b.deny(Book.WALL, &"c", &"a")
	b.duel(&"d", &"p", true)
	b.save()
	var saved := Book.new(file)
	check_eq(saved.turn(&"b", &"a"), 2)
	check_eq(saved.turn(&"b", &"c"), 1)
	check_eq(saved.turn(&"b", &"b"), 0)
	check_eq(saved.matchup(&"d", &"p", {}).count, 1)
	check(saved.reply(Book.WALL, &"c", {&"lf": &"a"}), "saved robbery")
	DirAccess.remove_absolute(file)


func test_pair_requires_clean_forces_in_order() -> void:
	var o := PlayOutcome.new()
	for base in [2, 1]:
		o.throws.append({"base": base})
		o.outs.append({"kind": PlayOutcome.OUT_FORCE, "base": base})
	check(Book.clean_turn(o), "two clean throws")
	o.throws[1].no_look = "early"
	check(not Book.clean_turn(o), "rushed")
	o.throws[1].no_look = "clean"
	check(Book.clean_turn(o), "no-look")
	o.outs[0].kind = PlayOutcome.OUT_TAG
	check(not Book.clean_turn(o), "tag")
	o.outs[0].kind = PlayOutcome.OUT_FORCE
	o.errors.append({"type": "bobble"})
	check(not Book.clean_turn(o), "error")


func test_reply_does_not_steal_the_hitters_encore() -> void:
	var meter := preload("res://app/show_meter.gd").new()
	var batter := PlayerDef.new()
	batter.id = &"batter"
	batter.charisma = 0
	var runner := PlayerDef.new()
	runner.id = &"runner"
	var o := PlayOutcome.new()
	o.kind = PlayOutcome.KIND_DOUBLE
	meter.award(o, null, true, batter)
	meter.credit_player(runner, Book.BONUS)
	check(meter.try_encore(0.5), "hitter can still tap")
	check_eq(meter.scores[batter.id], 20)
	check_eq(meter.scores[runner.id], 10)
	check_eq(meter.points, 30)
	for turns in [1, 2, 5]:
		var expected := 5 if turns == 1 else (8 if turns == 2 else 10)
		var next := PlayOutcome.new()
		next.kind = PlayOutcome.KIND_DOUBLE_PLAY
		next.outs.assign([{"kind": PlayOutcome.OUT_FORCE, "base": 2}, {"kind": PlayOutcome.OUT_FORCE, "base": 1}])
		meter.award(next, null, false, batter)
		var before: int = meter.scores[runner.id]
		check(meter.try_encore(0.51, runner, turns), "paired encore")
		check(not meter.try_encore(0.52, runner, turns), "one partner bonus")
		check_eq(meter.scores[runner.id], before + expected)


func test_live_results_give_credit_to_the_pivot_and_the_plate_receiver() -> void:
	var book := Book.new()
	var state := MatchState.from_teams(content().teams[0], content().teams[1], content().rules)
	var bip := BallInPlay.new()
	bip.tuning = tuning()
	bip.batter_id = state.current_batter()
	var defense: Dictionary = state.defense[state.fielding_team()]
	for pos in bip.tuning.fielder_ids:
		var f := FielderState.new()
		f.player_id = defense[pos]
		bip.fielders.append(f)
	bip.fielding = FieldingResult.new()
	bip.fielding.fielder_index = bip.tuning.fielder_ids.find(&"ss")
	var o := PlayOutcome.new()
	o.kind = PlayOutcome.KIND_DOUBLE_PLAY
	for base in [2, 1]:
		o.throws.append({"base": base})
		o.outs.append({"base": base, "kind": PlayOutcome.OUT_FORCE})
	var regular := book.observe(o, bip, state)
	check_eq(regular.turns, 1)
	check_eq(bip.fielders[regular.partner].player_id, defense[&"2b"])
	o.throws[1].no_look = "clean"
	var flair := book.observe(o, bip, state)
	check_eq(flair.turns, 2)
	check_eq(bip.fielders[flair.partner].player_id, defense[&"ss"])
	var tag := PlayOutcome.new()
	tag.throws.append({"base": 4, "arrival": 2.8})
	tag.outs.append({"base": 4, "kind": PlayOutcome.OUT_TAG, "runner_id": &"speed", "time": 2.9})
	book.observe(tag, bip, state)
	check_eq(book.matchup(&"speed", &"p", defense).opponent, defense[&"c"])
	var hr := PlayOutcome.new()
	hr.kind = PlayOutcome.KIND_HOME_RUN
	hr.runs.append(&"speed")
	check_eq(book.observe(hr, bip, state).answers[&"speed"], "PLATE PAYBACK")
	check(book.observe(hr, bip, state).answers.is_empty(), "plate paid back once")
