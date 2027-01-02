class_name ActorView
extends Node3D
## A player's body: the Quaternius mannequin (CC0, Universal Animation
## Library) in team colors. Baseball moves (stance, swing, bunt, pitch,
## throw, ready, scoop, high catch, dive, tag, lead, slide) are the game's
## own, baked by BaseballMoves; runs and celebrations come from the library.
## Gameplay decides where everyone is; this only picks a clip per pose,
## matches run cycles to speed and keeps the glove on the hand. Visual only.

enum Pose { IDLE, RUN, TURN, CHASE, TAG, THROW, DOWN, SLIDE, BAT_STANCE, SWING, CELEBRATE, BUNT, PITCH,
	SCOOP, CATCH_HIGH, DIVE, LEAD, APPROACH, FINISH, WALK_UP, UMP_CALL, TAKE_STRIKE, CATCH, RELAY,
	STRETCH, NO_LOOK_RELAY, FUMBLE_RELAY, WALL_JUMP, WALL_RETURN, KNEE_THROW, BEAT_IT }

const SOURCE_BODY := "res://assets/third_party/quaternius/universal-animation-library/UAL1_Standard.glb"
const WEB_BODY := "res://web_generated/player_rig.scn"
static var BODY := load(WEB_BODY if WebProfile.enabled() and ResourceLoader.exists(WEB_BODY) else SOURCE_BODY) as PackedScene
## Quaternius torso and limbs on the animation library skeleton.
const Head := preload("res://presentation/match/ballplayer_head.gd")
const BASE_DIR := "res://assets/third_party/quaternius/universal-base-characters/"
const BASE_BODY := preload(BASE_DIR + "Superhero_Male_FullBody.gltf")
const SKIN_TEX := preload(BASE_DIR + "T_Superhero_Male_Light.png")
const SKIN_NORMAL := preload(BASE_DIR + "T_Superhero_Male_Normal.png")
## Fielder's glove (Artlist AI, see the asset manifest): fingers along +Y,
## wrist at y = -0.95, about 1.9 units tall.
const GLOVE := "res://assets/generated/artlist/glove/glove.glb"
const WebKit := preload("res://presentation/match/web_kit.gd")
const WebGlove := preload("res://presentation/match/web_glove.gd")
const GLOVE_SCALE := 0.15
const GEAR_DIR := "res://assets/generated/meshy/gear/"
const WEB_GEAR := "res://web_generated/%s.res"
## Crown in skeleton rest space (+Z faces forward).
const CROWN := Vector3(0.0, 1.653, -0.021)
const BLEND := 0.12
## Cleats over the feet (the foot is 27 cm long, from z -0.14 to 0.13 at
## rest): the shoe's length, its sole's height and its middle along Z.
const CLEAT := "res://assets/generated/meshy/field/cleat.glb"
const CLEAT_LENGTH := 0.3
const CLEAT_SOLE := -0.012
const CLEAT_Z := 0.016
const Marks := preload("res://presentation/club_marks.gd")
const HELMET_WIDTH := 0.218
const CAP_WIDTH := 0.19
## The ball in the throwing hand (hand-bone space: x toward the palm, y
## along the fingers, m).
const BALL_IN_PALM := Vector3(0.04, 0.085, 0.0)
## The bunt capture plays this much faster than captured (squared in ~0.4 s).
const BUNT_SPEED := 2.4
## The umpire's called strike, a little quicker than captured (~1.7 s).
const UMP_CALL_SPEED := 1.3
## Hands off the knees into the ready crouch.
const READY_BLEND := 0.35
## Arcade proportions: a little broader and bigger than life, so players
## read from the high field camera (the base character is already athletic).
const BUILD := Vector3(1.15, 1.08, 1.15)
## Ground speed (m/s) the jog and sprint cycles are animated at.
## Moves that play once and hold their last frame, by pose.
const ONE_SHOTS := {Pose.SCOOP: "Scoop", Pose.CATCH_HIGH: "Catch_High", Pose.DIVE: "Dive", Pose.CATCH: "Catch"}
const JOG_SPEED := 3.6
## How fast a body turns to face where it runs or the ball (rad/s).
const TURN_RATE := 9.0
const SPRINT_SPEED := 7.2

var _model: Node3D
var _player: AnimationPlayer
var _idle_elapsed := 0.0
var _idle_manual := false
var _mesh: MeshInstance3D
## Glove hand (left for a righty).
var _hand: BoneAttachment3D
var _plant: FootPlant
var _stride_start := Vector3.ZERO
var _glove: Node3D
## Throwing hand (right for a righty): holds the bat's handle and the ball.
var _grip: BoneAttachment3D
var _lefty := false
var _kit: ShaderMaterial
var _hats: Array[ShaderMaterial] = []
var _club_id := &""
var _head: Head
var _skeleton: Skeleton3D
## Batting helmet (with ear flap) for batters and runners, cap for fielders.
var _helmet: Node3D
var _cap: Node3D
var _mask: Node3D
var _chest: Node3D
var _shins: Array[Node3D] = []
var _mitt: Node3D
## The team color the gear was last tinted with (alpha 0 before set_look).
var _kit_trim := Color.TRANSPARENT
var _kit_color := Color(0, 0, 0, 0)
var _catcher := false
## The match's effects (dust when he slides or dives), if any.
var fx: MatchFx
var _glove_on := true
var _cloth: MeshInstance3D
## The browser's compact body and kit for distant players (see _limit_detail).
var _far: Array[MeshInstance3D] = []
var _cloth_mat: ShaderMaterial
var _grip_ik: BatGrip
## How this batter stands and swings (BattingStyles).
var personality := PlayerIdentity.STEADY
const TEMPO := [2.9, 4.6, 2.5, 3.8]
const ENERGY := [0.76, 1.32, 0.97, 1.22]
var style: StringName = &"classic"
var _twist := 0.0
var _tag: Label3D
const Posture := preload("res://presentation/match/arcade_pose.gd")
var _posture := Posture.new()
var _stop_age := 0.0
var _momentum := 0.0
var _last_speed := 0.0
var _clock := 0.0
var _idle_phase := 0.0
var _sway := 0.0
var _crouched := false
var _cleats: Array[Node3D] = []
## Fielders between pitches stand hands on knees, then drop into their
## ready crouch as the pitcher starts (MatchView clears it).
var relaxed := false:
	set(value):
		if value == relaxed:
			return
		relaxed = value
		if _pose == -1 or _pose == Pose.IDLE:
			_play(_idle_clip(), 1.0, READY_BLEND)
## A captured clip (BaseballMoves) to idle in instead of the usual one:
## the umpire's set, the on-deck batter's warm-up, the dugout's milling.
var idle_move := "":
	set(value):
		idle_move = value
		if _player != null and (_pose == -1 or _pose == Pose.IDLE):
			_play(_idle_clip(), 1.0, 0.0)
## A bat in the throwing hand (the on-deck batter's).
var _carried_bat: Node3D
## The pitcher winds up (bases empty) instead of pitching from the stretch.
var full_windup := false
var _pose := -1:
	set(value):
		if _pose == value:
			return
		_pose = value
		if _kit != null:
			_apply_expression()
var _ready_grip := 0.0
var _swing_entry := 1.0
const TAKE_BLEND := 0.30
var _wall_pocket := Vector3.ZERO
var _clip := &""
## A body worn over the skeleton instead of the person in the kit (the
## robot), and which one.
var _double: BodyDouble
var _faceplate: MeshInstance3D
var _body := &""


