extends TestCase
## The baked baseball moves: IK puts hands and feet where a pose says,
## mirroring swaps sides, and every move (and its lefty copy) is baked.

const BODY := preload("res://assets/third_party/quaternius/universal-animation-library/UAL1_Standard.glb")


func _rig() -> Node3D:
	return BODY.instantiate()


## Forward kinematics of a solved pose: skeleton-space bone positions.
func _posed(model: Node3D, pose: Dictionary) -> Dictionary:
	var sk := model.find_child("Skeleton3D") as Skeleton3D
	var solved := PoseBaker.new(sk).solve(pose)
	var global := {}
	for bone: String in PoseBaker.BODY_BONES:
		var i := sk.find_bone(bone)
		var origin: Vector3 = solved["@pelvis_position"] if bone == "pelvis" else sk.get_bone_rest(i).origin
		var local := Transform3D(Basis(solved[bone] as Quaternion), origin)
		var parent := sk.get_bone_name(sk.get_bone_parent(i))
		global[bone] = (global[parent] as Transform3D) * local if global.has(parent) else sk.get_bone_global_rest(sk.get_bone_parent(i)) * local
	return global


func test_ik_reaches_hand_and_foot_targets() -> void:
	var model := _rig()
	for pose: Dictionary in [BaseballMoves.STANCE, BaseballMoves.READY, BaseballMoves.CATCHER]:
		var bones := _posed(model, pose)
		for end in ["hand_l", "hand_r", "foot_l", "foot_r"]:
			var at := (bones[end] as Transform3D).origin
			check(at.distance_to(pose[end]) < 0.03, "%s lands on its target (%.3f m off)" % [end, at.distance_to(pose[end])])
	model.free()


func test_mirror_swaps_sides() -> void:
	var m := PoseBaker.mirror({"hand_r": PoseBaker.P(0.2, 1.4, 0.1), "hips": Vector3(5, 30, 10), "toe_l": 20.0})
	check(m.has("hand_l") and not m.has("hand_r"), "right hand becomes left")
	check_eq(m["hand_l"], PoseBaker.P(-0.2, 1.4, 0.1), "position flips across the body")
	check_eq(m["hips"], Vector3(5, -30, -10), "turns flip, lean stays")
	check_eq(m["toe_r"], -20.0, "foot turn flips")


func test_every_move_is_baked_for_both_hands() -> void:
	var model := _rig()
	var player := model.find_child("AnimationPlayer") as AnimationPlayer
	var lib := BaseballMoves.library(model.find_child("Skeleton3D") as Skeleton3D, player)
	for move: String in BaseballMoves.MOVES:
		check(lib.has_animation(StringName(move)), "%s baked" % move)
		check(lib.has_animation(StringName(move + "_L")), "%s lefty copy baked" % move)
	check_eq(lib.get_animation(&"Pitch").length, BaseballMoves.PITCH_LENGTH, "pitch runs through its follow-through")
	check(lib.get_animation(&"Stance").loop_mode == Animation.LOOP_LINEAR, "the stance loops")
	model.free()


func test_no_look_release_turns_the_head_but_preserves_the_throwing_hand() -> void:
	var model := _rig()
	var sk := model.find_child("Skeleton3D") as Skeleton3D
	var forward := sk.get_bone_global_rest(sk.find_bone("Head")).basis.inverse() * Vector3.BACK
	for lefty in [false, true]:
		var plain := _posed(model, PoseBaker.mirror(BaseballMoves.THROW_RELEASE_POSE) if lefty else BaseballMoves.THROW_RELEASE_POSE)
		var show := _posed(model, PoseBaker.mirror(BaseballMoves.NO_LOOK_RELEASE) if lefty else BaseballMoves.NO_LOOK_RELEASE)
		var hand := "hand_l" if lefty else "hand_r"
		check((plain[hand] as Transform3D).is_equal_approx(show[hand]), "same palm at the release")
		var facing := (plain["Head"] as Transform3D).basis * forward
		var turned := (show["Head"] as Transform3D).basis * forward
		check(facing.dot(turned) < 0.35, "looks away over the glove shoulder")
	model.free()


