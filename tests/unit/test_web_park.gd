extends TestCase
## The browser keeps the live park and the field layout on a small geometry
## budget. Pass the profile explicitly so this runs in the desktop suite.


func test_web_halo_keeps_live_club_boards_and_crowd() -> void:
	var park := content().park(&"halo_dome")
	# Even visiting teams can use the showcase park as their home.
	var home := content().team(&"gearheads")
	var away := content().team(&"glitterati")
	var stadium := Stadium.new()
	stadium.build(content().tuning_for(park), park, home, away, true)
	for node in ["Halo", "SeatingBowl", "BattersEye", "HaloTerraces/Deco", "HaloTerraces/Marquee", "HaloTerraces/Skyline"]:
		check(stadium.has_node(node), "keeps %s" % node)
	var state := MatchState.from_teams(away, home, content().rules)
	state.score[MatchState.HOME] = 3
	stadium.update_scoreboard(state, MatchRoster.new(away, home))
	var jumbo := stadium.get_node("Centerpiece/Jumbotron") as Jumbotron
	check_eq(jumbo.size, Vector2i(640, 360), "quarter-resolution video board")
	check_eq(jumbo._labels["home_score"].text, "3", "updates the live video board")
	check_eq(jumbo._home, home, "video board follows the selected home club")
	var fans := 0
	var triangles := 0
	for batch: MultiMeshInstance3D in stadium.find_children("*", "MultiMeshInstance3D", true, false):
		var mm := batch.multimesh
		triangles += mm.mesh.get_faces().size() / 3 * mm.instance_count
		if batch.name.begins_with("Crowd"):
			fans += mm.instance_count
			check_eq(batch.material_override, stadium._crowd_mat, "a shared crowd reaction")
	for mesh: MeshInstance3D in stadium.find_children("*", "MeshInstance3D", true, false):
		triangles += mesh.mesh.get_faces().size() / 3
	check(fans > 5000, "the stands are full (%d fans)" % fans)
	check(triangles < 110000, "instanced and individual park meshes fit the budget (%d triangles)" % triangles)
	stadium.free()


func test_batched_wall_matches_the_playing_field() -> void:
	var park := content().park(&"halo_dome")
	var t := content().tuning_for(park)
	var field := GrayboxField.new()
	field.build(t, park, true)
	check_eq(field._grass_mat.shader, GrayboxField.WEB_SURFACE, "use the browser field shader")
	var walls := (field.get_node("Wall") as MultiMeshInstance3D).multimesh
	check_eq(walls.instance_count, 72, "all padded panels share a draw")
	for panel in ["WallCap", "WarningTrack"]:
		var batch := field.get_node(panel) as MultiMeshInstance3D
		check_eq(batch.multimesh.instance_count, walls.instance_count, "one %s per wall" % panel)
	# The dummy headless renderer always returns identity for MultiMesh transforms.
	if DisplayServer.get_name() != "headless":
		_check_panel_positions(walls, t)
	for light: Light3D in field.find_children("*", "Light3D", true, false):
		check(not light.shadow_enabled, "no shadow maps for %s" % light.name)
	for world: WorldEnvironment in field.find_children("*", "WorldEnvironment", true, false):
		var env := world.environment
		check(env.sky.sky_material is ShaderMaterial and env.sky.sky_material.shader == preload("res://presentation/stadium/afterglow.gdshader"), "procedural dusk with no imported sky")
		check(not env.glow_enabled and not env.ssao_enabled and not env.adjustment_enabled, "no post-process passes")
	field.free()


func _check_panel_positions(walls: MultiMesh, t: BaseballTuning) -> void:
	for i in walls.instance_count:
		var panel := walls.get_instance_transform(i)
		var a := lerpf(-t.foul_line_angle, t.foul_line_angle, float(i) / walls.instance_count)
		var foot := panel.origin - panel.basis.y * 0.5
		# Each wall has 10 cm overlap at its ends, matching the desktop wall.
		var start := foot + panel.basis.x * 0.5 - panel.basis.x.normalized() * 0.1
		var fence := FieldLayout.direction_for_spray(a) * FieldLayout.fence_distance(a, t)
		check(start.distance_to(fence) < 0.001, "panel %d starts at the rules fence" % i)


func test_web_match_can_start_before_venue_selection() -> void:
	# MatchView.setup constructs a temporary field before it receives a park.
	var field := GrayboxField.new()
	field.build(tuning(), null, true)
	check_eq(field._grass_mat.shader, GrayboxField.WEB_SURFACE, "temporary field needs no desktop normals")
	check_eq(field._dirt_mat.shader, GrayboxField.WEB_SURFACE, "temporary dirt needs no desktop normals")
	field.free()
