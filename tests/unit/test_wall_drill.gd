extends TestCase

const WallDrill := preload("res://app/wall_drill.gd")


func test_every_starting_center_fielder_can_reach_the_drill_in_every_park() -> void:
	var lib := content()
	for home in lib.teams:
		var t := lib.tuning_for(home.stadium_def)
		var contact := WallDrill.practice_contact(t)
		var visitors := lib.teams[1] if home == lib.teams[0] else lib.teams[0]
		for defense in lib.teams:
			var away := visitors if defense == home else defense
			var state := MatchState.from_teams(away, home, lib.rules)
			state.is_top = defense == home
			var play := BallInPlay.create(contact, state, t, MatchRoster.new(away, home))
			var where := "%s at %s" % [defense.team_name, home.stadium_def.display_name]
			check_eq(play.trajectory.result, BallTrajectory.Result.HOME_RUN, where)
			check(play.fielding.is_wall_jump and play.fielding.fielder_id == &"cf", "reachable for " + where)


func test_drill_is_repeatable_and_uses_the_unmodified_park() -> void:
	var t := content().tuning_for(content().team(&"glitterati").stadium_def)
	var wall := t.field_shape.points.duplicate()
	var air := FieldLayout.drag(t)
	var a := WallDrill.practice_contact(t)
	var b := WallDrill.practice_contact(t)
	check_eq(a.exit_velocity, b.exit_velocity, "same swing on retry")
	check_eq(t.field_shape.points, wall, "same fence")
	check_eq(FieldLayout.drag(t), air, "same air")
	check_eq(a.outcome, ContactResult.Outcome.IN_PLAY, "fair contact")
	check_eq(a.spray_angle, 0.0, "straightaway center")
