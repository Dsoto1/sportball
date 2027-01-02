class_name MatchView
extends Node3D
## Presents authoritative match data. Every position here is sampled from
## resolver output (PitchResult, BallTrajectory, FieldingResult, RunnerPlan,
## PlayOutcome); nothing in this node decides a baseball outcome.

enum CameraMode { BAT, PITCH, FIELD, FLIGHT }

const AWAY_COLOR := Color(0.85, 0.22, 0.2)
const HOME_COLOR := Color(0.18, 0.42, 0.9)
## Where a right-handed batter stands (his hips), from Statcast's stance
## tracking: 27 in off the plate's inside edge and 28 in behind its front.
const BATTER_SPOT := Vector3(-0.91, 0.0, 0.49)
const CAMERA_SPOTS := {
	# Low behind the plate, off the batter's back shoulder: he fills the left
	# of the frame, the plate at the bottom, the zone and pitcher beyond.
	# (The catcher steps out of this shot: he would stand between.)
	CameraMode.BAT: [Vector3(0.5, 1.22, 4.09), Vector3(-0.36, 2.01, -18.0)],
	# Over the pitcher's throwing shoulder, close and long-lens: he fills the
	# lower left, the plate, batter and catcher sit right of center.
	CameraMode.PITCH: [Vector3(-0.9, 2.35, -25.8), Vector3(0.35, 1.0, 0.0)],
	# Offset from the field focus: high behind the play, looking out over
	# it, close enough that the fielders read as players (from 50 m they
	# were dots).
	CameraMode.FIELD: [Vector3(0.0, 15.0, 24.0), Vector3.ZERO],
}

var tuning: BaseballTuning
var _debug_bip: BallInPlay
var debug_visible := true

var _field: GrayboxField
## The home team's park around the field (null until a roster is set).
var _stadium: Stadium
var _camera: Camera3D
var _camera_mode := CameraMode.BAT
var _ball: MeshInstance3D
var _ball_shadow: MeshInstance3D
const FieldBallCue := preload("res://presentation/match/field_ball_cue.gd")
const BALL_SHADOW := Color(0, 0, 0, 0.45)
const FIELD_SHADOW := Color(0, 0, 0, 0.8)
var _field_ball_cue: FieldBallCue
var _fielders: Array[ActorView] = []
## Green ring on the base the stick is aiming a throw at.
var _throw_target: MeshInstance3D
var _roster: MatchRoster
## Current batter hits left-handed: he stands in the other box.
var _bats_left := false
var _batter_id: StringName = &""
## When the current batter's walk-up into the box ends (view clock).
var _walkup_until := -1.0
## When the batter's reaction to a called strike started (view clock).
var _react_start := -1.0
## The home-plate umpire (the owner's Meshy model over a player skeleton),
## and when his called-strike signal ends.
var _umpire: ActorView
var _ump_call_until := -1.0
## The next batter, warming up in the batting club's on-deck circle.
var _on_deck: ActorView
## Bench players standing at each dugout's rail (club abbreviation ->
## actors), dressed each pitch.
var _dugout_crowd: Array[ActorView] = []
## The on-deck circle: 37 ft from home toward each dugout (as drawn).
const ON_DECK_SPRAY := 118.0
const ON_DECK_FROM_HOME := 37.0 * 0.3048
## Standing at the rail: across the opening, between the rail and the
## bench (m).
const DUGOUT_SPOTS := [Vector3(-4.2, -0.3, 0.45), Vector3(0.9, -0.3, 0.5), Vector3(4.6, -0.3, 0.4)]
## Behind the catcher, on the batter's side of him (m).
const UMPIRE_BACK := 0.95
const UMPIRE_INSIDE := 0.3
var _runners := {}
var _zone: Node3D
var _cursor: MeshInstance3D
## The orange target ring round the magnified zone while aiming a pitch.
var _reticle: Node3D
var _cursor_inner: MeshInstance3D
var _debug_root: Node3D
var _trajectory_line: MeshInstance3D
var _landing_marker: MeshInstance3D
var _intercept_marker: MeshInstance3D
var _pitch_marker: MeshInstance3D
var _control_ring: MeshInstance3D
var _ring_speed := 0
var _last_power_leg := -1
var _last_plant := -INF
var _last_dive := -INF
var _glove_spark := false
var _landing_hint: MeshInstance3D
var _chasing := false
var _chase_feet := Vector3.ZERO
var _chase_distance := 21.0
var _field_focus := Vector3(0.0, 0.0, -42.0)
## What the field camera actually aims at: the focus eased in with a
## critically damped spring, so a jump in the focus (a throw caught, the
## control passing to another fielder) is a glide, not a lurch.
var _focus_eased := Vector3(0.0, 0.0, -42.0)
var _focus_speed := Vector3.ZERO
const FOCUS_EASE := 0.28
## Close in from the warning track as a reachable fly comes down.
const WALL_SHOT_LEAD := 1.55
const WALL_FOV := 46.0
const WALL_REACH := 0.50
const WALL_MEET_TIME := 0.20
var _wall_shot := false
var _replay_flash := false
var _wall_camera := Transform3D.IDENTITY
const WebPrewarm := preload("res://presentation/match/web_prewarm.gd")
## The park whose materials the browser has compiled (see _web_prewarm).
var _prewarmed_park := &""
## Fielders reach full speed over their first step (s); base covers and the
## cutoff man hurry a little past a normal run.
const FIRST_STEP := 0.35
const COVER_HURRY := 1.15
## A throw's receiver shows his glove this long before it arrives (s).
const RECEIVE_LEAD := PlayAnimator.STRETCH_LEAD
## The fielder with the ball closes on where the play holds it at up to
## this (m/s).
const HOLDER_CATCH_UP := 12.0
## A diver leaves his feet this long before he gloves it (the Dive move's
## launch, 0.22 s in, is CATCH_LEAD 0.3 s before the catch).
const DIVE_LUNGE_TIME := 0.12
## Throws this long (m) get a crow hop of CROW_HOP m over CROW_HOP_TIME s.
const CROW_HOP_THROW := 32.0
const CROW_HOP := 1.4
const CROW_HOP_TIME := 0.3
## Faster than this (m/s) a fielder faces where he runs, else the ball.
const FACE_RUN_SPEED := PlayAnimator.STRIDE_SPEED
## On a ball in play the pitching or batting shot holds through the swing
## for this long, then cuts (framed, no swoop) to the field camera.
const SWING_HOLD := 0.4
var _field_cut_at := -1.0
var _cut_now := false
## The long-ball camera: a deep fly or a home run, followed from the bat
## to where it comes down (into the seats for a homer), then the trot.
var _flight: BallTrajectory
var _flight_hr := false
## A foul ball's flight: into the seats or onto the foul ground.
var _flight_foul := false
var _flight_t := 0.0
var _flight_offset := Vector3.ZERO
## Hand back to the field camera at this play time (a catch or a bounce).
var _flight_until := INF
## Where and when a homer comes down (seats or ground), presentation time.
var _flight_land_t := INF
var _flight_land := Vector3.ZERO
var _flight_cheered := false
var _flight_shot := -1
## What the video board celebrates when a homer lands.
var _flight_moment := {}
## The long ball's comet tail (recent positions) and the burst where a
## homer lands.
var _flight_tail: Array[MeshInstance3D] = []
var _flight_burst: CPUParticles3D
## Fired when a home run lands in the stands (the board's cue).
signal home_run_landed(distance_ft: int)
## Seconds a swing takes to come through the zone and follow through.
## Time scale of the follow-through. DRIVE_SECONDS controls the
## press-to-impact interval independently of the finish.
const SWING_TIME := 0.3
## Frames of the barrel's swoosh.
const TRAIL_SECONDS := 0.14
const TRAIL_LENGTH := 20
## Hands apart on the handle (m): together to swing, spread to bunt.
const SWING_GRIP := 0.09
const BUNT_GRIP := 0.3
const BALL_SHADER := preload("res://presentation/props/baseball.gdshader")
const BALL_MODEL := "res://assets/generated/meshy/field/ball.glb"
## How fast the ball tumbles (radians per meter travelled), so its seams spin.
const BALL_SPIN := 9.0
const BALL_RADIUS := 0.045
## How much bigger the strike zone is drawn while the user aims a pitch.
const PITCH_ZONE_MAGNIFY := 2.2
## The ball is drawn at least this many degrees across (readability), so it
## grows with distance from the camera (up to BALL_MAX_SCALE).
const BALL_MIN_DEGREES := 0.32
const BALL_MAX_SCALE := 3.5
## Pitcher's follow-through after release (s), and the windup progress
## where his hands break and the ball leaves the glove.
const FOLLOW_TIME := 0.45
const HANDS_BREAK := 0.55
var _bat_pivot: Node3D
var _bat_swing_start := -1.0
var _bat_bunt := false
## Approach clock 0..1 (stance, load, stride), and the pitch's flight
## progress driving it (-1 when no pitch is in the air).
var _approach := 0.0
var _pitch_u := -1.0
## Bat (yaw, lift) this frame, and where the swing started from.
var _bat_now := Vector2(100, 50)
var _swing_from := Vector2(100, 50)
var _contact_tier := ContactFeedback.Tier.MISS
var _contact_feel := ContactFeedback.Feel.NORMAL
## The batter's swing signature (PlayerSwing) and this swing's bat speed.
var _swing_profile: Dictionary = {}
## The last swing's numbers for its pitch (SwingPath.for_pitch).
var _swing_at := {}
## Seconds from this swing's press to contact.
var _swing_to_contact := DRIVE_SECONDS
var _swing_elapsed := 0.0
var _swing_met := false
var _out_in_front := false
var _incoming := Vector3.ZERO
var _play_time := -1.0
var _pitch_read := Vector2.ZERO
var _swing_mph := 72.0
var _swing_path: SwingPath
## Share of the time to contact over which the swing path takes over the
## hands from the load.
const PATH_TAKEOVER := 0.7
const PATH_RELEASE := 0.13
## The button is judged immediately. Leave several frames for the
## hands to lead the barrel into the zone even at 30 Hz.
const DRIVE_SECONDS := 0.125
const MAX_SWING_STEP := 1.0 / 30.0
var _trail_mesh: ImmediateMesh
var _trail_points: Array = []
var _trail_color := Color(1, 1, 1, 0.55)
var _tossing := false
## A ball in play: he swings through the finish before he drops the bat and
## runs (LivePlay's batter_start_delay), then eases from the box onto the
## base path instead of jumping to it.
var _batter_holding := false
const BATTER_MERGE := 0.3
var _toss_velocity := Vector3.ZERO
var _toss_spin := Vector3.ZERO
var _view_clock := 0.0
var _timing_ring: MeshInstance3D
var _windup := -1.0
## The pitcher's hand at the release, and its gap to the pitch's release
## point (eased out of the drawn flight).
var _release_hand := Vector3.INF
var _release_offset := Vector3.INF
const RELEASE_BLEND := 0.12
const RELEASE_MAX_GAP := 0.8
## A batted ball leaves the bat where it met it and eases onto its flight
## over this long (s); farther than FLIGHT_MAX_GAP from it, it doesn't.
const FLIGHT_BLEND := 0.15
const FLIGHT_MAX_GAP := 1.5
## Before the pitch the pitcher stands in his set on the rubber, the ball
## in his glove (until the windup starts, or a play takes him off it).
var _pitcher_set := false
## View clock when the pitcher let go (his follow-through), or -1.
var _follow_start := -1.0
var _last_ball_position := Vector3.ZERO
## [axis, rate] while a pitch is in flight (its own spin), else empty.
var _pitch_spin: Array = []
## Whether the batting side is the home club (home whites, road grays).
var _batting_home := false
var _batting_club := &""
var _aim: Node3D
var _aim_shaft: MeshInstance3D
var _aim_head: MeshInstance3D
var _contact_sound: ContactSound
var bench_audio_us := 0
var _bench_profile := OS.get_cmdline_user_args().has("--bench-profile")
## Sound effects and the crowd.
var sfx: Sfx
var _trail: Array[MeshInstance3D] = []
## The pitch's streak in its tell colour, styled by pitch kind.
var _pitch_trail: PitchTrail
## A hitter on a streak: fire on the barrel, and on the ball he hits.
var _bat_flames: StreakFlames
var _ball_flames: StreakFlames
var _hot_streak := 0
var _punch_start := -10.0
var _punch_strength := 0.0
var _recoil := Vector2.ZERO
## Accessibility (GameSettings): a gentler camera punch, no contact flash.
var reduce_shake := false
var reduce_flashes := false:
	set(value):
		reduce_flashes = value
		if fx != null:
			fx.reduce_flashes = value
## Particle effects (MatchFx): contact bursts, home-run fireworks, dust.
var fx: MatchFx
var _batting_color := Color.WHITE
const FieldMotion := preload("res://presentation/match/field_motion.gd")
var _field_motion: Array[FieldMotion] = []
var _animator := PlayAnimator.new()
var _replay := preload("res://presentation/match/close_play_replay.gd").new()
var _last_actor_pos := {}
var _rundown_focus := Vector3.ZERO
var _rundown_zoom := false


func setup(p_tuning: BaseballTuning) -> void:
	tuning = p_tuning
	_field = GrayboxField.new()
	_field.name = "GrayboxField"
	add_child(_field)
	_field.build(tuning)
	fx = MatchFx.new()
	fx.name = "MatchFx"
	add_child(fx)
	if WebProfile.enabled():
		var quality := WebQuality.new()
		quality.name = "WebQuality"
		add_child(quality)
	_camera = Camera3D.new()
	_camera.fov = 55.0
	# Never this close to anything; the depth buffer keeps the layered
	# field (grass, dirt, chalk a few cm apart) clean out to the stands.
	_camera.near = 0.25
	add_child(_camera)
	_camera.current = true
	_snap_camera()
	# Hit effects compile now, not at the first contact.
	fx.warm_up.call_deferred(_camera)
	# Close to a real ball (3.7 cm radius); _update_shadow grows it with
	# distance from the camera so it stays readable far off, never huge.
	_ball = _sphere(BALL_RADIUS, Color(1, 1, 1), true)
	var ball_mat := ShaderMaterial.new()
	ball_mat.shader = BALL_SHADER
	_ball.material_override = ball_mat
	_wear_ball_model()
	_ball_shadow = _disc(0.07, BALL_SHADOW)
	_field_ball_cue = FieldBallCue.new()
	add_child(_field_ball_cue)
	for id in tuning.fielder_ids:
		var actor := ActorView.new()
		add_child(actor)
		actor.setup(HOME_COLOR, String(id).to_upper())
		actor.fx = fx
		_fielders.append(actor)
	_build_umpire()
	_build_zone()
	_build_bat()
	_build_aim_and_trails()
	_build_debug()


const CAMERA_FOV := {CameraMode.BAT: 42.0, CameraMode.PITCH: 23.0, CameraMode.FIELD: 55.0, CameraMode.FLIGHT: 50.0}


func cut_to_defense() -> void:
	set_camera_mode(CameraMode.FIELD)
	_cut_now = true


func set_camera_mode(mode: CameraMode) -> void:
	if mode != CameraMode.FIELD:
		clear_field_ball()
	if mode != _camera_mode and fx != null:
		fx.clear_contact()
	_camera_mode = mode
	_field_cut_at = -1.0
	if mode == CameraMode.FIELD or mode == CameraMode.FLIGHT:
		# A play (a pickoff, the ball in play) takes him out of his set.
		_pitcher_set = false
	# The HUD names the batter; over his head the tag would cover the pitcher.
	# At the plate and on the mound the HUD names everyone; floating tags
	# would only cover the pitcher, batter and catcher through the long lens.
	var tags := mode == CameraMode.FIELD or mode == CameraMode.FLIGHT
	var catcher := tuning.fielder_ids.find(&"c")
	for actor: ActorView in _runners.values():
		actor.set_tag_visible(tags)
	for actor in _fielders:
		actor.set_tag_visible(tags and not _wall_shot)
	if catcher >= 0 and catcher < _fielders.size():
		_fielders[catcher].visible = mode != CameraMode.BAT