## Driven by the same pose transitions in live play and replay. Positive
## x narrows the eyes. Positive y smiles, negative y sets the jaw.
static func expression_for(pose: int) -> Vector2:
	match pose:
		Pose.CELEBRATE, Pose.BEAT_IT:
			return Vector2(0.38, 1.0)
		Pose.SWING, Pose.DIVE, Pose.THROW, Pose.WALL_JUMP, Pose.KNEE_THROW, Pose.SLIDE:
			return Vector2(0.90, -1.0)
		Pose.BAT_STANCE, Pose.CHASE, Pose.PITCH, Pose.LEAD, Pose.BUNT, Pose.SCOOP:
			return Vector2(0.62, -0.22)
		Pose.TAKE_STRIKE, Pose.DOWN:
			return Vector2(0.84, -0.48)
	return Vector2.ZERO


func _apply_expression() -> void:
	if _head != null:
		_head.express(expression_for(_pose))
		_head.set_running(_pose in [Pose.RUN, Pose.CHASE])


func setup(color: Color, tag: String) -> void:
	_model = BODY.instantiate()
	_model.name = "Body"
	# The mannequin faces +Z; actors face -Z (look_at), so turn it around.
	_model.rotation.y = PI
	_model.scale = BUILD
	add_child(_model)
	_player = _model.find_child("AnimationPlayer") as AnimationPlayer
	var skeleton := _model.find_child("Skeleton3D") as Skeleton3D
	_skeleton = skeleton
	skeleton.add_child(_posture)
	# Feet on the field's surface where each one stands (the mound's slope).
	_plant = FootPlant.new()
	_plant.player = _player
	_plant.name = "FootPlant"
	skeleton.add_child(_plant)
	if WebProfile.enabled():
		_plant.shadow = WebKit.shadow()
		add_child(_plant.shadow)
	# The library's mannequin only lends its skeleton and clips; the base
	# character's body (same bones) is worn on it.
	var mannequin := _model.find_child("Mannequin") as MeshInstance3D
	if mannequin != null:
		mannequin.visible = false
	_mesh = _body_mesh(skeleton)
	# Both layers use the original rest mesh, just like the web bake.
	# Fitting cloth to an already painted body tucks the armholes twice.
	var shirt := UniformLook.shell_for(_mesh)
	_mesh.mesh = UniformLook.mesh_for(_mesh)
	_kit = UniformLook.material()
	_kit.set_shader_parameter("textured_skin", true)
	_kit.set_shader_parameter("skin_tex", SKIN_TEX)
	_kit.set_shader_parameter("skin_normal", SKIN_NORMAL)
	_mesh.material_override = _kit
	_head = Head.new()
	_attach(skeleton, "Head", _head, Transform3D(Basis.IDENTITY, CROWN))
	_apply_expression()
	# The uniform itself, as cloth standing off the painted body.
	_cloth = MeshInstance3D.new()
	_cloth.name = "Uniform"
	_cloth.mesh = shirt
	_cloth.skin = _mesh.skin
	skeleton.add_child(_cloth)
	_cloth.skeleton = NodePath("..")
	_cloth_mat = UniformLook.cloth_material()
	_cloth_mat.set_shader_parameter("marks", Marks.ATLAS)
	_cloth.material_override = _cloth_mat
	_player.add_animation_library(BaseballMoves.LIBRARY, BaseballMoves.library(skeleton, _player))
	var attach := BoneAttachment3D.new()
	attach.bone_name = "hand_l"
	skeleton.add_child(attach)
	_glove = WebGlove.make() if WebProfile.enabled() else (load(GLOVE) as PackedScene).instantiate()
	# Bone space: +Y runs from the wrist toward the fingers.
	_glove.scale = Vector3.ONE * GLOVE_SCALE
	_glove.position = Vector3(0.0, 0.95 * GLOVE_SCALE * 0.75, 0.0)
	attach.add_child(_glove)
	_hand = attach
	var grip := BoneAttachment3D.new()
	grip.bone_name = "hand_r"
	skeleton.add_child(grip)
	_grip = grip
	_build_headwear(skeleton)
	_build_cleats(skeleton)
	_tag = Label3D.new()
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.position.y = 2.55
	_tag.fixed_size = true
	_tag.pixel_size = 0.0012
	_tag.font_size = 22
	_tag.outline_size = 8
	_tag.no_depth_test = true
	add_child(_tag)
	set_look(color, tag)
	if WebProfile.enabled():
		_limit_detail(skeleton)
	_play(&"Idle", 1.0)


## The head manages its own distance ranges. Hide cleats past 45 metres.
const DETAIL_RANGES := {"cleat": 45.0}


func _limit_detail(skeleton: Skeleton3D) -> void:
	for node in skeleton.find_children("*", "GeometryInstance3D", true, false):
		if DETAIL_RANGES.has(String(node.name)):
			(node as GeometryInstance3D).visibility_range_end = DETAIL_RANGES[String(node.name)]
	# Past FAR_FROM the body and kit change to their compact copies, which
	# share the skin, the skeleton and this player's own materials.
	if not ResourceLoader.exists(UniformLook.WEB_BODY_FAR):
		return
	for pair: Array in [[_mesh, UniformLook.WEB_BODY_FAR], [_cloth, UniformLook.WEB_SHELL_FAR]]:
		var near: MeshInstance3D = pair[0]
		var far := MeshInstance3D.new()
		far.name = near.name + "Far"
		far.mesh = load(pair[1]) as ArrayMesh
		far.skin = near.skin
		far.material_override = near.material_override
		skeleton.add_child(far)
		far.skeleton = NodePath("..")
		var distance := UniformLook.FAR_FROM
		if WebQuality.preset == "performance":
			distance = 20.0
		elif WebQuality.preset == "quality":
			distance = 45.0
		near.visibility_range_end = distance
		far.visibility_range_begin = distance
		_far.append(far)


func set_tag_visible(value: bool) -> void:
	_tag.visible = value


## Off the field, gloveless: a helmet (the batting club) or a cap.
func set_headwear(helmet: bool) -> void:
	set_glove_visible(not helmet)
	_glove.visible = false
	if _mitt != null:
		_mitt.visible = false


## Fielders wear a glove and a cap; batters and runners wear batting
## gloves and a helmet.
func set_glove_visible(value: bool) -> void:
	_glove_on = value
	_head.set_covered(not value or _catcher)
	_glove.visible = value and not _catcher
	if _mitt != null:
		_mitt.visible = value and _catcher
	_cap.visible = value and not _catcher and _body == &""
	_helmet.visible = not value and not _catcher and _body == &""
	_kit.set_shader_parameter("gloved", not value)
	if _pose <= Pose.IDLE:
		_play(_idle_clip(), 1.0, 0.0)


func glove_on_right() -> bool:
	return _lefty


## Lefties play the mirrored moves and wear the glove on the right hand.
func set_lefty(value: bool) -> void:
	if value == _lefty:
		return
	_lefty = value
	_hand.bone_name = "hand_r" if value else "hand_l"
	_grip.bone_name = "hand_l" if value else "hand_r"
	if _grip_ik != null:
		_grip_ik.lefty = value
	_clip = &""
	_play(_idle_clip(), 1.0, 0.0)


## Carries a bat in the throwing hand (gripped across the palm), or puts
## it away.
func carry_bat(on: bool) -> void:
	if on and _carried_bat == null:
		_carried_bat = Node3D.new()
		_carried_bat.name = "CarriedBat"
		var mesh := MeshInstance3D.new()
		mesh.mesh = BatMesh.build()  # along -Z
		mesh.position = Vector3(0.0, 0.0, 0.06)
		mesh.material_override = BatMesh.material()
		_carried_bat.add_child(mesh)
		add_child(_carried_bat)
	if _carried_bat != null:
		_carried_bat.visible = on
	if on:
		# The grip places it every frame: in the top hand's fist, the barrel
		# out past the thumb, the fingers closed round the handle.
		grip_bat(_carried_bat)
		_grip_ik.carry = true
	elif _grip_ik != null and _grip_ik.carry:
		_grip_ik.carry = false
		_grip_ik.active = false


