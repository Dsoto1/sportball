extends TestCase
## Ratings and situational traits are shared by the sim and controller.
## These checks use the real league and never edit its player resources.


func _roster(seed_value: int = 7) -> MatchRoster:
	return MatchRoster.new(content().team(&"gearheads"), content().team(&"glitterati"), seed_value)


func _swing(roster: MatchRoster, state: MatchState, id: StringName, family: StringName = &"changeup",
		kind: SwingIntent.Type = SwingIntent.Type.CONTACT) -> SwingIntent:
	var pitch := PitchResult.new()
	pitch.family_id = family
	var swing := SwingIntent.swing(kind, 0.0)
	roster.apply_batter(swing, roster.player(id), state, pitch, tuning())
	return swing


func test_every_player_has_a_stable_profile() -> void:
	var seen := {}
	var total := 0
	for team in content().teams:
		for p in team.roster:
			total += 1
			var ids := PlayerTraits.for_player(p)
			check(ids.size() >= 2 and ids.size() <= 4, "%s has two to four traits" % p.id)
			var flaws := 0
			for id in ids:
				check_eq(ids.count(id), 1, "%s has %s once" % [p.id, id])
				check(PlayerTraits.description(id) != "" and PlayerTraits.title(id) != "", "text for %s" % id)
				if PlayerTraits.is_flaw(id):
					flaws += 1
				seen[id] = true
			check(flaws <= 1, "%s has at most one flaw" % p.id)
			check_eq(ids, PlayerTraits.for_player(p), "repeatable profile")
	check_eq(total, 306, "18 full squads")
	for id in PlayerTraits.DESCRIPTIONS:
		check(seen.has(id), "there is a player with %s" % id)


func test_authored_profiles_can_override_a_star_without_mutating_the_resource() -> void:
	var who := content().team(&"glitterati").player(&"nhg_who")
	check(PlayerTraits.for_player(who).has(&"showboat"), "Who plays to the crowd")
	var custom := who.duplicate() as PlayerDef
	custom.traits = [&"clutch", &"two_strike"]
	var selected := PlayerTraits.for_player(custom)
	check_eq(selected, custom.traits, "explicit choice takes precedence")
	selected.clear()
	check_eq(custom.traits.size(), 2, "caller does not own the authored array")
	check(who.traits.is_empty(), "shipped resource intact")
	var axle := content().team(&"sentinels").player(&"iss_mcallister")
	check(PlayerTraits.for_player(axle).has(&"glass_cannon"), "Axle can sell out for power")


func test_match_day_is_seeded_independently_of_roster_order() -> void:
	var levels := {}
	var state := new_match()
	for seed_value in 64:
		var roster := _roster(seed_value)
		var reversed := MatchRoster.new(roster.teams[1], roster.teams[0], seed_value)
		for p in roster.teams[0].roster:
			var level := roster.condition(p.id, state)
			check_eq(level, reversed.condition(p.id, state), "same player and seed, reversed clubs")
			levels[level] = true
	check_eq(levels.size(), 5, "all five levels appear")
	for level in range(-2, 3):
		check(levels.has(level) and PlayerTraits.condition_name(level) != "", "named level %d" % level)
	check_eq(_roster().condition(&"", state), 0, "placeholder is neutral")


func test_form_tracks_actual_results_once_and_starts_fresh_next_game() -> void:
	var roster := _roster()
	var s := MatchState.from_teams(roster.teams[0], roster.teams[1], content().rules)
	var batter := s.current_batter()
	var pitcher := s.pitcher(MatchState.HOME)
	var before := roster.condition(batter, s)
	var arm := roster.condition(pitcher, s)
	for i in 3:
		s.apply_pitch_call(MatchState.PitchCall.SWINGING_STRIKE)
	for i in 3:
		check_eq(roster.condition(batter, s), maxi(-2, before - 1), "strikeout cools batter once")
		check_eq(roster.condition(pitcher, s), mini(2, arm + 1), "strikeout lifts pitcher once")
	for i in 4:
		s.apply_pitch_call(MatchState.PitchCall.BALL)
	check_eq(roster.condition(pitcher, s), mini(2, arm + 1) - 1, "a walk hurts command")
	for i in 5:
		s.emit(DomainEvent.RUN_SCORED, {"pitcher": pitcher})
		s.emit(DomainEvent.PLATE_APPEARANCE_ENDED, {"batter": batter, "result": &"single"})
	check_eq(roster.condition(pitcher, s), -2, "cold floor")
	check_eq(roster.condition(batter, s), 2, "hot ceiling")
	check_eq(roster.condition(batter, new_match()), before, "new event log resets the day")
	check_eq(roster.condition(batter, s), 2, "re-reading the old game reconstructs it")


func test_batting_traits_follow_pitch_count_and_bases() -> void:
	var r := _roster()
	var s := new_match()
	var id := &"rwg_paskett"
	var base := _swing(r, s, id)
	for family in [&"slider", &"curveball"]:
		check(_swing(r, s, id, family).window_scale > base.window_scale, "breaking pitch read")
	s.bases[1] = &"runner"
	check(_swing(r, s, id).window_scale > base.window_scale, "clutch")
	var bunt := _swing(r, s, id, &"slider", SwingIntent.Type.BUNT)
	check_near(bunt.window_scale / base.window_scale, 1.15, 0.0001, "only bunt timing applies")
	id = &"rwg_calloway"
	base = _swing(r, s, id)
	s.strikes = 2
	check(_swing(r, s, id).window_scale > base.window_scale, "protect the plate")


