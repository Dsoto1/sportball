extends TestCase

const WebKit := preload("res://presentation/match/web_kit.gd")


func test_browser_kit_uses_one_shared_surface_per_piece() -> void:
	for name: String in ["cap", "batting_helmet", "cleat", "face"]:
		var a := WebKit.piece(name)
		var b := WebKit.piece(name)
		check(a.mesh == b.mesh, "%s shares geometry" % name)
		check_eq(a.mesh.get_surface_count(), 1, "%s uses one surface" % name)
		var count := a.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array
		check(count.size() > 0 and count.size() <= 400 * 3, "%s has at most 400 triangles" % name)
		var bounds := a.get_aabb()
		if name == "cleat":
			check_near(bounds.size.z, ActorView.CLEAT_LENGTH, 0.01, "matches the animation's foot length")
			check_near(bounds.position.y, 0.0, 0.001, "sole at the attachment height")
		elif name != "face":
			var width := ActorView.CAP_WIDTH if name == "cap" else ActorView.HELMET_WIDTH
			check_near(bounds.size.x, width, 0.012, "same hat width as the sculpted version")
			check(bounds.end.z > absf(bounds.position.z), "bill extends forward")
		a.free()
		b.free()


func test_contact_shadow_stays_grounded_during_the_jump_and_tracks_the_mound() -> void:
	var left := Vector3(0.3, 0.0, -95.0)
	var right := Vector3(-0.3, 0.0, -95.0)
	var on_track := FootPlant.shadow_transform(left, right)
	var at_peak := FootPlant.shadow_transform(left + Vector3.UP * 3.0, right + Vector3.UP * 3.0)
	check_eq(on_track, at_peak, "the oval stays on the track")
	check(on_track.origin.y > GrayboxField.TRACK_TOP, "above the track")
	var center := FieldLayout.MOUND_CENTER + Vector3.BACK * 0.5
	var slope := FootPlant.shadow_transform(center + Vector3.RIGHT * 0.25, center - Vector3.RIGHT * 0.25)
	check(slope.basis.y.is_equal_approx(FieldLayout.ground_normal(center)), "tilts with mound")
	check_near(slope.origin.y - FieldLayout.ground_height(center), on_track.origin.y, 0.001, "height over mound")
	check(FootPlant.shadow_transform(left, left).basis.determinant() > 0.0, "crossed feet keep a valid basis")


func test_browser_helmet_wraps_below_the_brow_and_covers_both_ears() -> void:
	var hat := WebKit.piece("batting_helmet")
	var vertices: PackedVector3Array = hat.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var nape := 0.0
	var bill := 0.0
	var ears := [false, false]
	for p in vertices:
		if p.z < -0.105 and absf(p.x) < 0.035:
			nape = minf(nape, p.y)
		if p.z > 0.15:
			bill = minf(bill, p.y)
		if p.y < -0.21 and absf(p.x) > 0.085:
			ears[int(p.x > 0.0)] = true
	check(bill < -0.09 and bill > -0.13, "bill clears the eyes")
	check(nape < bill - 0.065, "back drops at least 6.5 cm below the bill")
	check(ears[0] and ears[1], "both guards reach below the ears")
	hat.free()


func test_each_bill_curves_down_around_the_brow() -> void:
	for kind in ["cap", "batting_helmet"]:
		var hat := WebKit.piece(kind)
		var arrays := hat.mesh.surface_get_arrays(0)
		var middle := -1.0
		var corners := [-1.0, -1.0]
		for i in arrays[Mesh.ARRAY_VERTEX].size():
			var p: Vector3 = arrays[Mesh.ARRAY_VERTEX][i]
			if not arrays[Mesh.ARRAY_TEX_UV][i].is_equal_approx(Vector2.RIGHT):
				continue
			if absf(p.x) < 0.001:
				middle = p.y
			if absf(p.x) > 0.083:
				corners[int(p.x > 0.0)] = p.y
		for y: float in corners:
			check(y > -0.14 and middle - y > 0.012, "%s turns down on both sides" % kind)
		hat.free()