## Seeks the idle clip to `t` seconds (players standing about start at
## different points of the same capture).
func idle_from(t: float) -> void:
	if _player.is_playing():
		_player.seek(fmod(t, maxf(_player.current_animation_length, 0.01)), true)


## Where the batter's hands hold the bat (the throwing hand's wrist).
func grip_position() -> Vector3:
	return _grip.global_position


## Where a thrower holds the ball: in the palm at the base of the fingers
## of the throwing hand (its wrist, grip_position, is behind the ball).
func ball_position() -> Vector3:
	var palm_side := signf(_skeleton.get_bone_rest(_skeleton.find_bone("thumb_01_" + _grip.bone_name.right(1))).origin.x)
	var palm := Vector3(palm_side * BALL_IN_PALM.x, BALL_IN_PALM.y, BALL_IN_PALM.z)
	if (_pose == Pose.PITCH and _posture.gather <= 0.0) or _pose in [Pose.THROW, Pose.RELAY, Pose.KNEE_THROW]:
		# A scrubbed throw can cross release before the attachment updates.
		return _skeleton.global_transform * _skeleton.get_bone_global_pose(_grip.bone_idx) * palm
	if _pose in [Pose.NO_LOOK_RELAY, Pose.FUMBLE_RELAY, Pose.WALL_RETURN]:
		# Keep the ball in the glove until the bare hand gets it.
		var transfer := BaseballMoves.FUMBLE_TRANSFER if _pose == Pose.FUMBLE_RELAY else BaseballMoves.RELAY_TRANSFER
		var hand := _skeleton.global_transform * _skeleton.get_bone_global_pose(_grip.bone_idx) * palm
		return glove_position().lerp(hand, smoothstep(transfer - 0.05, transfer, _player.current_animation_position))
	return _grip.global_transform * palm


## Turns the body about its feet (degrees, + = counterclockwise from above):
## the batter's torso following his swing.
func set_twist(degrees: float) -> void:
	_twist = degrees
	_model.rotation.y = PI + deg_to_rad(degrees)


## The team's kit: jersey, helmet and cap in its main color, sleeve
## trim, belt, batting gloves and socks from its second color; home whites
## or road grays.
func set_look(color: Color, tag: String, trim: Color = Color(0, 0, 0, 0), home: bool = true, club_id: StringName = &"") -> void:
	if _club_id != club_id:
		_club_id = club_id
		var tile := Marks.IDS.find(club_id)
		_cloth_mat.set_shader_parameter("club", tile)
		for paint in _hats:
			paint.set_shader_parameter("club", tile)
	var second := trim if trim.a > 0.0 else color.darkened(0.35)
	_kit.set_shader_parameter("jersey", color)
	_kit.set_shader_parameter("trim", second)
	_head.set_trim(second)
	_kit.set_shader_parameter("socks", color.darkened(0.25))
	_kit.set_shader_parameter("pants", Color(0.94, 0.93, 0.89) if home else Color(0.66, 0.67, 0.7))
	for key in ["jersey", "trim", "pants"]:
		_cloth_mat.set_shader_parameter(key, _kit.get_shader_parameter(key))
	if _kit_color != color or _kit_trim != second:
		_kit_color = color
		_kit_trim = second
		_tint_gear(color)
	_tag.text = tag


## The model's own (white) texture tinted to the team: its shading,
## seams and stitching stay; the mask's cage stays dark.
func _tint_gear(color: Color) -> void:
	for paint in _hats:
		paint.set_shader_parameter("team", color)
		paint.set_shader_parameter("trim", _kit_trim)
	for gear: Node3D in [_mask, _chest] + _shins:
		if gear == null:
			continue
		for part: MeshInstance3D in gear.find_children("*", "MeshInstance3D", true, false):
			if not part.has_meta("gear_part"):
				continue
			var source := part.mesh.surface_get_material(0) as StandardMaterial3D
			var tinted: StandardMaterial3D = source.duplicate() if source != null else StandardMaterial3D.new()
			tinted.albedo_color = color.lightened(0.08) if gear == _mask else color.lerp(Color(0.2, 0.2, 0.22), 0.35)
			tinted.roughness = 0.8
			part.material_override = tinted


## Who wears the kit: skin tone, hair color and beard from his id, number
## on his back.
func set_player(id: String, number: int, body: StringName = &"") -> void:
	_idle_phase = float(absi(hash(id)) % 101) / 101.0
	set_body(body)
	var machine := _faceplate != null and _faceplate.visible
	# Same rig, different outlines. Keep physical contacts and stride fixed.
	var build: float = [0.001, -0.011, 0.024, 0.011][personality]
	if machine or _body != &"":
		build = 0.0
	_kit.set_shader_parameter("physique", build)
	_cloth_mat.set_shader_parameter("physique", build)
	_head.dress(id)
	_kit.set_shader_parameter("sleeves", posmod(hash("sleeve/" + id), 4))
	_kit.set_shader_parameter("skin", WebKit.STEEL if machine else UniformLook.skin_for(id))
	_kit.set_shader_parameter("textured_skin", not machine)
	_cloth_mat.set_shader_parameter("jersey_number", number)
	for paint in _hats:
		paint.set_shader_parameter("jersey_number", number)


## Who takes the field: &"" the person in the kit, &"robot" the robot
## player, worn over the same skeleton (BodyDouble) so it moves with every
## animation and IK. The robot brings its own cap and plating: the kit,
## hair and headwear step aside with the jersey number.
func set_body(kind: StringName) -> void:
	_head.visible = kind == &""
	# The browser's robot wears the same kit and follows the same rig.
	if WebProfile.enabled():
		if kind == &"robot":
			if _faceplate == null:
				_faceplate = WebKit.piece("face")
				_attach(_skeleton, "Head", _faceplate, Transform3D(Basis.IDENTITY, CROWN))
			kind = &""
			_faceplate.visible = true
		elif _faceplate != null:
			_faceplate.visible = false
	if kind == _body:
		return
	if kind != &"" and _double == null:
		_double = BodyDouble.make(kind, _skeleton)
		if _double == null:
			return
		_model.add_child(_double.body)
		_skeleton.add_child(_double)
	_body = kind
	var robot := kind != &""
	if _double != null:
		_double.body.visible = robot
		_double.active = robot
	for mi in [_mesh, _cloth] + _far:
		if mi != null:
			mi.visible = not robot
	for c: Node3D in _cleats:
		c.visible = not robot
	if robot:
		_cap.visible = false
		_helmet.visible = false
	else:
		set_glove_visible(_glove_on)
		set_catcher(_catcher)