## Point the ball-in-play camera tracks.
## Follows a long ball with the flight camera: from behind the plate as it
## leaves the bat, chasing it out over the field, and for a home run a cut
## to the wall to watch it drop into the crowd, then the trot from up high.
## A non-homer hands back to the field camera at `until` (catch, bounce).
## Keeps the current shot through the swing's follow-through, then cuts
## to the field camera already framed on the play.
func cut_to_field_after_swing() -> void:
	_field_cut_at = _view_clock + SWING_HOLD


func start_flight(traj: BallTrajectory, home_run: bool, until: float = INF, moment: Dictionary = {}) -> void:
	_field_cut_at = -1.0
	_flight = traj
	_flight_moment = moment
	_flight_hr = home_run
	_flight_t = 0.0
	_flight_until = until
	_flight_cheered = false
	_flight_shot = -1
	_flight_land_t = INF
	_flight_foul = false
	if home_run:
		# Where it comes down: the first seat row (or ground) under it.
		var t := traj.end_time()
		var stop := traj.end_time() + traj.tail_points.size() * traj.step
		while t < stop:
			t += traj.step * 0.5
			var p := traj.flight_position(t)
			var floor_h := _stadium.surface_height(p) if _stadium != null else 0.0
			if p.y <= floor_h:
				_flight_land_t = t
				_flight_land = Vector3(p.x, floor_h, p.z)
				break
		if _flight_land_t == INF:
			_flight_land_t = stop
			_flight_land = traj.flight_position(stop)
	_build_flight_fx()
	for ghost in _flight_tail:
		ghost.visible = false
	set_camera_mode(CameraMode.FLIGHT)


## A foul ball off the bat: followed until it comes down in the stands (a
## ripple through the crowd) or on the foul ground.
func start_foul(traj: BallTrajectory) -> void:
	start_flight(traj, false)
	_flight_foul = true
	_flight_until = INF
	var t := 0.0
	var stop := traj.end_time()
	_flight_land_t = stop
	_flight_land = traj.flight_position(stop)
	while t < stop:
		t += traj.step * 0.5
		var p := traj.flight_position(t)
		var floor_h := _stadium.surface_height(p) if _stadium != null else 0.0
		if t > 0.3 and p.y <= floor_h:
			_flight_land_t = t
			_flight_land = Vector3(p.x, floor_h, p.z)
			break
	_ball.visible = true


## When a foul ball's show is over (it landed a moment ago).
func foul_done_at() -> float:
	return _flight_land_t + 1.2


func _build_flight_fx() -> void:
	if not _flight_tail.is_empty():
		return
	for i in 14:
		var ghost := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.07 * (1.0 - i / 16.0)
		s.height = s.radius * 2.0
		s.radial_segments = 8
		s.rings = 4
		ghost.mesh = s
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = Color(1.0, 0.95, 0.8, 0.55 * (1.0 - i / 14.0))
		ghost.material_override = m
		ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ghost.visible = false
		add_child(ghost)
		_flight_tail.append(ghost)
	_flight_burst = CPUParticles3D.new()
	_flight_burst.emitting = false
	_flight_burst.one_shot = true
	_flight_burst.amount = 60
	_flight_burst.lifetime = 1.6
	_flight_burst.explosiveness = 0.95
	_flight_burst.direction = Vector3.UP
	_flight_burst.spread = 70.0
	_flight_burst.initial_velocity_min = 4.0
	_flight_burst.initial_velocity_max = 9.0
	_flight_burst.gravity = Vector3(0, -6, 0)
	_flight_burst.scale_amount_min = 0.15
	_flight_burst.scale_amount_max = 0.35
	var bit := BoxMesh.new()
	bit.size = Vector3(0.6, 0.6, 0.08)
	_flight_burst.mesh = bit
	var bm := StandardMaterial3D.new()
	bm.vertex_color_use_as_albedo = true
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flight_burst.material_override = bm
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.85, 0.3))
	ramp.set_color(1, Color(1.0, 1.0, 1.0))
	_flight_burst.color_initial_ramp = ramp
	add_child(_flight_burst)


## Advances the long-ball camera to play time `t`: the ball (a homer flies
## on into the seats), the crowd going up as it lands, and the hand-back to
## the field camera for anything else.
func step_flight(t: float) -> void:
	_flight_t = t
	# The comet tail, gone once the ball comes down.
	var airborne := t < (_flight_land_t if (_flight_hr or _flight_foul) else _flight.first_bounce_time)
	for i in _flight_tail.size():
		var ghost := _flight_tail[i]
		var at := t - (i + 1) * 0.035
		ghost.visible = airborne and at > 0.05
		ghost.position = flight_ball(at)
	if _flight_hr:
		_ball.position = flight_ball(t)
		if t >= _flight_land_t and not _flight_cheered:
			_flight_cheered = true
			_flight_burst.position = _flight_land + Vector3.UP * 0.5
			_flight_burst.restart()
			cheer(1.0)
			# Fireworks over the outfield stands, in the hitting club's colors.
			var colors: Array[Color] = [_batting_color, Color(1.0, 0.82, 0.3), Color.WHITE]
			# High over the outfield architecture (the tallest pieces reach
			# about 50 m), just beyond the wall.
			fx.fireworks(Vector3.ZERO, FieldLayout.fence_distance(0.0, tuning) + 15.0, 75.0, colors)
			var moment := _flight_moment.duplicate()
			moment["distance"] = roundi(_flight.projected_distance() * 3.28084)
			board_moment(&"home_run", moment)
			home_run_landed.emit(roundi(_flight.projected_distance() * 3.28084))
	elif _flight_foul:
		_ball.position = flight_ball(t)
		if t >= _flight_land_t and not _flight_cheered:
			_flight_cheered = true
			# In the seats: the fans there go up for a souvenir.
			if _flight_land.y > 0.5:
				cheer(0.4)
	elif t >= _flight_until:
		for ghost in _flight_tail:
			ghost.visible = false
		set_camera_mode(CameraMode.FIELD)


## The middle of the park's video board (straightaway center if none).
func _board_spot() -> Vector3:
	var board: Node3D = _stadium.find_child("Centerpiece", false, false) if _stadium != null else null
	return board.global_position if board != null else Vector3(0, 25, -130)


## Where the ball is drawn on a flight: a homer stops in the seats.
## A ball put in play leaves where the bat met it, then eases onto its own
## path (which the rules start at the plate) over FLIGHT_BLEND s. Call at
## contact, before the ball is moved.
func ball_off_bat(traj: BallTrajectory) -> void:
	# Switch clocks on contact. Waiting for the first fielding tick can
	# extend the elbows for a frame and rewind them during hit stop.
	if traj.result != BallTrajectory.Result.FOUL:
		_play_time = 0.0
	_flight_offset = _contact_spot(Vector2(_ball.position.x, _ball.position.y)) - traj.position_at(0.0)
	if _flight_offset.length() > FLIGHT_MAX_GAP:
		_flight_offset = Vector3.ZERO
	if OS.has_environment("SYNC_PROBE") and _bat_swing_start >= 0.0:
		# Bat and ball in step: the ball leaves as the bat gets to it.
		print("SYNC the bat reached the ball %.0f ms before it left; eased %.2f m onto its path" % [(_swing_t() - _swing_to_contact) * 1000.0, _flight_offset.length()])


## The cage stays in the box even on a foul. Drive the follow-through
## and the outgoing ball from the same contact-relative clock as a live hit.
func cage_flight(t: float, traj: BallTrajectory) -> void:
	_play_time = t
	_clear_incoming_pitch()
	_pitch_marker.visible = false
	_pitcher_set = false
	_ball.position = traj.flight_position(t) + _off_bat(t)
	_update_shadow()


func _clear_incoming_pitch() -> void:
	_zone.visible = false
	_aim.visible = false
	_timing_ring.visible = false
	_pitch_trail.hide_trail()
	for ghost in _trail:
		ghost.visible = false
	_windup = -1.0
	_pitch_spin.clear()


func _off_bat(t: float) -> Vector3:
	return _flight_offset * (1.0 - smoothstep(0.0, FLIGHT_BLEND, t))


func flight_ball(t: float) -> Vector3:
	if _flight == null:
		return Vector3.ZERO
	if (_flight_hr or _flight_foul) and t >= _flight_land_t:
		return _flight_land + Vector3.UP * 0.12
	return _flight.flight_position(t) + _off_bat(t)


## Whether the swing's bat has reached the ball (or there's no swing).
func bat_reached_ball() -> bool:
	return _bat_swing_start < 0.0 or _swing_t() >= _swing_to_contact


## How far into `pitch`'s flight (s) it reaches the contact spot for a
## swing at `aim`: the hitter's contact depth in front of the plate.
func pitch_contact_time(pitch: PitchResult) -> float:
	var profile := _swing_profile if not _swing_profile.is_empty() else {"tilt": SwingProfile.LEAGUE_TILT, "attack_lift": 10.0, "attack_yaw": 0.0}
	var z := SwingPath.contact_point(profile, pitch.location, -1.0 if _bats_left else 1.0).z
	var from := pitch.release_point.z
	if absf(from) < 0.01:
		return pitch.travel_time
	return pitch.travel_time * clampf((from - z) / from, 0.0, 1.0)


## Where the bat meets the ball, drawn: the pitch's spot at the swing's
## contact depth in front of the plate (the plate's middle without one).
func _contact_spot(location: Vector2) -> Vector3:
	return Vector3(location.x, location.y, _swing_path.contact.z if _swing_path != null and _bat_swing_start >= 0.0 else 0.0)


func fielder_position(i: int) -> Vector3:
	return _fielders[i].position if i >= 0 and i < _fielders.size() else Vector3.ZERO


func set_field_focus(point: Vector3) -> void:
	_field_focus = point


func set_debug_visible(value: bool) -> void:
	debug_visible = value
	_debug_root.visible = value
	if value and _debug_bip != null and _trajectory_line.mesh == null:
		show_debug_play(_debug_bip)


## Places everyone for the next pitch from the authoritative state.
func reset_for_pitch(state: MatchState) -> void:
	end_spotlight()
	fx.clear_contact()
	var fielding_color := HOME_COLOR if state.fielding_team() == MatchState.HOME else AWAY_COLOR
	var batting_color := AWAY_COLOR if state.batting_team() == MatchState.AWAY else HOME_COLOR
	var fielding_club := &""
	_batting_club = &""
	var fielding_trim := Color(0, 0, 0, 0)
	var batting_trim := Color(0, 0, 0, 0)
	if _roster != null:
		fielding_club = _roster.teams[state.fielding_team()].id
		_batting_club = _roster.teams[state.batting_team()].id
		fielding_color = _roster.teams[state.fielding_team()].primary_color
		fielding_trim = _roster.teams[state.fielding_team()].secondary_color
		batting_color = _roster.teams[state.batting_team()].primary_color
		batting_trim = _roster.teams[state.batting_team()].secondary_color
	_animator = PlayAnimator.new()
	_field_motion.clear()
	for i in _fielders.size():
		_field_motion.append(FieldMotion.new())
	_wild_thrower = -1
	_last_actor_pos.clear()
	_rundown_zoom = false
	_wall_shot = false
	_field.wall_shadow()
	for i in _fielders.size():
		_fielders[i].reset_pose()
		_fielders[i].set_look(fielding_color, String(tuning.fielder_ids[i]).to_upper(), fielding_trim, state.fielding_team() == MatchState.HOME, fielding_club)
		var fielder_id: StringName = state.defense[state.fielding_team()].get(tuning.fielder_ids[i], &"") if _roster != null else &""
		var fielder_def := _roster.player(fielder_id) if fielder_id != &"" else null
		_fielders[i].personality = PlayerIdentity.role(fielder_def)
		_fielders[i].set_lefty(fielder_def != null and fielder_def.throws == &"L")
		_fielders[i].set_player(String(fielder_id) if fielder_def != null else String(tuning.fielder_ids[i]), fielder_def.number if fielder_def != null else -1, fielder_def.body if fielder_def != null else &"")
		_fielders[i].position = FieldLayout.fielder_spot(i, tuning)
		_fielders[i].face(Vector3.ZERO)
		_fielders[i].set_crouch(tuning.fielder_ids[i] == &"c")
		_fielders[i].set_catcher(tuning.fielder_ids[i] == &"c")
	# Retain the same batter and occupied bases between pitches. Retire
	# players who left the field or changed roles (batter to runner).
	for id in _runners.keys():
		if (id == _batter_id and id != state.current_batter()) or (id != state.current_batter() and not state.bases.has(id)):
			_runners[id].queue_free()
			_runners.erase(id)
	_batting_home = state.batting_team() == MatchState.HOME
	var batter := _runner_actor(state.current_batter(), batting_color, batting_trim)
	if state.current_batter() != _batter_id and BaseballMoves.has_mocap():
		# A new batter: he walks up into the box first.
		_walkup_until = _view_clock + BaseballMoves.WALKUP_TIME
		_react_start = -1.0
	_batter_id = state.current_batter()
	batter.set_tag_visible(_camera_mode == CameraMode.FIELD or _camera_mode == CameraMode.FLIGHT)
	var hitter := _roster.player(state.current_batter()) if _roster != null else null
	_bats_left = hitter != null and hitter.bats_left()
	batter.set_lefty(_bats_left)
	# The bat's grip tape is the batting club's second color.
	_batting_color = batting_color
	var tape := batting_trim if batting_trim.a > 0.0 else batting_color.darkened(0.4)
	var bat_mat := _bat_pivot.get_node("BatMesh").material_override as ShaderMaterial
	if bat_mat != null:
		bat_mat.set_shader_parameter("tape", tape)
	var pitcher_index := tuning.fielder_ids.find(&"p")
	if pitcher_index >= 0:
		# Bases empty: the full windup; anyone on, from the stretch.
		_fielders[pitcher_index].full_windup = state.runner_on(1) == &"" and state.runner_on(2) == &"" and state.runner_on(3) == &""
	# Between pitches the fielders stand hands on knees (not the pitcher
	# or catcher), until the windup starts.
	for i in _fielders.size():
		var role := StringName(tuning.fielder_ids[i])
		_fielders[i].relaxed = role != &"p" and role != &"c"
	batter.style = BattingStyles.for_player(hitter)  # (his spot depends on it)
	batter.position = _batter_spot()
	batter.face(batter.position + (Vector3.LEFT if _bats_left else Vector3.RIGHT))  # square to the plate
	_place_umpire()
	_place_sideline(state, batting_color, batting_trim)
	set_bat(true)
	_pitch_u = -1.0
	_contact_tier = ContactFeedback.Tier.MISS
	_contact_feel = ContactFeedback.Feel.NORMAL
	_punch_start = -10.0
	_recoil = Vector2.ZERO
	_ball_flames.set_level(0)
	clear_field_ball()
	_pitch_trail.hide_trail()
	batter.style = BattingStyles.for_player(hitter)
	_swing_profile = PlayerSwing.for_player(hitter, batter.style)
	set_aim_preview(false)
	_windup = -1.0
	_release_hand = Vector3.INF
	_pitcher_set = true
	_follow_start = -1.0
	_pitch_spin = []
	_timing_ring.visible = false
	for base in [1, 2, 3]:
		var id := state.runner_on(base)
		if id != &"":
			var actor := _runner_actor(id, batting_color, batting_trim)
			actor.position = FieldLayout.base_position(base)
			actor.face(FieldLayout.base_position(base + 1))
	_ball.position = Vector3(tuning.release_side, tuning.release_height, -tuning.release_distance)
	_update_shadow()
	_pitch_marker.visible = false
	_control_ring.visible = false
	_landing_hint.visible = false
	_throw_target.visible = false
	_chasing = false
	_last_power_leg = -1
	_last_plant = -INF
	_last_dive = -INF
	_glove_spark = false
	_field_focus = Vector3(0.0, 0.0, -42.0)
	_focus_eased = _field_focus
	_focus_speed = Vector3.ZERO
	_zone.visible = true


