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


func test_scout_hold_and_release_keep_the_next_pitch_clear() -> void:
	var hud := MatchHud.new()
	hud._ready()
	var roster := MatchRoster.new(content().teams[0], content().teams[1])
	var state := MatchState.from_teams(roster.teams[0], roster.teams[1], content().rules)
	hud.set_roster(roster)
	hud.show_state(state, MatchState.AWAY)
	hud.show_batting(true, [content().pitch(&"slider")])
	check(hud._strip.visible and not hud._pitch_list.visible, "start with the small stat strip")
	check_eq(hud._slug.text, roster.player(state.current_batter()).display_name.to_upper())
	Input.action_press(&"pickoff")
	hud._process(0.016)
	check(hud._pitch_list.visible and hud._pitcher_card.panel.visible, "show opposing pitcher")
	check(hud._hitter.box.visible and not hud._strip.visible, "show hitter ratings")
	hud.set_gamepad(true)
	hud.show_pitching(false)
	check(hud._pitch_list.visible and hud._pitch_rows[0].row.visible, "hold through device change")
	Input.action_release(&"pickoff")
	hud._process(0.016)
	check(hud._strip.visible and not hud._pitch_list.visible and not hud._banner.box.visible, "release clears the lane")
	hud.set_live_field(true)
	check(not hud._strip.visible and not hud._swing_box.visible, "no batting prompts in the field")
	hud.free()


func test_opening_tip_clears_the_left_handers_helmet() -> void:
	var hud := MatchHud.new()
	hud._ready()
	hud.set_anchors_preset(Control.PRESET_TOP_LEFT)
	hud.size = Vector2(1600, 900)
	var roster := MatchRoster.new(content().team(&"gearheads"), content().team(&"glitterati"))
	var state := MatchState.from_teams(roster.teams[0], roster.teams[1], content().rules)
	hud.set_roster(roster)
	hud.show_callout("PLAY BALL", "Swing as the ring closes")
	hud.show_state(state, MatchState.AWAY)
	hud.show_batting(true)
	check(hud._lefty and hud._callout_box.get_rect().end.x < 800, "opening tip goes opposite the lefty")
	hud.show_batting(false)
	hud.show_callout("OUT")
	check_near(hud._callout_box.get_rect().end.x, 1576.0, 0.1, "live calls return to the right")
	hud.free()


func test_portrait_refreshes_only_for_a_new_hitter_and_swaps_the_robot() -> void:
	var photo := MatchHud.Portrait.new()
	var club := content().team(&"gearheads")
	var player := club.player(&"rwg_calloway")
	photo.pose(player, club)
	check_eq(photo.render_target_update_mode, SubViewport.UPDATE_ONCE)
	check(photo._head.visible and not photo._machine.visible, "show Wren")
	var original := photo._head.face.mesh
	# Simulate the renderer consuming the single requested frame.
	photo.render_target_update_mode = SubViewport.UPDATE_DISABLED
	photo.pose(player, club)
	check_eq(photo.render_target_update_mode, SubViewport.UPDATE_DISABLED, "same player reuses the shot")
	var robots := content().team(&"sentinels")
	photo.pose(robots.player(&"iss_mcallister"), robots)
	check_eq(photo.render_target_update_mode, SubViewport.UPDATE_ONCE)
	check(photo._machine.visible and not photo._head.visible, "show visor")
	photo.pose(player, club)
	check(photo._head.visible and photo._head.face.mesh == original, "restore sculpt after robot")
	photo.free()
