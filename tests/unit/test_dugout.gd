extends TestCase
## Scouting must stay read-only, including after the last reserve is used.


func test_scouting_tabs_reach_both_rosters_without_substituting() -> void:
	var roster := MatchRoster.new(content().teams[0], content().teams[1])
	var state := MatchState.from_teams(roster.teams[0], roster.teams[1], content().rules)
	var menu := MatchHud.Dugout.new()
	var current := state.pitcher(MatchState.HOME)
	var reserve := roster.teams[1].bullpen[0]
	menu.open(roster, state, tuning(), MatchState.HOME, [current, reserve], false)
	check_eq(menu.choice(), reserve, "one button confirms the first available reliever")
	menu.navigate(0, -1, false)
	check_eq(menu.choice(), &"", "incumbent is for comparison")
	for club in [1, 0]:
		menu.navigate(1, 0, true)
		var seen := {}
		for i in roster.teams[club].roster.size():
			check_eq(menu.choice(), &"", "roster cannot confirm a substitution")
			seen[menu._rows[menu._index]] = true
			menu.navigate(0, 1, true)
		for p in roster.teams[club].roster:
			check(seen.has(p.id), "can scout " + p.display_name)
	menu.navigate(1, 0, false)
	check_eq(menu.choice(), reserve)
	check_eq(state.pitcher(MatchState.HOME), current)
	menu.close()
	check_eq(menu.choice(), &"")
	menu.free()


func test_empty_bench_keeps_scouting_available() -> void:
	var roster := MatchRoster.new(content().teams[0], content().teams[1])
	var state := MatchState.from_teams(roster.teams[0], roster.teams[1], content().rules)
	var menu := MatchHud.Dugout.new()
	menu.open(roster, state, tuning(), MatchState.AWAY, [state.current_batter()], false)
	menu.navigate(0, 1, false)
	check_eq(menu.choice(), &"")
	menu.navigate(-1, 0, false)
	check(menu._rows.has(state.pitcher(MatchState.HOME)), "can inspect opposing pitcher")
	check_eq(menu.choice(), &"")
	menu.free()


func test_hud_traits_and_condition_are_readable_for_every_club() -> void:
	var colors := {}
	for level in range(-2, 3):
		colors[MatchHud.Dugout.condition_color(level)] = true
	check_eq(colors.size(), 5, "each condition has its own color")
	for team in content().teams:
		for p in team.roster:
			var summary := MatchHud.Dugout.summary(p, 275.0)
			check(not summary.is_empty(), p.display_name + " shows at least one trait")
			check(MenuStyle.text_width(summary, MenuStyle.body(), 15) <= 275.0, "full names fit on card")
			for id in PlayerTraits.for_player(p):
				check(not PlayerTraits.description(id).is_empty(), "scouting explains " + String(id))


func test_pitch_and_batting_cards_follow_the_next_at_bat() -> void:
	var roster := MatchRoster.new(content().teams[0], content().teams[1])
	var state := MatchState.from_teams(roster.teams[0], roster.teams[1], content().rules)
	var hud := MatchHud.new()
	hud._ready()
	hud.set_roster(roster)
	hud.show_batting(true)
	for turn in 2:
		hud.show_state(state, MatchState.AWAY)
		var hitter := roster.player(state.current_batter())
		var arm := roster.player(state.pitcher(MatchState.HOME))
		for card in [hud._hitter, hud._batter_card, hud._pitcher_card]:
			var player := arm if card == hud._pitcher_card else hitter
			var level := roster.condition(player.id, state)
			check_eq(card["form"].text, PlayerTraits.condition_name(level).to_upper())
			check_eq(card["form"].get_theme_color("font_color"), MatchHud.Dugout.condition_color(level))
			check_eq(card["traits"].text, MatchHud.Dugout.summary(player, 275.0))
		for strike in 3:
			state.apply_pitch_call(MatchState.PitchCall.SWINGING_STRIKE)
	hud.free()