## The batter's bat: shown in his stance until the ball is put in play.
func set_bat(visible_now: bool) -> void:
	_bat_pivot.visible = visible_now
	_tossing = false
	_approach = 0.0
	_pitch_read = Vector2.ZERO
	_play_time = -1.0
	_swing_elapsed = 0.0
	_swing_met = false
	_trail_points.clear()
	if not visible_now:
		_drop_bat()
	_bat_swing_start = -1.0
	_bat_bunt = false


func _build_umpire() -> void:
	if not ResourceLoader.exists(BodyDouble.UMPIRE):
		return
	_umpire = ActorView.new()
	_umpire.name = "Umpire"
	add_child(_umpire)
	_umpire.setup(Color(0.12, 0.13, 0.16), "UMP")
	_umpire.set_glove_visible(false)
	_umpire.set_body(&"umpire")
	_umpire.set_tag_visible(false)
	_umpire.idle_move = "Knees_Mocap"


func _build_on_deck() -> void:
	_on_deck = ActorView.new()
	_on_deck.name = "OnDeck"
	add_child(_on_deck)
	_on_deck.setup(HOME_COLOR, "")
	_on_deck.set_glove_visible(false)
	_on_deck.set_tag_visible(false)
	_on_deck.carry_bat(true)
	_on_deck.idle_move = "OnDeck_Mocap"


## Dresses and places the on-deck batter (the one after the current
## batter) and the bench players at both dugout rails.
func _place_sideline(state: MatchState, batting_color: Color, batting_trim: Color) -> void:
	if not BaseballMoves.has_mocap() or _roster == null:
		return
	if _on_deck == null:
		_build_on_deck()
	var team := state.batting_team()
	var order: Array = state.lineups[team]
	var next_id: StringName = order[(state.lineup_index[team] + 1) % order.size()]
	var p := _roster.player(next_id)
	_on_deck.set_look(batting_color, "", batting_trim, _batting_home, _batting_club)
	_on_deck.personality = PlayerIdentity.role(p)
	_on_deck.set_player(String(next_id), p.number if p != null else -1, p.body if p != null else &"")
	_on_deck.set_lefty(p != null and p.bats_left())
	var side := 1.0 if team == MatchState.HOME else -1.0
	_on_deck.position = FieldLayout.direction_for_spray(side * ON_DECK_SPRAY) * ON_DECK_FROM_HOME
	_on_deck.face(Vector3.ZERO)
	_on_deck.visible = true
	_place_dugouts(state)


func _place_dugouts(state: MatchState) -> void:
	# Keep the on-deck batter, skip animating two benches of distant extras.
	if _stadium == null or WebProfile.enabled():
		return
	var k := 0
	for t: int in [MatchState.AWAY, MatchState.HOME]:
		var club: TeamDef = _roster.teams[t]
		var dugout: Node3D = _stadium.find_child("Dugout_%s" % club.abbreviation, true, false)
		if dugout == null:
			continue
		var bench := _bench(state, t, club)
		var at_bat := t == state.batting_team()
		for i in mini(DUGOUT_SPOTS.size(), bench.size()):
			if k >= _dugout_crowd.size():
				var a := ActorView.new()
				a.name = "Dugout%d" % k
				add_child(a)
				a.setup(HOME_COLOR, "")
				a.set_glove_visible(false)
				a.set_tag_visible(false)
				a.idle_move = "Milling_Mocap"
				a.idle_from(7.3 * k)
				_dugout_crowd.append(a)
			var actor := _dugout_crowd[k]
			var pd: PlayerDef = bench[i]
			actor.set_look(club.primary_color, "", club.secondary_color, t == MatchState.HOME, club.id)
			actor.personality = PlayerIdentity.role(pd)
			actor.set_player(String(pd.id), pd.number, pd.body)
			# The batting club in helmets, the fielding club in caps.
			actor.set_headwear(at_bat)
			actor.global_position = dugout.global_transform * (DUGOUT_SPOTS[i] as Vector3)
			actor.face(actor.global_position - dugout.global_transform.basis.z)
			actor.visible = true
			k += 1
	for j in range(k, _dugout_crowd.size()):
		_dugout_crowd[j].visible = false


## A club's players not on the field or in the lineup (the bench, then the
## bullpen), up to the dugout's spots.
func _bench(state: MatchState, team: int, club: TeamDef) -> Array:
	var out := []
	var busy: Array = state.lineups[team].duplicate()
	busy.append(state.pitcher(team))
	for pd: PlayerDef in club.roster:
		if not pd.id in busy and not pd.id in club.bullpen:
			out.append(pd)
	for pd: PlayerDef in club.roster:
		if out.size() >= DUGOUT_SPOTS.size():
			break
		if pd.id in club.bullpen and not pd.id in busy:
			out.append(pd)
	return out.slice(0, DUGOUT_SPOTS.size())


## Stands the umpire in the slot behind the catcher, inside toward the
## batter, facing the pitcher.
func _place_umpire() -> void:
	if _umpire == null:
		return
	var c := tuning.fielder_ids.find(&"c")
	var behind := FieldLayout.fielder_spot(c, tuning) if c >= 0 else Vector3(0, 0, 1.2)
	_umpire.position = behind + Vector3((UMPIRE_INSIDE if _bats_left else -UMPIRE_INSIDE), 0.0, UMPIRE_BACK)
	_umpire.face(Vector3(0.0, 0.0, FieldLayout.MOUND_CENTER.z))
	_ump_call_until = -1.0
	_umpire.reset_pose()


## The release burst at the pitcher's hand (call right after the release).
func release_burst(color: Color, strength: float) -> void:
	if _release_hand != Vector3.INF:
		fx.release(_release_hand, color, strength)


## A called strike: the umpire punches it out.
## Strike three: the burst at the mitt where the pitch crossed
## (`location` in the plate plane), in the pitching club's `color`.
func strikeout_moment(location: Vector2, color: Color) -> void:
	fx.strikeout(Vector3(location.x, location.y, 0.25), color)
	_punch_start = _view_clock
	_recoil = Vector2.ZERO
	_punch_strength = 0.35 * (0.25 if reduce_shake else 1.0)


func umpire_call_strike() -> void:
	if _umpire != null and BaseballMoves.has_mocap():
		_ump_call_until = _view_clock + BaseballMoves.UMP_CALL_TIME


func _update_umpire(delta: float) -> void:
	if _umpire == null:
		return
	_umpire.visible = _camera_mode != CameraMode.BAT
	_umpire.animate(ActorView.Pose.UMP_CALL if _view_clock < _ump_call_until else ActorView.Pose.IDLE, delta)


## The new batter is still walking up to the plate (the pitch waits).
func walking_up() -> bool:
	return _view_clock < _walkup_until


## A called strike: the batter turns away, steps out and back in.
func batter_react_strike() -> void:
	if BaseballMoves.has_mocap():
		_react_start = _view_clock


func reacting() -> bool:
	return _react_start >= 0.0 and _view_clock < _react_start + BaseballMoves.STRIKE_TIME


## The batter isn't ready for the pitch yet (walking up, or stepped out).
func batter_busy() -> bool:
	return walking_up() or reacting()


## Squares around: the bat held flat out over the plate.
func bunt_bat() -> void:
	_bat_bunt = true
	_bat_swing_start = -1.0


## A runner off his bag toward the next one: his lead before the pitch
## (standing), or stealing during it (running).
func set_runner_off_base(id: StringName, base: int, meters: float, running: bool = true) -> void:
	var actor: ActorView = _runners.get(id)
	if actor == null:
		return
	var from := FieldLayout.base_position(base)
	var to := FieldLayout.base_position(base + 1)
	actor.position = from.move_toward(to, meters)
	actor.face(to)
	if running:
		actor.animate(ActorView.Pose.RUN, get_process_delta_time(), tuning.runner_speed)
	else:
		actor.animate(ActorView.Pose.LEAD, get_process_delta_time())


## Aim preview while batting: an arrow from home plate in the direction the
## stick sends the ball, long and sky-blue for lift, short and brown for a
## chop. spray_deg as in FieldLayout (+ = right field); lift = stick y.
func set_aim_preview(show: bool, spray_deg: float = 0.0, lift: float = 0.0) -> void:
	_aim.visible = show and (absf(spray_deg) > 0.1 or absf(lift) > 0.03)
	if not _aim.visible:
		return
	var dir := FieldLayout.direction_for_spray(spray_deg)
	_aim.position = Vector3(0.0, 0.06, -1.0)
	_aim.look_at(_aim.position + dir, Vector3.UP)
	var length := lerpf(14.0, 55.0, (clampf(lift, -1.0, 1.0) + 1.0) * 0.5)
	_aim_shaft.scale = Vector3(1.0, 1.0, length)
	_aim_shaft.position = Vector3(0.0, 0.0, -length * 0.5)
	_aim_head.position = Vector3(0.0, 0.0, -length - 1.2)
	var color := Color(1.0, 1.0, 1.0, 0.5)
	if lift > 0.3:
		color = Color(0.45, 0.8, 1.0, 0.6)  # in the air
	elif lift < -0.3:
		color = Color(0.85, 0.55, 0.25, 0.6)  # on the ground
	(_aim_shaft.material_override as StandardMaterial3D).albedo_color = color
	(_aim_head.material_override as StandardMaterial3D).albedo_color = color


## The whole response starts on the measured contact frame. A take,
## whiff or bunt should never borrow the previous swing's finish.
func contact_feedback(location: Vector2, tier: int, feel := ContactFeedback.Feel.NORMAL) -> void:
	_contact_tier = tier
	_contact_feel = ContactFeedback.Feel.NORMAL if _bat_bunt or tier == ContactFeedback.Tier.MISS else feel
	if _hot_streak >= StreakFlames.HOT_FROM and tier > ContactFeedback.Tier.MISS:
		_ball_flames.set_level(_hot_streak, 0.0, 1.6)
	var audio_start := Time.get_ticks_usec() if _bench_profile else 0
	_contact_sound.play_tier(tier, _contact_feel)
	if tier == ContactFeedback.Tier.MISS:
		return
	# Wood under the short attack. Vary its tuning less than the crack.
	var wood := lerpf(0.85, 1.05, tier / 4.0) * lerpf(1.0, _contact_sound.pitch_scale, 0.6)
	sfx.play(&"bat", -8.0 + 2.0 * tier, wood)
	if _bench_profile:
		bench_audio_us = Time.get_ticks_usec() - audio_start
	fx.contact(_contact_spot(location), tier, _batting_color, _contact_feel)
	if _camera_mode == CameraMode.FIELD or _bat_bunt:
		return
	if tier >= ContactFeedback.Tier.SOLID:
		_trail_color = Color(1.0, 0.85, 0.3, 0.9) if tier == ContactFeedback.Tier.SWEET else Color(1, 1, 1, 0.75)
	# An off-centre hit nudges the framing in the direction of contact.
	# Use a bounded displacement instead of accumulating random offsets.
	var side := -1.0 if _bats_left else 1.0
	match _contact_feel:
		ContactFeedback.Feel.JAMMED: _recoil = Vector2(-side, -0.25)
		ContactFeedback.Feel.REACH: _recoil = Vector2(side, 0.25)
		ContactFeedback.Feel.UNDER: _recoil = Vector2(0.0, 1.0)
		ContactFeedback.Feel.TOPPED: _recoil = Vector2(0.0, -1.0)
		_: _recoil = Vector2(0.0, 0.35)
	_punch_start = _view_clock
	_punch_strength = [0.0, 0.11, 0.22, 0.5, 1.0][tier] * (0.25 if reduce_shake else 1.0)


## Plays the swing (on contact and on a miss alike): from his stride, the
## barrel reaches the zone CONTACT_AT into it. Timing is judged on the press.
func swing_bat(power: bool = false, aim: Vector2 = Vector2(0.0, SwingPath.DEFAULT_HEIGHT), meets_in: float = -1.0) -> void:
	_contact_tier = ContactFeedback.Tier.MISS
	_contact_feel = ContactFeedback.Feel.NORMAL
	_bat_swing_start = _view_clock
	_swing_from = _bat_now
	_swing_mph = PlayerSwing.swing_speed(_swing_profile, power) if not _swing_profile.is_empty() else PlayerSwing.LEAGUE_BAT_SPEED
	_swing_to_contact = DRIVE_SECONDS * clampf(PlayerSwing.LEAGUE_BAT_SPEED / _swing_mph, 0.94, 1.10)
	_swing_elapsed = 0.0
	_play_time = -1.0
	_swing_met = meets_in >= 0.0
	# If he swings through empty space well before arrival, let the
	# real pitch keep travelling while he finishes.
	_out_in_front = not _swing_met and _pitch_u < 0.75
	_incoming = _ball.position
	if meets_in > _swing_to_contact:
		_bat_swing_start += meets_in - _swing_to_contact
	# Into contact the sweet spot rides his Savant-shaped arc (SwingPath),
	# from wherever the bat is now to the ball.
	var xf := _bat_pivot.global_transform
	var profile := _swing_profile if not _swing_profile.is_empty() else {"tilt": SwingProfile.LEAGUE_TILT, "attack_lift": 10.0, "attack_yaw": 0.0}
	var side := -1.0 if _bats_left else 1.0
	# His swing for this pitch: met deeper and pulled inside, steeper and
	# with more lift down low (SwingPath.for_pitch, from Savant).
	_swing_at = SwingPath.for_pitch(profile, aim, side)
	_swing_path = SwingPath.build(_swing_at, SwingPath.contact_point(profile, aim, side), side,
		xf * Vector3(0, 0, -BatMesh.LENGTH + SwingPath.SWEET_FROM_TIP), -xf.basis.z, _swing_to_contact, _swing_mph)
	_trail_color = Color(1, 1, 1, 0.55)


## Pitcher's windup, 0..1, or -1 when not winding up. The ball sits in his
## glove until the pitch is released.
func show_windup(progress: float) -> void:
	if progress >= 0.0:
		_pitcher_set = false
	if progress >= 0.0 and _windup < 0.0:
		for f: ActorView in _fielders:
			f.relaxed = false
	if progress < 0.0 and _windup >= 0.0:
		# The first show_pitch call is next frame. Bridge the release so
		# the hitter stays loaded across the change of clocks.
		_pitch_u = 0.0
		_follow_start = _view_clock
		# Where his hand let go: the ball's drawn flight starts there.
		var pi := tuning.fielder_ids.find(&"p")
		_release_hand = Vector3.INF
		if pi >= 0:
			# The director can cross release between view ticks. Sample
			# the actual release key before launching the visible ball.
			_fielders[pi].animate(ActorView.Pose.PITCH, 0.0, 0.0, false, BaseballMoves.PITCH_RELEASE)
			_release_hand = _fielders[pi].ball_position()
			_ball.position = _release_hand
			_update_shadow()
		_release_offset = Vector3.INF
	_windup = progress