## Hands on the bat (batter at the plate): the IK holds both hands on the
## handle and places the bat, pointing along direction (world), hands gap
## meters apart. Pass bat = null to let go.
func grip_bat(bat: Node3D, direction: Vector3 = Vector3.FORWARD, gap: float = 0.1, one_hand: bool = false, choke: float = 0.0, anchor: Vector3 = Vector3.ZERO, anchor_weight: float = 0.0, set_up: float = 0.0, cocked: float = 0.0) -> void:
	if bat == null:
		if _grip_ik != null:
			_grip_ik.active = false
		return
	if _grip_ik == null:
		_grip_ik = BatGrip.new()
		_grip_ik.name = "BatGrip"
		_skeleton.add_child(_grip_ik)
		# The worn body copies the pose last, after the IK.
		if _double != null:
			_skeleton.move_child(_double, -1)
	_grip_ik.active = true
	_grip_ik.bat = bat
	_grip_ik.direction = direction
	_grip_ik.gap = gap
	_grip_ik.lefty = _lefty
	_grip_ik.one_hand = one_hand
	# Only the compact capture finishes with both hands together.
	_grip_ik.release = 0.0 if style == &"slap" else smoothstep(1.32, 1.50, _plant.batting)
	_grip_ik.choke = choke
	_grip_ik.anchor = anchor
	_grip_ik.anchor_weight = anchor_weight
	_grip_ik.set_up = 0.0 if BaseballMoves.has_mocap() else set_up
	_grip_ik.cocked = cocked
	_grip_ik.follow_elbows = BaseballMoves.has_mocap()
	_grip_ik.from_hands = BaseballMoves.has_mocap()
	_grip_ik.phase = _plant.batting if _pose in [Pose.APPROACH, Pose.SWING] else -1.0
	_grip_ik.ready_weight = _ready_grip
	var free := _ready_grip * (1.0 - cocked)
	var beat := Posture.beat(personality, _phase()) - 0.5
	_grip_ik.waggle = free * beat * 0.32 * ENERGY[personality]
	_grip_ik.hand_lift = free * (Posture.beat(personality, _phase() - 0.52) - 0.5) * 0.068 * ENERGY[personality]
	_grip_ik.carry = false


## Keep the lead foot where the hitter read the pitch. The hips,
## shoulders and hands can still adjust to late break after the plant.
func track_pitch(read: Vector2, aim: Vector3) -> void:
	_plant.stride_read = read
	_plant.swing_read = read if aim == Vector3.INF else BattingStyles.read_pitch(Vector2(aim.x, aim.y), _lefty)


## Called after animate. These channels are cleared on the next
## pose and sampled directly by replay, including during hit stop.
func follow_contact(feel: int, tier: int, elapsed: float) -> void:
	_posture.follow_contact(feel, tier, elapsed, -1.0 if _lefty else 1.0)


## Crouching roles (catcher) idle in a crouch.
func set_crouch(crouched: bool) -> void:
	_crouched = crouched
	if _pose == -1 or _pose == Pose.IDLE:
		_play(_idle_clip(), 1.0, 0.0)


func face(target: Vector3) -> void:
	var flat := Vector3(target.x, global_position.y, target.z)
	if flat.distance_to(global_position) > 0.05:
		look_at(flat, Vector3.UP)


## Turns toward `target` at up to `rate` (rad/s): a body turns, it doesn't
## snap.
func turn_toward(target: Vector3, delta: float, rate: float = TURN_RATE) -> void:
	var to := Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
	if to.length() < 0.05:
		return
	# look_at aims -Z at the target.
	var want := atan2(-to.x, -to.z)
	var diff := wrapf(want - rotation.y, -PI, PI)
	rotation.y += clampf(diff, -rate * delta, rate * delta)


## Snap back to standing (between plays).
func reset_pose() -> void:
	field_adjusted = false
	_momentum = 0.0
	_last_speed = 0.0
	_ready_grip = 0.0
	_resume_animation()
	_posture.step(rotation.y, 0.0, false, 0.0, 0.0, false)
	_plant.travel = Vector3.ZERO
	_plant.pin = false
	_plant.delivery = -1.0
	_plant.batting = -1.0
	track_pitch(Vector2.ZERO, Vector3.INF)
	_sway = 0.0
	_model.position = Vector3.ZERO
	_model.scale = BUILD
	set_twist(0.0)
	_pose = -1
	_play(_idle_clip(), 1.0, 0.0)


## World position of the glove hand's wrist.
func hand_position() -> Vector3:
	if _pose == Pose.PITCH and _posture.gather <= 0.0:
		return _skeleton.global_transform * _skeleton.get_bone_global_pose(_hand.bone_idx).origin
	return _hand.global_position


## A tag or stretch can move the mitt quickly. Read the newly posed bone
## directly, before BoneAttachment3D catches up at the end of the frame.
func glove_position() -> Vector3:
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(_hand.bone_idx) * _glove.position


## Positions for the close wall camera's soft projected shadow. Read
## the posed rig for either live action or a sampled replay.
func shadow_joints() -> PackedVector3Array:
	var points := PackedVector3Array()
	var frame := _skeleton.global_transform
	for bone in ["pelvis", "Head", "calf_l", "foot_l", "calf_r", "foot_r", "hand_l", "hand_r"]:
		points.append(frame * _skeleton.get_bone_global_pose(_skeleton.find_bone(bone)).origin)
	return points


## Measure the gloved hand on this skeleton at full extension. Lift the
## body, leaving the player's ground position and control ring on the turf.
func wall_jump(delta: float, progress: float, reach: Vector3) -> void:
	if _clip != BaseballMoves.clip("WallJump", _lefty):
		_scrub("WallJump", BaseballMoves.WALL_CATCH, 1.0)
		_wall_pocket = to_local(glove_position()) - _model.position
	animate(Pose.WALL_JUMP, delta, 0.0, false, progress)
	var shift := global_basis.inverse() * reach - _wall_pocket
	shift.y = maxf(shift.y, 0.0)
	_model.position += shift * PlayAnimator.jump_lift(progress)


## Only the fielder making a play needs a second pose over the clip.
## Store the local joints we move, leaving the fingers and face alone.
const FIELD_JOINTS := [&"pelvis", &"spine_01", &"spine_02", &"spine_03", &"neck_01", &"Head",
	&"clavicle_l", &"upperarm_l", &"lowerarm_l", &"hand_l", &"clavicle_r", &"upperarm_r", &"lowerarm_r", &"hand_r",
	&"thigh_l", &"calf_l", &"foot_l", &"thigh_r", &"calf_r", &"foot_r"]
var field_adjusted := false


func field_pose() -> Array[Transform3D]:
	var bones: Array[Transform3D] = []
	for joint: StringName in FIELD_JOINTS:
		bones.append(_skeleton.get_bone_pose(_skeleton.find_bone(joint)))
	return bones


func blend_field_pose(from: Array[Transform3D], weight: float, to: Array[Transform3D] = []) -> void:
	for i in from.size():
		var bone := _skeleton.find_bone(FIELD_JOINTS[i])
		var end := _skeleton.get_bone_pose(bone) if to.is_empty() else to[i]
		_skeleton.set_bone_pose(bone, from[i].interpolate_with(end, weight))
	field_adjusted = true


## Field replays sample only the active fielder's corrections.
## The look and handedness stay the same until the next pitch.
func replay_sample() -> Dictionary:
	var sample := {
		"stride_read": _plant.stride_read, "swing_read": _plant.swing_read,
		"travel": _plant.travel, "batting": _plant.batting, "rest": Vector2(_plant.settle, _plant.recover),
		"delivery": _plant.delivery, "pin": _plant.pin, "gesture": _posture.gesture, "gather": _posture.gather,
		"drive": _posture.drive, "angles": _posture.angles, "transform": transform, "visible": visible, "body": _model.transform,
		"clip": _clip, "time": _player.current_animation_position, "pose": _pose,
	}
	if field_adjusted:
		sample["field"] = field_pose()
	return sample