func test_wall_leap_extends_the_glove_and_lands_ready_to_throw() -> void:
	var model := _rig()
	for lefty in [false, true]:
		var reach := _posed(model, PoseBaker.mirror(BaseballMoves.WALL_REACH) if lefty else BaseballMoves.WALL_REACH)
		var glove := "hand_r" if lefty else "hand_l"
		var hand := (reach[glove] as Transform3D).origin
		check(hand.y > (reach["Head"] as Transform3D).origin.y + 0.2, "reaches above the cap")
		check(hand.z > 0.25, "reaches out toward the padding")
	var landing: Array = BaseballMoves.MOVES["WallJump"]["keys"]
	var transfer: Array = BaseballMoves.MOVES["WallReturn"]["keys"]
	check_eq(landing[-1][1], transfer[0][1], "the throw starts right where he lands")
	model.free()


func test_uniform_regions_follow_the_body() -> void:
	check_eq(UniformLook.region_for("Head", Vector3(0, 1.7, 0)), UniformLook.Region.SKIN, "head is skin")
	check_eq(UniformLook.region_for("spine_02", Vector3(0, 1.2, 0)), UniformLook.Region.JERSEY, "chest is jersey")
	check_eq(UniformLook.region_for("pelvis", Vector3(0, 0.96, 0)), UniformLook.Region.BELT, "belt at the waist")
	check_eq(UniformLook.region_for("thigh_l", Vector3(0.1, 0.7, 0)), UniformLook.Region.PANTS, "thighs in pants")
	check_eq(UniformLook.region_for("calf_r", Vector3(-0.1, 0.2, 0)), UniformLook.Region.SOCKS, "socks below the knee")
	check_eq(UniformLook.region_for("foot_l", Vector3(0.1, 0.05, 0)), UniformLook.Region.CLEATS, "cleats")
	check_eq(UniformLook.region_for("upperarm_r", Vector3(-0.25, 1.44, 0)), UniformLook.Region.JERSEY, "sleeve")
	check_eq(UniformLook.region_for("lowerarm_r", Vector3(-0.6, 1.44, 0)), UniformLook.Region.SKIN, "bare forearm")
	check_eq(UniformLook.region_for("index_02_l", Vector3(0.8, 1.44, 0)), UniformLook.Region.HANDS, "hands")


func test_every_pitch_has_a_spin() -> void:
	for family: PitchFamilyDef in content().pitches:
		var spin := PitchSpin.for_family(family)
		check_near((spin[0] as Vector3).length(), 1.0, 0.001, "%s spin axis is a direction" % family.id)
		check(float(spin[1]) > 0.0 and float(spin[1]) < 70.0, "%s spins at a readable rate" % family.id)
	check(float(PitchSpin.BY_FAMILY[&"junkball"][1]) < 5.0, "the knuckler barely turns over")


func test_every_batting_style_is_baked() -> void:
	var model := _rig()
	var lib := BaseballMoves.library(model.find_child("Skeleton3D") as Skeleton3D, model.find_child("AnimationPlayer") as AnimationPlayer)
	for style: StringName in BattingStyles.ORDER:
		for move in ["Stance_%s", "Approach_%s", "Swing_%s"]:
			check(lib.has_animation(StringName(move % style)), "%s baked" % (move % style))
			check(lib.has_animation(StringName((move % style) + "_L")), "%s lefty baked" % (move % style))
		check(BattingStyles.BAT.has(style), "%s has a bat setup" % style)
	model.free()