## Timing aid: a ring on the plate that closes as the pitch arrives
## (u = flight / travel time; hidden outside 0..1.2).
func show_timing_ring(u: float, travel := 0.42) -> void:
	_timing_ring.visible = u >= 0.0 and u <= 1.2
	if not _timing_ring.visible:
		return
	var r := lerpf(0.75, tuning.zone_half_width * 0.6, clampf(u, 0.0, 1.0))
	_timing_ring.scale = Vector3.ONE * r
	# A fixed time cue is consistent across heaters and slow breaking balls.
	var remaining := (1.0 - u) * travel
	var tint := Color(1, 1, 1, 0.84)
	if absf(remaining) <= 0.035:
		tint = Color(0.3, 1.0, 0.4)
	elif remaining > 0.0 and remaining <= tuning.contact_timing_window:
		tint = Color(1.0, 0.74, 0.08)
	(_timing_ring.material_override as StandardMaterial3D).albedo_color = tint


## tell: the pitch family's colour and trail length (batter's read).
func show_pitch(pitch: PitchResult, t: float, tell_color: Color = Color.WHITE, tell_trail: int = 0, family: PitchFamilyDef = null) -> void:
	_pitch_u = t / maxf(pitch.travel_time, 0.01)
	# Read the visible break only after release. Lock the stride before
	# the foot touches down. No windup telegraph on either side.
	if _bat_swing_start < 0.0:
		var u := clampf(_pitch_u, 0.0, 0.78)
		var pos := pitch.position_at(pitch.travel_time * u)
		var straight := pitch.release_point.lerp(Vector3(0, SwingPath.DEFAULT_HEIGHT, 0), u)
		var read := Vector2(pos.x - straight.x, pos.y - straight.y) / maxf(u, 0.25)
		_pitch_read = BattingStyles.read_pitch(read + Vector2(0, SwingPath.DEFAULT_HEIGHT), _bats_left) * smoothstep(0.12, 0.74, u)
	# Keep a short final length of visible travel for the hands to beat.
	# The timing ring and decision clock still use real pitch time.
	var near := smoothstep(0.75, 1.0, _pitch_u)
	var shown := minf(_pitch_u, 1.0) - 0.075 * near + 0.043 * smoothstep(1.0, 1.34, _pitch_u)
	if _bat_swing_start >= 0.0 and _out_in_front:
		shown = minf(1.0, _pitch_u)
	t = pitch.travel_time * shown
	_pitch_spin = PitchSpin.for_family(family) if family != null else []
	_ball.position = pitch.position_at(t)
	# Out of the pitcher's hand: the gap to the pitch's release point closes
	# over the first RELEASE_BLEND s (presentation only; the pitch itself
	# is unchanged).
	if _release_hand != Vector3.INF:
		if _release_offset == Vector3.INF:
			_release_offset = _release_hand - pitch.position_at(0.0)
			if _release_offset.length() > RELEASE_MAX_GAP:
				_release_offset = Vector3.ZERO
		_ball.position += _release_offset * (1.0 - smoothstep(0.0, RELEASE_BLEND, t))
	if _bat_swing_start >= 0.0 and _swing_path != null and not _out_in_front:
		var u := minf(1.0, _swing_t() / _swing_to_contact)
		if _view_clock < _bat_swing_start:
			_incoming = _ball.position
		else:
			var end := _swing_path.contact if _swing_met else Vector3(pitch.location.x, pitch.location.y, 0.0)
			_ball.position = _incoming.lerp(end, u * (1.5 - 0.5 * u))
			# Sample the tell behind the visible ball, even on a late press.
			if pitch.release_point.z < -0.01:
				t = pitch.travel_time * clampf(1.0 - _ball.position.z / pitch.release_point.z, 0.0, 1.0)
	elif _pitch_u >= 1.0 and _bat_bunt:
		_ball.position = pitch.position_at(pitch.travel_time)
	if OS.has_environment("RELEASE_PROBE") and t < 0.2 and _release_hand != Vector3.INF:
		print("RELEASE t=%.3f ball-hand %.2f m, ball-path %.2f m" % [t, _ball.position.distance_to(_release_hand), _ball.position.distance_to(pitch.position_at(t))])
	_update_shadow()
	for i in _trail.size():
		var ghost := _trail[i]
		ghost.visible = i < tell_trail and t > 0.0 and t < pitch.travel_time
		if not ghost.visible:
			continue
		ghost.position = pitch.position_at(maxf(t - (i + 1) * 0.022, 0.0))
		var fade := 1.0 - float(i + 1) / (tell_trail + 1)
		# Same distance-based growth as the ball, so the tell reads from the box.
		ghost.scale = _ball.scale * (0.9 * fade + 0.35)
		(ghost.material_override as StandardMaterial3D).albedo_color = Color(tell_color, 0.35 + 0.6 * fade)
	_pitch_trail.draw(pitch, t, _ball.position, _ball.scale.x, tell_color, tell_trail, family, _camera, _release_lead)


## The batter's hits in a row today: from StreakFlames.HOT_FROM his bat
## burns (and the ball he hits).
func set_hot_streak(streak: int) -> void:
	_hot_streak = streak
	_bat_flames.set_level(streak, BatMesh.LENGTH * 0.22)


## The drawn ball's gap to the pitch's path at flight time `at` (eased out
## of the first RELEASE_BLEND s), so the trail leaves the hand with it.
func _release_lead(at: float) -> Vector3:
	if _release_offset == Vector3.INF:
		return Vector3.ZERO
	return _release_offset * (1.0 - smoothstep(0.0, RELEASE_BLEND, at))


func show_pitch_marker(pitch: PitchResult) -> void:
	# The call closes the late-input window. Until then a take and a
	# last-instant swing need exactly the same planted starting pose.
	if _bat_swing_start < 0.0:
		_ball.position = pitch.position_at(pitch.travel_time)
	_pitch_u = -1.0
	_pitch_marker.position = Vector3(pitch.location.x, pitch.location.y, 0.02)
	_pitch_marker.visible = debug_visible


## cursor_radius 0 hides the cursor.
func set_cursor(at: Vector2, outer_radius: float, inner_radius: float, color: Color) -> void:
	# Pitching: while the user aims, the zone (with the cursor in it) is
	# drawn magnified round its middle, a target box big enough to work
	# with from behind the mound; back to true size once the ball is let go,
	# so the pitch arrives where it really goes.
	var magnify := _camera_mode == CameraMode.PITCH and outer_radius > 0.0
	var k := PITCH_ZONE_MAGNIFY if magnify else 1.0
	var mid := Vector3(0.0, (tuning.zone_top + tuning.zone_bottom) * 0.5, 0.0)
	_zone.scale = Vector3(k, k, 1.0)
	_zone.position = mid * (1.0 - k)
	_reticle.visible = magnify
	_cursor.visible = outer_radius > 0.0
	_cursor_inner.visible = inner_radius > 0.0
	_cursor.position = Vector3(at.x, at.y, 0.03)
	_cursor_inner.position = _cursor.position
	_cursor.scale = Vector3.ONE * outer_radius
	_cursor_inner.scale = Vector3.ONE * inner_radius
	(_cursor.material_override as StandardMaterial3D).albedo_color = color
	(_cursor_inner.material_override as StandardMaterial3D).albedo_color = color.lightened(0.4)


## Draws a ball in play at contact-relative time t from the LivePlay
## (runners, ball, holder, covers). play is null for a home run, which is
## drawn from the outcome. live is the LiveFielding while a human fields.
## Cutoff man by relay target: left side / right side of the field.
const CUTOFF_PREFERENCE := {1: [&"2b", &"2b"], 2: [&"ss", &"2b"], 3: [&"ss", &"ss"], 4: [&"3b", &"1b"]}


func show_play(bip: BallInPlay, t: float, play: LivePlay, outcome: PlayOutcome, live: LiveFielding = null, selected_runner: StringName = &"") -> void:
	_play_time = t
	_clear_incoming_pitch()
	_batter_holding = t < tuning.batter_start_delay and _bat_pivot.visible and not _tossing \
		and _bat_swing_start >= 0.0 and not _bat_bunt and _runners.has(_batter_id)
	if _bat_pivot.visible and not _tossing and not _batter_holding:
		_toss_bat()
	_follow_start = -1.0
	var fielding := bip.fielding
	var secured := play != null and play.ball != LivePlay.Ball.LOOSE
	var wall := play != null and play.projection.is_wall_jump
	_ball.position = play.ball_position() if play != null else bip.trajectory.position_at(t)
	if wall and not secured and t > bip.trajectory.end_time():
		_ball.position = bip.trajectory.flight_position(t)
	if play == null or play.ball == LivePlay.Ball.LOOSE:
		_ball.position += _off_bat(t)
	if _camera_mode == CameraMode.FLIGHT and _flight == bip.trajectory:
		step_flight(t)
	_update_shadow()
	_chasing = false
	var over_wall := live != null and live.wall_missed
	_control_ring.visible = live != null and not live.is_secured() and not over_wall and live.controlled >= 0
	# Keep the same mesh and material across changes of speed and possession.
	var pace := 0
	if _control_ring.visible and live.sprinting(live.controlled):
		pace = 2 if live.bursting(live.controlled) else 1
	if pace != _ring_speed:
		_ring_speed = pace
		var paint := _control_ring.material_override as StandardMaterial3D
		paint.albedo_color = Color(1.0, 0.85, 0.2) if pace == 0 else Color(0.15, 1.0, 0.95)
		_control_ring.scale = Vector3.ONE * (1.35 if pace == 2 else 1.1)
	# Gameplay aid for the human fielder: where a fly ball will come down.
	_landing_hint.visible = live != null and not live.is_secured() and not wall and bip.trajectory.is_airborne_at(t) and live.controlled < 0
	_landing_hint.position = bip.trajectory.landing_point + Vector3.UP * 0.06
	var cutoff := -1
	if play != null and play.cutoff_active:
		cutoff = _cutoff_fielder(play.relay_target, fielding)
	var covers := _cover_assignments(fielding.fielder_index, cutoff)
	var holder := -1
	if secured:
		match play.holder_cover:
			-1:
				holder = fielding.fielder_index
			LivePlay.CUTOFF:
				holder = cutoff
			_:
				holder = covers.get(play.holder_cover, -1)
	var backup := _backup_fielder(fielding)
	var frame := get_process_delta_time()
	var now := maxf(t, play.time) if play != null and play.is_done() else t
	for i in _fielders.size():
		var start := FieldLayout.fielder_spot(i, tuning)
		var actor := _fielders[i]
		_last_actor_pos[actor] = actor.position
		actor.set_crouch(false)
		var since := maxf(t - tuning.fielder_reaction, 0.0)
		var speed := bip.fielders[i].speed if i < bip.fielders.size() else tuning.fielder_speed
		if i == holder:
			# Quick, but no jump: a human's diving catch or a cover taking a
			# throw a step off where the play holds the ball.
			actor.position = actor.position.move_toward(play.holder_pos + _crow_hop(play), HOLDER_CATCH_UP * frame)
			continue
		if live != null and secured and i != fielding.fielder_index and now < live.dive_end(i):
			# A teammate picking up the ball cannot pull a fallen diver to a bag.
			actor.position = live.positions[i]
			continue
		if live != null and not secured:
			actor.position = live.positions[i]
			if i == live.controlled:
				_control_ring.position = live.positions[i] + Vector3.UP * 0.05
			continue
		if i == fielding.fielder_index and not secured:
			actor.position = _chase_position(start, fielding, since, speed)
			continue
		# Everyone else heads for a spot, never faster than a sprint: a
		# body never jumps (the fielder who threw used to snap back to his
		# position, a cover to his bag).
		var spot := actor.position
		if i == cutoff:
			spot = play.covers[LivePlay.CUTOFF]
		elif secured and covers.values().has(i):
			spot = play.covers[covers.find_key(i)]
		elif i == fielding.fielder_index or (live != null and live.chasers.has(i)):
			pass  # made the play (or went for it): stays where he is
		elif covers.values().has(i):
			spot = start.move_toward(FieldLayout.base_position(covers.find_key(i)), _run_distance(since, speed))
		elif i == backup:
			# The nearest other outfielder backs up the play, behind it.
			var behind := Vector3(fielding.secure_point.x, 0.0, fielding.secure_point.z)
			behind += Vector3(behind.x, 0.0, behind.z).normalized() * 9.0
			spot = start.move_toward(behind, _run_distance(since, speed))
		elif live != null:
			spot = live.positions[i]
		else:
			# Not his ball: a few ready steps toward the play, then hold.
			var drift := Vector3(_ball.position.x, 0.0, _ball.position.z)
			spot = start.move_toward(drift, minf(_run_distance(since, speed * 0.5), 2.5))
		actor.position = actor.position.move_toward(spot, speed * COVER_HURRY * frame)
	if play != null:
		for r in play.runners:
			var actor: ActorView = _runners.get(r.id)
			if actor == null:
				continue
			actor.visible = r.state != LivePlay.State.OUT and r.state != LivePlay.State.SCORED
			if r.id == _batter_id and _batter_holding:
				continue  # still swinging, in the box (_update_bat poses him)
			var at := PlayAnimator.base_path(r.s, r.start_base, r.target)
			if r.id == _batter_id:
				at = _batter_merge(t, at)
			actor.position = at
			if r.state == LivePlay.State.RUNNING:
				actor.face(at + PlayAnimator.running_direction(r.s, r.start_base, r.target))
			if r.id == selected_runner:
				_control_ring.visible = true
				_control_ring.position = at + Vector3.UP * 0.05
	elif outcome != null:
		# Home run trot.
		for advance in outcome.advances:
			var actor: ActorView = _runners.get(advance["runner_id"])
			if actor == null or (advance["runner_id"] == _batter_id and _batter_holding):
				continue
			var start: int = advance["from"]
			var end := FieldLayout.SCORED
			var arrival := RunnerResolver.arrival_between(start, end, tuning.batter_start_delay, tuning)
			var u := clampf(inverse_lerp(tuning.batter_start_delay, arrival, t), 0.0, 1.0)
			var meters := lerpf(start * LivePlay.BASE, end * LivePlay.BASE, u)
			actor.position = PlayAnimator.base_path(meters, start, end)
			if advance["runner_id"] == _batter_id:
				actor.position = _batter_merge(t, actor.position)
			actor.face(actor.position + PlayAnimator.running_direction(meters, start, end))
			actor.animate(ActorView.Pose.RUN, get_process_delta_time(), tuning.runner_speed * 0.7)
	_animate_play(play, fielding, holder, covers, cutoff, live, t)
	if wall or _wall_shot:
		_frame_wall(play, t, live)
	# Track the ball after animation has placed it in a hand or glove.
	if play != null and _camera_mode == CameraMode.FIELD and not over_wall:
		if secured:
			# Clear the names around a contested bag before the throw
			# arrives. A long runner name can cover both glove and ball.
			var target: Vector3 = play.flight["to"] if play.ball == LivePlay.Ball.FLIGHT else play.holder_pos
			for fielder in _fielders:
				fielder.set_tag_visible(fielder.position.distance_to(target) > 6.0)
			for runner: ActorView in _runners.values():
				runner.set_tag_visible(runner.position.distance_to(target) > 6.0)
		if live != null:
			_field_effects(play, live)
		track_field_ball(play.time, FieldBallCue.tracks(play), play.legs.size())
		if not wall and live != null and not live.is_secured() and live.controlled >= 0:
			var feet := live.positions[live.controlled]
			_chasing = true
			_chase_feet = feet
			if not live.is_diving(live.controlled) and not live.planting(live.controlled):
				_field_ball_cue.guide(feet, live.route_target(), live.fielders[live.controlled].reach, live.route_time())
	else:
		clear_field_ball()