## Seek the clip directly. Calling animate would kick up another cloud of
## dust or restart the stride when replaying a slide or dive.
func apply_replay_sample(a: Dictionary, b: Dictionary, weight: float) -> void:
	_resume_animation()
	var frame := a if weight < 0.5 else b
	visible = frame["visible"]
	transform = (a["transform"] as Transform3D).interpolate_with(b["transform"], weight)
	_model.transform = (a["body"] as Transform3D).interpolate_with(b["body"], weight)
	_pose = frame["pose"]
	_posture.drive = (a["drive"] as Vector2).lerp(b["drive"], weight)
	_posture.angles = (a["angles"] as Vector3).lerp(b["angles"], weight)
	_posture.gesture = (a["gesture"] as Vector4).lerp(b["gesture"], weight) if a["pose"] == b["pose"] else frame["gesture"]
	_posture.gather = lerpf(a["gather"], b["gather"], weight) if a["pose"] == b["pose"] else frame["gather"]
	_plant.pin = frame["pin"]
	_plant.stride_read = frame["stride_read"]
	_plant.swing_read = frame["swing_read"]
	_plant.batting = lerpf(a["batting"], b["batting"], weight) if a["pose"] == b["pose"] else frame["batting"]
	_plant.lefty = _lefty
	_plant.style = style
	var rest: Vector2 = (a["rest"] as Vector2).lerp(b["rest"], weight) if a["pose"] == b["pose"] else frame["rest"]
	_plant.settle = rest.x
	_plant.recover = rest.y
	_plant.travel = frame["travel"]
	if a["clip"] == b["clip"]:
		_plant.travel = (a["travel"] as Vector3).lerp(b["travel"], weight)
	var clip: StringName = frame["clip"]
	var at: float = frame["time"]
	if a["clip"] == b["clip"]:
		var start: float = a["time"]
		var end: float = b["time"]
		var anim := _player.get_animation(clip)
		if anim.loop_mode == Animation.LOOP_LINEAR and end < start:
			# Interpolate a running stride through its loop point.
			at = fposmod(lerpf(start, end + anim.length, weight), anim.length)
		else:
			at = lerpf(start, end, weight)
	_play(clip, 0.0, 0.0)
	_player.seek(at, true)
	field_adjusted = false
	if a.has("field") and b.has("field"):
		blend_field_pose(a["field"], weight, b["field"])
	elif frame.has("field"):
		blend_field_pose(frame["field"], 0.0)
	_plant.delivery = -1.0
	if _pose == Pose.PITCH and frame["delivery"] >= 0.0:
		_pitch_drive(lerpf(a["delivery"], b["delivery"], weight) if a["clip"] == b["clip"] else frame["delivery"])


func _resume_animation() -> void:
	if _idle_manual:
		_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
		_idle_manual = false
		_idle_elapsed = 0.0


func _phase() -> float:
	return _clock * TEMPO[personality] + TAU * _idle_phase


## The ready clip is already playing. Fade the extra movement out
## before release without restarting it or affecting the battery.
func watch_plate(delta: float, windup: float) -> void:
	# Only the seven background defenders during setup. Keep locomotion,
	# throws, catches and the pitcher/batter on the normal animation clock.
	if WebQuality.preset == "performance":
		if not _idle_manual:
			_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			_idle_manual = true
		_idle_elapsed += delta
		if _idle_elapsed < 0.05:
			return
		delta = _idle_elapsed
		_idle_elapsed = 0.0
		_player.advance(delta)
	_clock += delta
	var ready := 1.0 - smoothstep(0.0, 0.8, windup)
	_posture.step(rotation.y, delta, false, ready * ENERGY[personality], _phase(), true)
	_posture.gesture = Posture.read_pitch(personality, _phase(), windup)


## Reaction shots share the broadcast clock. Different players can hit
## the same accent at slightly different times without changing its end.
func reaction(move: String, progress: float) -> void:
	var t := clampf(progress, 0.0, 1.0)
	var accent: float = [0.0, 0.068, -0.054, 0.038][personality]
	var u := t + accent * sin(PI * t)
	var happy := move in ["SafeCall", "BackUp", "Pump"]
	_broadcast_pose(move, u, Pose.CELEBRATE if happy else Pose.DOWN)
	var intensity := smoothstep(0.03, 0.26, u) * (1.0 - smoothstep(0.80, 1.0, u))
	var mood := Vector2(0.19, 1.0) if happy else Vector2(1.0, -1.0)
	_head.express(Vector2(0.42, -0.08).lerp(mood, intensity))


func signature(progress: float, paired := false) -> void:
	_broadcast_pose("Bump" if paired else PlayerIdentity.MOVES[personality], progress, Pose.CELEBRATE)


func _broadcast_pose(move: String, progress: float, pose: Pose) -> void:
	field_adjusted = false
	_resume_animation()
	_pose = pose
	_model.scale = BUILD
	_posture.step(rotation.y, 0.0, false, 0.0, 0.0, false)
	_plant.pin = false
	_plant.delivery = -1.0
	_plant.travel = Vector3.ZERO
	_plant.batting = -1.0
	_model.position = Vector3.UP * FieldLayout.ground_height(global_position)
	_scrub(move, progress, 1.0)