func test_the_barrel_is_square_at_contact() -> void:
	for style: StringName in BattingStyles.ORDER:
		var start := BattingStyles.approach_bat(style, 1.0, 0.0)
		var at := BattingStyles.swing_bat(style, BattingStyles.CONTACT_AT, start)
		var b: Dictionary = BattingStyles.style_attack(style)
		check_near(at.x, float(b["attack_yaw"]), 0.5, "%s: barrel meets the ball on its attack direction" % style)
		check_near(at.y, float(b["attack_lift"]), 0.5, "%s: and at its attack angle" % style)
		check(absf(at.x) <= 15.0, "%s: still through the hitting zone, not around it" % style)
		var finish := BattingStyles.swing_bat(style, 1.0, start)
		check_eq(finish.x, float(BattingStyles.BAT[style]["finish_yaw"]), "%s: sweeps through to its finish" % style)
	for style: StringName in BattingStyles.ORDER:
		var start := BattingStyles.approach_bat(style, 1.0, 0.0)
		var slot := BattingStyles.swing_bat(style, BattingStyles.CONTACT_AT * BattingStyles.SLOT_AT, start)
		var attack := float(BattingStyles.style_attack(style)["attack_yaw"])
		check(slot.y < 0.0, "%s: the barrel drops below the hands into the slot" % style)
		check_near(BattingStyles.swing_tilt(style), BattingStyles.style_tilt(style), 2.0, "%s: swing path tilt on target" % style)
		check(slot.x > attack + 40.0, "%s: and lags well behind them" % style)
	check(float(BattingStyles.style_attack(&"slap")["attack_yaw"]) > 5.0, "the slap goes the other way")
	check(float(BattingStyles.style_attack(&"leg_kick")["attack_lift"]) > float(BattingStyles.style_attack(&"slap")["attack_lift"]), "the slugger swings up, the slapper flat")
	# Statcast anchors: MLB average attack angle about 10, power 16-19,
	# compact contact about 4; tilt 30-36.
	check_near(float(BattingStyles.style_attack(&"classic")["attack_lift"]), 10.0, 2.0, "classic swings at the league-average attack angle")
	for power: StringName in [&"leg_kick", &"wrap"]:
		var aa := float(BattingStyles.style_attack(power)["attack_lift"])
		check(aa >= 15.0 and aa <= 20.0, "%s swings up like a power hitter (%.0f)" % [power, aa])
	check(BattingStyles.swing_tilt(&"leg_kick") > BattingStyles.swing_tilt(&"slap"), "power swings are steeper than compact ones")


func test_styles_suit_the_hitter() -> void:
	var slugger := PlayerDef.new()
	slugger.id = &"x_slugger"
	slugger.power = 90
	check([&"leg_kick", &"wrap"].has(BattingStyles.for_player(slugger)), "sluggers load big")
	var slapper := PlayerDef.new()
	slapper.id = &"x_slapper"
	slapper.power = 35
	slapper.contact = 80
	slapper.speed = 85
	check([&"slap", &"open"].has(BattingStyles.for_player(slapper)), "quick contact hitters slap")
	slapper.batting_style = &"crouch"
	check_eq(BattingStyles.for_player(slapper), &"crouch", "a set style wins")


## BATTING_STYLE_SPEC.md's QA checklist, checked on every style's poses.
func test_styles_obey_the_batters_box() -> void:
	for style: StringName in BattingStyles.ORDER:
		var p := BattingStyles.poses(style)
		for key: String in p:
			var pose: Dictionary = p[key]
			for foot in ["foot_l", "foot_r"]:
				var at: Vector3 = pose.get(foot, BaseballMoves.STANCE[foot])
				# Body space: +Z toward the plate.
				check(at.z < BattingStyles.PLATE_CLEAR, "%s %s: %s stays off the plate" % [style, key, foot])
				# Body +X is toward the pitcher (P() flips right to -X).
				check(-at.x > BattingStyles.BOX_TOWARD_PITCHER and -at.x < BattingStyles.BOX_TOWARD_CATCHER, "%s %s: %s stays in the box (%.2f)" % [style, key, foot, -at.x])
		# The rear foot is anchored through the load.
		check_eq(p["load"].get("foot_r", BaseballMoves.STANCE["foot_r"]), p["stance"].get("foot_r", BaseballMoves.STANCE["foot_r"]), "%s: rear foot anchored through the load" % style)
		# The lead foot strides toward the pitcher, not across the plate.
		var from: Vector3 = p["load"]["foot_l"]
		var to: Vector3 = p["stride"]["foot_l"]
		check(absf(to.z - from.z) <= 0.5 * absf(to.x - from.x) + 0.05, "%s: stride goes at the pitcher" % style)
		check(to.x > from.x - 0.001, "%s: stride lands toward the pitcher's side" % style)
	var stride := func(style: StringName) -> float:
		var p := BattingStyles.poses(style)
		return float(p["stride"]["foot_l"].x - p["stance"]["foot_l"].x)
	for style: StringName in BattingStyles.ORDER:
		if style != &"leg_kick":
			check(stride.call(&"leg_kick") > stride.call(style), "leg kick strides farther than %s" % style)
		if style != &"slap":
			check(stride.call(&"slap") < stride.call(style), "slap strides shorter than %s" % style)
	var crouch := BattingStyles.poses(&"crouch")
	var classic := BattingStyles.poses(&"classic")
	check(float(crouch["stance"]["drop"]) > float(classic["stance"]["drop"]), "the crouch sits lowest")
	check(float(crouch["finish"]["drop"]) > float(classic["finish"]["drop"]), "and finishes lower")
	check(BattingStyles.ONE_HAND_RELEASE > BattingStyles.CONTACT_AT, "a one-hand release only comes after contact")
	# The front side braces: the planted lead foot does not spin with the hips.
	for style: StringName in BattingStyles.ORDER:
		var p := BattingStyles.poses(style)
		for key in ["stride", "contact", "finish"]:
			var toe := float(p[key].get("toe_l", 999.0))
			check(toe >= 0.0 and toe <= 60.0, "%s %s: lead foot planted and braced (%.0f°)" % [style, key, toe])