func _field_effects(play: LivePlay, live: LiveFielding) -> void:
	var i := live.controlled
	if i < 0:
		return
	if live.plant_start > _last_plant:
		_last_plant = live.plant_start
		fx.dust(live.positions[live.plant_index], 0.5)
	if live.dive_start(i) > _last_dive:
		_last_dive = live.dive_start(i)
		fx.dust(live.positions[i], 0.7)
	if live.is_secured() and not _glove_spark:
		_glove_spark = true
		var f := live.result
		if f.is_wall_jump:
			fx.contact(_fielders[f.fielder_index].glove_position(), ContactFeedback.Tier.SOLID, Color("ffcc5a"))
		elif (f.is_leap or f.is_block or f.manual_dive) and not play.is_bobbling():
			fx.field_spark(_fielders[f.fielder_index].glove_position(), Color("61ead7"))
	if play.ball == LivePlay.Ball.FLIGHT and play.legs.size() != _last_power_leg and play.time >= play.flight.release:
		_last_power_leg = play.legs.size()
		if play.flight.get("power", "") == "clean":
			fx.field_spark(play.flight.from + Vector3.UP * 1.5, Color("ffd461"))


func record_field_frame(t: float, play: LivePlay) -> void:
	if play.ball == LivePlay.Ball.LOOSE and (not play.projection.is_wall_jump or t < play.projection.secure_time - 0.65):
		return
	if _replay.actors.is_empty():
		_replay.actors.append_array(_fielders)
		_replay.actors.append_array(_runners.values())
	_replay.record(t, play, _ball.position, FieldBallCue.tracks(play))


## A dead-ball broadcast cut. The player stays on the field at the end
## of the play. Keep the lens on the infield side of the wall.
var _featured: ActorView
var _teammate: ActorView
var _support: Array[ActorView] = []
var _response := ""
var _wild_thrower := -1
var _bumped := false
var _cut_transforms := {}
var _cut_center := Vector3.ZERO
var _cut_hidden: Array[Node3D] = []
var _cut_direction := Vector3.ZERO
var _cut_was_visible := true


func start_response(result: PlayOutcome, fielding: FieldingResult, replayed: bool) -> bool:
	var runner := _replay.safe_runner if replayed else &""
	var move := PlayAnimator.response(result, fielding, runner)
	var index := -1
	match move:
		"SafeCall":
			var actor: ActorView = _runners.get(runner)
			return actor != null and _start_cut(actor, -1, move, false)
		"GloveSlap":
			if result.errors[-1].type == "wild_throw":
				index = _wild_thrower
			elif fielding != null:
				index = fielding.fielder_index
		"BackUp":
			index = fielding.fielder_index
		"LongBall":
			index = tuning.fielder_ids.find(&"p")
	if index < 0 or index >= _fielders.size():
		return false
	return _start_cut(_fielders[index], -1, move, move == "BackUp")


func start_spotlight(player: PlayerDef, index: int, partner := -1, great_catch := false) -> bool:
	var actor: ActorView = _fielders[index] if index >= 0 and index < _fielders.size() else _runners.get(player.id)
	if actor == null:
		return false
	actor.personality = PlayerIdentity.role(player)
	return _start_cut(actor, partner, "", great_catch and index >= 0 and partner < 0)


func _start_cut(actor: ActorView, partner: int, move: String, group: bool) -> bool:
	clear_replay()
	_response = move
	# Scored runners have already stepped out of the live play.
	_cut_was_visible = actor.visible
	actor.show()
	clear_field_ball()
	_featured = actor
	actor.set_twist(0.0)
	actor.set_crouch(false)
	actor.carry_bat(false)
	actor.grip_bat(null)
	var center := Vector3(0, 0, -36)
	_cut_direction = (center - actor.position).normalized()
	_cut_direction.y = 0
	if _cut_direction.length_squared() < 0.1:
		_cut_direction = Vector3.BACK
	_cut_direction = _cut_direction.normalized()
	_cut_center = actor.position
	_cut_transforms[actor] = actor.transform
	if partner >= 0 and partner < _fielders.size() and _fielders[partner] != actor:
		# Broadcast cut to the middle infield after play is dead. The
		# camera and both players share one ground-level point of contact.
		_teammate = _fielders[partner]
		_cut_transforms[_teammate] = _teammate.transform
		_teammate.set_crouch(false)
		_teammate.set_twist(0.0)
		_cut_center = FieldLayout.base_position(2) + Vector3.BACK * 1.15
		_bumped = false
		_cut_direction = Vector3.BACK.rotated(Vector3.UP, 0.51)
		actor.position = _cut_center + Vector3.LEFT * 0.802
		_teammate.position = _cut_center + Vector3.RIGHT * 0.802
		actor.face(_teammate.position)
		_teammate.face(actor.position)
	else:
		actor.face(actor.position + _cut_direction)
	if group:
		# Stage two outfielders on the field side of the wall. They
		# flank the catch without occluding the player in the middle.
		var right := Vector3.UP.cross(_cut_direction)
		for slot in [&"lf", &"rf", &"cf"]:
			var i := tuning.fielder_ids.find(slot)
			if i < 0 or _fielders[i] == actor or not _fielders[i].visible:
				continue
			var mate := _fielders[i]
			_cut_transforms[mate] = mate.transform
			var offset := -1.53 if _support.is_empty() else 1.53
			mate.position = _cut_center + right * offset + _cut_direction * 0.29
			mate.face(_cut_center + _cut_direction * 1.35)
			_support.append(mate)
			if _support.size() == 2:
				break
	for other: ActorView in _fielders + _runners.values():
		other.set_tag_visible(false)
		if not _cut_transforms.has(other) and other.visible and other.position.distance_to(actor.position) < 5.0:
			_cut_hidden.append(other)
			other.hide()
	for node: Node3D in [_umpire, _ball, _ball_shadow, _control_ring, _landing_hint, _throw_target, _bat_pivot]:
		if node != null and node.visible:
			_cut_hidden.append(node)
			node.hide()
	spotlight_frame(0.0)
	return true


func spotlight_frame(u: float) -> void:
	if _response.is_empty():
		_featured.signature(u, _teammate != null)
	else:
		_featured.reaction(_response, u)
	for i in _support.size():
		var delayed := clampf((u - 0.08 - 0.12 * i) / 0.80, 0.0, 1.0)
		_support[i].reaction("BackUp" if i == 0 else "Pump", delayed)
	if _teammate != null:
		_teammate.signature(u, true)
		if not _bumped and u >= 0.43:
			_bumped = true
			fx.field_spark(_cut_center + Vector3.UP * 1.42, Color("ffd466"))
	var ease := smoothstep(0.0, 0.85, u)
	var axis := _cut_direction.rotated(Vector3.UP, lerpf(-0.29, 0.10, ease) if not reduce_shake else -0.13)
	var at := _cut_center + Vector3.UP * (1.12 + FieldLayout.ground_height(_cut_center))
	var distance := 3.95 if reduce_shake else lerpf(4.45, 3.84, ease)
	if not _support.is_empty():
		distance += 0.85
	_camera.position = at + axis * distance - Vector3.UP * 0.25
	_camera.fov = 39.0
	_camera.look_at(at, Vector3.UP)


func end_spotlight() -> void:
	if _featured == null:
		return
	for actor: ActorView in _cut_transforms:
		actor.transform = _cut_transforms[actor]
	_cut_transforms.clear()
	_support.clear()
	_response = ""
	_teammate = null
	_featured.visible = _cut_was_visible
	for node in _cut_hidden:
		if is_instance_valid(node):
			node.show()
	_cut_hidden.clear()
	_featured = null
	_cut_now = true


func begin_close_replay() -> bool:
	if not _replay.begin(_camera):
		return false
	_control_ring.visible = false
	_landing_hint.visible = false
	_throw_target.visible = false
	_ball_flames.visible = false
	clear_field_ball()
	_replay_flash = false
	play_replay_frame(0.0)
	return true


func replay_label() -> String:
	return _replay.label


func play_replay_frame(elapsed: float) -> bool:
	var frame := _replay.sample(elapsed)
	if frame.is_empty():
		return false
	_ball.position = frame["ball"]
	var index := _replay.wall_fielder()
	if index >= 0:
		var jumper := _fielders[index]
		_field.wall_shadow(jumper)
		var age := _replay.wall_offset(frame.t)
		if not _replay_flash and age >= 0.0 and age < 0.12:
			_replay_flash = true
			# Put the additive sparks just in front of the leather.
			var pocket := jumper.glove_position()
			fx.contact(pocket + pocket.direction_to(_camera.position) * 0.18, ContactFeedback.Tier.SOLID, Color("ffd56e"))
	_size_ball()
	_update_shadow()
	track_field_ball(frame["t"], frame["tracking"], frame["leg"])
	return true


func clear_replay() -> void:
	if _replay.active:
		_field.wall_shadow()
		fx.clear_contact()
		_ball_flames.visible = true
		_cut_now = true
	_replay.clear()


## Field coordinates of the ball as drawn, including pickup and release.
func field_ball_position() -> Vector3:
	return _ball.position


## Only loose balls and released throws need the field cue. The play clock
## also lets a replay run the same path at any speed.
func track_field_ball(t: float, airborne_or_loose: bool, leg: int = 0) -> void:
	if not airborne_or_loose:
		clear_field_ball()
		return
	if not _field_ball_cue.visible:
		(_ball_shadow.material_override as StandardMaterial3D).albedo_color = FIELD_SHADOW
	var scale_x := _ball.scale.x * 2.1
	_ball_shadow.scale = Vector3(scale_x, 1.0, scale_x)
	_field_ball_cue.track(t, _ball.global_position, BALL_RADIUS * _ball.scale.x, leg)


func clear_field_ball() -> void:
	if _field_ball_cue == null or not _field_ball_cue.visible:
		return
	_field_ball_cue.clear()
	(_ball_shadow.material_override as StandardMaterial3D).albedo_color = BALL_SHADOW
	_ball_shadow.scale = Vector3(_ball.scale.x, 1.0, _ball.scale.x)


## Meters a fielder has run `since` seconds after his first step: up to
## speed over his first FIRST_STEP seconds, then flat out.
static func _run_distance(since: float, speed: float) -> float:
	if since <= 0.0:
		return 0.0
	if since < FIRST_STEP:
		return 0.5 * speed * since * since / FIRST_STEP
	return speed * (since - 0.5 * FIRST_STEP)


## A long throw's crow hop: the thrower gathers and hops toward his target
## over the moment before he lets it go, and stays there through the
## follow-through (the ball itself leaves from the play's spot).
static func _crow_hop(play: LivePlay) -> Vector3:
	if play.ball != LivePlay.Ball.FLIGHT or play.flight.is_empty():
		return Vector3.ZERO
	var from: Vector3 = play.flight["from"]
	var to: Vector3 = play.flight["to"]
	var along := Vector3(to.x - from.x, 0.0, to.z - from.z)
	if along.length() < CROW_HOP_THROW:
		return Vector3.ZERO
	var since := play.time - float(play.flight["release"])
	var gather := maxf(0.0, float(play.flight.get("windup", CROW_HOP_TIME + PlayAnimator.ARM_TIME)) - PlayAnimator.ARM_TIME)
	if gather <= 0.0:
		return Vector3.ZERO
	return along.normalized() * CROW_HOP * minf(1.0, gather / CROW_HOP_TIME) * smoothstep(-gather - PlayAnimator.ARM_TIME, -PlayAnimator.ARM_TIME, since)


## Where the fielder making an AI play is: running flat out at the spot he
## gloves it (where the play holds him once he has it, so no jump), there
## early on a routine ball and settling under it, never late (the play's
## timing is the model's). A diver runs to a dive's length short and
## lunges the rest as he leaves his feet.
func _chase_position(start: Vector3, fielding: FieldingResult, since: float, speed: float) -> Vector3:
	var spot := Vector3(fielding.secure_point.x, 0.0, fielding.secure_point.z)
	var lunge := tuning.dive_reach if fielding.is_dive else 0.0
	var goal := spot.move_toward(start, lunge)
	var need := start.distance_to(goal)
	var window := maxf(fielding.secure_time - tuning.fielder_reaction - DIVE_LUNGE_TIME, 0.01) if fielding.is_dive \
		else maxf(fielding.secure_time - tuning.fielder_reaction, 0.01)
	var run := maxf(_run_distance(since, speed), need * clampf(since / window, 0.0, 1.0))
	var at := start.move_toward(goal, minf(run, need))
	if fielding.is_dive:
		var t := since + tuning.fielder_reaction
		at = at.move_toward(spot, lunge * smoothstep(fielding.secure_time - DIVE_LUNGE_TIME, fielding.secure_time, t))
	return at


## Follow a loose ball even when the play has no throw or tag cues.
func _track_fielder(actor: ActorView, step: Vector3, delta: float) -> void:
	var moved := step.length() / delta
	if moved > FACE_RUN_SPEED:
		actor.turn_toward(actor.position + step.normalized(), delta, ActorView.TURN_RATE * 1.6)
	else:
		actor.turn_toward(_ball.position, delta)
	actor.animate(PlayAnimator.stride_pose(moved, false), delta, moved)