## Drives the body toward a pose. speed (m/s) matches run cycles; juke adds
## a side-to-side feint; progress scrubs the timed moves from 0 to 1,
## except PITCH which continues through BaseballMoves.PITCH_LENGTH.
func animate(pose: Pose, delta: float, speed: float = 0.0, juke: bool = false, progress: float = 0.0, field_clock: float = -1.0) -> void:
	_resume_animation()
	field_adjusted = false
	_clock += delta
	var landing := pose == Pose.DIVE and field_clock >= 0.29 and (_pose != Pose.DIVE or _player.current_animation_position < 0.29)
	var continuing := _pose in [Pose.RUN, Pose.CHASE]
	var fresh := pose != _pose
	var previous := _pose
	_pose = pose
	_ready_grip = 1.0 if pose == Pose.BAT_STANCE else 0.0
	if pose == Pose.APPROACH:
		_ready_grip = 1.0 - smoothstep(0.56, 1.0, progress)
	if pose in [Pose.BAT_STANCE, Pose.APPROACH, Pose.SWING, Pose.FINISH] and BaseballMoves.has_mocap():
		_batting_phase(pose, previous, progress, delta)
	else:
		_plant.batting = -1.0
	var ready := 1.0 if pose in [Pose.IDLE, Pose.LEAD] else _ready_grip
	_posture.step(rotation.y, delta, pose in [Pose.RUN, Pose.CHASE], ready,
			_phase(), pose == Pose.IDLE, speed)
	if fresh:
		_momentum = 0.0
		_stop_age = 0.0
		if pose == Pose.IDLE:
			if continuing:
				_momentum = smoothstep(1.0, SPRINT_SPEED, _last_speed)
			elif previous in [Pose.THROW, Pose.RELAY, Pose.SCOOP, Pose.CATCH_HIGH, Pose.STRETCH]:
				_momentum = 0.72
	_last_speed = speed
	if pose == Pose.IDLE and _momentum > 0.0:
		_stop_age += delta
		_posture.gesture = Posture.settle(_stop_age, _momentum, ENERGY[personality])
		if _stop_age >= 0.55:
			_momentum = 0.0
	if fx != null and (landing or (fresh and (pose == Pose.SLIDE or (pose == Pose.DIVE and field_clock < 0.0)))):
		# Dirt kicked up where he hits the ground, a stride ahead.
		var ahead := -global_transform.basis.z * 0.8
		fx.dust(global_position + ahead + Vector3.UP * 0.05, 1.0 if pose == Pose.SLIDE else 0.8)
	_plant.pin = false
	_plant.delivery = -1.0
	_plant.travel = Vector3.ZERO
	match pose:
		Pose.IDLE, Pose.TURN:
			_play(_idle_clip(), 1.0, lerpf(BLEND, 0.21, _momentum))
		Pose.RUN, Pose.CHASE:
			# Keep the same foot leading when crossing the jog/sprint threshold.
			var sprint := speed > (5.0 if _clip == &"Sprint" else 5.6)
			var next := &"Sprint" if sprint else &"Jog_Fwd"
			var phase := -1.0
			if next != _clip and _clip in [&"Sprint", &"Jog_Fwd"]:
				phase = _player.current_animation_position / maxf(0.001, _player.current_animation_length)
			# Shorten the stride at a shuffle instead of playing a long,
			# nearly frozen run cycle. Keep the through-speed at the feet.
			var rate := clampf(speed / (SPRINT_SPEED if sprint else JOG_SPEED), 0.74, 1.7)
			# Give the hands time to unwind from the finish while the
			# batter leans into the first step out of the box.
			var leaving_box := previous == Pose.SWING
			if leaving_box:
				_posture.angles.x = maxf(_posture.angles.x, 0.14)
			_play(next, rate, 0.10 if leaving_box else 0.045)
			var direction := Vector3.BACK
			var motion := global_position - _stride_start
			if continuing and motion.length_squared() > 0.000001:
				direction = _model.global_basis.inverse() * motion
				direction.y = 0.0
				direction = direction.normalized()
			_stride_start = global_position
			var distance := speed * _player.current_animation_length / (rate * BUILD.z)
			_plant.travel = direction * clampf(distance, 0.05, 4.4)
			_plant.travel.y = clampf(-_posture.angles.z / _posture.MAX_BANK, -1.0, 1.0)
			if phase >= 0.0:
				_player.seek(phase * _player.current_animation_length, true)
		Pose.KNEE_THROW:
			_scrub("KneeThrow", progress, 1.0)
		Pose.THROW:
			_scrub("Throw", progress, 1.0)
		Pose.RELAY:
			_scrub("Relay", progress, 1.0)
		Pose.NO_LOOK_RELAY:
			_scrub("NoLookRelay", progress, 1.0)
		Pose.FUMBLE_RELAY:
			_scrub("FumbleRelay", progress, 1.0)
		Pose.STRETCH:
			_scrub("Stretch", progress, 1.0)
		Pose.WALL_JUMP:
			_scrub("WallJump", progress, 1.0)
		Pose.WALL_RETURN:
			_scrub("WallReturn", progress, 1.0)
		Pose.TAG:
			_scrub("Tag", progress, 1.0)
		Pose.SLIDE:
			_scrub("Slide", progress, 1.0)
		Pose.SWING:
			if BaseballMoves.has_mocap():
				_scrub_batter()
			else:
				_scrub("Swing_%s" % style, progress, 1.0)
		Pose.APPROACH:
			if BaseballMoves.has_mocap():
				_scrub_batter()
			else:
				_scrub("Approach_%s" % style, progress, 1.0)
		Pose.FINISH:
			# Admiring it: holds the end of his swing.
			if BaseballMoves.has_mocap():
				var sw := BaseballMoves.swing_for(style)
				_scrub("Bat_Swing_%s" % sw[0], sw[3], sw[3])
			else:
				_scrub("Swing_%s" % style, 1.0, 1.0)
		Pose.PITCH:
			if BaseballMoves.has_mocap():
				_posture.gather = 1.0 - smoothstep(0.05, 0.38 if full_windup else 0.30, progress)
			if progress < 0.24:
				_posture.gesture = Posture.pitcher_set(personality, _phase(), progress, not full_windup, -1.0 if _lefty else 1.0)
			if BaseballMoves.has_mocap():
				# Release (progress 1) on the capture's release frame.
				var release := BaseballMoves.WINDUP_RELEASE if full_windup else BaseballMoves.MOCAP_RELEASE
				var end := BaseballMoves.WINDUP_END if full_windup else BaseballMoves.MOCAP_PITCH
				var t := progress * release if progress <= BaseballMoves.PITCH_RELEASE \
					else lerpf(release, end, (progress - BaseballMoves.PITCH_RELEASE) / (BaseballMoves.PITCH_LENGTH - BaseballMoves.PITCH_RELEASE))
				_scrub("Windup_Mocap" if full_windup else "Pitch_Mocap", t, end)
				_pitch_drive(progress)
			else:
				_scrub("Pitch", progress, BaseballMoves.PITCH_LENGTH)
				_plant.pin = progress > 0.05
		Pose.TAKE_STRIKE:
			# Use the clip clock for the glance so it follows the step out.
			# Keep the crossfade playing. Correct for late entry or a seek.
			var at := Posture.strike_time(personality, progress)
			var next := Posture.strike_time(personality, progress + delta)
			_posture.gesture = Posture.called_strike(personality, at / BaseballMoves.STRIKE_SPEED, -1.0 if _lefty else 1.0)
			var react := BaseballMoves.clip("Bat_Strike", _lefty)
			var entering := fresh or _clip != react
			_play(react, (next - at) / maxf(0.0001, delta), BLEND, entering)
			if entering or absf(_player.current_animation_position - at) > 0.045:
				_player.seek(at, true)
		Pose.UMP_CALL:
			if fresh:
				_play(BaseballMoves.clip("Ump_Call"), UMP_CALL_SPEED, BLEND, true)
		Pose.WALK_UP:
			# The next batter walks into the box and settles (held at its end).
			# (Also if something swapped his clip mid-walk, e.g. a switch of
			# sides.)
			var walk := BaseballMoves.clip("Bat_WalkUp", _lefty)
			if fresh or _clip != walk:
				_play(walk, BaseballMoves.WALKUP_SPEED, BLEND, true)
		Pose.BAT_STANCE:
			_play(BaseballMoves.clip("Bat_Stance" if BaseballMoves.has_mocap() else "Stance_%s" % style, _lefty), 1.0, TAKE_BLEND if previous == Pose.APPROACH else BLEND)
		Pose.BUNT:
			if BaseballMoves.has_mocap():
				# The capture squares around in about 0.4 s, then holds.
				_play(BaseballMoves.clip("Bunt_Mocap", _lefty), BUNT_SPEED)
			else:
				_play(BaseballMoves.clip("Bunt", _lefty), 1.6)
		Pose.LEAD:
			_play(BaseballMoves.clip("Lead", _lefty), 1.0)
		Pose.SCOOP, Pose.CATCH_HIGH, Pose.DIVE, Pose.CATCH:
			if field_clock >= 0.0:
				_scrub(ONE_SHOTS[pose], field_clock, 1.2)
			elif fresh or is_zero_approx(_player.speed_scale):
				# Get through extension and onto a knee before a quick throw.
				var rate := 1.55 if pose == Pose.DIVE else 1.0
				_play(BaseballMoves.clip(ONE_SHOTS[pose], _lefty), rate, BLEND, true)
		Pose.DOWN, Pose.BEAT_IT:
			var reaction := "Retired" if pose == Pose.DOWN else "BeatIt"
			_play(BaseballMoves.clip(reaction, _lefty), 1.0, 0.08, fresh)
		Pose.CELEBRATE:
			_play(&"Dance", 1.0)
	# A small weight shift before the pitch. Release it during the
	# approach, leaving the authored contact frame and throw IK alone.
	var load := 0.0
	if pose == Pose.BAT_STANCE or pose == Pose.APPROACH:
		var coil := Posture.beat(personality, _phase() + 0.32)
		var strength: float = ENERGY[personality] * _ready_grip
		if _plant.batting < 0.0:
			load = _ready_grip * 0.012 + 0.030 * strength * coil
		else:
			_plant.settle = strength * coil
		_posture.drive.y += (0.5 - coil) * 0.15 * strength * (-1.0 if _lefty else 1.0)
	_model.scale = BUILD * Vector3(1.0 + load * 0.35, 1.0 - load, 1.0 + load * 0.35)
	var target := sin(_clock * 9.0) * 0.22 if juke else 0.0
	_sway = lerpf(_sway, target, 1.0 - exp(-delta * 14.0))
	# Feet on the field's surface: up on the mound, flat everywhere else.
	_model.position = Vector3(_sway, FieldLayout.ground_height(global_position), 0.0)