## Every foot a style places is one the leg can reach (no hovering feet).
func test_style_feet_are_reachable() -> void:
	var model := _rig()
	for style: StringName in BattingStyles.ORDER:
		var p := BattingStyles.poses(style)
		for key: String in p:
			var pose: Dictionary = p[key]
			var bones := _posed(model, pose)
			for foot in ["foot_l", "foot_r"]:
				if not pose.has(foot):
					continue
				var at := (bones[foot] as Transform3D).origin
				check(at.distance_to(pose[foot]) < 0.03, "%s %s: %s reaches its spot (%.3f m off)" % [style, key, foot, at.distance_to(pose[foot])])
	model.free()


func test_elbows_swing_clear_of_the_torso() -> void:
	# A torso at the origin, a shoulder at its left edge, the hand reaching
	# across the chest, the bend asked to point straight into the body.
	var torso := [Vector3(0, 1.0, 0), Vector3(0, 1.5, 0), Vector3.RIGHT, Vector3.BACK]
	var shoulder := Vector3(0.19, 1.44, 0.0)
	var hand := Vector3(-0.1, 1.3, 0.32)
	var into := Vector3(-1, 0, -0.2)
	var plain := PoseBaker.bend(shoulder, hand, 0.27, 0.27, into)
	check(PoseBaker.torso_clearance(plain, torso) < 1.0, "the setup really buries the elbow")
	var cleared := PoseBaker.bend(shoulder, hand, 0.27, 0.27, into, torso)
	check(PoseBaker.torso_clearance(cleared, torso) >= 1.0, "the solver swings it clear")
	check_near(cleared.distance_to(shoulder), 0.27, 0.001, "upper arm keeps its length")
	check_near(cleared.distance_to(hand), 0.27, 0.001, "and so does the forearm")


## Every baked pose (batting, pitching, throwing, fielding) keeps its elbows
## and forearms off the chest: clearance above 0.6 of the keep-out (inside
## 1.0 is the margin over the skin; the lead arm may rest on the chest).
func test_baked_elbows_stay_out_of_the_body() -> void:
	var model := _rig()
	var poses := {}
	for move: String in BaseballMoves.MOVES:
		for k: Array in BaseballMoves.MOVES[move]["keys"]:
			poses["%s@%s" % [move, k[0]]] = k[1]
	for style: StringName in BattingStyles.ORDER:
		var p := BattingStyles.poses(style)
		for key: String in p:
			poses["%s %s" % [style, key]] = p[key]
	for name: String in poses:
		var pose: Dictionary = poses[name]
		if not pose.has("hand_l"):
			continue
		var bones := _posed(model, pose)
		var o := func(bone: String) -> Vector3: return (bones[bone] as Transform3D).origin
		var across: Vector3 = (o.call("upperarm_l") - o.call("upperarm_r")).normalized()
		var up: Vector3 = (o.call("neck_01") - o.call("spine_01")).normalized()
		var torso := [o.call("spine_01"), o.call("neck_01"), across, across.cross(up).normalized()]
		for side in ["l", "r"]:
			var elbow: Vector3 = o.call("lowerarm_" + side)
			var wrist: Vector3 = o.call("hand_" + side)
			var c := minf(PoseBaker.torso_clearance(elbow, torso), PoseBaker.torso_clearance((elbow + wrist) * 0.5, torso))
			check(c > 0.6, "%s: %s elbow/forearm off the body (%.2f)" % [name, side, c])
	model.free()


