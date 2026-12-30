extends TestCase


func test_matchup_hit_targets_are_distinct_and_visible() -> void:
	var card := MatchHud.MatchupCard.new()
	var bounds := Rect2(Vector2.ZERO, card.SIZE)
	for side in 2:
		for turn: int in [-1, 0, 1]:
			var rect := card.button(side, turn)
			check(bounds.encloses(rect), "control fits inside the panel")
			for point: Vector2 in [rect.position + Vector2.ONE, rect.get_center(), rect.end - Vector2.ONE]:
				check_eq(card.hit(point), Vector2i(side, turn), "one side and one action")
	check_eq(card.hit(Vector2(520, 342)), Vector2i(-1, 0), "gap between clubs")
	card.free()


func test_loading_freezes_match_time_and_drill_input() -> void:
	var director := MatchDirector.new()
	director.state = new_match()
	director.loading = true
	director._phase = MatchDirector.Phase.PREGAME
	director._process(3.0)
	director.start_wall_drill()
	check_eq(director.phase_time(), 0.0, "still waiting for the field")
	check_eq(director.current_phase(), MatchDirector.Phase.PREGAME, "second start ignored")
	director.free()


func test_club_marks_and_direct_picks_cover_the_whole_league() -> void:
	var teams := content().teams
	var card := MatchHud.MatchupCard.new()
	card.info = {"clubs": teams}
	var unique := {}
	for i in teams.size():
		var index := MenuStyle.CLUB_IDS.find(teams[i].id)
		check(index >= 0 and not unique.has(index), "distinct mark for %s" % teams[i].id)
		unique[index] = true
		var rect := card.slot(i, teams.size())
		check_eq(card.hit(rect.get_center()), Vector2i(2, i), "pick %s" % teams[i].id)
		check(rect.position.x >= -280 and rect.end.x <= 1320, "within the 1600-wide canvas")
	check_eq(teams.size(), MenuStyle.CLUB_IDS.size())
	check_eq(MenuStyle.CLUB_MARKS.get_width(), 2 * MenuStyle.CLUB_MARKS.get_height())
	card.free()
