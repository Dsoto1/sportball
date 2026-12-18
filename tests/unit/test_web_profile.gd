extends TestCase


func test_preview_keeps_every_roster_and_the_real_dome() -> void:
	var web := ContentLibrary.load_default()
	var desktop := content()
	var clubs := web.teams.duplicate()
	var venue := web.park(&"halo_dome")
	WebProfile.select_venue(web)
	check_eq(web.parks.size(), 1, "one browser venue")
	check_eq(web.parks[0], venue, "the original venue")
	check_eq(web.tuning_for(venue).field_shape, venue.field_shape, "same rules fence")
	check_eq(web.teams, clubs, "no club removed or reordered")
	check_eq(web.teams.size(), 18, "all teams")
	check_eq(desktop.parks.size(), 18, "native library unchanged")
	for team in clubs:
		check(desktop.parks.has(team.stadium_def), "club keeps its home park")
	check(web.validate().is_empty(), "the reduced selection validates")