func test_reused_kit_tracks_club_number_and_pose() -> void:
	var actor := ActorView.new()
	actor.setup(Color.WHITE, "")
	var builds := []
	for id in [&"gearheads", &"glitterati"]:
		var club := content().team(id)
		var player := club.player(&"rwg_calloway" if id == &"gearheads" else &"nhg_vandermeer")
		# Identical palettes on purpose. The team id determines the logo.
		actor.set_look(Color.WHITE, "", Color.BLUE, true, id)
		actor.personality = PlayerIdentity.role(player)
		actor.set_player(player.id, player.number)
		check_eq(actor._hats.size(), 2)
		for material: ShaderMaterial in actor._hats + [actor._cloth_mat]:
			check_eq(material.get_shader_parameter("club"), MenuStyle.CLUB_IDS.find(id))
			check_eq(material.get_shader_parameter("jersey_number"), player.number)
			check_eq(material.get_shader_parameter("marks"), MenuStyle.CLUB_MARKS)
		check_eq(actor._kit.get_shader_parameter("physique"), actor._cloth_mat.get_shader_parameter("physique"))
		builds.append(actor._kit.get_shader_parameter("physique"))
	check(builds[0] < builds[1], "power build broader than speed build")
	actor._pose = ActorView.Pose.DIVE
	check(actor._head.skin.get_shader_parameter("expression").y < 0.0, "effort")
	var focused := actor._head.brows.get_blend_shape_value(0)
	actor._pose = ActorView.Pose.CELEBRATE
	check(actor._head.skin.get_shader_parameter("expression").y > 0.0, "smile")
	check(actor._head.brows.get_blend_shape_value(0) > focused, "brows relax on celebration")
	actor.set_look(Color.WHITE, "")
	actor.set_player("", -1)
	for hat in actor._hats:
		check_eq(hat.get_shader_parameter("club"), -1, "reset club")
		check_eq(hat.get_shader_parameter("jersey_number"), -1, "reset number")
	actor.free()


func test_hair_is_shared_by_cut_and_helmet_fit() -> void:
	const Look := preload("res://presentation/match/roster_look.gd")
	const Hair := preload("res://presentation/match/player_hair.gd")
	for cut in Look.Cut.values():
		if cut == Look.Cut.FADE:
			check(Hair.mesh_for(cut, false) == null, "fade is painted on skin")
			continue
		for helmet in [true, false]:
			var mesh := Hair.mesh_for(cut, helmet)
			check(mesh == Hair.mesh_for(cut, helmet), "cut is cached")
			check_eq(mesh.get_surface_count(), 1)
			var indices: PackedInt32Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
			check(indices.size() <= 1500 * 3, "cut %d helmet %s has %d triangles" % [cut, helmet, indices.size() / 3])
			var bounds := mesh.get_aabb()
			check(bounds.end.y < 0.06 and bounds.position.y > -0.26, "clear crown and jersey")
			if helmet:
				check(bounds.end.z < 0.0, "no fringe through guards")


func test_roster_identity_survives_role_and_headwear_changes() -> void:
	const Look := preload("res://presentation/match/roster_look.gd")
	var faces := {}
	var cuts := {}
	for id: StringName in ActorView.Marks.IDS:
		for player in content().team(id).roster:
			var look := Look.new(player.id)
			check(look.shape >= 0 and look.shape < Look.Face.size(), "valid face")
			check(look.phase >= 0.0 and look.phase < 1.0, "blink offset")
			faces[look.shape] = true
			cuts[look.cut] = true
	check_eq(faces.size(), Look.Face.size())
	check_eq(cuts.size(), Look.Cut.size())
	var actor := ActorView.new()
	actor.setup(Color.WHITE, "")
	actor.set_player("rwg_calloway", 1)
	var head := actor._head
	var pony := head.hair.mesh
	var wren := head.face.mesh
	check_eq(head.look.cut, Look.Cut.PONY)
	actor.set_headwear(true)
	var tucked := head.hair.mesh
	check(pony != tucked, "lower attachment under helmet")
	actor._pose = ActorView.Pose.RUN
	check(head.strands.get_shader_parameter("running"), "running motion")
	actor._pose = ActorView.Pose.IDLE
	check(not head.strands.get_shader_parameter("running"), "relax on stop")
	actor.set_headwear(false)
	actor.set_catcher(true)
	check(head.hair.mesh == tucked, "catcher mask also clears hair")
	actor.set_catcher(false)
	actor.set_player("nhg_vandermeer", 24)
	check_eq(head.look.cut, Look.Cut.BRAID)
	check(head.face.mesh != wren, "distinct head shape")
	actor.set_player("iss_mcallister", 9, &"robot")
	check(not head.visible, "robot hides human features")
	actor.set_player("rwg_calloway", 1)
	check(head.visible and head.hair.mesh == pony and head.face.mesh == wren, "identity restored")
	actor.free()