## Poses every body for this frame and puts a held ball in the glove.
func _animate_play(play: LivePlay, fielding: FieldingResult, holder: int, covers: Dictionary, cutoff: int, live: LiveFielding, t: float) -> void:
	var delta := maxf(get_process_delta_time(), 1.0 / 240.0)
	if play == null:
		# A home run has no live throw decisions, but the defense is still
		# chasing the ball and backing up the play.
		var pitcher := tuning.fielder_ids.find(&"p")
		var reaction := _homer_response(t)
		for i in _fielders.size():
			var actor := _fielders[i]
			if i == pitcher and reaction >= 0.0:
				actor.face(_flight_land)
				actor.reaction("LongBall", reaction)
				continue
			var step: Vector3 = actor.position - _last_actor_pos.get(actor, actor.position)
			_track_fielder(actor, step, delta)
		return
	_animator.update(play, t)
	var now := maxf(t, play.time) if play.is_done() else play.time
	var knee := play.knee_throw_pending() and not play.is_done()
	var thrower := _actor_for_cover(_animator.thrower_cover, fielding, covers, cutoff)
	if thrower >= 0 and play.ball == LivePlay.Ball.FLIGHT and play.flight.get("wild", false):
		_wild_thrower = thrower
	var stretching: int = covers.get(_animator.stretch_cover, -1)
	# Whoever a throw is coming to gives a target with his glove as it
	# arrives.
	var receiver := -1
	if play.ball == LivePlay.Ball.FLIGHT and not play.flight.get("wild", false) \
			and play.time > float(play.flight["arrival"]) - RECEIVE_LEAD:
		receiver = _actor_for_cover(int(play.flight["base"]), fielding, covers, cutoff)
	var tagging := -1
	if _animator.holder_pose == ActorView.Pose.TAG:
		tagging = receiver if play.ball == LivePlay.Ball.FLIGHT else holder
	var jumper := -1
	var jump := -1.0
	if play.projection.is_wall_jump:
		var crossing := play.projection.secure_time
		jumper = live.jump_index if live != null else play.projection.fielder_index
		var start := live.jump_started if live != null else crossing - FieldingResolver.JUMP_LEAD
		jump = PlayAnimator.jump_progress(t, start, crossing, live == null or live.jump_on_time)
	for i in _fielders.size():
		var actor := _fielders[i]
		var step: Vector3 = actor.position - _last_actor_pos.get(actor, actor.position)
		var moved: float = step.length() / delta
		var motion := _field_motion[i]
		var carrying := i == holder and play.ball == LivePlay.Ball.HELD and now > fielding.secure_time + 0.13
		motion.observe(now, step, play.ball == LivePlay.Ball.LOOSE or carrying or (i != holder and i != thrower))
		if live != null and i == live.plant_index and now < live.plant_start + LiveFielding.PLANT_TIME and i != thrower:
			var age := now - live.plant_start
			actor.turn_toward(actor.position + Vector3.BACK, delta, ActorView.TURN_RATE * 2.0)
			if live.leap:
				var progress := BaseballMoves.WALL_CATCH * age / LiveFielding.PLANT_PEAK
				if age > LiveFielding.PLANT_PEAK:
					progress = lerpf(BaseballMoves.WALL_CATCH, 1.0, inverse_lerp(LiveFielding.PLANT_PEAK, LiveFielding.PLANT_TIME, age))
				actor.wall_jump(delta, progress, Vector3.UP * (tuning.catch_max_height + LiveFielding.EXTRA_HEIGHT))
			else:
				actor.animate(ActorView.Pose.SCOOP, delta, 0.0, false, 0.0, PlayAnimator.glove_clock(ActorView.Pose.SCOOP, age - LiveFielding.PLANT_PEAK))
			continue
		if i == jumper and jump >= 0.0:
			var projection := play.projection
			var outward := projection.secure_point.normalized()
			actor.turn_toward(actor.position + outward, delta, ActorView.TURN_RATE * 1.5)
			var reach := outward * WALL_REACH + Vector3.UP * projection.catch_height
			actor.wall_jump(delta, jump, reach)
			# The sim's sample is at the fence plane. Meet a clean catch
			# just in front of the wall trim, without pulling a miss back.
			if play.ball == LivePlay.Ball.LOOSE and (live == null or live.jump_on_time):
				var over := play.trajectory.position_at(projection.secure_time)
				var to_glove := projection.secure_point + reach - over
				_ball.position += to_glove * (1.0 - smoothstep(0.0, WALL_MEET_TIME, projection.secure_time - play.time))
				_update_shadow()
			continue
		var diver := live != null and now < live.dive_end(i)
		var scooped := fielding != null and i == fielding.fielder_index and fielding.is_dive and now >= fielding.secure_time
		if scooped:
			diver = now < fielding.ready_time
		# Facing: a thrower squares to his target, a runner looks where he
		# runs, anyone else watches the ball.
		if i == thrower:
			motion.deliver(actor, play, _animator.thrower_pose, _animator.thrower_progress, now, delta)
			continue
		if i == tagging:
			actor.turn_toward(_animator.tag_target, delta, ActorView.TURN_RATE * 3.0)
		elif i == stretching:
			actor.turn_toward(_animator.stretch_target, delta, ActorView.TURN_RATE * 2.0)
		elif diver and knee and scooped and now > play.knee_start() - 0.14:
			actor.turn_toward(play.covers[play.queued_throw_base()], delta, ActorView.TURN_RATE * 2.0)
		elif diver and live != null:
			actor.face(actor.position + live.dive_direction(i))
		elif moved > FACE_RUN_SPEED:
			actor.turn_toward(actor.position + step.normalized(), delta, ActorView.TURN_RATE * 1.6)
		elif i != holder:
			actor.turn_toward(_ball.position, delta)
		# Open the glove on the last stride only if the actual route
		# is converging on a reachable ball. A wrong read stays a run.
		var catch_pose := -1
		var clip_time := -1.0
		var pocket := fielding.secure_point + Vector3.UP * fielding.catch_height
		var since := now - fielding.secure_time
		var approaching := live != null and not live.is_secured()
		if approaching and not diver and not live.projection.is_wall_jump and (i == live.controlled or live.chasers.has(i)):
			var lead := motion.read_hop(live, i, now, tuning.catch_max_height)
			if is_finite(lead):
				pocket = live.trajectory.position_at(now + lead)
				since = -lead
				catch_pose = ActorView.Pose.CATCH_HIGH if pocket.y > PlayAnimator.HIGH_CATCH else ActorView.Pose.CATCH
				if pocket.y < PlayAnimator.LOW_CATCH and not FieldingResolver.on_fly(live.trajectory, now + lead):
					catch_pose = ActorView.Pose.SCOOP
		if not approaching and i == fielding.fielder_index:
			catch_pose = PlayAnimator.catch_pose(now, fielding)
		if diver or catch_pose == ActorView.Pose.DIVE:
			catch_pose = ActorView.Pose.DIVE
			var manual := live != null and (not scooped or fielding.manual_dive)
			var push := live.dive_start(i) if manual else fielding.secure_time - DIVE_LUNGE_TIME
			var meet := push + tuning.dive_lunge_time if manual and not scooped else fielding.secure_time
			var up := live.dive_end(i) if manual and not scooped else fielding.ready_time
			if knee and scooped:
				up = play.knee_start()
			clip_time = PlayAnimator.dive_clock(now, push, meet, up, knee and scooped)
		if i == tagging:
			actor.animate(ActorView.Pose.TAG, delta, 0.0, false, _animator.holder_progress)
		elif i == stretching:
			actor.animate(ActorView.Pose.STRETCH, delta, 0.0, false, _animator.stretch_progress)
		elif i == receiver and moved <= FACE_RUN_SPEED:
			actor.animate(ActorView.Pose.CATCH, delta, 0.0, false, 0.0, PlayAnimator.glove_clock(ActorView.Pose.CATCH, now - float(play.flight.arrival)))
		elif catch_pose == ActorView.Pose.DIVE:
			actor.animate(catch_pose, delta, 0.0, false, 0.0, clip_time)
		elif catch_pose >= 0 and (approaching or moved < FACE_RUN_SPEED or since <= 0.06) and not play.is_bobbling() and not play.is_pickoff and not play.is_steal:
			motion.receive(actor, catch_pose, pocket, since, now, delta)
		elif i == holder and _animator.holder_pose not in [ActorView.Pose.IDLE, ActorView.Pose.CHASE]:
			actor.animate(_animator.holder_pose, delta, _animator.holder_speed)
		else:
			actor.animate(PlayAnimator.stride_pose(moved, i == holder), delta, moved)
	if holder >= 0 and play.ball == LivePlay.Ball.HELD and not play.is_bobbling():
		_ball.position = _fielders[holder].glove_position()
		_update_shadow()
	elif thrower >= 0 and play.ball == LivePlay.Ball.FLIGHT:
		_ball.position = _field_motion[thrower].thrown_ball(_fielders[thrower], play, _ball.position, _animator.thrower_pose)
		_update_shadow()
	if receiver >= 0 and (receiver == stretching or receiver == tagging) and play.time >= play.flight.release:
		# The throw meets a reaching or swiping glove short of the bag.
		var target := ThrowModel.position_at(play.flight["from"], play.flight["to"], 1.0, tuning)
		var remaining := float(play.flight["arrival"]) - play.time
		_ball.position += (_fielders[receiver].glove_position() - target) * (1.0 - smoothstep(0.0, 0.12, remaining))
		_update_shadow()
	for r in play.runners:
		var actor: ActorView = _runners.get(r.id)
		if actor == null:
			continue
		var cue := _animator.runner_cue(play, r)
		actor.visible = cue["visible"]
		if r.id == _batter_id and _batter_holding:
			continue
		if cue.has("offset"):
			actor.position += cue["offset"]
		if cue.has("direction"):
			actor.face(actor.position + cue["direction"])
		if r.is_batter and cue["pose"] == ActorView.Pose.RUN and actor._pose != ActorView.Pose.RUN and r.s < 1.5:
			fx.dust(actor.position + Vector3.UP * 0.06, 0.42)
		actor.animate(cue["pose"], delta, cue["speed"], cue["juke"], cue["progress"])
	_rundown_zoom = _animator.rundown_active()
	if _rundown_zoom:
		var r := play.runner(_animator.rundown_runner)
		var ball := _ball.position
		_rundown_focus = play.runner_position(r).lerp(Vector3(ball.x, 0.0, ball.z), 0.5)


func _actor_for_cover(cover: int, fielding: FieldingResult, covers: Dictionary, cutoff: int) -> int:
	match cover:
		-2:
			return -1
		-1:
			return fielding.fielder_index
		LivePlay.CUTOFF:
			return cutoff
	return covers.get(cover, -1)


func show_debug_play(bip: BallInPlay) -> void:
	_debug_bip = bip
	if not debug_visible:
		_trajectory_line.mesh = null
		return
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	var stride := 4
	for i in range(0, bip.trajectory.points.size(), stride):
		mesh.surface_add_vertex(bip.trajectory.points[i])
	mesh.surface_add_vertex(bip.trajectory.rest_point())
	mesh.surface_end()
	_trajectory_line.mesh = mesh
	_landing_marker.position = bip.trajectory.landing_point + Vector3.UP * 0.05
	_landing_marker.visible = true
	_intercept_marker.visible = bip.fielding.has_fielder()
	if bip.fielding.has_fielder():
		_intercept_marker.position = bip.fielding.secure_point + Vector3.UP * 0.07


func clear_debug_play() -> void:
	_debug_bip = null
	_trajectory_line.mesh = null
	_landing_marker.visible = false
	_intercept_marker.visible = false


## Follow the controlled player's route all the way to the track. The AI
## uses the long-ball camera for the rise, then joins this shot on descent.
func _frame_wall(play: LivePlay, t: float, live: LiveFielding) -> void:
	var projection := play.projection if play != null else null
	# Have the framing prepared for the first frame after the swing cut.
	var field_view := _camera_mode == CameraMode.FIELD or _field_cut_at >= 0.0
	if projection == null or not projection.is_wall_jump or not field_view or t > projection.ready_time:
		if _wall_shot:
			_wall_shot = false
			_field.wall_shadow()
			_cut_now = _camera_mode == CameraMode.FIELD
			for fielder in _fielders:
				if play == null:
					# The camera cut to the stands on a missed homer can
					# interrupt the landing of a late attempt.
					fielder.reset_pose()
				fielder.set_tag_visible(true)
		return
	var index := projection.fielder_index
	if live != null:
		index = live.jump_index if live.jump_index >= 0 else live.controlled
	var turf := projection.secure_point
	var feet := _fielders[index].position if index >= 0 else turf
	if not _wall_shot:
		for fielder in _fielders:
			fielder.set_tag_visible(false)
	_wall_shot = true
	_field.wall_shadow(_fielders[index] if index >= 0 else null)
	var high := play.trajectory.position_at(minf(t, projection.secure_time))
	_wall_camera = wall_camera(turf, feet, high)


## Stay inside the park, offset toward center for a view along the wall.
## Leave room above the ball and below both feet for the timing cue.
static func wall_camera(turf: Vector3, feet: Vector3, high: Vector3) -> Transform3D:
	var outward := turf.normalized()
	var side := outward.cross(Vector3.UP) * (-1.0 if outward.x >= 0.0 else 1.0)
	var chase := smoothstep(5.5, 20.0, turf.distance_to(high))
	var back := (-outward + side * lerpf(0.9, 0.5, chase) + Vector3.UP * lerpf(-0.08, 0.48, chase)).normalized()
	var basis := Basis.looking_at(-back, Vector3.UP)
	var focus := turf.lerp(feet, 0.5).lerp(high, 0.43)
	focus.y = maxf(focus.y, 1.55)
	var distance := 7.6
	var half_tan := tan(deg_to_rad(WALL_FOV * 0.5))
	for point: Vector3 in [feet, turf, high]:
		var at := basis.inverse() * (point - focus)
		var extent := maxf(absf(at.y) / (0.70 if at.y > 0.0 else 0.58), absf(at.x) / 1.05)
		distance = maxf(distance, at.z + extent / half_tan)
	return Transform3D(basis, focus + back * distance)


func _process(delta: float) -> void:
	if _camera == null or _replay.active or _featured != null:
		return
	_view_clock += delta
	if _bat_swing_start >= 0.0:
		# Land exactly on the contact key before the director sends the
		# ball away. Keep bat and ball on the same clock during hit stop.
		if _play_time >= 0.0:
			_swing_elapsed = _swing_to_contact + _play_time
		else:
			var step := clampf(_view_clock - _bat_swing_start, 0.0, delta)
			_swing_elapsed = advance_swing(_swing_elapsed, step, _swing_to_contact)
	_size_ball()
	if _ball_flames.lit():
		_ball_flames.position = _ball.position
	_camera.fov = lerpf(_camera.fov, CAMERA_FOV[_camera_mode], 1.0 - exp(-delta * 6.0))
	var punch_age := _view_clock - _punch_start
	var kick := 0.0
	if punch_age < 0.25:
		kick = _punch_strength * (1.0 - smoothstep(0.0, 0.25, punch_age))
		_camera.fov = CAMERA_FOV[_camera_mode] - 5.0 * kick
	_update_bat()
	_update_windup(delta)
	_update_umpire(delta)
	_spin_ball()
	if _field_cut_at >= 0.0 and _view_clock >= _field_cut_at:
		set_camera_mode(CameraMode.FIELD)
		_cut_now = true
	if _camera_mode == CameraMode.FLIGHT and _flight != null:
		_flight_camera(delta, kick)
		return
	if _camera_mode == CameraMode.FIELD and _wall_shot:
		_cut_now = false
		_camera.transform = _wall_camera
		_camera.fov = WALL_FOV
		return
	var spot: Array = CAMERA_SPOTS[_camera_mode]
	var weight := 1.0 - exp(-delta * 6.0)
	var goal: Vector3 = spot[0]
	var target: Vector3 = spot[1]
	if _camera_mode == CameraMode.BAT and _bats_left:
		goal.x = -goal.x  # look over the lefty's shoulder, not through him
		target.x = -target.x
	if _camera_mode == CameraMode.FIELD:
		if _cut_now:
			_focus_eased = _field_focus
			_focus_speed = Vector3.ZERO
		# A rundown pulls the camera in tight on the runner and the ball.
		_ease_focus(_rundown_focus if _rundown_zoom else _field_focus, delta)
		var focus := _focus_eased
		var flat := Vector3(focus.x, 0.0, focus.z)
		if _chasing:
			# Pull back immediately for a hard liner. Ease back in for the
			# catch. The focus spring already smooths position and direction.
			var axis := goal.normalized()
			var needed := maxf(21.0, _fit_distance(_ball.position - focus, axis))
			needed = maxf(needed, _fit_distance(_chase_feet - focus, axis))
			_chase_distance = needed if _cut_now else maxf(needed, lerpf(_chase_distance, needed, weight))
			target = focus
			goal = focus + axis * _chase_distance
			weight = 1.0
		else:
			goal *= 0.45 if _rundown_zoom else lerpf(0.9, 1.15, clampf(flat.length() / 100.0, 0.0, 1.0))
			goal += flat
			target += flat + Vector3.UP * clampf(focus.y, 0.0, 30.0) * 0.6
	if _cut_now:
		_cut_now = false
		weight = 1.0
		_camera.fov = CAMERA_FOV[_camera_mode]
	if kick > 0.0 and _camera_mode == CameraMode.BAT and not reduce_shake:
		goal += Vector3(_recoil.x, _recoil.y, 0.0) * (0.17 * kick)
	_camera.position = _camera.position.lerp(goal, weight)
	var forward := -_camera.global_transform.basis.z
	var wanted := (target - _camera.position).normalized()
	var look := forward.slerp(wanted, weight)
	_camera.look_at(_camera.position + look, Vector3.UP)


## Perspective fit for the field camera, allowing room for the scorebug
## and prompts within its 55 degree vertical field of view.
static func _fit_distance(offset: Vector3, axis: Vector3) -> float:
	var up := axis.cross(Vector3.RIGHT)
	return offset.dot(axis) + maxf(absf(offset.dot(up)) / 0.345, absf(offset.x) / 0.69)


## Moves the eased focus toward `goal` (a smooth-damp spring: no
## overshoot, settles in about FOCUS_EASE seconds).
func _ease_focus(goal: Vector3, delta: float) -> void:
	var omega := 2.0 / (0.14 if _chasing else FOCUS_EASE)
	var x := omega * delta
	var decay := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var change := _focus_eased - goal
	var temp := (_focus_speed + change * omega) * delta
	_focus_speed = (_focus_speed - temp * omega) * decay
	_focus_eased = goal + (change + temp) * decay