func test_every_hitter_has_his_own_swing_in_league_range() -> void:
	var seen := {}
	for team_id: StringName in [&"gearheads", &"glitterati"]:
		var team := content().team(team_id)
		for p: PlayerDef in team.roster:
			var style := BattingStyles.for_player(p)
			var s := PlayerSwing.for_player(p, style)
			check(s["bat_speed"] >= PlayerSwing.BAT_SPEED.x and s["bat_speed"] <= PlayerSwing.BAT_SPEED.y, "%s bat speed in range" % p.id)
			check(s["attack_lift"] >= 0.0 and s["attack_lift"] <= 20.0, "%s attack angle in range" % p.id)
			check_near(BattingStyles.swing_tilt(style, s), float(s["tilt"]), 1.0, "%s: his slot gives his tilt" % p.id)
			seen["%.1f" % s["attack_lift"]] = true
	check(seen.size() > 8, "hitters swing differently (%d distinct attack angles)" % seen.size())
	var slugger := PlayerDef.new()
	slugger.id = &"x_big"
	slugger.power = 95
	var slapper := PlayerDef.new()
	slapper.id = &"x_small"
	slapper.power = 25
	check(PlayerSwing.for_player(slugger, &"classic")["bat_speed"] > PlayerSwing.for_player(slapper, &"classic")["bat_speed"], "power swings the bat faster")
	var profile := PlayerSwing.for_player(slugger, &"classic")
	check(PlayerSwing.swing_speed(profile, true) > PlayerSwing.swing_speed(profile, false), "a power swing is faster than a contact swing")


## The stances match Statcast's batting-stance tracking.
func test_stances_match_statcast() -> void:
	var inch := 0.0254
	for style: StringName in BattingStyles.ORDER:
		var p := BattingStyles.poses(style)
		var l: Vector3 = p["stance"]["foot_l"]
		var r: Vector3 = p["stance"]["foot_r"]
		var width := Vector2(l.x - r.x, l.z - r.z).length()
		check(width > 22.0 * inch and width < 38.0 * inch, "%s: stance width in the league's range (%.0f in)" % [style, width / inch])
		var plant: Vector3 = p["stride"]["foot_l"]
		var stride := plant.x - l.x
		check(stride > 7.0 * inch and stride < 26.0 * inch, "%s: stride in the league's range (%.0f in)" % [style, stride / inch])
		var spread := Vector2(plant.x - r.x, plant.z - r.z).length()
		check(spread > 33.0 * inch and spread < 52.0 * inch, "%s: feet at contact in the league's range (%.0f in)" % [style, spread / inch])
		# Open: the lead foot set back from the plate (lower forward).
		check(l.z <= r.z, "%s: square or open, like most hitters" % style)
	var classic := BattingStyles.FEET[&"classic"]
	check_near(float(classic["width"]) / inch, 30.0, 2.0, "classic stands at the league's median width")
	check_near(float(classic["stride"]) / inch, 12.0, 4.0, "and strides like the median hitter")
	check(float(BattingStyles.FEET[&"open"]["open"]) >= 25.0, "the open stance is among the league's most open")


func test_first_base_calls_read_in_silhouette() -> void:
	var model := _rig()
	for left in [false, true]:
		var pump := _posed(model, PoseBaker.mirror(BaseballMoves.PUMP_UP) if left else BaseballMoves.PUMP_UP)
		var slump := _posed(model, PoseBaker.mirror(BaseballMoves.SLOUCH) if left else BaseballMoves.SLOUCH)
		var fist := "hand_l" if left else "hand_r"
		check(pump[fist].origin.y > pump["Head"].origin.y, "fist clears the helmet")
		check(slump["Head"].origin.y < pump["Head"].origin.y - 0.15, "head sinks on the out")
	model.free()


func test_shoulder_follows_reach_before_ik_on_both_sides() -> void:
	var model := _rig()
	for side in ["_l", "_r"]:
		var hand: String = "hand" + side
		var arm: String = "upperarm" + side
		var low := Vector3(0.27 if side == "_l" else -0.27, 1.16, 0.13)
		var high := low + Vector3(0, 0.53, 0.13)
		var down := _posed(model, {hand: low})
		var up := _posed(model, {hand: high})
		var delta: Vector3 = up[arm].origin - down[arm].origin
		check(delta.y > 0.025 and delta.z > 0.002, "shoulder lifts and advances")
		check(up[hand].origin.distance_to(high) < 0.002, "wrist still hits the target")
	model.free()


