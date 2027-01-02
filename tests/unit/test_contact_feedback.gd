extends TestCase


func _contact(timing: float, location: Vector2, type: SwingIntent.Type = SwingIntent.Type.CONTACT) -> ContactResult:
	var intent := PitchIntent.new(&"fastball", location, 0.0)
	var pitch := PitchResolver.resolve(intent, content().pitch(&"fastball"), tuning(), MatchRng.new(1))
	pitch.location = location
	return ContactResolver.resolve(pitch, SwingIntent.swing(type, timing), tuning(), MatchRng.new(1))


func test_perfect_swing_down_the_middle_is_the_sweet_spot() -> void:
	var c := _contact(0.0, PitchResolver.zone_center(tuning()), SwingIntent.Type.POWER)
	var f := ContactFeedback.describe(c, tuning())
	check_eq(f["tier"], ContactFeedback.Tier.SWEET, "sweet spot")
	check_eq(f["headline"], "CRUSHED!", "power barrel is crushed")
	check(f["detail"].contains("PERFECT timing"), "explains timing: %s" % f["detail"])
	check(f["detail"].contains("middle of the zone"), "explains location: %s" % f["detail"])


func test_edge_pitch_explains_why_it_was_not_barreled() -> void:
	var c := _contact(0.0, Vector2(0.26, 1.1))
	var f := ContactFeedback.describe(c, tuning())
	check(f["tier"] < ContactFeedback.Tier.SWEET, "not the sweet spot")
	check_eq(f["headline"], "", "no big callout")
	check(f["detail"].contains("edge") or f["detail"].contains("chased"), "names the location: %s" % f["detail"])


func test_late_swing_is_called_late() -> void:
	var c := _contact(0.06, PitchResolver.zone_center(tuning()))
	var f := ContactFeedback.describe(c, tuning())
	check(f["detail"].contains("late 60 ms"), "timing in ms: %s" % f["detail"])


func test_whiff_is_a_miss() -> void:
	var c := _contact(0.4, PitchResolver.zone_center(tuning()))
	check_eq(ContactFeedback.tier(c), ContactFeedback.Tier.MISS)


func test_slightly_off_is_a_hair_not_perfect() -> void:
	var window := tuning().contact_timing_window
	var c := _contact(window * 0.2, PitchResolver.zone_center(tuning()))
	var f := ContactFeedback.describe(c, tuning())
	check(f["detail"].contains("a hair late"), "close but not perfect: %s" % f["detail"])


func test_binbun_contact_scales_reuses_and_clears() -> void:
	var fx := MatchFx.new()
	var hit := fx._contact
	var spot := Vector3(0.1, 1.0, 0.0)
	fx.contact(spot, ContactFeedback.Tier.MISS, Color.WHITE)
	check(not hit.visible, "no particles on a miss")
	var width := 0.0
	for tier in range(ContactFeedback.Tier.WEAK, ContactFeedback.Tier.SWEET + 1):
		fx.contact(spot, tier, Color.WHITE)
		check(hit.visible and hit.scale.x > width, "stronger contact spreads farther")
		check_eq(hit._row, 1 if tier == ContactFeedback.Tier.SWEET else 0, "extra flare only on a barrel")
		check_eq(hit.position, spot, "burst stays at contact")
		width = hit.scale.x
		hit._process(0.05)
		check(hit._material.uv1_offset.x > 0.0, "animation advances")
		hit._process(0.25)
		check(not hit.visible and not hit.is_processing(), "idle after playback")
	check_eq(fx.get_child_count(), 1, "all hits reuse one surface")
	fx.contact(spot, ContactFeedback.Tier.SWEET, Color.WHITE)
	fx.reduce_flashes = true
	check(not hit.visible, "changing settings clears an active flare")
	fx.contact(spot, ContactFeedback.Tier.SWEET, Color.WHITE)
	check(not hit.visible, "reduce flashes silences new hits")
	fx.free()


func test_contact_feel_mirrors_the_hitter_and_respects_timing() -> void:
	var pitch := PitchResult.new()
	var hit := ContactResult.new()
	hit.outcome = ContactResult.Outcome.IN_PLAY
	hit.quality = 0.5
	hit.timing_norm = 0.35
	for lefty in [true, false]:
		pitch.location.x = tuning().zone_half_width * (0.85 if lefty else -0.85)
		check_eq(ContactFeedback.feel(hit, pitch, lefty, tuning()), ContactFeedback.Feel.JAMMED)
		check_eq(ContactFeedback.feel(hit, pitch, not lefty, tuning()), ContactFeedback.Feel.REACH)
		hit.timing_norm = -0.4
		check_eq(ContactFeedback.feel(hit, pitch, lefty, tuning()), ContactFeedback.Feel.NORMAL)
		hit.timing_norm = 0.35
	hit.quality = 0.98
	check_eq(ContactFeedback.feel(hit, pitch, true, tuning()), ContactFeedback.Feel.BARREL)
	hit.is_bunt = true
	check_eq(ContactFeedback.feel(hit, pitch, true, tuning()), ContactFeedback.Feel.NORMAL)


func test_contact_feel_uses_actual_launch_and_skips_misses() -> void:
	var pitch := PitchResult.new()
	var hit := ContactResult.new()
	hit.outcome = ContactResult.Outcome.IN_PLAY
	hit.exit_velocity = 25.0
	hit.launch_angle = -9.0
	check_eq(ContactFeedback.feel(hit, pitch, true, tuning()), ContactFeedback.Feel.TOPPED)
	hit.launch_angle = 53.0
	check_eq(ContactFeedback.feel(hit, pitch, true, tuning()), ContactFeedback.Feel.UNDER)
	hit.outcome = ContactResult.Outcome.WHIFF
	check_eq(ContactFeedback.feel(hit, pitch, true, tuning()), ContactFeedback.Feel.NORMAL)