## Borrow part of the existing trot shot after the ball has landed.
func _homer_response(t: float) -> float:
	if not _flight_hr or _flight == null:
		return -1.0
	var u := (t - _flight_land_t - 2.2) / 1.26
	return u if u >= 0.0 and u < 1.0 else -1.0


## The long-ball shots. 0 rise: from behind and above the plate as it leaves
## the bat. 1 chase: trailing it out over the field, leading it a little.
## For a homer, 2 the wall: a cut to the warning track to watch it sail
## over the wall into the crowd, held while they celebrate; 3 the trot: up
## high behind first base looking over the diamond.
func _flight_camera(delta: float, kick: float) -> void:
	var t := _flight_t
	var ball := flight_ball(t)
	var aim := _flight_land if (_flight_hr or _flight_foul) else _flight.landing_point
	var dir := Vector3(aim.x, 0.0, aim.z).normalized()
	if dir.length() < 0.5:
		dir = Vector3(0, 0, -1)
	var side := dir.cross(Vector3.UP).normalized()
	var shot := 0
	var wall_cut := (_flight.fence_time if _flight.fence_time != INF else _flight.end_time()) - 0.9
	if t > 0.45:
		shot = 1
	if _flight_hr and t > wall_cut:
		shot = 2
	if _flight_hr and t > _flight_land_t + 2.2:
		shot = 3
	var pitcher := tuning.fielder_ids.find(&"p")
	var reaction := _homer_response(t)
	if reaction >= 0.0 and pitcher >= 0:
		shot = 5
	var goal: Vector3
	var look: Vector3
	var fov := 50.0
	match shot:
		0:
			goal = Vector3(0, 0, 0) - dir * 9.0 + Vector3.UP * 5.0 + side * 1.5
			look = ball
			fov = 46.0
		1:
			var flat := Vector3(ball.x, 0.0, ball.z)
			goal = flat - dir * 26.0 + side * 6.0 + Vector3.UP * (ball.y * 0.55 + 7.0)
			look = ball + dir * 10.0
			fov = 52.0
		2:
			# From short of the wall and off to one side, looking up past it
			# to where the ball comes down, the big screen in the frame.
			var wall := dir * FieldLayout.fence_distance(FieldLayout.spray_angle_of(dir), tuning)
			var falling := (ball if t < _flight_land_t else _flight_land).lerp(_flight_land, 0.5)
			goal = wall - dir * 58.0 + side * 10.0 + Vector3.UP * 4.0
			look = falling.lerp(_board_spot(), 0.45) + Vector3.UP * 2.0
			fov = 56.0
		3:
			goal = Vector3(26.0, 20.0, 16.0)
			look = Vector3(-4.0, 0.0, -16.0)
			fov = 50.0
		5:
			var actor := _fielders[pitcher]
			look = actor.position + Vector3.UP * (1.23 + FieldLayout.ground_height(actor.position))
			var push := 0.0 if reduce_shake else smoothstep(0.0, 1.0, reaction)
			goal = look + dir * (3.95 - 0.31 * push) + side * 1.38 - Vector3.UP * 0.17
			fov = 36.0
	if _flight_foul and t > 0.35:
		# A foul: from beside the plate, high, panning after it into the
		# seats (or back over the screen).
		shot = 4
		goal = Vector3(0, 0, 0) - dir * 6.0 + side * 9.0 + Vector3.UP * 7.0
		look = ball.lerp(_flight_land, 0.35)
		fov = 58.0
	var weight := 1.0 - exp(-delta * (2.5 if shot == 1 or shot == 4 else (7.0 if shot == 0 else 5.0)))
	if shot != _flight_shot:
		if shot == 5 or _flight_shot == 5:
			for actor: ActorView in _fielders + _runners.values():
				actor.set_tag_visible(shot != 5)
		# The rise and the chase grow out of the batting camera as one quick
		# move (a cut there, right off the bat, read as the game skipping);
		# the wall, the trot and a foul's pan are cuts, each starting framed.
		if shot >= 2:
			weight = 1.0
			_camera.fov = fov
		_flight_shot = shot
	_camera.fov = lerpf(_camera.fov, fov - 5.0 * kick, 1.0 - exp(-delta * 4.0))
	_camera.position = _camera.position.lerp(goal, weight)
	var forward := -_camera.global_transform.basis.z
	var wanted := (look - _camera.position).normalized()
	_camera.look_at(_camera.position + (wanted if weight >= 1.0 else forward.slerp(wanted, 1.0 - exp(-delta * 8.0))), Vector3.UP)


## Tumbles the ball about the axis across its travel, so its seams spin in
## flight and roll on the ground.
func _spin_ball() -> void:
	var moved := _ball.position - _last_ball_position
	_last_ball_position = _ball.position
	var distance := moved.length()
	if distance < 0.001 or distance > 5.0:
		return
	if not _pitch_spin.is_empty():
		# A pitch keeps the spin its family puts on it.
		_ball.rotate(_pitch_spin[0], _pitch_spin[1] * get_process_delta_time())
		return
	var axis := moved.cross(Vector3.UP)
	if axis.length() < 0.0001:
		axis = Vector3.RIGHT
	_ball.rotate(axis.normalized(), -distance * BALL_SPIN)


## The batter lets go of the bat (he runs, or the bat is put away).
func _drop_bat() -> void:
	var batter: ActorView = _runners.get(_batter_id)
	if batter != null:
		batter.grip_bat(null)


func _update_bat() -> void:
	if _tossing:
		_update_toss(get_process_delta_time())
		return
	if not _bat_pivot.visible:
		return
	var batter: ActorView = _runners.get(_batter_id)
	var delta := get_process_delta_time()
	var bat_mesh := _bat_pivot.get_node("BatMesh") as Node3D
	if (reacting() or walking_up()) and batter != null:
		# Walking up, or stepped out after a called strike: the bat in his
		# top hand, both hands off the handle (a two-hand grip at the
		# stance's angle would drive the bat through him as he walks).
		if walking_up():
			batter.animate(ActorView.Pose.WALK_UP, delta)
		else:
			batter.animate(ActorView.Pose.TAKE_STRIKE, delta, 0.0, false, _view_clock - _react_start)
		batter.grip_bat(null)
		batter.carry_bat(true)
		bat_mesh.visible = false
		_bat_flames.visible = false
		return
	bat_mesh.visible = true
	_bat_flames.visible = true
	if batter != null:
		batter.carry_bat(false)
	var style: StringName = batter.style if batter != null else &"classic"
	var side := -1.0 if _bats_left else 1.0
	# Gather through release, stride with the pitch, settle just before
	# the decision. On a take blend back to idle without rewinding the kick.
	var target := 0.0
	if _windup >= 0.0:
		target = BattingStyles.LOAD_AT * smoothstep(0.21, 1.0, _windup)
	elif _pitch_u >= 0.0:
		var flight := clampf(_pitch_u / 0.93, 0.0, 1.0)
		target = lerpf(BattingStyles.LOAD_AT, 1.0, lerpf(flight, smoothstep(0.0, 1.0, flight), 0.35))
	_approach = move_toward(_approach, target, delta * 6.0) if target > 0.0 else 0.0
	if batter != null:
		batter.track_pitch(_pitch_read, _swing_path.contact if _bat_swing_start >= 0.0 and _swing_path != null else Vector3.INF)
	var bat := BattingStyles.approach_bat(style, _approach, _view_clock)
	var gap := SWING_GRIP
	var one_hand := false
	# The elbows hold the stance and load's shape until the swing is under
	# way, then slot (BatGrip.set_up / cocked).
	var set_up := 1.0
	var cocked := smoothstep(0.0, BattingStyles.LOAD_AT, _approach)
	if _bat_bunt:
		bat = Vector2(0.0, 6.0)  # flat across the front of the plate
		gap = BUNT_GRIP
		set_up = 0.0
		if batter != null:
			batter.animate(ActorView.Pose.BUNT, delta)
	elif _bat_swing_start >= 0.0 and _view_clock >= _bat_swing_start:
		var p := _swing_progress()
		set_up = 1.0 - smoothstep(0.0, BattingStyles.CONTACT_AT * 0.6, p)
		cocked = 1.0
		bat = BattingStyles.swing_bat(style, p, _swing_from, _swing_profile)
		one_hand = bool(BattingStyles.BAT[style]["one_hand"]) and p > BattingStyles.ONE_HAND_RELEASE
		if batter != null:
			batter.animate(ActorView.Pose.SWING, delta, 0.0, false, p)
			if _contact_tier != ContactFeedback.Tier.MISS:
				batter.follow_contact(_contact_feel, _contact_tier, _swing_t() - _swing_to_contact)
	elif batter != null:
		if walking_up():
			batter.animate(ActorView.Pose.WALK_UP, delta)
		elif _approach > 0.001:
			batter.animate(ActorView.Pose.APPROACH, delta, 0.0, false, _approach)
		else:
			batter.animate(ActorView.Pose.BAT_STANCE, delta)
	_bat_now = bat
	# Yaw 90 = barrel back toward the catcher, 0 = across the plate, -90 =
	# toward the pitcher. Lift in degrees above level.
	var y := deg_to_rad(bat.x)
	var e := deg_to_rad(bat.y)
	var dir := Vector3(cos(e) * cos(y) * side, sin(e), cos(e) * sin(y))
	var choke := float(BattingStyles.BAT[style]["choke"])
	var anchor := Vector3.ZERO
	var weight := 0.0
	if _swing_path != null and _bat_swing_start >= 0.0 and not _bat_bunt:
		var t := _swing_t()
		var after := t - _swing_path.to_contact
		if after < PATH_RELEASE:
			if BaseballMoves.has_mocap():
				# Meet the moving ball with the hands and bat together.
				var fit := _swing_path.through_zone(t, side, choke)
				weight = smoothstep(0.24, 0.94, t / _swing_to_contact) * (1.0 - smoothstep(0.0, PATH_RELEASE, after))
				anchor = fit.origin
				dir = -fit.basis.z
			else:
				var on := _swing_path.at(t)
				weight = smoothstep(0.0, _swing_path.to_contact * PATH_TAKEOVER, t) * (1.0 - smoothstep(0.0, PATH_RELEASE, after))
				var axis: Vector3 = on["axis"]
				dir = axis.slerp(dir, 1.0 - weight).normalized() if axis.dot(dir) > -0.99 else axis
				anchor = SwingPath.grip_for(on["sweet"], axis, choke)
	if batter != null:
		batter.grip_bat(_bat_pivot, dir, gap, one_hand, choke, anchor, 0.0 if OS.has_environment("STEER_OFF") else weight, set_up, cocked)
	else:
		_bat_pivot.position = _batter_spot() + Vector3(0.3 * side, 1.0, 0.05)
		_bat_pivot.look_at(_bat_pivot.global_position + dir, Vector3.UP)
	_update_trail()


## Seconds into the swing (0 while an early swing waits to start).
func _swing_t() -> float:
	return _swing_elapsed


static func advance_swing(elapsed: float, delta: float, contact: float) -> float:
	var next := elapsed + minf(delta, MAX_SWING_STEP)
	return minf(next, contact) if elapsed < contact else next


## Swing clock (0..1): contact always lands CONTACT_AT in, _swing_to_contact
## after the press; after it a faster bat whips through the follow-through sooner.
func _swing_progress() -> float:
	var t := _swing_t()
	var at := _swing_to_contact
	if t <= at:
		return t / at * BattingStyles.CONTACT_AT
	# Let the barrel lead through extension. Running the captured
	# finish flat out here adds a second burst just past the ball.
	var finish := 1.0 - BattingStyles.CONTACT_AT
	var elapsed := (t - at) * (_swing_mph / PlayerSwing.LEAGUE_BAT_SPEED)
	var u := clampf(elapsed / (SWING_TIME * finish), 0.0, 1.0)
	return BattingStyles.CONTACT_AT + finish * u * (0.5 + 0.5 * u)


## The last swing in Statcast terms: {bat_speed mph, attack_angle deg}.
func swing_readout() -> Dictionary:
	if _swing_profile.is_empty():
		return {}
	return {"bat_speed": _swing_mph, "attack_angle": float(_swing_at.get("attack_lift", _swing_profile["attack_lift"]))}


## The barrel's swoosh: a ribbon through the last few spots of the bat,
## from just above the hands to the end of the barrel, fading behind.
func _update_trail() -> void:
	var swinging := _bat_swing_start >= 0.0 and _view_clock >= _bat_swing_start and _swing_t() < _swing_to_contact + SWING_TIME * 0.55
	var tip := _bat_pivot.global_transform * Vector3(0, 0, -BatMesh.LENGTH + 0.06)
	var mid := _bat_pivot.global_transform * Vector3(0, 0, -0.45)
	if swinging:
		_trail_points.push_front([mid, tip, _view_clock])
	while not _trail_points.is_empty() and (_trail_points.size() > TRAIL_LENGTH or _view_clock - _trail_points.back()[2] > TRAIL_SECONDS):
		_trail_points.pop_back()
	_trail_mesh.clear_surfaces()
	if _trail_points.size() < 2:
		return
	# A translucent brush stroke with a bright outer edge. Taper the last
	# sample to a point even on a short swing or a slow browser frame.
	_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in _trail_points.size():
		var sample: Array = _trail_points[i]
		var fade := 1.0 - maxf(float(i) / (_trail_points.size() - 1), (_view_clock - sample[2]) / TRAIL_SECONDS)
		var edge: Vector3 = sample[1]
		var inner := edge.lerp(sample[0], fade * 0.85)
		_trail_mesh.surface_set_color(Color(_trail_color, 0.0))
		_trail_mesh.surface_add_vertex(inner)
		_trail_mesh.surface_set_color(Color(_trail_color, _trail_color.a * fade * 0.62))
		_trail_mesh.surface_add_vertex(edge)
	_trail_mesh.surface_end()


## The batter leaving the box: from where he swung onto the base path
## (which starts at the plate) over BATTER_MERGE once he runs.
func _batter_merge(t: float, on_path: Vector3) -> Vector3:
	var u := smoothstep(0.0, BATTER_MERGE, t - tuning.batter_start_delay)
	return on_path + (_batter_spot() - FieldLayout.base_position(FieldLayout.HOME)) * (1.0 - u)


## The bat leaves his hands when the ball is put in play: tossed aside on
## most hits, flipped high on one he barreled.
func _toss_bat() -> void:
	var batter: ActorView = _runners.get(_batter_id)
	_drop_bat()
	_tossing = true
	var side := -1.0 if _bats_left else 1.0
	var big := _contact_tier >= ContactFeedback.Tier.SWEET
	# Toward the first-base side for a righty, high and spinning for a flip.
	_toss_velocity = Vector3(side * (1.2 if big else 2.4), 5.5 if big else 1.6, 0.9 if big else 0.4)
	_toss_spin = Vector3(side * (14.0 if big else 4.0), 2.0, 3.0 if big else 1.0)
	if batter == null:
		_tossing = false
		_bat_pivot.visible = false


func _update_toss(delta: float) -> void:
	_toss_velocity.y -= 9.8 * delta
	var p := _bat_pivot.global_position + _toss_velocity * delta
	if p.y < 0.06:
		p.y = 0.06
		# A dead bounce, then it lies still on the dirt.
		_toss_velocity = Vector3(_toss_velocity.x * 0.4, absf(_toss_velocity.y) * 0.25, _toss_velocity.z * 0.4)
		_toss_spin *= 0.4
		if _toss_velocity.length() < 0.4:
			_toss_velocity = Vector3.ZERO
			_toss_spin = Vector3.ZERO
			var flat := _bat_pivot.global_transform.basis.z
			flat.y = 0.0
			if flat.length() > 0.01:
				_bat_pivot.look_at(p - flat, Vector3.UP)
	_bat_pivot.global_position = p
	if _toss_spin.length() > 0.0:
		_bat_pivot.rotate(_toss_spin.normalized(), _toss_spin.length() * delta)
	_update_trail()