func test_rival_and_first_plate_appearance() -> void:
	var r := _roster()
	var other := MatchRoster.new(content().team(&"bankers"), r.teams[1], 7)
	var s := new_match()
	s.is_top = false
	var id := &"nhg_who"
	var first := _swing(r, s, id)
	check(first.power_scale > _swing(other, s, id).power_scale, "extra pop against Gearheads")
	s.strikes = 1
	check(first.power_scale > _swing(r, s, id).power_scale, "first-pitch boost ends")
	s.emit(DomainEvent.PLATE_APPEARANCE_ENDED, {"batter": id, "result": &"ground_out"})
	check(_swing(r, s, id).window_scale > first.window_scale, "slow starter settles in")


func test_glass_cannon_trades_contact_for_power() -> void:
	var r := MatchRoster.new(content().team(&"sentinels"), content().team(&"legion"))
	var s := new_match()
	var id := &"iss_mcallister"
	var straight := _swing(r, s, id, &"fastball")
	var power := _swing(r, s, id, &"fastball", SwingIntent.Type.POWER)
	check(straight.window_scale > _swing(r, s, id).window_scale, "hunts fastballs")
	check(power.power_scale > straight.power_scale and power.window_scale < straight.window_scale, "risk and reward")


func test_pitcher_traits_keep_fatigue_and_change_with_the_count() -> void:
	var r := _roster()
	var s := new_match()
	var p := r.player(&"nhg_tomorrow")
	var first := r.pitcher_mods(p, s, tuning())
	s.strikes = 2
	var finish := r.pitcher_mods(p, s, tuning())
	check(first["speed"] > finish["speed"] and finish["break"] > first["break"], "heater then putaway")
	s.balls = 3
	check(r.pitcher_mods(p, s, tuning())["scatter"] > finish["scatter"], "three-ball nerves")
	s.pitches_by[p.id] = 150
	check_eq(r.pitcher_mods(p, s, tuning())["fatigue"], 1.0, "fatigue retained")
	p = r.player(&"rwg_hollerith")
	var empty := r.pitcher_mods(p, s, tuning())
	s.bases[2] = &"runner"
	check(r.pitcher_mods(p, s, tuning())["scatter"] < empty["scatter"], "ace under pressure")
	p = r.player(&"nhg_gloss")
	var early := r.pitcher_mods(p, s, tuning())
	s.inning = s.innings_scheduled
	check(r.pitcher_mods(p, s, tuning())["speed"] > early["speed"], "closer saves extra velocity")


func test_form_affects_new_swing_and_field_snapshots() -> void:
	var r := _roster()
	var s := new_match()
	var p := r.player(&"rwg_calloway")
	for i in 5:
		s.emit(DomainEvent.PLATE_APPEARANCE_ENDED, {"batter": p.id, "result": &"strikeout"})
	var cold := FielderState.new()
	r.apply_defense(cold, p, s)
	var swing := _swing(r, s, p.id)
	for i in 5:
		s.emit(DomainEvent.PLATE_APPEARANCE_ENDED, {"batter": p.id, "result": &"single"})
	var hot := FielderState.new()
	r.apply_defense(hot, p, s)
	check(cold.wall_climber and hot.wall_climber, "climber in either condition")
	check(cold.error_scale > 1.0 and hot.error_scale < 1.0, "form only affects new snapshots")
	check(_swing(r, s, p.id).window_scale > swing.window_scale, "hot swing has more margin")
	for pair in [[&"rwg_brightwater", "double_play_artist"], [&"nhg_vandermeer", "cannon_arm"], [&"nhg_today", "bad_knees"]]:
		var f := FielderState.new()
		r.apply_defense(f, r.player(pair[0]), s)
		check(f.get(pair[1]), "applied %s" % pair[1])


func test_ai_uses_the_same_swing_adjustments_without_a_new_rng_draw() -> void:
	var r := _roster()
	var s := new_match()
	var p := r.player(&"rwg_paskett")
	var family := content().pitch(&"slider")
	var pitch := PitchResult.new()
	pitch.family_id = family.id
	pitch.location = PitchResolver.zone_center(tuning())
	var ai_rng := MatchRng.new(81)
	var plain_rng := MatchRng.new(81)
	for i in 24:
		var ai := AiBatter.decide(pitch, family, s, tuning(), ai_rng, r.teams[0], p, r)
		var plain := AiBatter.decide(pitch, family, s, tuning(), plain_rng, r.teams[0], p)
		check_eq(ai.type, plain.type, "same choice")
		if ai.type != SwingIntent.Type.NONE:
			var manual := _swing(r, s, p.id, family.id, ai.type)
			check_eq(ai.window_scale, manual.window_scale, "same timing")
			check_eq(ai.power_scale, manual.power_scale, "same power")
	check_eq(ai_rng.randf(), plain_rng.randf(), "unchanged gameplay RNG")