## Leave the stock eyes and brows on the discarded source scene.
func _body_mesh(skeleton: Skeleton3D) -> MeshInstance3D:
	var source := BASE_BODY.instantiate()
	var body := source.find_child("SuperHero_Male", true, false) as MeshInstance3D
	body.owner = null
	body.get_parent().remove_child(body)
	source.free()
	skeleton.add_child(body)
	body.transform = Transform3D.IDENTITY
	body.skeleton = NodePath("..")
	return body


## Hangs a node on a bone at a rest-pose spot (skeleton space).
func _attach(skeleton: Skeleton3D, bone: String, node: Node3D, at: Transform3D) -> BoneAttachment3D:
	var attach := BoneAttachment3D.new()
	attach.bone_name = bone
	skeleton.add_child(attach)
	attach.add_child(node)
	node.transform = skeleton.get_bone_global_rest(skeleton.find_bone(bone)).affine_inverse() * at
	return attach


## Local to the sculpt, also used for the scouting photo.
static func hat_fit(helmet: bool) -> Transform3D:
	var top := Vector3(0, 0.151, 0.001) if helmet else Vector3(0, 0.143, 0.010)
	return Transform3D(Basis(Vector3.RIGHT, deg_to_rad(3.0)), top)


## One fitted shell per role, shared across platforms. The crest, binding
## and number live on that surface so they follow head turns without fighting.
func _hat(skeleton: Skeleton3D, helmet: bool) -> Node3D:
	var hat := Node3D.new()
	hat.name = "Helmet" if helmet else "Cap"
	var shell := WebKit.piece("batting_helmet" if helmet else "cap")
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://presentation/match/web_hat.gdshader")
	paint.set_shader_parameter("helmet", helmet)
	paint.set_shader_parameter("marks", Marks.ATLAS)
	paint.set_shader_parameter("digits", _cloth_mat.get_shader_parameter("digits"))
	_hats.append(paint)
	shell.material_override = paint
	hat.add_child(shell)
	_attach(skeleton, "Head", hat, hat_fit(helmet).translated(CROWN))
	return hat


func _build_headwear(skeleton: Skeleton3D) -> void:
	_helmet = _hat(skeleton, true)
	_cap = _hat(skeleton, false)
	# The browser dresses only the catcher: every other fielder would carry
	# four hidden pieces that still follow his bones each frame.
	if not WebProfile.enabled():
		_build_catcher_gear()
	set_catcher(false)


func _build_catcher_gear() -> void:
	var skeleton := _skeleton
	_mask = _gear(skeleton, "catcher_mask", "Head", 0.25, CROWN + Vector3.UP * 0.19, &"top", "main", 0.22)
	_chest = _gear(skeleton, "chest_protector", "spine_03", 0.52, Vector3(0, 1.52, 0.02), &"top", "main")
	for side: float in [1.0, -1.0]:
		var bone := "calf_l" if side > 0.0 else "calf_r"
		_shins.append(_gear(skeleton, "shin_guard", bone, 0.19, Vector3(0.1 * side, 0.58, 0.02), &"top", "main"))
	_mitt = _equipment("catcher_mitt")
	_mitt.scale = Vector3.ONE * GLOVE_SCALE
	_mitt.position = Vector3(0.0, 0.95 * GLOVE_SCALE * 0.75, 0.0)
	_hand.add_child(_mitt)
	if _kit_color.a > 0.0:
		_tint_gear(_kit_color)


## Cleats (the owner's Meshy model) over each foot: CLEAT_LENGTH long, its
## sole on the ground, its toe toward the foot's ball (+Z at rest).
func _build_cleats(skeleton: Skeleton3D) -> void:
	if not WebProfile.enabled() and not ResourceLoader.exists(CLEAT):
		return
	for side: String in ["l", "r"]:
		var holder := Node3D.new()
		holder.name = "Cleat_" + side
		if WebProfile.enabled():
			holder.add_child(WebKit.piece("cleat"))
		else:
			var node: Node3D = (load(CLEAT) as PackedScene).instantiate()
			var box := ModelKit._aabb(node)
			var k := CLEAT_LENGTH / maxf(box.size.x, 0.001)
			holder.add_child(node)
			# The model's toe runs along -X: turned to +Z.
			node.transform = Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis.from_scale(Vector3.ONE * k), Vector3.ZERO)
		var foot := skeleton.get_bone_global_rest(skeleton.find_bone("foot_" + side)).origin
		var sole := -0.002 if WebProfile.enabled() else CLEAT_SOLE
		_attach(skeleton, "foot_" + side, holder, Transform3D(Basis.IDENTITY, Vector3(foot.x, sole, CLEAT_Z)))
		_cleats.append(holder)


## Catchers wear the mask, chest protector, shin guards and mitt.
func set_catcher(value: bool) -> void:
	_catcher = value
	_head.set_covered(not _glove_on or value)
	if value and _mask == null:
		_build_catcher_gear()
	if _mask != null:
		for gear: Node3D in [_mask, _chest, _mitt] + _shins:
			gear.visible = value
		_mitt.visible = _glove_on and value
	_glove.visible = _glove_on and not value
	# A new actor starts as a fielder, even before any batting switch.
	_cap.visible = _glove_on and not value and _body == &""
	_helmet.visible = not _glove_on and not value and _body == &""


## The web build keeps one level of detail with the same fit and UVs.
static func _equipment(model: String) -> Node3D:
	if WebProfile.enabled() and ResourceLoader.exists(WEB_GEAR % model):
		var holder := Node3D.new()
		var part := MeshInstance3D.new()
		part.mesh = load(WEB_GEAR % model)
		holder.add_child(part)
		return holder
	return (load(GEAR_DIR + model + ".glb") as PackedScene).instantiate()


## A gear model on a bone: `width` m across, its `anchor` (its top) at a
## rest-pose spot (skeleton space). `back` shifts it forward by that share
## of its depth (a brim reaches out in front of the crown it sits on).
func _gear(skeleton: Skeleton3D, model: String, bone: String, width: float, at: Vector3, anchor: StringName, part: String, back: float = 0.0) -> Node3D:
	var node := _equipment(model)
	var box := ModelKit._aabb(node)
	var k := width / maxf(box.size.x, 0.001)
	var center := box.get_center()
	var top := box.end.y if anchor == &"top" else box.position.y
	var holder := Node3D.new()
	holder.name = model
	holder.add_child(node)
	var scale := Vector3.ONE * k
	node.transform = Transform3D(Basis.from_scale(scale), -Vector3(center.x, top, center.z - back * box.size.z * 0.5) * scale)
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		mi.set_meta("gear_part", part)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_attach(skeleton, bone, holder, Transform3D(Basis.IDENTITY, at))
	return holder