func _update_windup(delta: float) -> void:
	var pitcher := tuning.fielder_ids.find(&"p")
	if pitcher < 0:
		return
	var actor := _fielders[pitcher]
	# Before the ball is live, the fielding animator isn't ticking yet.
	# Let the infield and outfield scan, then settle as the pitcher loads.
	if _pitcher_set or _windup >= 0.0:
		for i in _fielders.size():
			if i != pitcher and tuning.fielder_ids[i] != &"c":
				_fielders[i].watch_plate(delta, _windup)
	if _windup < 0.0:
		# After the release: the arm sweeps through and he lands ready.
		if _follow_start < 0.0:
			if _pitcher_set:
				# In his set, the ball in his glove, waiting to start.
				actor.face(Vector3.ZERO)
				actor.animate(ActorView.Pose.PITCH, delta, 0.0, false, 0.0)
				_ball.position = actor.hand_position()
				_update_shadow()
			return
		var u := (_view_clock - _follow_start) / FOLLOW_TIME
		if u >= 1.0:
			_follow_start = -1.0
			return
		actor.animate(ActorView.Pose.PITCH, delta, 0.0, false, lerpf(BaseballMoves.PITCH_RELEASE, BaseballMoves.PITCH_LENGTH, u))
		return
	actor.face(Vector3.ZERO)
	actor.animate(ActorView.Pose.PITCH, delta, 0.0, false, _windup)
	# The ball sits in the glove until his hands break.
	_ball.position = actor.hand_position().lerp(actor.ball_position(), smoothstep(0.42, HANDS_BREAK, _windup))
	_update_shadow()


func _build_aim_and_trails() -> void:
	_aim = Node3D.new()
	_aim.name = "AimPreview"
	add_child(_aim)
	_aim_shaft = MeshInstance3D.new()
	var shaft := BoxMesh.new()
	shaft.size = Vector3(0.095, 0.02, 1.0)
	_aim_shaft.mesh = shaft
	_aim_shaft.material_override = _unshaded(Color(1, 1, 1, 0.5))
	_aim.add_child(_aim_shaft)
	_aim_head = MeshInstance3D.new()
	var head := CylinderMesh.new()
	head.top_radius = 0.0
	head.bottom_radius = 1.0
	head.height = 2.4
	_aim_head.mesh = head
	_aim_head.rotation_degrees.x = -90.0  # point along -Z
	_aim_head.scale = Vector3(1.0, 1.0, 0.05)  # flat on the ground
	_aim_head.material_override = _unshaded(Color(1, 1, 1, 0.5))
	_aim.add_child(_aim_head)
	_aim.visible = false
	for i in 8:
		var ghost := _sphere(BALL_RADIUS, Color(1, 1, 1, 0.5), false)
		ghost.visible = false
		_trail.append(ghost)
	_pitch_trail = PitchTrail.new()
	_pitch_trail.name = "PitchTrail"
	add_child(_pitch_trail)
	_contact_sound = ContactSound.new()
	_contact_sound.name = "ContactSound"
	add_child(_contact_sound)
	sfx = Sfx.new()
	sfx.name = "Sfx"
	add_child(sfx)


func _build_bat() -> void:
	_bat_pivot = Node3D.new()
	_bat_pivot.name = "Bat"
	add_child(_bat_pivot)
	var bat := MeshInstance3D.new()
	bat.name = "BatMesh"
	bat.mesh = BatMesh.build()  # along -Z, the pivot's facing
	# The hands grip a little above the knob.
	bat.position = Vector3(0.0, 0.0, 0.06)
	bat.material_override = BatMesh.material()
	_bat_pivot.add_child(bat)
	_bat_flames = StreakFlames.new()
	_bat_flames.name = "BatFlames"
	# Over the barrel (its outer 45%).
	_bat_flames.position = Vector3(0.0, 0.0, -BatMesh.LENGTH * 0.72)
	_bat_pivot.add_child(_bat_flames)
	_ball_flames = StreakFlames.new()
	_ball_flames.name = "BallFlames"
	add_child(_ball_flames)
	var trail := MeshInstance3D.new()
	trail.name = "BatTrail"
	_trail_mesh = ImmediateMesh.new()
	trail.mesh = _trail_mesh
	var trail_mat := StandardMaterial3D.new()
	trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	trail_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	trail_mat.vertex_color_use_as_albedo = true
	trail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	trail.material_override = trail_mat
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trail)
	_timing_ring = _ring(Color(1, 1, 1, 0.8))
	_timing_ring.position = Vector3(0.0, (tuning.zone_top + tuning.zone_bottom) * 0.5, 0.04)
	_timing_ring.visible = false
	_zone.add_child(_timing_ring)


func _snap_camera() -> void:
	var spot: Array = CAMERA_SPOTS[_camera_mode]
	_camera.position = spot[0]
	_camera.look_at(spot[1], Vector3.UP)


## The outfielder who backs up a ball hit to the outfield: the nearest
## other outfielder to where it's fielded (-1 for a ball in the infield).
func _backup_fielder(fielding: FieldingResult) -> int:
	var at := Vector3(fielding.secure_point.x, 0.0, fielding.secure_point.z)
	if at.length() < 45.0:
		return -1
	var best := -1
	var best_d := INF
	for id: StringName in [&"lf", &"cf", &"rf"]:
		var i := tuning.fielder_ids.find(id)
		if i < 0 or i == fielding.fielder_index:
			continue
		var d := FieldLayout.fielder_spot(i, tuning).distance_to(at)
		if d < best_d:
			best = i
			best_d = d
	return best


func _cutoff_fielder(target: int, fielding: FieldingResult) -> int:
	var side := 0 if fielding.secure_point.x < 0.0 else 1
	var options: Array = CUTOFF_PREFERENCE.get(target, [&"ss", &"2b"])
	for id: StringName in [options[side], options[1 - side], &"p"]:
		var i := tuning.fielder_ids.find(id)
		if i >= 0 and i != fielding.fielder_index:
			return i
	return -1


## Which fielder covers each base this play: {base: fielder_index}.
func _cover_assignments(fielder_index: int, cutoff: int = -1) -> Dictionary:
	return FieldLayout.cover_assignments(tuning, fielder_index, cutoff)


## Highlights the base a directional throw would go to (0 hides it).
func set_throw_target(base: int) -> void:
	_throw_target.visible = base > 0
	if base > 0:
		_throw_target.position = FieldLayout.base_position(base) + Vector3.UP * 0.06
		_throw_target.scale = Vector3.ONE * (1.6 + 0.15 * sin(_view_clock * 10.0))


func set_roster(roster: MatchRoster) -> void:
	if _roster != roster:
		for old in _runners.values():
			old.queue_free()
		_runners.clear()
	_roster = roster


## Rebuilds the field and the park around it for a venue. p_tuning carries
## the park's walls (its field shape); the view draws from it from now on.
func set_park(p_tuning: BaseballTuning, park: StadiumDef) -> void:
	tuning = p_tuning
	_field.build(tuning, park)
	if _stadium != null:
		_stadium.queue_free()
		_stadium = null
	if park != null and _roster != null:
		_stadium = Stadium.new()
		_stadium.name = "Stadium"
		add_child(_stadium)
		_stadium.build(tuning, park, _roster.teams[MatchState.HOME], _roster.teams[MatchState.AWAY])
	if WebProfile.enabled() and park != null and _prewarmed_park != park.id:
		_prewarmed_park = park.id
		_web_prewarm.call_deferred()


## Browser only: compile every material behind the matchup card (see
## web_prewarm.gd), including effects that only appear once they play.
func _web_prewarm() -> void:
	if _camera == null or not _camera.is_inside_tree():
		return
	_build_flight_fx()
	var extra: Array[Material] = [MatchFx.WebBurst._keep, BatMesh.material()]
	WebPrewarm.start(self, _camera, extra)


## The crowd reacts to a moment (0..1): the roar and the fans jumping.
## Takes the park's video board over for a celebration.
func board_moment(kind: StringName, data: Dictionary = {}) -> void:
	if _stadium != null:
		_stadium.board_moment(kind, data)


func cheer(level: float) -> void:
	sfx.cheer(level)
	if _stadium != null:
		_stadium.cheer(level)


func update_scoreboard(state: MatchState) -> void:
	if _stadium != null:
		_stadium.update_scoreboard(state, _roster)


func _batter_spot() -> Vector3:
	var spot := BATTER_SPOT
	var batter: ActorView = _runners.get(_batter_id)
	if batter != null:
		spot.x -= BattingStyles.off_plate(batter.style)  # (a righty stands at -x)
	return Vector3(-spot.x, spot.y, spot.z) if _bats_left else spot


func _runner_actor(id: StringName, color: Color, trim: Color = Color(0, 0, 0, 0)) -> ActorView:
	if _runners.has(id):
		var same: ActorView = _runners[id]
		same.visible = true
		same.grip_bat(null)
		same.carry_bat(false)
		same.reset_pose()
		return same
	var actor := ActorView.new()
	add_child(actor)
	actor.fx = fx
	var p := _roster.player(id) if _roster != null else null
	actor.setup(color, String(id).get_slice("_", 1))
	actor.set_glove_visible(false)
	if p != null:
		actor.set_look(color, p.display_name.to_upper(), trim, _batting_home, _batting_club)
	else:
		actor.set_look(color, String(id).get_slice("_", 1), trim, _batting_home, _batting_club)
	actor.personality = PlayerIdentity.role(p)
	actor.set_player(String(id), p.number if p != null else -1, p.body if p != null else &"")
	_runners[id] = actor
	return actor


func _update_shadow() -> void:
	# Over the mound the ball stays on its surface (play bounces and rolls
	# off it too; this keeps the drawn ball's radius above it).
	var floor_y := FieldLayout.ground_height(_ball.position)
	if floor_y > 0.0:
		_ball.position.y = maxf(_ball.position.y, floor_y + BALL_RADIUS * _ball.scale.x)
	_ball_shadow.position = Vector3(_ball.position.x, floor_y + 0.03, _ball.position.z)
	_ball_shadow.scale = Vector3(_ball.scale.x, 1.0, _ball.scale.x)


## Readability: the ball grows with its distance from the camera, measured
## as size on screen (so a long lens zooms nothing extra). Every frame, so
## it never keeps a size from an earlier shot.
func _size_ball() -> void:
	var wanted := deg_to_rad(BALL_MIN_DEGREES) * (_camera.fov / 55.0) * _camera.global_position.distance_to(_ball.global_position) * 0.5 / BALL_RADIUS
	_ball.scale = Vector3.ONE * clampf(wanted, 1.0, BALL_MAX_SCALE)


func _build_zone() -> void:
	_zone = Node3D.new()
	_zone.name = "StrikeZone"
	add_child(_zone)
	var w := tuning.zone_half_width * 2.0
	var h := tuning.zone_top - tuning.zone_bottom
	var mid_y := (tuning.zone_top + tuning.zone_bottom) * 0.5
	var color := Color(1, 1, 1, 0.55)
	for spec in [
		[Vector3(w, 0.015, 0.01), Vector3(0, tuning.zone_top, 0)],
		[Vector3(w, 0.015, 0.01), Vector3(0, tuning.zone_bottom, 0)],
		[Vector3(0.015, h, 0.01), Vector3(-w * 0.5, mid_y, 0)],
		[Vector3(0.015, h, 0.01), Vector3(w * 0.5, mid_y, 0)],
	]:
		var bar := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = spec[0]
		bar.mesh = box
		bar.position = spec[1]
		bar.material_override = _unshaded(color)
		_zone.add_child(bar)
	_control_ring = _ring(Color(1.0, 0.85, 0.2))
	_control_ring.rotation_degrees.x = 0.0
	_control_ring.scale = Vector3.ONE * 1.1
	_control_ring.visible = false
	add_child(_control_ring)
	_landing_hint = _ring(Color(1.0, 1.0, 1.0, 0.7))
	_landing_hint.rotation_degrees.x = 0.0
	_landing_hint.scale = Vector3.ONE * tuning.catch_reach * 1.5
	_landing_hint.visible = false
	add_child(_landing_hint)
	_throw_target = _ring(Color(0.3, 1.0, 0.45, 0.9))
	_throw_target.rotation_degrees.x = 0.0
	_throw_target.scale = Vector3.ONE * 1.6
	_throw_target.visible = false
	add_child(_throw_target)
	_reticle = Node3D.new()
	_reticle.position = Vector3(0, mid_y, 0.02)
	_reticle.visible = false
	_zone.add_child(_reticle)
	# Two orange brackets either side of the zone, like a scope's.
	for side: float in [-1.0, 1.0]:
		for k in 7:
			var a := deg_to_rad(-48.0 + k * 16.0)
			var seg := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.022, h * 0.17, 0.01)
			seg.mesh = box
			var r := h * 0.78
			seg.position = Vector3(side * cos(a) * r, sin(a) * r, 0.0)
			seg.rotation.z = a * side
			seg.material_override = _unshaded(Color(1.0, 0.62, 0.12, 0.95))
			_reticle.add_child(seg)
	_cursor = _ring(Color(1.0, 0.85, 0.2))
	_cursor_inner = _ring(Color(1.0, 0.95, 0.6))
	_zone.add_child(_cursor)
	_zone.add_child(_cursor_inner)
	_cursor.hide()
	_cursor_inner.hide()


func _build_debug() -> void:
	_debug_root = Node3D.new()
	_debug_root.name = "DebugDraw"
	add_child(_debug_root)
	_trajectory_line = MeshInstance3D.new()
	_trajectory_line.material_override = _unshaded(Color(1.0, 0.3, 0.9))
	_debug_root.add_child(_trajectory_line)
	_landing_marker = _disc(1.2, Color(1.0, 0.25, 0.25, 0.8))
	_intercept_marker = _disc(0.9, Color(1.0, 0.9, 0.1, 0.8))
	_pitch_marker = _sphere(0.04, Color(0.2, 1.0, 1.0), false)
	for node in [_landing_marker, _intercept_marker, _pitch_marker]:
		node.reparent(_debug_root)
	clear_debug_play()
	_pitch_marker.visible = false


func _ring(color: Color) -> MeshInstance3D:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.9
	torus.outer_radius = 1.0
	ring.mesh = torus
	ring.rotation_degrees.x = 90.0
	ring.material_override = _unshaded(color)
	return ring


## The owner's chosen community baseball (Meshy, CC0) in place of the
## shader-stitched sphere, sized to BALL_RADIUS; the sphere node stays (its
## scale still grows the ball with distance).
func _wear_ball_model() -> void:
	if WebProfile.enabled() or not ResourceLoader.exists(BALL_MODEL):
		return
	var scene: Node = (load(BALL_MODEL) as PackedScene).instantiate()
	var src: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var mesh := src.mesh
	scene.free()
	var box := mesh.get_aabb()
	var k := BALL_RADIUS * 2.0 / maxf(box.size.y, 0.0001)
	var model := MeshInstance3D.new()
	model.name = "BallModel"
	model.mesh = mesh
	model.transform = Transform3D(Basis.from_scale(Vector3.ONE * k), -box.get_center() * k)
	_ball.add_child(model)
	_ball.mesh = null


func _sphere(radius: float, color: Color, shaded: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	if WebProfile.enabled():
		# A ball a few pixels across: 24 x 12 reads as round, not 64 x 32.
		sphere.radial_segments = 24
		sphere.rings = 12
	mi.mesh = sphere
	mi.material_override = GrayboxField._mat(color) if shaded else _unshaded(color)
	add_child(mi)
	return mi


func _disc(radius: float, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = 0.02
	mi.mesh = cyl
	mi.material_override = _unshaded(color)
	add_child(mi)
	return mi


static func _unshaded(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m
