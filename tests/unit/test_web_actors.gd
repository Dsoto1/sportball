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