## Holds a timed move at a point on its 0..length progress clock.
func _scrub(move: String, progress: float, length: float) -> void:
	# No cross-fade: a blend only advances while the clip plays, and a
	# scrubbed clip stands still, so it would never finish blending in.
	_play(BaseballMoves.clip(move, _lefty), 0.0, 0.0)
	_player.seek(clampf(progress, 0.0, length), true)


# Apply the upper body changes immediately after seeking the captured
# clip. The ball samples the palm on this frame, before skeleton modifiers
# and attachments run. Keep all turns relative to the authored pose so
# seeking to a pitch in replay produces the same release.
func _pitch_drive(phase: float) -> void:
	_plant.delivery = phase
	_plant.lefty = _lefty
	var sk := _skeleton
	var side := -1.0 if _lefty else 1.0
	var gather := smoothstep(0.30, 0.63, phase)
	var stride := smoothstep(0.56, 0.86, phase)
	var brace := smoothstep(0.80, 1.0, phase)
	var push := stride * (1.0 - brace)
	var hips := sk.find_bone("pelvis")
	var hip := sk.get_bone_global_pose(hips)
	# Flex under the raised knee. Drive the belt forward and down the
	# slope before the shoulders open, then rise against the front leg.
	hip.origin += Vector3(0, -0.057 * gather * (1.0 - brace), -0.034 * (gather - stride) + 0.093 * push)
	hip.basis = Basis(Vector3.UP, side * 0.17 * push) * hip.basis
	sk.set_bone_global_pose(hips, hip)
	var spine := sk.find_bone("spine_01")
	var chest := sk.get_bone_global_pose(spine)
	chest.basis = Basis(Vector3.UP, -side * 0.26 * push) * chest.basis
	sk.set_bone_global_pose(spine, chest)
	# The shoulder starts bringing the elbow over the front side as
	# the foot settles. Let the forearm trail that turn before it whips
	# through, then ease out as the arm crosses the chest.
	var whip := smoothstep(0.88, 1.01, phase) * (1.0 - smoothstep(1.01, 1.13, phase))
	var shoulder := sk.find_bone("upperarm_l" if _lefty else "upperarm_r")
	var upper := sk.get_bone_global_pose(shoulder)
	upper.basis = Basis(Vector3.RIGHT, 0.65 * whip) * Basis(Vector3.BACK, 0.20 * side * whip) * upper.basis
	sk.set_bone_global_pose(shoulder, upper)
	var layback := smoothstep(0.78, 0.92, phase) * (1.0 - smoothstep(0.92, 1.0, phase))
	var elbow := sk.find_bone("lowerarm_l" if _lefty else "lowerarm_r")
	var arm := sk.get_bone_global_pose(elbow)
	arm.basis = Basis(Vector3.RIGHT, -0.29 * layback) * arm.basis
	sk.set_bone_global_pose(elbow, arm)
	# At release the elbow must have cleared the shoulder. Extend down
	# the throwing line, then carry the wrist across the lead leg.
	var extend := smoothstep(0.91, 1.0, phase) * (1.0 - smoothstep(1.0, 1.12, phase))
	if extend > 0.0:
		var down := smoothstep(0.99, 1.12, phase)
		_aim_segment(shoulder, elbow, Vector3(-side * 0.56, 0.47 - 0.73 * down, 0.68), extend)
		var wrist := sk.find_bone("hand_l" if _lefty else "hand_r")
		_aim_segment(elbow, wrist, Vector3(side * (0.04 + 0.6 * down), 0.30 - 1.13 * down, 0.95), extend)


func _aim_segment(bone: int, child: int, line: Vector3, weight: float) -> void:
	var joint := _skeleton.get_bone_global_pose(bone)
	var from := _skeleton.get_bone_global_pose(child).origin - joint.origin
	var turn := Quaternion(from.normalized(), line.normalized())
	joint.basis = Basis(Quaternion().slerp(turn, weight)) * joint.basis
	_skeleton.set_bone_global_pose(bone, joint)


## The first quarter of the captured turn is still the stride. Play
## that part with the pitch so the front foot bears weight at the press.
const PLANTED := 1.0 + 0.25 * BattingStyles.CONTACT_AT


func _batting_phase(pose: Pose, previous: int, progress: float, delta: float) -> void:
	# One continuous capture clock. Even an early press picks up the
	# actual stride in progress. Contact and the finish retain their keys.
	_plant.lefty = _lefty
	_plant.style = style
	_plant.settle = 0.0
	if pose != Pose.BAT_STANCE:
		_plant.recover = 0.0
	match pose:
		Pose.APPROACH:
			_plant.batting = progress * PLANTED
		Pose.SWING:
			if previous != Pose.SWING:
				_swing_entry = _plant.batting if previous == Pose.APPROACH else PLANTED
			var u := progress / BattingStyles.CONTACT_AT
			# Finish an early stride before the barrel crosses the plate.
			# The first frame still picks up the exact pose at the press.
			var entry := lerpf(_swing_entry, PLANTED, smoothstep(0.0, 0.48, u))
			_plant.batting = lerpf(entry, 1.0 + BattingStyles.CONTACT_AT, u) if u < 1.0 else 1.0 + minf(progress, 1.0)
			_ready_grip = 1.0 - smoothstep(0.56, 1.0, _plant.batting / PLANTED)
		Pose.FINISH:
			_plant.batting = 2.0
		Pose.BAT_STANCE:
			if previous != pose:
				_plant.recover = 1.0 if previous == Pose.APPROACH else 0.0
			_plant.recover = maxf(0.0, _plant.recover - delta / TAKE_BLEND)
			_ready_grip = 1.0 - smoothstep(0.0, 1.0, _plant.recover)
			_plant.batting = 0.0


func _scrub_batter() -> void:
	var sw := BaseballMoves.swing_for(style)
	var phase := _plant.batting
	if phase < 1.0:
		_scrub("Bat_Approach_%s" % sw[0], phase * float(sw[1]), sw[1])
	else:
		_scrub("Bat_Swing_%s" % sw[0], _swing_time(phase - 1.0, sw[2], sw[3]), sw[3])


## Swing progress (0..1, contact at BattingStyles.CONTACT_AT) to the
## captured swing's time, so its contact frame lands on contact.
static func _swing_time(p: float, contact: float, length: float) -> float:
	var c := BattingStyles.CONTACT_AT
	if p <= c:
		return p / c * contact
	# Carry the barrel through the ball and ease into the finish.
	var u := clampf((p - c) / (1.0 - c), 0.0, 1.0)
	return lerpf(contact, length, u + u * u * (1.0 - u))


## Standing still: catchers squat, gloved fielders sit in their ready
## stance, everyone else stands.
func _idle_clip() -> StringName:
	if _crouched:
		return BaseballMoves.clip("Catcher_Mocap" if BaseballMoves.has_mocap() else "Catcher", _lefty)
	if idle_move != "" and BaseballMoves.has_mocap():
		return BaseballMoves.clip(idle_move, _lefty)
	if _glove != null and _glove.visible:
		if relaxed and BaseballMoves.has_mocap():
			return BaseballMoves.clip("Knees_Mocap", _lefty)
		return BaseballMoves.clip("Ready", _lefty)
	return &"Idle"


func _play(clip: StringName, speed: float, blend: float = BLEND, restart: bool = false) -> void:
	_player.speed_scale = speed
	if clip == _clip and not restart:
		return
	_clip = clip
	_player.play(clip, blend)
	# Fielders settle and scan independently, even after a simultaneous reset.
	if clip == BaseballMoves.clip("Ready", _lefty) or clip == BaseballMoves.clip("Knees_Mocap", _lefty):
		_player.seek(_idle_phase * _player.current_animation_length, true)