func test_throw_opens_the_correct_hand_after_release() -> void:
	var model := _rig()
	var player := model.find_child("AnimationPlayer") as AnimationPlayer
	var lib := BaseballMoves.library(model.find_child("Skeleton3D") as Skeleton3D, player)
	for lefty in [true, false]:
		var clip := lib.get_animation(&"Throw_L" if lefty else &"Throw")
		var finger := "index_02_l" if lefty else "index_02_r"
		var path := NodePath("%s:%s" % [PoseBaker.SKELETON_PATH, finger])
		var track := clip.find_track(path, Animation.TYPE_ROTATION_3D)
		check(track >= 0, "throw has a finger track")
		if track >= 0:
			var grip := clip.rotation_track_interpolate(track, BaseballMoves.THROW_RELEASE)
			check(grip.angle_to(clip.rotation_track_interpolate(track, 0.0)) < 0.01, "grip holds through release")
			check(grip.angle_to(clip.rotation_track_interpolate(track, 0.49)) > 0.1, "fingers open after release")
	model.free()


func test_throw_tucks_the_mitt_outside_the_ribs() -> void:
	var model := _rig()
	for pose in [BaseballMoves.THROW_RELEASE_POSE, BaseballMoves.THROW_SWEEP, BaseballMoves.THROW_FOLLOW]:
		for lefty in [true, false]:
			var bones := _posed(model, PoseBaker.mirror(pose) if lefty else pose)
			var side := "_r" if lefty else "_l"
			var wrist: Vector3 = bones["hand" + side].origin
			var elbow: Vector3 = bones["lowerarm" + side].origin
			var mitt := wrist + (wrist - elbow).normalized() * 0.12
			check(mitt.distance_to(bones.spine_03.origin) > 0.265, "mitt clears chest through the throw")
	model.free()


func test_throw_braces_on_the_lead_leg_and_pivots_on_the_trailing_toe() -> void:
	var model := _rig()
	var sk := model.find_child("Skeleton3D") as Skeleton3D
	for lefty in [false, true]:
		var rear := "foot_l" if lefty else "foot_r"
		var front := "foot_r" if lefty else "foot_l"
		var rest := sk.get_bone_global_rest(sk.find_bone(rear)).basis
		var fixed := Vector3.ZERO
		var pivot := Vector3.ZERO
		var rise := 0.0
		for pose in [BaseballMoves.THROW_COCK, BaseballMoves.THROW_DRIVE, BaseballMoves.THROW_RELEASE_POSE]:
			var bones := _posed(model, PoseBaker.mirror(pose) if lefty else pose)
			var back: Transform3D = bones[rear]
			var toe := back.origin + back.basis * rest.inverse() * FootPlant.TOE
			if pose == BaseballMoves.THROW_COCK:
				fixed = bones[front].origin
				pivot = toe
			check(fixed.distance_to(bones[front].origin) < 0.004, "front foot holds through release")
			check(toe.distance_to(pivot) < 0.004, "back foot rolls on its studs")
			check(back.origin.y > rise, "rear ankle climbs as hips turn")
			rise = back.origin.y
	model.free()


func test_drive_samples_the_whole_swing_and_lands_on_contact() -> void:
	for fps: float in [15.0, 30.0, 60.0, 120.0]:
		var time := 0.0
		var samples := 0
		var impact := MatchView.DRIVE_SECONDS
		while time < impact and samples < 30:
			time = MatchView.advance_swing(time, 1.0 / fps, impact)
			samples += 1
		check(samples >= 4, "at least three intermediate poses")
		check_eq(time, impact, "never skip the ball")
		check(MatchView.advance_swing(time, 1.0 / fps, impact) > impact, "follow through")
		if fps >= 30.0:
			check(samples / fps <= 0.15, "responsive swing")


func test_location_is_hitter_relative_and_bounded() -> void:
	check(BattingStyles.read_pitch(Vector2(0, SwingPath.DEFAULT_HEIGHT), false).is_zero_approx(), "neutral read")
	check_eq(BattingStyles.read_pitch(Vector2(0.4, 1.35), false), Vector2.ONE)
	check_eq(BattingStyles.read_pitch(Vector2(-0.4, 1.35), true), Vector2.ONE)
	check_eq(BattingStyles.read_pitch(Vector2(-0.4, 0.2), false), -Vector2.ONE)
