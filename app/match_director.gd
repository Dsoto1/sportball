class_name MatchDirector
extends Node
## Runs one interactive match. Turns semantic input into the same intents
## the AI produces, hands them to the pure resolvers, applies results to
## MatchState and tells the view/HUD what to show. Real-time windows (pitch
## meter, swing, throw choice) live here; baseball outcomes never do.

signal cage_exit_requested


enum Phase { PREGAME, PRE_PITCH, METER, PITCH_FLIGHT, CALL, BALL_IN_PLAY, GAME_OVER }

# Presentation pacing (seconds). Kept short: no dead air between pitches.
const AI_PRE_PITCH_DELAY := 1.8
# The last part of the pre-pitch is the pitcher's visible windup.
const WINDUP_TIME := 0.7
## Arcade feedback: the
## barrel's slow motion (real s, its time scale, the ease back), and
## m/s -> mph.
const Duel := preload("res://baseball/pitch/pitch_duel.gd")
const SLOWMO_TIME := 0.55
const SLOWMO_SCALE := 0.3
const SLOWMO_EASE := 0.2
## The strikeout's beat: a short slow-down as the K lands.
const K_SLOWMO_TIME := 0.5
const K_SLOWMO_SCALE := 0.45
const MPH := 2.23694
## The stop is the drive into the plant. Leave the arm throw for
## after the press, even when the cursor runs past the sweet spot.
const METER_PLANT := 0.80
const DELIVERY_SECONDS := 0.72
## How far the field camera leans from a thrown ball toward where it is going.
const THROW_FRAME_LEAN := 0.5
## Hit pause by contact tier (seconds the play clock holds after contact).
## A barely-there beat on the barrel (longer read as the game freezing).
const HIT_STOP := {ContactFeedback.Tier.SOLID: 0.03, ContactFeedback.Tier.SWEET: 0.05}
const CALL_PAUSE := 0.8
## Crowd reaction (0..1) to how a plate appearance ended.
## Extra seconds a home run plays out after it clears the wall: the landing,
## the crowd and the trot camera.
const HOME_RUN_SHOW := 6.5
const CROWD := {&"strikeout": 0.3, &"single": 0.45, &"double": 0.65, &"triple": 0.8, &"home_run": 1.0,
	&"inside_the_park_home_run": 1.0, &"double_play": 0.6, &"triple_play": 0.9}
const PLAY_SETTLE_PAUSE := 0.9
const REPLAY_LEAD_IN := 0.35
# How long a human fielder can hold the ball before the AI throw is used.
const THROW_DECISION_WINDOW := 0.6
# Cursor speed in the plate plane, meters per second.
const CURSOR_SPEED := 1.5

var content: ContentLibrary
var tuning: BaseballTuning
var state: MatchState
var rng: MatchRng
var user_team := MatchState.AWAY
var roster: MatchRoster
## Where the game is played; kept across restarts once picked.
var park: StadiumDef
var _park_index := -1
## The matchup card's choices (kept across restarts): clubs by library
## index, which row is being changed (0 away, 1 home, 2 venue), and whether
## the venue still follows the home club's park.
var _away_index := 0
var _home_index := 1
var _card_row := 0
var _preview := false
var loading := false
const NO_CLICK := Vector2i(-2, 0)
var _card_click := NO_CLICK
var _venue_follows_home := true
var _seed := 0
## Practice owns a temporary state. Preserve the untouched matchup for
## returning to the card after the play or its replay.
var _before_drill: MatchState
const Practice := preload("res://app/field_practice.gd")
const Rush := preload("res://app/glove_rush.gd")
const ShowMeter := preload("res://app/show_meter.gd")
const Cage := preload("res://app/batting_cage.gd")
const CageBoard := preload("res://ui/hud/cage_board.gd")
var _cage: Cage
var _cage_board: CageBoard
var _cage_state: MatchState
var _cage_roster: MatchRoster
var _rush := Rush.new()
var _show := ShowMeter.new()
const Rivals := preload("res://app/rival_book.gd")
var _rivals := Rivals.new()
var _partner_index := -1
var _partner: PlayerDef
var _shared_turns := 0
var _series := [0, 0]
const FEATURE_TIME := 1.46
var _featured_player: PlayerDef
var _feature_index := -1
var _feature_at := -1.0
var _response_at := -1.0
var _rush_rng: MatchRng
var _rush_engaged := false
var _rush_ready := false
var _practice: Practice
var _practicing := false
var _before_side := MatchState.AWAY
var _dive_drill := false
var _waiting_for_break := false
var _dive_cue := false
const WallDrill := preload("res://app/wall_drill.gd")

var _view: MatchView
var _hud: MatchHud
var _last_board_event := -1
var _last_board_state: MatchState
var _debug: DebugOverlay
var _phase := Phase.PRE_PITCH
## The user's pitch: the windup progress driven by the meter, and the
## pitch locked in by the press while the windup finishes.
var _user_windup := 0.0
## Real seconds of the barrel's slow motion left.
var _slowmo_left := 0.0
var _slowmo_scale := SLOWMO_SCALE
## The last pitch call and the club in the field when it was made (the
## strikeout moment reads them; the half may have ended by then).
var _last_call := -1
var _call_team := MatchState.HOME
## The batter the streak flames were last set for (announced once each
## time he comes up hot).
var _streak_batter: StringName = &""
var _meter_intent: PitchIntent
var _meter_start_usec := 0
var _stop_usec := -1
var _power_stop := false
var _preview_speed := 1.0
var _pad := -1
var _last_pitch: PitchResult
var _last_pair: Array[StringName] = []
var _read: StringName = &""
var _release_grade := ""
var _phase_time := 0.0
# Opt-in deterministic contact for the local browser benchmark only.
var _bench_contact := OS.get_cmdline_user_args().has("--bench-contact")
var _bench_frames := 0
var _bench_wall := OS.get_cmdline_user_args().has("--bench-wall")
var _profile := OS.get_cmdline_user_args().has("--bench-profile")
var _sim_us := 0
var _feedback_us := 0
var _view_us := 0
var _measuring := false
## Real seconds left in the impact hold.
var _hit_stop := 0.0
var _cursor := Vector2.ZERO
var _selected_pitch := 0
var _meter := 0.0
var _pitch: PitchResult
var _ai_swing: SwingIntent
var _contact: ContactResult
## Where the drawn pitch stops (s into its flight): at the contact spot when
## the bat meets it, else at the plate (INF).
var _pitch_hold := INF
## A foul ball in the air during the call: when its show is over.
var _foul_until := -1.0
## Looks only (where a foul ball flies): its own generator, so the match's
## seeded rolls never depend on it.
var _look_rng := RandomNumberGenerator.new()
var _bip: BallInPlay
var _live: LiveFielding
## Buttons go down on render frames. During hit pause or slow motion a
## frame can have no simulation step. Keep each order, including its aim
## or runner selection, until LivePlay consumes it on a fixed step.
var _charge_start := -1.0
var _power := ""
var _throw_requested := -1
var _no_look_requested := false
var _runner_requests: Array[Dictionary] = []
var _dive_requested := false
var _jump_requested := false
var _dive_direction := Vector2.ZERO
var _sprint_at_dive := false
var _replay_start := -1.0
var _play: LivePlay
var _play_event_cursor := 0
var _play_done_at := -1.0
var _outcome: PlayOutcome
var _event_cursor := 0
## Swing timing clock. Wall-clock microseconds in play; tools that run
## faster than real time (--fixed-fps) switch to accumulated frame time.
var use_wall_clock := true
var _virtual_usec := 0
var _last_frame_usec := -1
var _paused_usec := 0
var _frame_interval := 1.0 / 60.0
var _pitch_release_usec := 0
var _pending_swing := SwingIntent.Type.NONE
var _pending_swing_usec := 0
var _pending_stick := Vector2.ZERO
var _input_log: Array[Dictionary] = []
## Current player, then eligible replacements. Keep the current player
## even with an empty bench so both rosters are still available to scout.
var _sub_options: Array[StringName] = []
## Who's on first: announced once each time he gets there.
var _who_on_first := false
## Human steal orders before the pitch: start base -> phase time pressed.
var _steal_orders := {}
## Runners going on this pitch: start base -> jump delay (s).
var _steals := {}
## When the human fields: the AI offense's steal plan, made before the pitch
## so its runners lean (a cue for a pickoff). When the human bats: the phase
## time the AI pitcher throws over (or -1) and to which base.
var _ai_steal_plan := {}
var _ai_pickoff_at := -1.0
var _ai_pickoff_base := 0
## Slide step: the human pitcher's toggle; the AI pitcher's choice (decided
## as his windup starts) and when he releases.
var _slide_step := false
var _ai_slide_step := false
var _ai_windup_decided := false


func setup(p_content: ContentLibrary, view: MatchView, hud: MatchHud, debug: DebugOverlay) -> void:
	# Capture tools and bots must not seed real exhibition history.
	if DisplayServer.get_name() != "headless" and not OS.get_cmdline_args().has("-s") and not OS.get_cmdline_args().has("--script"):
		_rivals = Rivals.new(Rivals.FILE)
	content = p_content
	tuning = content.tuning
	_view = view
	_hud = hud
	_debug = debug


## A 6-inning exhibition between the clubs picked on the matchup card
## (the first two in the library to begin with), away at home.
func start_match(seed_value: int, preview: bool = false) -> void:
	_leave_cage()
	_series = [0, 0]
	_reset_match(seed_value, preview)
	if _park_index < 0 or _venue_follows_home:
		_park_index = maxi(content.parks.find(roster.teams[1].stadium_def), 0)
	# In the web menu, cycle clubs against the poster. Build the actual park
	# and dress its players only once the user settles on a matchup.
	if _preview:
		park = content.parks[_park_index]
		get_viewport().disable_3d = true
		_view.visible = false
	else:
		_apply_park()
		_view.reset_for_pitch(state)
		_view.set_camera_mode(MatchView.CameraMode.FIELD)
	_set_phase(Phase.PREGAME)
	_show_pregame_card()


## The players, RNG and scores belong to one game. The series keeps
## the same two clubs and field, so a rematch can reuse the loaded park.
func _rematch() -> void:
	_reset_match(int(Time.get_ticks_usec() % 1000000), false)
	_hud.show_card([])
	_view.sfx.play(&"ui_confirm")
	_enter_pre_pitch()
	_hud.show_callout("GAME %d" % (1 + _series[0] + _series[1]), _series_line(), 2.0)


func _series_line() -> String:
	return "SERIES    %s  %d   /   %d  %s" % [roster.teams[0].abbreviation, _series[0], _series[1], roster.teams[1].abbreviation]


func _reset_match(seed_value: int, preview: bool) -> void:
	_preview = preview
	_last_pitch = null
	_last_pair.clear()
	# A fast click (or gamepad A) can open the menu tile and count as
	# swing_contact in the same frame. Consume it before polling the card.
	_card_click = Vector2i(-1, 0) if Input.is_action_just_pressed(&"swing_contact") else NO_CLICK
	_slowmo_left = 0.0
	_streak_batter = &""
	Engine.time_scale = 1.0
	_before_drill = null
	_dive_drill = false
	_waiting_for_break = false
	_practicing = false
	_rush = Rush.new()
	_show = ShowMeter.new()
	_rush_rng = MatchRng.new(seed_value ^ 623751)
	_hud.arcade.hide()
	_practice = Practice.new(seed_value)
	_hud.practice_board.hide()
	_steals.clear()
	_seed = seed_value
	rng = MatchRng.new(seed_value)
	roster = MatchRoster.new(content.teams[_away_index], content.teams[_home_index], seed_value)
	state = MatchState.from_teams(roster.teams[0], roster.teams[1], content.rules)
	_event_cursor = 0
	_input_log.clear()
	_sub_options.clear()
	_who_on_first = false
	print("[match] seed=%d  %s at %s" % [seed_value, roster.teams[0].full_name(), roster.teams[1].full_name()])
	_debug.set_section("match", {"seed": seed_value})
	_view.clear_debug_play()
	_view.set_roster(roster)
	_hud.set_roster(roster)
	_hud.tuning = tuning


## The venue: its walls and air go into this match's tuning.
func _apply_park() -> void:
	park = content.parks[_park_index] if not content.parks.is_empty() else null
	var assist := tuning.rookie_assist
	tuning = content.tuning_for(park)
	tuning.rookie_assist = assist
	_view.set_park(tuning, park)
	_log({"park": park.id if park != null else &"none"})


func _show_pregame_card() -> void:
	var away := roster.teams[0]
	var home := roster.teams[1]
	var venue := park.display_name if park != null else home.stadium
	var shape := park.field_shape if park != null else null
	var dims := ""
	if shape != null:
		dims = "LF %d · CF %d · RF %d ft" % [roundi(shape.distance_at(-45) * 3.2808), roundi(shape.distance_at(0) * 3.2808), roundi(shape.distance_at(45) * 3.2808)]
	_hud.show_matchup({
		"away": away, "home": home, "row": _card_row,
		"venue": venue, "preview": _preview, "clubs": content.teams if _card_row < 2 else [],
		"venue_color": MatchHud.text_color(home) if park == home.stadium_def else Color(0.95, 0.95, 0.85),
		"blurb": park.blurb if park != null else "",
		"dims": dims,
		"rules": "%d innings  ·  %s rules" % [content.rules.innings, content.rules.display_name],
		"fine_print": "Mercy rule at %d runs after %d  ·  runner on second in extras  ·  %ds pitch clock" % [content.rules.mercy_runs, content.rules.mercy_after_inning, roundi(content.rules.pitch_clock)],
	})
	var selection := "Teams & venue" if content.parks.size() > 1 else "Choose teams"
	_hud.show_prompt("{swing_contact} Bat    {swing_power} Field    {move} %s    {pitch_next} Practice    {switch_fielder} Dive    {show_play} Wall" % selection)


# --- Batting cage ---------------------------------------------------------

func in_cage() -> bool:
	return _cage != null


func open_cage() -> void:
	if loading or state == null or _phase != Phase.PREGAME or in_cage():
		return
	_cage = Cage.new(content, _away_index)
	if _cage_board == null:
		_cage_board = CageBoard.new()
		_cage_board.name = "CageBoard"
		_hud.get_parent().add_child(_cage_board)
		_hud.get_parent().move_child(_cage_board, _hud.get_index() + 1)
	_hud.show_card([])
	_hud.hide()
	_card_click = Vector2i(-1, 0)
	_cage_setup()


func _cage_setup() -> void:
	if _cage.active:
		_restore_exhibition()
	_cage.row = 0
	_cage.panel = true
	_cage_board.setup(_cage, _hud.gamepad)
	if OS.has_feature("web"):
		print("[cage] setup")
	_set_phase(Phase.PREGAME)


func _restore_exhibition() -> void:
	state = _cage_state
	roster = _cage_roster
	user_team = _before_side
	_view.set_roster(roster)
	_cage_state = null
	_cage_roster = null
	_cage.active = false
	_pending_swing = SwingIntent.Type.NONE
	_hit_stop = 0.0
	_slowmo_left = 0.0
	Engine.time_scale = 1.0


func _leave_cage() -> void:
	if not in_cage():
		return
	if _cage.active:
		_restore_exhibition()
	_cage = null
	_cage_board.hide()
	_hud.show()


func _start_cage() -> void:
	_view.sfx.play(&"ui_confirm")
	if _preview:
		_cage_board.loading = true
		_cage_board.queue_redraw()
		await _load_preview()
		_cage_board.loading = false
	if not _cage.active:
		_before_side = user_team
		_cage_state = state
		_cage_roster = roster
		user_team = MatchState.AWAY
		var opponent := roster.teams[MatchState.HOME] if _cage.club != _home_index else roster.teams[MatchState.AWAY]
		roster = MatchRoster.new(_cage.team(), opponent, _seed)
		state = MatchState.from_teams(_cage.team(), opponent, content.rules)
		state.lineup_index[MatchState.AWAY] = _cage.hitter
		_view.set_roster(roster)
		_view.update_scoreboard(state)
	_cage.start(_seed, tuning.rookie_assist)
	_cage_windup()


func _cage_windup(repeat := false) -> void:
	var pitcher := _player(state.pitcher(state.fielding_team()))
	_pitch = _cage.next_pitch(tuning, pitcher.throws == &"L", repeat)
	_contact = null
	_hit_stop = 0.0
	_slowmo_left = 0.0
	Engine.time_scale = 1.0
	_view.reset_for_pitch(state)
	_view.set_camera_mode(MatchView.CameraMode.BAT)
	_show_stick_marker()
	_cage_board.ready_pitch(content.pitch(_pitch.family_id).display_name)
	if OS.has_feature("web"):
		print("[cage] pitch ", _pitch.to_dict())
	_set_phase(Phase.PRE_PITCH)


func _process_cage(delta: float) -> void:
	var click := _card_click
	_card_click = NO_CLICK
	if _cage_board.pad != _hud.gamepad:
		_cage_board.pad = _hud.gamepad
		_cage_board.queue_redraw()
	if click.x == CageBoard.BACK or Input.is_action_just_pressed(&"switch_fielder"):
		if _cage.panel:
			_leave_cage()
			cage_exit_requested.emit()
		else:
			_cage_setup()
		return
	if _cage.panel:
		if click != NO_CLICK and click.x < 0:
			return
		var step := int(Input.is_action_just_pressed(&"aim_right")) - int(Input.is_action_just_pressed(&"aim_left"))
		var row := int(Input.is_action_just_pressed(&"aim_down")) - int(Input.is_action_just_pressed(&"aim_up"))
		if click.x >= 0 and click.x < Cage.TITLES.size():
			_cage.row = click.x
			_cage.change(click.x, click.y)
		elif click.x == CageBoard.ZONE:
			_cage.row = Cage.Option.TARGET
			_cage.target = click.y
		elif click.x == CageBoard.PLAY or Input.is_action_just_pressed(&"pitch_primary"):
			_start_cage()
			return
		elif row:
			_cage.row = posmod(_cage.row + row, Cage.TITLES.size())
		elif step:
			_cage.change(_cage.row, step)
		else:
			return
		_view.sfx.play(&"ui_tick")
		_cage_board.queue_redraw()
		return
	match _phase:
		Phase.PRE_PITCH:
			_show_stick_marker()
			if _view.batter_busy():
				return
			var start := 0.38 if _cage.reps == 0 else 0.12
			if _phase_time >= start:
				_view.show_windup((_phase_time - start) / WINDUP_TIME)
			if _phase_time >= start + WINDUP_TIME:
				_release_pitch(content.pitch(_pitch.family_id), 1.0)
		Phase.PITCH_FLIGHT:
			_process_pitch_flight(delta)
		Phase.CALL:
			if _cage.flight != null:
				_view.cage_flight(_phase_time, _cage.flight)
			if _cage.complete():
				if _phase_time >= 0.85 and not _cage_board.recap:
					_cage_board.recap = true
					_cage_board.queue_redraw()
				elif _cage_board.recap and (click.x == CageBoard.PLAY or (click == NO_CLICK and Input.is_action_just_pressed(&"pitch_primary"))):
					_start_cage()
			elif _cage.mode == Cage.Mode.FREE and (click.x == CageBoard.REPEAT or Input.is_action_just_pressed(&"show_play")):
				_cage_windup(true)
			elif _phase_time >= 1.10 or click.x == CageBoard.PLAY or Input.is_action_just_pressed(&"pitch_next"):
				_cage_windup()


func _cage_result() -> void:
	_set_phase(Phase.CALL)
	_cage.record(_contact)
	var kind := _contact_feel()
	var fair := _contact.outcome == ContactResult.Outcome.IN_PLAY
	if fair or _contact.outcome == ContactResult.Outcome.FOUL:
		_cage.flight = BallTrajectory.simulate(_contact.exit_velocity, _contact.launch_angle, _contact.spray_angle, tuning) if fair else _foul_path()
		_view.ball_off_bat(_cage.flight)
		_view.cage_flight(0.0, _cage.flight)
		_view.set_cursor(Vector2.ZERO, 0.0, 0.0, Color.WHITE)
	else:
		_view.sfx.play(&"glove")
	if _contact.swing_type != SwingIntent.Type.NONE:
		var tier := ContactFeedback.tier(_contact)
		_view.contact_feedback(_pitch.location, tier, kind)
		if fair:
			_impact_beat(tier)
	_cage_board.result(_contact, kind)
	if OS.has_feature("web"):
		print("[cage] ", ContactResult.Outcome.keys()[_contact.outcome], " ", _cage.last_points, " pts")


func _show_practice() -> void:
	_rush.panel = false
	_hud.arcade.hide()
	_hud.practice_board.session = _practice
	_hud.practice_board.show()
	_hud.practice_board.queue_redraw()
	var retry := "    {show_play} Retry last ball" if _practice.mode else ""
	_hud.show_prompt("{move} Choose    {swing_contact} Start    {pitch_next} Glove Rush%s    {switch_fielder} Back" % retry)


func open_rush() -> void:
	_rush = Rush.new()
	var matchup := "%s_%s_%s" % [roster.teams[0].id, roster.teams[1].id, park.id if park != null else "default"]
	_rush.configure(matchup, tuning.rookie_assist)
	_show_rush()


func _show_rush() -> void:
	_hud.practice_board.hide()
	_rush.panel = true
	_hud.arcade.present(_rush, roster.teams[0])
	var again := "    {show_play} Same nine" if _rush.complete() else ""
	_hud.show_prompt("{pitch_primary} New run%s    {switch_fielder} Practice" % again)


func _choose_rush(click: Vector2i) -> void:
	var ui := _hud.arcade
	if click != NO_CLICK and click.x < 0:
		return
	if click.x == ui.BACK or Input.is_action_just_pressed(&"switch_fielder"):
		_show_practice()
		return
	var again := _rush.complete() and (click.x == ui.REPEAT or Input.is_action_just_pressed(&"show_play"))
	if again or click.x == ui.PLAY or Input.is_action_just_pressed(&"pitch_primary"):
		var same_assist := _rush.assisted == tuning.rookie_assist
		_rush.configure(_rush.key, tuning.rookie_assist)
		_rush.start(_rush.seed_value if again else _rush_rng.pick_index(2147483647), again and same_assist)
		ui.hide()
		_view.sfx.play(&"ui_confirm")
		_start_drill(false, true)


func _choose_drill(click: Vector2i) -> void:
	var board := _hud.practice_board
	if click != NO_CLICK and click.x < 0:
		return
	if click.x == board.RUSH or Input.is_action_just_pressed(&"pitch_next"):
		open_rush()
		return
	if click.x == board.BACK or Input.is_action_just_pressed(&"switch_fielder"):
		board.hide()
		_show_pregame_card()
		return
	var col := int(Input.is_action_just_pressed(&"aim_right")) - int(Input.is_action_just_pressed(&"aim_left"))
	var row := int(Input.is_action_just_pressed(&"aim_down")) - int(Input.is_action_just_pressed(&"aim_up"))
	if col or row:
		_practice.selected = posmod((_practice.selected ^ absi(col)) + row * 2, Practice.TITLES.size())
		board.queue_redraw()
		_view.sfx.play(&"ui_tick")
	var retry := _practice.mode != Practice.MIX and (click.x == board.RETRY or Input.is_action_just_pressed(&"show_play"))
	if not retry:
		if click.x >= 0:
			_practice.selected = click.x
		elif not Input.is_action_just_pressed(&"pitch_primary"):
			return
		_practice.next()
	board.hide()
	_view.sfx.play(&"ui_confirm")
	_start_drill(false, true)


func _process_pregame() -> void:
	var click := _card_click
	_card_click = NO_CLICK
	if _rush.panel:
		_choose_rush(click)
		return
	if _hud.practice_board.visible:
		_choose_drill(click)
		return
	if click.x == 3 or Input.is_action_just_pressed(&"pitch_next"):
		_show_practice()
		return
	# A left click also maps to swing_contact. Only an explicit Play button
	# can confirm a side with the mouse, even on a near miss.
	if click != NO_CLICK and click.x < 0:
		return
	if click.x == 2:
		_pick_club(click.y)
		return
	if click.x >= 0 and click.y != 0:
		_card_row = click.x
		_change_card_row(click.y)
		_view.sfx.play(&"ui_tick")
		return
	if Input.is_action_just_pressed(&"switch_fielder"):
		_start_drill(true)
		return
	if Input.is_action_just_pressed(&"show_play"):
		start_wall_drill()
		return
	var row := int(Input.is_action_just_pressed(&"aim_down")) - int(Input.is_action_just_pressed(&"aim_up"))
	if row != 0:
		_card_row = posmod(_card_row + row, 3 if content.parks.size() > 1 else 2)
		_view.sfx.play(&"ui_tick")
		_show_pregame_card()
	var turn := int(Input.is_action_just_pressed(&"aim_right")) - int(Input.is_action_just_pressed(&"aim_left"))
	if turn != 0:
		_change_card_row(turn)
		_view.sfx.play(&"ui_tick")
		return
	var pick := click.x
	if pick < 0 and Input.is_action_just_pressed(&"swing_contact"):
		pick = MatchState.AWAY
	elif pick < 0 and Input.is_action_just_pressed(&"swing_power"):
		pick = MatchState.HOME
	if pick < 0:
		return
	if _preview:
		await _load_preview()
	user_team = pick
	_hud.show_card([])
	_view.sfx.play(&"ui_confirm")
	_view.cheer(0.5)
	var hint := "Track the pitch with the yellow ring. Swing on green." if pick == MatchState.AWAY else "Aim and start. Stop on white for command or gold for power."
	_hud.show_callout("PLAY BALL", "You are the %s. %s" % [roster.teams[pick].full_name(), hint], 3.0)
	_enter_pre_pitch()


## Render the status before doing synchronous work on the single web thread.
## Keep game time and input stopped through the first 3D render.
func _load_preview() -> void:
	loading = true
	_hud.show_prompt("")
	_hud.loading_stage(1)
	await get_tree().process_frame
	await get_tree().process_frame
	_apply_park()
	_view.reset_for_pitch(state)
	_view.set_camera_mode(MatchView.CameraMode.FIELD)
	_view.visible = true
	_hud.loading_stage(2)
	await get_tree().process_frame
	get_viewport().disable_3d = false
	await get_tree().process_frame
	# The remaining camera previews can run offscreen during play.
	_hud.loading_stage(0)
	_view.update_scoreboard(state)
	_preview = false
	loading = false


## One attempt with the visiting center fielder, the current park and
## the player's usual assist setting. Jump timing and scoring are live.
func start_wall_drill() -> void:
	_start_drill(false)


func _start_drill(dive: bool, practice := false) -> void:
	if loading or _before_drill != null:
		return
	if _preview:
		await _load_preview()
	_before_drill = state
	_before_side = user_team
	_practicing = practice
	state = MatchState.from_teams(roster.teams[0], roster.teams[1], content.rules)
	state.is_top = false
	user_team = MatchState.AWAY
	_dive_drill = dive
	_waiting_for_break = dive or practice
	_dive_cue = false
	if _rush.active:
		_rush_engaged = false
		_rush_ready = false
		_contact = _rush.prepare(state, tuning)
	elif practice:
		_contact = _practice.prepare(state, tuning)
	elif dive:
		_contact = ContactResult.new()
		_contact.outcome = ContactResult.Outcome.IN_PLAY
		_contact.swing_type = SwingIntent.Type.CONTACT
		_contact.exit_velocity = 36.0
		_contact.launch_angle = -9.0
		_contact.spray_angle = -32.0
	else:
		_contact = WallDrill.practice_contact(tuning)
	_hud.show_card([])
	_view.reset_for_pitch(state)
	_start_ball_in_play()
	if _rush.active:
		var index := _rush.rows.size()
		if _live == null or (_rush.deck.mode == Practice.WALL and not _live.jump_available()):
			_abort_rush("Change the visiting team or park for a reachable play.")
			return
		if _rush.deck.mode == Practice.HOME:
			_runner_requests.append({"base": 3, "advance": true})
		if index == Rush.HIT_RUN:
			_play.set_running_start(1, LivePlay.steal_head_start(_play.runner(state.bases[0]).speed, 0.48, 0.15, tuning))
		_hud.arcade.live(_rush, true)
		_hud.show_callout(Rush.NAMES[index], Rush.GOALS[index], 60)
		return
	if practice:
		if _live == null or (_practice.mode == Practice.WALL and not _live.jump_available()):
			_practice.notice = "No reachable play for this defense. Try another drill or change the visiting team."
			_practice.mode = Practice.MIX
			_finish_drill()
			return
		if _practice.mode == Practice.HOME:
			_runner_requests.append({"base": 3, "advance": true})
		_hud.show_callout(Practice.TITLES[_practice.mode].to_upper(), Practice.GOALS[_practice.mode], 60)
		return
	if dive and _live != null:
		_hud.show_callout("DEEP IN THE HOLE", "Sprint left to start", 60.0)
		return
	if _live == null or not _live.jump_available() or _bip.trajectory.result != BallTrajectory.Result.HOME_RUN:
		_finish_drill()
		_hud.show_callout("NO WALL PLAY", "Try a different ballpark.")
		return
	var cf := _live.fielders[_live.controlled]
	_hud.show_callout("WALL CATCH DRILL", _name(cf.player_id), 1.8)


func _abort_rush(message := "") -> void:
	_rush.notice = message
	_rush.active = false
	_practicing = false
	_finish_drill()
	_show_rush()


func _finish_drill() -> void:
	var feedback := ""
	if _dive_drill and not _waiting_for_break and _play != null:
		var knee: bool = not _play.legs.is_empty() and _play.legs[0].get("transfer", "") == "knee"
		var out := _outcome != null and not _outcome.outs.is_empty()
		if knee:
			feedback = "Knee throw · Out at first!" if out else "Knee throw · Safe"
		elif _play.fielding != null and _play.fielding.manual_dive:
			feedback = "Stop made · Queue first just before pickup"
		elif _live.dives_missed > 0:
			feedback = "Missed · Dive left as the ball reaches short"
		else:
			feedback = "Try a dive and queue first"
	var practice := _practicing
	if _rush.active:
		var own := _live != null and _live.controlled == _bip.fielding.fielder_index
		_rush.record(_outcome, _bip.fielding, own, _rush_engaged)
		_hud.arcade.hide()
	elif practice and _outcome != null and not _waiting_for_break:
		_practice.score(_outcome, _bip.fielding)
	_practicing = false
	user_team = _before_side
	state = _before_drill
	_before_drill = null
	_dive_drill = false
	_waiting_for_break = false
	_bip = null
	_live = null
	_play = null
	_outcome = null
	_contact = null
	_set_phase(Phase.PREGAME)
	_view.clear_debug_play()
	_view.reset_for_pitch(state)
	_view.set_camera_mode(MatchView.CameraMode.FIELD)
	if _rush.active and not _rush.complete():
		_rush.deal()
		_start_drill(false, true)
		return
	_show_pregame_card()
	if _rush.active:
		_rush.active = false
		_rush.save_best()
		_view.cheer(0.85 if _rush.medal() != "" else 0.25)
		_show_rush()
	elif practice:
		_show_practice()
	if feedback != "":
		_hud.show_prompt("%s    {switch_fielder} Retry    {swing_contact} Bat    {swing_power} Field    {move} Teams    {show_play} Wall catch" % feedback)


func _pick_club(index: int) -> void:
	if index < 0 or index >= content.teams.size() or _card_row > 1:
		return
	if index == _away_index or index == _home_index:
		_card_row = 0 if index == _away_index else 1
		_show_pregame_card()
	else:
		if _card_row == 0:
			_away_index = index
		else:
			_home_index = index
		start_match(_seed, WebProfile.enabled())
	_view.sfx.play(&"ui_tick")


## Steps the matchup card's selected row: the away club, the home club
## (never the same club twice; the venue follows a new home club unless it
## was picked by hand) or the venue.
func _change_card_row(turn: int) -> void:
	var count := content.teams.size()
	match _card_row:
		0, 1:
			if count < 2:
				return
			var index := _away_index if _card_row == 0 else _home_index
			var other := _home_index if _card_row == 0 else _away_index
			index = posmod(index + turn, count)
			if index == other:
				index = posmod(index + turn, count)
			if _card_row == 0:
				_away_index = index
			else:
				_home_index = index
			start_match(_seed, WebProfile.enabled())
		2:
			if content.parks.size() < 2:
				return
			_park_index = posmod(_park_index + turn, content.parks.size())
			_venue_follows_home = content.parks[_park_index] == roster.teams[1].stadium_def
			_apply_park()
			_view.reset_for_pitch(state)
			_show_pregame_card()


func user_is_batting() -> bool:
	return state.batting_team() == user_team


# Read-only accessors for tools (playtest bot, future replay tooling).
func current_phase() -> Phase:
	return _phase


func phase_time() -> float:
	return _phase_time


func current_pitch() -> PitchResult:
	return _pitch


func meter_value() -> float:
	return _meter


func ball_in_play() -> BallInPlay:
	return _bip


func live_fielding() -> LiveFielding:
	return _live


func sub_menu_open() -> bool:
	return not _sub_options.is_empty()


## Tool hook: place the aim/bat cursor directly (bots, tests).
func debug_set_cursor(at: Vector2) -> void:
	_cursor = at.clamp(tuning.cursor_min, tuning.cursor_max)


## Swings are stamped here, as the event arrives, not when _process polls.
func _input(event: InputEvent) -> void:
	if loading:
		return
	if in_cage() and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_card_click = _cage_board.hit(event.position)
		if _card_click.x >= 0:
			return
	elif state != null and _phase == Phase.PREGAME and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _rush.panel:
			_card_click = Vector2i(_hud.arcade.hit(event.position), 0)
		elif _hud.practice_board.visible:
			_card_click = Vector2i(_hud.practice_board.hit(event.position), 0)
		else:
			_card_click = _hud.matchup_hit(event.position)
	# Prompts follow whichever device the player is using.
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		_pad = event.device
		_hud.set_gamepad(true)
	elif event is InputEventKey or event is InputEventMouseButton:
		_pad = -1
		_hud.set_gamepad(false)
	if _phase == Phase.METER and _meter_intent == null and _stop_usec < 0:
		if event.is_action_pressed(&"pitch_primary") or event.is_action_pressed(&"swing_power"):
			_stop_usec = _now_usec()
			_power_stop = event.is_action_pressed(&"swing_power")
	if state == null or _phase != Phase.PITCH_FLIGHT or not user_is_batting():
		return
	if _contact != null or _pending_swing != SwingIntent.Type.NONE:
		return
	var type := SwingIntent.Type.NONE
	if event.is_action_pressed(&"swing_contact"):
		type = SwingIntent.Type.CONTACT
	elif event.is_action_pressed(&"swing_power"):
		type = SwingIntent.Type.POWER
	elif event.is_action_pressed(&"swing_bunt") and not in_cage():
		type = SwingIntent.Type.BUNT
	if type == SwingIntent.Type.NONE:
		return
	_pending_swing = type
	_pending_swing_usec = _now_usec()
	_pending_stick = Input.get_vector(&"aim_left", &"aim_right", &"aim_down", &"aim_up")


## A tight click on release, a heavier pulse off the barrel. Users
## who disable camera shake also opt out of controller vibration.
func _pulse(weak: float, strong: float, duration: float) -> void:
	if _pad >= 0 and not _view.reduce_shake and _pad in Input.get_connected_joypads():
		Input.start_joy_vibration(_pad, weak, strong, duration)


func _after_impact(delta: float, scale_now: float) -> float:
	var spent := minf(_hit_stop, delta / maxf(scale_now, 0.01))
	_hit_stop -= spent
	return maxf(0.0, delta - spent * scale_now)


func _process(delta: float) -> void:
	if loading:
		return
	var started := Time.get_ticks_usec() if _profile else 0
	if _profile:
		_sim_us = 0
		_feedback_us = 0
		_view_us = 0
		if not _measuring:
			RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
			_measuring = true
	var tick_scale := Engine.time_scale
	if _slowmo_left > 0.0:
		# Counted in real seconds (delta is slowed with the engine).
		_slowmo_left -= delta / maxf(Engine.time_scale, 0.01)
		Engine.time_scale = _slowmo_scale if _slowmo_left > SLOWMO_EASE else lerpf(1.0, _slowmo_scale, clampf(_slowmo_left / SLOWMO_EASE, 0.0, 1.0))
		if _slowmo_left <= 0.0:
			Engine.time_scale = 1.0
	if state == null:
		return
	if _bench_frames > 0:
		_bench_frames -= 1
		if _bench_frames == 0:
			print("[sportball] follow_through")
	_tick_clock(delta)
	if (_phase == Phase.BALL_IN_PLAY or in_cage()) and _hit_stop > 0.0:
		# Impact budget is wall time. Carry the remainder of a long frame
		# forward instead of losing a whole tick or stacking it with slow-mo.
		_phase_time += _after_impact(delta, tick_scale)
	elif not (_phase == Phase.PRE_PITCH and (sub_menu_open() or _view.batter_busy())):
		# The pitch clock and windup wait through walk-ups, step-outs
		# and roster checks. Scouting resumes the same pitch setup.
		_phase_time += delta
	if in_cage():
		_process_cage(delta)
		return
	_handle_global_input()
	match _phase:
		Phase.PREGAME:
			_process_pregame()
		Phase.PRE_PITCH:
			if not _sub_options.is_empty():
				_process_sub_menu()
			elif _view.batter_busy():
				if Input.is_action_just_pressed(&"open_subs"):
					_open_sub_menu()
				else:
					_show_leads()
			else:
				_process_pre_pitch(delta)
		Phase.METER:
			_process_meter(delta)
		Phase.PITCH_FLIGHT:
			_process_pitch_flight(delta)
		Phase.CALL:
			if _foul_until > 0.0:
				_view.step_flight(_phase_time)
			if _phase_time >= maxf(CALL_PAUSE, _foul_until):
				if _foul_until > 0.0:
					_view.step_flight(INF)  # down: its trail cleared
				_foul_until = -1.0
				_enter_pre_pitch()
		Phase.BALL_IN_PLAY:
			_process_ball_in_play()
		Phase.GAME_OVER:
			if _phase_time > 0.35 and Input.is_action_just_pressed(&"show_play"):
				_rematch()
	_drain_events()
	var hud_start := Time.get_ticks_usec() if _profile else 0
	_hud.show_state(state, user_team)
	if not _preview and (_last_board_state != state or _last_board_event != state.events.size()):
		_last_board_state = state
		_last_board_event = state.events.size()
		_view.update_scoreboard(state)
	_update_debug()
	if _profile:
		var now := Time.get_ticks_usec()
		var vp := get_viewport().get_viewport_rid()
		print("[bench] frame ", JSON.stringify([Phase.keys()[_phase], now - started, now - hud_start,
				_sim_us, _feedback_us, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS),
				RenderingServer.viewport_get_measured_render_time_cpu(vp),
				RenderingServer.viewport_get_measured_render_time_gpu(vp),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
				RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS,
						RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), _view_us, _view.bench_audio_us]))
		_view.bench_audio_us = 0


func _handle_global_input() -> void:
	# R3 doubles as sprint while chasing. Keyboard debug stays available.
	var chasing := _live != null and not _live.is_secured() and _phase == Phase.BALL_IN_PLAY
	if Input.is_action_just_pressed(&"toggle_debug") and not (chasing and Input.is_action_just_pressed(&"sprint")):
		_debug.visible = not _debug.visible
		_view.set_debug_visible(_debug.visible)
	if Input.is_action_just_pressed(&"restart_match"):
		start_match(int(Time.get_ticks_usec() % 1000000), WebProfile.enabled())
	if Input.is_action_just_pressed(&"toggle_assist"):
		tuning.rookie_assist = not tuning.rookie_assist
		if _live != null:
			_live.assist = tuning.rookie_assist
			_play.error_scale = tuning.assist_error_scale if _live.assist else 1.0
		_hud.show_callout("ROOKIE ASSIST %s" % ("ON" if tuning.rookie_assist else "OFF"), "batting: slower pitches, wider window · fielding: quicker, longer reach, auto-runs to the ball")
		if _rush.panel:
			if not _rush.complete():
				_rush.configure(_rush.key, tuning.rookie_assist)
			_show_rush()
		elif _hud.practice_board != null and _hud.practice_board.visible:
			_show_practice()
		else:
			_hud.show_prompt(_hud_prompt_suffix())
	if Input.is_action_just_pressed(&"switch_side") and _phase != Phase.PREGAME and _before_drill == null:
		user_team = MatchState.HOME if user_team == MatchState.AWAY else MatchState.AWAY
		_clear_play_input()
		_hud.show_callout("YOU CONTROL THE %s" % roster.teams[user_team].team_name.to_upper())
		if _phase == Phase.PRE_PITCH:
			_enter_pre_pitch()


# --- Pitch setup ---------------------------------------------------------

func _enter_pre_pitch() -> void:
	_hud.set_clock(-1.0)
	_steal_orders.clear()
	_ai_steal_plan.clear()
	_ai_pickoff_at = -1.0
	_ai_slide_step = false
	_ai_windup_decided = false
	if state.game_over:
		_enter_game_over()
		return
	_set_phase(Phase.PRE_PITCH)
	_ai_pitching_change()
	_announce_whos_on_first()
	_view.reset_for_pitch(state)
	_show_streak()
	if user_is_batting():
		# The AI pitcher may throw over to keep a runner honest.
		_ai_pickoff_base = AiManager.pickoff_choice(state, roster, tuning, rng)
		if _ai_pickoff_base > 0:
			_ai_pickoff_at = rng.randf_range(0.4, AI_PRE_PITCH_DELAY - WINDUP_TIME - 0.1)
	else:
		_ai_steal_plan = AiManager.steal_attempts(state, roster, tuning, rng)
	_bip = null
	_outcome = null
	_meter = 0.0
	_release_grade = ""
	_read = &""
	if state.balls + state.strikes == 0 or not _same_matchup():
		_last_pitch = null
	_cursor = PitchResolver.zone_center(tuning)
	if user_is_batting():
		_view.set_camera_mode(MatchView.CameraMode.BAT)
		# The first frame after loading can be on screen for a while.
		# Place the aim marker before the first pre-pitch input tick.
		_show_stick_marker()
		_hud.show_pitching(false)
	else:
		_view.set_camera_mode(MatchView.CameraMode.PITCH)
		_view.set_cursor(_cursor, 0.07, 0.0, Color(0.3, 0.95, 1.0))
		_selected_pitch = mini(_selected_pitch, _repertoire().size() - 1)
		_hud.show_pitching(true, _repertoire(), _selected_pitch, _slide_step)
		var pitcher := _player(state.pitcher(state.fielding_team()))
		_preview_speed = roster.pitcher_mods(pitcher, state, tuning).get("speed", 1.0)
		_hud.set_meter(0.0, tuning.pitch_meter_sweet_spot)
		_pitch_hint(_repertoire()[_selected_pitch])
	_hud.show_prompt(_hud_prompt_suffix())
	_show_rival()


func _show_rival() -> void:
	if _before_drill != null or _phase != Phase.PRE_PITCH:
		return
	var team := state.fielding_team()
	var batter := state.current_batter()
	var read := _rivals.matchup(batter, state.pitcher(team), state.defense[team])
	if read.is_empty():
		return
	var target := _name(read.opponent).to_upper()
	var title := "REMATCH"
	var objective := ""
	var n: int = read.count
	match read.kind:
		Rivals.WALL:
			title = "ROBBED BY " + target
			objective = "Get extra bases" if user_is_batting() else "Deny extra bases"
		Rivals.PLATE:
			title = "TAGGED BY " + target
			objective = "Score a run" if user_is_batting() else "Keep the runner from scoring"
		Rivals.DUEL:
			if n < 0:
				title = "%d K   /   %s" % [-n, target]
				objective = "Get a hit" if user_is_batting() else "Protect the strikeout streak"
			else:
				title = "%d HIT%s   /   %s" % [n, "S" if n > 1 else "", _name(batter).to_upper()]
				objective = "Avoid a strikeout" if user_is_batting() else "Strike out the batter"
	var can_answer := user_is_batting() if read.kind != Rivals.DUEL else (user_is_batting() == (n < 0))
	_hud.arcade.rematch(title, objective, Rivals.BONUS if can_answer else 0)


func _same_matchup() -> bool:
	return _last_pair.size() == 2 and _last_pair[0] == state.pitcher(state.fielding_team()) and _last_pair[1] == state.current_batter()


func _pitch_hint(family: PitchFamilyDef) -> void:
	var cue: StringName = &""
	if _last_pitch != null and _same_matchup():
		var speed := family.speed * _preview_speed
		cue = Duel.read(_last_pitch, family.id, _cursor, speed * (tuning.slide_step_speed if _slide_step else 1.0))
	_hud.pitch_hint(cue, _phase == Phase.METER)


func _process_pre_pitch(delta: float) -> void:
	_show_leads()
	if user_is_batting():
		if _ai_pickoff_at >= 0.0 and _phase_time >= _ai_pickoff_at:
			_start_pickoff(_ai_pickoff_base)
			return
		_show_stick_marker()
		if Input.is_action_just_pressed(&"runner_advance"):
			_order_steal(_held_base())
		if Input.is_action_just_pressed(&"runner_retreat") and not _steal_orders.is_empty():
			_steal_orders.clear()
			_hud.show_callout("STEAL OFF", "", 0.8)
		var windup_start := AI_PRE_PITCH_DELAY - WINDUP_TIME
		if _phase_time >= windup_start and not _ai_windup_decided:
			# From the stretch: a quick slide step against a runner he fears.
			_ai_windup_decided = true
			_ai_slide_step = AiManager.slide_step(state, roster, tuning, rng, _steal_orders)
		var windup := WINDUP_TIME * (tuning.slide_step_windup_share if _ai_slide_step else 1.0)
		if _phase_time >= windup_start:
			_view.show_windup((_phase_time - windup_start) / windup)
		if Input.is_action_just_pressed(&"open_subs") and _phase_time < AI_PRE_PITCH_DELAY - WINDUP_TIME:
			_open_sub_menu()
			return
		if _phase_time >= windup_start + windup:
			var intent := AiPitcher.choose(state, content.pitches, tuning, rng, _club(state.fielding_team()), _player(state.pitcher(state.fielding_team())), _player(state.current_batter()))
			intent.slide_step = _ai_slide_step
			if tuning.rookie_assist:
				intent.speed_scale = tuning.assist_pitch_speed_scale
			_throw_pitch(intent)
		return
	if Input.is_action_just_pressed(&"open_subs"):
		_open_sub_menu()
		return
	if Input.is_action_just_pressed(&"pickoff"):
		_human_pickoff()
		return
	# Pitch clock: a human pitcher who never starts the pitch is charged a ball.
	var clock := content.rules.pitch_clock
	if clock > 0.0:
		_hud.set_clock(clock - _phase_time)
		if _phase_time >= clock:
			_hud.set_clock(-1.0)
			_hud.show_callout("PITCH CLOCK", "automatic ball", 1.2)
			_log({"pitch_clock": "ball"})
			state.apply_pitch_call(MatchState.PitchCall.BALL)
			_set_phase(Phase.CALL)
			return
	_move_cursor(delta)
	_view.set_cursor(_cursor, 0.07, 0.0, Color(0.3, 0.95, 1.0))
	var repertoire := _repertoire()
	var count := repertoire.size()
	if Input.is_action_just_pressed(&"pitch_next"):
		_selected_pitch = (_selected_pitch + 1) % count
		_view.sfx.play(&"ui_tick")
	if Input.is_action_just_pressed(&"pitch_prev"):
		_selected_pitch = (_selected_pitch + count - 1) % count
		_view.sfx.play(&"ui_tick")
	for slot in mini(count, 5):
		if Input.is_action_just_pressed(StringName("pitch_slot_%d" % (slot + 1))):
			_selected_pitch = slot
	if Input.is_action_just_pressed(&"slide_step"):
		_slide_step = not _slide_step
		_view.sfx.play(&"ui_toggle")
	_hud.show_pitching(true, repertoire, _selected_pitch, _slide_step)
	_pitch_hint(repertoire[_selected_pitch])
	if Input.is_action_just_pressed(&"pitch_primary"):
		_hud.set_clock(-1.0)
		_set_phase(Phase.METER)
		_meter_start_usec = _now_usec()
		_stop_usec = -1
		_power_stop = false
		_meter_intent = null
		_user_windup = 0.0
		_pitch_hint(repertoire[_selected_pitch])
		_hud.show_prompt("")


func _process_meter(delta: float) -> void:
	if _meter_intent != null:
		# Don't skip the stride with an early stop or freeze at release
		# on a late one. The last fifth takes about 145 ms.
		_user_windup = minf(_user_windup + delta / DELIVERY_SECONDS, 1.0)
		_view.show_windup(_user_windup)
		if _user_windup >= 1.0:
			var intent := _meter_intent
			_meter_intent = null
			_throw_pitch(intent)
		return
	var family := _repertoire()[_selected_pitch]
	# Synthetic actions (including the playtest bot) bypass _input.
	if _stop_usec < 0 and (Input.is_action_just_pressed(&"pitch_primary") or Input.is_action_just_pressed(&"swing_power")):
		_stop_usec = _now_usec()
		_power_stop = Input.is_action_just_pressed(&"swing_power")
	if _stop_usec < 0:
		_move_cursor(delta)
		_pitch_hint(family)
	_view.set_cursor(_cursor, 0.07, 0.0, Color(0.3, 0.95, 1.0))
	# Use the same pause-aware clock for the sweep and the actual input.
	# A press arriving before a long render frame retains its original time.
	var elapsed := float((_stop_usec if _stop_usec >= 0 else _now_usec()) - _meter_start_usec) * 0.000001
	var sweep := tuning.pitch_meter_sweep_time
	var shown := Duel.meter_time(_meter * sweep, elapsed, tuning.pitch_meter_sweet_spot * sweep, _stop_usec >= 0)
	_meter_start_usec += roundi((elapsed - shown) * 1000000.0)
	_meter = clampf(shown / sweep, 0.0, 1.0)
	_hud.set_meter(_meter, tuning.pitch_meter_sweet_spot)
	_user_windup = minf(METER_PLANT * _meter / tuning.pitch_meter_sweet_spot, 0.90)
	_view.show_windup(_user_windup)
	if _stop_usec >= 0 or _meter >= 1.0:
		var offset := (_meter - tuning.pitch_meter_sweet_spot) * tuning.pitch_meter_sweep_time
		var clean := absf(offset) <= (Duel.POWER if _power_stop else Duel.COMMAND)
		_meter_intent = Duel.release(family, _cursor, offset, _power_stop, tuning)
		_meter_intent.slide_step = _slide_step
		if _power_stop:
			_release_grade = ("HEAT" if family.category == &"fastball" else "SHARP BREAK") if clean else "HUNG IT"
		else:
			_release_grade = "PAINT" if clean else ("EARLY" if offset < 0.0 else "LATE")
		_hud.meter_release(_release_grade, offset, clean)
		if clean:
			_pulse(0.45, 0.34 if _power_stop else 0.10, 0.065)
			_view.sfx.play(&"ui_confirm", -3.0, 1.48 if _power_stop else 1.18)
		elif _power_stop:
			_view.sfx.play(&"ui_tick", -3.0, 0.72)


func _throw_pitch(intent: PitchIntent) -> void:
	var family := content.pitch(intent.family_id)
	var pitcher := state.pitcher(state.fielding_team())
	_pitch = PitchResolver.resolve(intent, family, tuning, rng, roster.pitcher_mods(_player(pitcher), state, tuning))
	if _bench_contact:
		_pitch.location = PitchResolver.zone_center(tuning)
	state.record_pitch(_pitch.to_dict())
	_log({"pitch": state.pitch_count, "family": intent.family_id, "aim": intent.aim, "meter_error": snappedf(intent.meter_error, 0.001), "release": _release_grade, "slide_step": intent.slide_step})
	_ai_swing = SwingIntent.take()
	_contact = null
	_pitch_hold = INF
	_decide_steals()
	if user_is_batting():
		_last_pitch = null
	else:
		_ai_swing = AiBatter.decide(_pitch, family, state, tuning, rng, _club(state.batting_team()), _player(state.current_batter()), roster)
		if _same_matchup():
			_read = Duel.read(_last_pitch, _pitch.family_id, _pitch.location, _pitch.speed)
			Duel.adjust(_ai_swing, _last_pitch, _pitch, _read)
		_last_pair = [pitcher, state.current_batter()]
		_last_pitch = _pitch
		_hud.show_pitching(false)
		_view.set_cursor(_cursor, 0.0, 0.0, Color.WHITE)
	_release_pitch(family, 1.0 - clampf(intent.meter_error * 2.0, 0.0, 1.0))


func _release_pitch(family: PitchFamilyDef, strength: float) -> void:
	_debug.clear_section("contact")
	_pending_swing = SwingIntent.Type.NONE
	_pitch_release_usec = _now_usec()
	_view.show_windup(-1.0)
	_view.release_burst(family.tell_color, strength)
	_set_phase(Phase.PITCH_FLIGHT)


# --- Pitch flight and swing ------------------------------------------------

func _process_pitch_flight(_delta: float) -> void:
	var travel := _pitch.travel_time
	# Flight runs on the same clock the swing is judged on.
	var flight := float(_now_usec() - _pitch_release_usec) / 1000000.0
	var family := content.pitch(_pitch.family_id)
	_view.show_pitch(_pitch, flight, family.tell_color, family.tell_trail, family)
	for base: int in _steals:
		_view.set_runner_off_base(state.runner_on(base), base, _steal_head(base, minf(flight, travel)))
	var timing := flight - travel
	if user_is_batting():
		_view.show_timing_ring(flight / travel if _contact == null or flight < travel else -1.0, travel)
	if _bench_contact and _contact == null and timing >= -0.05:
		_resolve_swing(SwingIntent.swing(SwingIntent.Type.CONTACT, 0.0, Vector2.DOWN * 0.4))
	if _contact == null:
		if user_is_batting():
			_show_stick_marker()
			if _pending_swing != SwingIntent.Type.NONE:
				var offset := SwingTiming.offset(_pending_swing_usec, _pitch_release_usec, travel,
					_frame_interval, tuning.swing_latency_calibration)
				var swing := SwingIntent.swing(_pending_swing, offset, _pending_stick)
				swing.track_zone = true
				swing.protect = state.strikes == 2
				roster.apply_batter(swing, _player(state.current_batter()), state, _pitch, tuning)
				if tuning.rookie_assist:
					swing.window_scale *= tuning.assist_timing_window_scale
				_resolve_swing(swing)
		elif _ai_swing.type != SwingIntent.Type.NONE and timing >= _ai_swing.timing_offset:
			_resolve_swing(_ai_swing)
		# A CPU take is already decided. Do not park the ball at
		# the plate for the player's late-input allowance on defense.
		var cutoff := tuning.swing_late_cutoff if user_is_batting() else _ai_swing.timing_offset
		if _contact == null and timing >= cutoff:
			_resolve_swing(SwingIntent.take())
	# The ball always reaches the plate (or, met, the spot where the bat
	# meets it) before the result plays out; a ball the bat meets leaves
	# when the bat gets there.
	var met := _contact != null and (_contact.outcome == ContactResult.Outcome.IN_PLAY or _contact.outcome == ContactResult.Outcome.FOUL)
	if _contact != null and flight >= (minf(_pitch_hold, travel) if met else travel) and _view.bat_reached_ball():
		if _debug != null and _debug.visible:
			_debug.mark(ContactResult.Outcome.keys()[_contact.outcome])
		_view.show_pitch_marker(_pitch)
		_view.set_aim_preview(false)
		if in_cage():
			_cage_result()
			return
		var call_text := ""
		var bases_before := state.bases.duplicate()
		var hitting := user_is_batting()
		if _contact.outcome == ContactResult.Outcome.IN_PLAY:
			var start_us := Time.get_ticks_usec() if _bench_contact else 0
			if _bench_contact:
				print("[sportball] impact")
			_start_ball_in_play()
			if _bench_contact:
				print("[bench] setup_us ", Time.get_ticks_usec() - start_us)
				_bench_frames = 24
		else:
			call_text = _apply_call()
			if _contact.outcome == ContactResult.Outcome.FOUL:
				_fly_foul()
			else:
				_view.sfx.play(&"glove", 2.0 if _pitch.speed > 38.0 else 0.0)
				_hud.show_speed(_pitch.speed * MPH)
		if _contact.swing_type != SwingIntent.Type.NONE:
			var feedback_start := Time.get_ticks_usec() if _profile else 0
			_show_contact_feedback(call_text)
			if _profile:
				_feedback_us = Time.get_ticks_usec() - feedback_start
		if not hitting and (_contact.outcome == ContactResult.Outcome.WHIFF or (_contact.outcome == ContactResult.Outcome.TAKE and _pitch.in_zone)):
			_pulse(0.18, 0.30, 0.075)
		if hitting and _contact.swing_type in [SwingIntent.Type.CONTACT, SwingIntent.Type.POWER]:
			_hud.swing_result(_contact, _contact_feel())
		elif not hitting and not _release_grade.is_empty():
			_hud.pitch_result(_read, _release_grade, _pitch)
		if _contact.outcome != ContactResult.Outcome.IN_PLAY and _contact.outcome != ContactResult.Outcome.FOUL:
			_start_steal_play(bases_before)
		_steals.clear()


## The moment the ball meets the bat (or doesn't): what kind of contact it
## was and why, the burst, and the crack.
func _foul_path() -> BallTrajectory:
	# Off the bat as it was hit; a ticked one (no flight of its own) gets
	# a plausible one: back over the screen, or high into the side seats.
	var ev := _contact.exit_velocity
	var launch := _contact.launch_angle
	var spray := _contact.spray_angle
	if ev < 5.0:
		ev = _look_rng.randf_range(20.0, 34.0)
		launch = _look_rng.randf_range(15.0, 70.0)
		var side := signf(_contact.timing_norm) if _contact.timing_norm != 0.0 else (1.0 if _look_rng.randf() < 0.5 else -1.0)
		spray = side * (_look_rng.randf_range(150.0, 178.0) if _look_rng.randf() < 0.35 else _look_rng.randf_range(55.0, 110.0))
	elif FieldLayout.is_fair_angle(spray, tuning):
		# Called foul off a weak swing: it hooks just foul.
		spray = signf(spray if spray != 0.0 else 1.0) * _look_rng.randf_range(47.0, 70.0)
	return BallTrajectory.simulate(ev, launch, spray, tuning)


func _fly_foul() -> void:
	var traj := _foul_path()
	_view.ball_off_bat(traj)
	_view.start_foul(traj)
	_foul_until = minf(_view.foul_done_at(), 4.5)


func _contact_feel() -> ContactFeedback.Feel:
	return ContactFeedback.feel(_contact, _pitch, _view._bats_left, tuning)


func _impact_beat(tier: int) -> void:
	_hit_stop = HIT_STOP.get(tier, 0.0)
	if _hit_stop > 0.0:
		_pulse(0.38, 0.72 if tier == ContactFeedback.Tier.SWEET else 0.36, 0.11)
	if tier == ContactFeedback.Tier.SWEET:
		_slow_motion(SLOWMO_TIME, SLOWMO_SCALE)


func _show_contact_feedback(call_text: String) -> void:
	var f := ContactFeedback.describe(_contact, tuning)
	_view.contact_feedback(_pitch.location, f["tier"], _contact_feel())
	if _phase == Phase.BALL_IN_PLAY:
		if user_is_batting():
			_impact_beat(f["tier"])
		return
	# A timing stamp belongs to the hitter. Keep it out of the field
	# camera and don't grade a computer opponent's timing for the player.
	if not user_is_batting():
		return
	var detail: String = f["detail"]
	var readout := _view.swing_readout()
	if not readout.is_empty() and not _contact.is_bunt and _contact.outcome == ContactResult.Outcome.FOUL:
		detail += " · bat %d mph, %d° attack" % [roundi(readout["bat_speed"]), roundi(readout["attack_angle"])]
	_hud.show_callout(call_text, detail, 2.2)


## `seconds` (real time) at `scale` speed, easing back to full speed.
func _slow_motion(seconds: float, scale: float) -> void:
	_slowmo_left = seconds
	_slowmo_scale = scale
	Engine.time_scale = scale


func _resolve_swing(swing: SwingIntent) -> void:
	_contact = ContactResolver.resolve(_pitch, swing, tuning, _cage.rng if in_cage() else rng)
	_log({"swing": SwingIntent.Type.keys()[swing.type], "timing_ms": roundi(swing.timing_offset * 1000.0), "stick": swing.stick})
	if swing.type == SwingIntent.Type.BUNT:
		_view.bunt_bat()
	elif swing.type != SwingIntent.Type.NONE:
		# The bat meets the pitch where it crosses (a whiff swings under it).
		var aim := _pitch.location
		if _contact.outcome == ContactResult.Outcome.WHIFF:
			# A chase over a low pitch or under a high one still reads
			# the pitch, but the barrel never seeks the ball on a miss.
			aim.y += 0.19 if aim.y < SwingPath.DEFAULT_HEIGHT else -0.19
			aim.x *= 0.78
		# A swing that meets it gets to the ball with it: the drawn pitch
		# stops at the contact spot, the bat arrives as it does.
		var meets_in := -1.0
		if _contact.outcome == ContactResult.Outcome.IN_PLAY or _contact.outcome == ContactResult.Outcome.FOUL:
			var flight := float(_now_usec() - _pitch_release_usec) / 1000000.0
			# (A late swing: it stays where it's drawn now.)
			_pitch_hold = maxf(_view.pitch_contact_time(_pitch), minf(flight, _pitch.travel_time))
			meets_in = maxf(0.0, _pitch_hold - flight)
		_view.swing_bat(swing.type == SwingIntent.Type.POWER, aim, meets_in)


func _apply_call() -> String:
	var call := ContactResolver.call_for(_pitch, _contact) as MatchState.PitchCall
	var text: String = {
		MatchState.PitchCall.BALL: "BALL",
		MatchState.PitchCall.CALLED_STRIKE: "STRIKE",
		MatchState.PitchCall.SWINGING_STRIKE: "SWING & MISS",
		MatchState.PitchCall.FOUL: "FOUL",
		MatchState.PitchCall.FOUL_BUNT: "FOUL BUNT",
	}[call]
	_hud.show_callout(text, _timing_detail(), 1.0)
	var batter_before := state.current_batter()
	if call == MatchState.PitchCall.CALLED_STRIKE:
		_view.umpire_call_strike()
	_last_call = call
	_call_team = state.fielding_team()
	state.apply_pitch_call(call)
	# Still up after a called strike (not strike three): he steps out.
	if call == MatchState.PitchCall.CALLED_STRIKE and state.current_batter() == batter_before:
		_view.batter_react_strike()
	_set_phase(Phase.CALL)
	return text


# --- Ball in play ---------------------------------------------------------

func _start_ball_in_play() -> void:
	if _rush.active:
		_bip = BallInPlay.create(_contact, state, tuning, roster) if _rush.rows.size() == Rush.DIVE else _rush.deck.project(_contact, state, tuning, roster)
	elif _practicing:
		_bip = _practice.project(_contact, state, tuning, roster)
	else:
		_bip = BallInPlay.create(_contact, state, tuning, roster)
	_play = null
	_outcome = null
	_play_event_cursor = 0
	_play_done_at = -1.0
	_view.show_debug_play(_bip)
	if _bip.is_runner_play() or not user_is_batting():
		_view.cut_to_defense()
	else:
		_view.cut_to_field_after_swing()
	_view.set_cursor(Vector2.ZERO, 0.0, 0.0, Color.WHITE)
	_live = null
	_view.ball_off_bat(_bip.trajectory)
	if _bip.is_home_run():
		_award_home_run()
	else:
		var human_fields := not user_is_batting() and _bip.fielding.has_fielder()
		if human_fields:
			# The human steers whoever the projection says gets there first.
			_live = LiveFielding.new(_bip.trajectory, _bip.fielders, _bip.fielding, tuning, _bip.fielding.fielder_index)
			_live.assist = tuning.rookie_assist
			if _dive_drill or (_rush.active and _rush.rows.size() == Rush.DIVE):
				_live.controlled = tuning.fielder_ids.find(&"ss")
				_live.switch_after = 1.7
		var play_rng := rng
		if _rush.active:
			play_rng = null  # Identical execution has no random bobbles on a scored card.
		elif _before_drill != null:
			play_rng = MatchRng.new(_practice.rep_seed if _practicing else _seed)
		_play = _bip.start_live(not human_fields, play_rng)
		# A deep fly the AI is chasing gets the long-ball camera until it
		# comes down; a human fielder keeps the field camera to play it.
		var traj := _bip.trajectory
		if _bip.fielding.is_wall_jump:
			if not human_fields:
				_view.start_flight(traj, false, maxf(0.0, _bip.fielding.secure_time - MatchView.WALL_SHOT_LEAD))
		elif not human_fields and not _bip.is_runner_play() and traj.apex_height > 14.0 and traj.distance() > 70.0:
			var until := traj.first_bounce_time
			if _bip.fielding.has_fielder() and _bip.fielding.secure_time < until:
				until = _bip.fielding.secure_time
			_view.start_flight(traj, false, minf(until, traj.end_time()) + 0.3)
		_play.human_defense = not user_is_batting()
		for base: int in _steals:
			_play.set_running_start(base, _steal_head(base, _pitch.travel_time))
		if _play.human_defense and tuning.rookie_assist:
			_play.error_scale = tuning.assist_error_scale
	_set_phase(Phase.BALL_IN_PLAY)
	if _live != null:
		_view.show_play(_bip, 0.0, _play, null, _live)
		_view.set_field_focus(_field_focus(0.0))
	_hud.show_prompt(_hud_prompt_suffix())


## Ordinary homers and missed robberies share a single scoring path.
## A miss joins the existing flight at the current time.
func _award_home_run() -> void:
	_play = null
	_live = null
	_bip.fielding = FieldingResult.new()
	var hitter := roster.player(_bip.batter_id)
	var moment := {"team": roster.teams[state.batting_team()], "name": hitter.display_name if hitter != null else "", "number": hitter.number if hitter != null else 0,
		"exit_velocity": roundi(_contact.exit_velocity * ContactFeedback.MPH), "launch": roundi(_contact.launch_angle),
		"runs": 1 + _bip.bases_before.filter(func(r: StringName) -> bool: return r != &"").size()}
	_view.start_flight(_bip.trajectory, true, INF, moment)
	# Long enough to watch it land, the crowd go up, and the trot.
	_play_done_at = maxf(_bip.home_run_settle_time(), _bip.trajectory.end_time() + HOME_RUN_SHOW)
	_finish_play(RunnerResolver.home_run(_bip.bases_before, _bip.batter_id))


## Identify the pivot on a 6-4-3 or 4-6-3. Other fielding highlights
## credit the player who actually secured the loose ball.
func _performer(outcome: PlayOutcome) -> PlayerDef:
	_feature_index = -1
	if user_is_batting():
		return roster.player(_bip.batter_id)
	if _bip.fielding == null or not _bip.fielding.has_fielder():
		return null
	_feature_index = _bip.fielding.fielder_index
	if ShowMeter.no_look(outcome):
		_feature_index = FieldLayout.cover_assignments(tuning, _feature_index).get(2, _feature_index)
	return roster.player(_bip.fielders[_feature_index].player_id)


func _finish_broadcast(skip: bool) -> void:
	var group := _bip != null and _outcome != null and PlayAnimator.response(_outcome, _bip.fielding, &"") == "BackUp"
	if skip or _featured_player == null or not _view.start_spotlight(_featured_player, _feature_index, _partner_index, group):
		_commit_play()
		return
	_feature_at = _phase_time
	_replay_start = -1.0
	_partner = roster.player(_bip.fielders[_partner_index].player_id) if _partner_index >= 0 else null
	_hud.show_spotlight(_featured_player, roster.team_of(_featured_player.id), null if _rush.active else _show, _partner, _shared_turns)
	_hud.show_prompt("{skip} Skip" if _rush.active else "{show_play} Encore on gold    {skip} Skip")


## Ordinary reactions use the existing settle pause. A photo finish
## gets one skippable beat after its replay. Never stack it with Encore.
func _try_response(replayed: bool) -> bool:
	if _before_drill != null or _rush.active or _featured_player != null or _play == null:
		return false
	if not _view.start_response(_outcome, _bip.fielding, replayed):
		return false
	_response_at = _phase_time if replayed else _play_done_at
	_replay_start = -1.0
	_hud.set_live_field(false)
	_hud.show_prompt("{skip} Skip")
	return true


func _step_spotlight() -> void:
	var u := (_phase_time - _feature_at) / FEATURE_TIME
	if u >= 1.0 or Input.is_action_just_pressed(&"pitch_primary") or Input.is_action_just_pressed(&"swing_contact"):
		_commit_play()
		return
	if not _rush.active and _show.encore.is_empty() and Input.is_action_just_pressed(&"show_play"):
		_hud.show_prompt("{skip} Skip")
		if _show.try_encore(u, _partner, _shared_turns):
			_view.cheer(1.0)
			_view.sfx.play(&"ui_confirm")
	_view.spotlight_frame(u)
	_hud.arcade.progress(u)


func _process_ball_in_play() -> void:
	if _feature_at >= 0.0:
		if _rush.active and Input.is_action_just_pressed(&"switch_side"):
			_abort_rush()
		else:
			_step_spotlight()
		return
	if _rush.active:
		if tuning.rookie_assist != _rush.assisted:
			_rush.previous.clear()
		if tuning.rookie_assist and not _rush.assisted:
			_rush.configure(_rush.key, true)
		if Input.is_action_just_pressed(&"switch_side") or (_waiting_for_break and Input.is_action_just_pressed(&"switch_fielder")):
			_abort_rush()
			return
		if _outcome != null and (_phase_time - _play_done_at >= 1.1 or Input.is_action_just_pressed(&"pitch_primary")):
			_finish_broadcast(Input.is_action_just_pressed(&"pitch_primary"))
			return
	if _practicing and Input.is_action_just_pressed(&"switch_side"):
		_finish_drill()
		return
	if _practicing and _waiting_for_break:
		_phase_time = 0.0
		if Input.is_action_just_pressed(&"switch_fielder"):
			_finish_drill()
			return
		_view.show_play(_bip, 0.0, _play, null, _live)
		_view.set_field_focus(_field_focus(0.0))
		var moving := Input.get_vector(&"aim_left", &"aim_right", &"aim_down", &"aim_up").length() > 0.25
		if not moving:
			_rush_ready = true
		if Input.is_action_just_pressed(&"pitch_primary") or (moving and (not _rush.active or _rush_ready)):
			_waiting_for_break = false
			if _rush.active:
				_hud.arcade.live(_rush, false)
			_hud.show_callout("", "", 0.01)
			_hud.show_prompt(_hud_prompt_suffix())
		return
	if _waiting_for_break:
		_phase_time = 0.0
		if Input.is_action_just_pressed(&"switch_fielder"):
			_finish_drill()
			return
		if Input.is_action_pressed(&"sprint") and Input.get_axis(&"aim_left", &"aim_right") < -0.5:
			_waiting_for_break = false
			_hud.show_callout("SPRINT", "Watch for the dive cue", 0.85)
			_hud.show_prompt(_field_prompt())
		else:
			_view.show_play(_bip, 0.0, _play, null, _live)
			_view.set_field_focus(_field_focus(0.0))
			return
	var dive_lesson := _dive_drill or (_rush.active and _rush.rows.size() == Rush.DIVE)
	if dive_lesson and not _dive_cue and _phase_time >= 1.04 and _live != null and not _live.is_secured():
		_dive_cue = true
		_hud.show_callout("DIVE LEFT!", "Queue first", 0.55)
	var t := _phase_time
	var skip := Input.is_action_just_pressed(&"swing_contact") or Input.is_action_just_pressed(&"pitch_primary")
	if _response_at >= 0.0:
		var progress := (t - _response_at) / PLAY_SETTLE_PAUSE
		if skip or progress >= 1.0:
			_commit_play()
		else:
			_view.spotlight_frame(progress)
		return
	if _replay_start >= 0.0:
		if skip or (not _view.play_replay_frame(t - _replay_start) and not _try_response(true)):
			_finish_broadcast(skip)
		return
	# J and A are also throw controls. A last-second throw tap cannot
	# skip an outcome that hasn't been shown yet.
	skip = skip and _outcome != null
	var before := _play.time if _play != null else 0.0
	if _play != null and _outcome == null:
		_step_play(t)
	if _play != null and not _bip.is_runner_play() and before < _bip.trajectory.first_bounce_time and _play.time >= _bip.trajectory.first_bounce_time and _play.ball == LivePlay.Ball.LOOSE:
		_view.sfx.play(&"ball_land")
	var selected: StringName = &""
	if user_is_batting() and _play != null and _outcome == null and _held_base() > 0:
		var r := _play.runner_for_base(_held_base())
		selected = r.id if r != null else &""
	var view_start := Time.get_ticks_usec() if _profile else 0
	_view.show_play(_bip, t, _play, _outcome, _live, selected)
	if _profile:
		_view_us = Time.get_ticks_usec() - view_start
	var aim := 0
	if not user_is_batting() and _play != null and _outcome == null and _play.ball == LivePlay.Ball.HELD:
		aim = ThrowAim.base_for(Input.get_vector(&"aim_left", &"aim_right", &"aim_down", &"aim_up"))
	# A selected destination stays lit through the pickup and the relay.
	if _play != null and _play.human_defense and _outcome == null:
		var queued := _throw_requested if _throw_requested >= 0 else _play.queued_throw_base()
		if queued >= 0:
			aim = queued
	_hud.power_meter.visible = _charge_start >= 0.0 and _outcome == null
	if _hud.power_meter.visible:
		_hud.power_meter.charge = _play.time - _charge_start
		_hud.power_meter.queue_redraw()
		aim = ThrowAim.base_for(Input.get_vector(&"aim_left", &"aim_right", &"aim_down", &"aim_up"))
	_view.set_throw_target(aim)
	_view.set_field_focus(_field_focus(t))
	_hud.update_live_field(_play, _live, _view.field_ball_position(), aim, selected)
	if _play != null:
		_view.record_field_frame(t, _play)
	if _outcome == null or _rush.active:
		return
	var since := t - _play_done_at
	if (skip and since > 0.0) or since >= PLAY_SETTLE_PAUSE:
		_finish_broadcast(skip)
	elif since >= 0.0 and _view.replay_label().is_empty() and _try_response(false):
		return
	elif since >= REPLAY_LEAD_IN and _play != null and _view.begin_close_replay():
		_replay_start = t
		var label := _view.replay_label()
		if _no_look_double_play():
			label = "NO-LOOK DOUBLE PLAY  ·  " + label
		elif _outcome.kind in [PlayOutcome.KIND_DOUBLE_PLAY, PlayOutcome.KIND_TRIPLE_PLAY]:
			label = String(_outcome.kind).replace("_", " ").to_upper() + "  ·  " + label
		_hud.show_field_replay(label)
		_hud.show_prompt(_hud_prompt_suffix())


## Normal completion, skipping and finishing a replay all commit the
## original result exactly once. No replay frame ever advances LivePlay.
func _commit_play() -> void:
	if _before_drill != null:
		_finish_drill()
		return
	if _bip.is_pickoff():
		state.apply_pickoff(_outcome)
	elif _bip.is_steal():
		state.apply_steal(_outcome)
	else:
		state.apply_play(_outcome)
		_rivals.save()
	_enter_pre_pitch()


func _clear_play_input() -> void:
	_charge_start = -1.0
	_power = ""
	if _hud != null and _hud.power_meter != null:
		_hud.power_meter.hide()
	_throw_requested = -1
	_no_look_requested = false
	_runner_requests.clear()
	_dive_requested = false
	_jump_requested = false


## Steps fielding and the live play together at the fixed sim step, feeding
## the human's intents to whichever side they control.
func _step_play(t: float) -> void:
	var move := Input.get_vector(&"aim_left", &"aim_right", &"aim_down", &"aim_up")
	var before := _field_prompt()
	_sample_play_input(move)
	var started := Time.get_ticks_usec() if _profile else 0
	_advance_play(t, move)
	if _profile:
		_sim_us = Time.get_ticks_usec() - started
	if _outcome == null and before != _field_prompt():
		_hud.show_prompt(_hud_prompt_suffix())


func _sample_play_input(move: Vector2) -> void:
	if user_is_batting():
		# Hold a base button to order just that runner; otherwise all of them.
		var advance := Input.is_action_just_pressed(&"runner_advance")
		var retreat := Input.is_action_just_pressed(&"runner_retreat")
		if advance or retreat:
			_runner_requests.append({"advance": advance, "retreat": retreat, "base": _held_base()})
	else:
		var target := -1
		for base in [1, 2, 3, 4]:
			if Input.is_action_just_pressed(StringName("throw_base_%d" % base)):
				target = base
		# Or point at the base and press throw (centered = best play).
		var modifier := Input.is_action_pressed(&"show_play")
		var charged := false
		if _charge_start < 0.0 and Input.is_action_just_pressed(&"throw_ball"):
			if modifier and _live != null and not _play.no_look_available() and _play.queued_throw_base() < 0:
				target = -1
				_charge_start = _play.time
			else:
				target = ThrowAim.base_for(move)
		if target < 0 and _charge_start >= 0.0:
			var held := _play.time - _charge_start
			if not Input.is_action_pressed(&"throw_ball") or held >= LivePlay.POWER_LIMIT:
				charged = true
				target = ThrowAim.base_for(move)
				_power = LivePlay.release_grade(held)
		if target >= 0:
			_charge_start = -1.0
			if not charged:
				_power = ""
			_throw_requested = target
			_no_look_requested = not charged and target == FieldLayout.FIRST and modifier
		if _rush.active and (target >= 0 or move.length() > 0.25 or Input.is_action_just_pressed(&"dive")):
			_rush_engaged = true
		if _live != null and not _live.is_secured():
			if Input.is_action_just_pressed(&"switch_fielder"):
				_live.switch_to_nearest()
			if Input.is_action_just_pressed(&"dive"):
				_jump_requested = (_live.jump_available() or not _live.projection.is_wall_jump) and Input.is_action_pressed(&"show_play")
				_dive_requested = not _jump_requested
				_dive_direction = move
				_sprint_at_dive = Input.is_action_pressed(&"sprint")


func _advance_play(t: float, move: Vector2) -> void:
	var defense := {}
	if not user_is_batting():
		defense["move"] = move if _live == null or _live.is_secured() else Vector2.ZERO
		if _throw_requested >= 0:
			defense["throw"] = _throw_requested
			defense["no_look"] = _no_look_requested
			defense["power"] = _power
		elif _charge_start >= 0.0:
			defense["charging"] = true
	var dt := tuning.sim_step
	var sprint := _live != null and Input.is_action_pressed(&"sprint")
	while _play.time + dt <= t and not _play.is_done():
		if _live != null and not _live.is_secured():
			if _bench_wall and _before_drill != null and _live.jump_ready():
				_jump_requested = true
				_dive_direction = move
			var tap := _dive_requested or _jump_requested
			_live.step(dt, _dive_direction if tap else move, _dive_requested, _jump_requested, _sprint_at_dive if _dive_requested else sprint)
			_dive_requested = false
			_jump_requested = false
			if _live.wall_missed:
				# Let the jumper land before the cut. Never step a loose
				# ball past the fence or count a provisional runner advance.
				if t >= _bip.trajectory.end_time() + FieldingResolver.JUMP_LAND:
					_award_home_run()
				return
			if _live.is_secured():
				_play.secure(_live.result)
				_bip.fielding = _live.result
				_log({"fielded": _live.result.fielder_id, "time": snappedf(_live.result.secure_time, 0.01), "in_air": _live.result.caught_in_air, "dive": _live.result.is_dive, "wall_jump": _live.result.is_wall_jump, "missed_dives": _live.dives_missed})
		var offense: Dictionary = _runner_requests.pop_front() if not _runner_requests.is_empty() else {}
		_play.step(dt, defense, offense)
		_throw_requested = -1
		_no_look_requested = false
		_power = ""
		defense.erase("power")
		defense.erase("no_look")
		defense.erase("throw")  # one-shot inputs apply to one step only
	_drain_play_events()
	if _play.is_done():
		_play_done_at = _play.time
		_finish_play(_play.outcome())


## Base button held down (1..4), or 0.
func _held_base() -> int:
	for base in [1, 2, 3, 4]:
		if Input.is_action_pressed(StringName("throw_base_%d" % base)):
			return base
	return 0


func _drain_play_events() -> void:
	while _play_event_cursor < _play.events.size():
		var e: Dictionary = _play.events[_play_event_cursor]
		_play_event_cursor += 1
		if _debug != null and _debug.visible:
			_debug.mark(str(e["type"]))
		match e["type"]:
			"out":
				_view.sfx.play(&"out")
				if e["kind"] == PlayOutcome.OUT_TAG and e["base"] == LivePlay.HOME_PLATE and _play.holder_pos.length() <= tuning.tag_reach:
					_view.cheer(0.8)
				var labels := {PlayOutcome.OUT_FORCE: "FORCE OUT", PlayOutcome.OUT_TAG: "TAGGED OUT", PlayOutcome.OUT_DOUBLED_OFF: "DOUBLED OFF", PlayOutcome.OUT_CATCH: "CAUGHT"}
				_hud.show_callout(labels.get(e["kind"], "OUT"), "at %s" % FieldLayout.base_name(e["base"]), 1.2)
				_log({"out": e["runner"], "kind": e["kind"], "base": e["base"], "time": snappedf(_play.time, 0.01)})
			"rundown":
				_hud.show_callout("RUNDOWN!", "", 1.0)
			"error":
				var labels := {"bobble": ["BOBBLED!", "can't find the handle"], "wild_throw": ["WILD THROW!", "it gets away at %s" % FieldLayout.base_name(e["base"])], "dive_miss": ["IT GETS BY HIM!", "the dive comes up empty"]}
				var text: Array = labels.get(e["kind"], ["ERROR", ""])
				_hud.show_callout(text[0], text[1], 1.2)
				_log({"error": e["kind"], "base": e["base"], "time": snappedf(_play.time, 0.01)})
			"no_look":
				if e["timing"] == "clean":
					_hud.show_callout("NO-LOOK!", "Force out at second", 1.1)
				else:
					_hud.show_callout("TOO EARLY", "Out at second · Slow transfer", 1.1)
				_log({"no_look": e["timing"], "time": snappedf(_play.time, 0.01)})
			"throw":
				match e.get("transfer", ""):
					"knee":
						_hud.show_callout("FROM ONE KNEE!", "Perfect release", 0.85)
					"perfect":
						_hud.show_callout("PERFECT RELEASE", "Clean transfer", 0.75)
					"quick":
						_hud.show_callout("QUICK THROW", "", 0.55)
				if e.get("cannon", false):
					_hud.show_callout("CANNON", "Straight to the bag", 0.8)
				elif e.get("power", "") == "clean":
					_hud.show_callout("POWER THROW", "On time", 0.65)
				elif e.get("power", "") == "late":
					_hud.show_callout("LATE RELEASE", "Accuracy reduced", 0.65)
				_log({"throw": e["base"], "time": snappedf(_play.time, 0.01)})
			"catch":
				_view.sfx.play(&"glove_big")
				var fielder := _play.fielding
				if fielder.is_leap:
					_hud.show_callout("LEAPING CATCH", "", 0.8)
				if fielder.is_wall_jump or fielder.is_dive or fielder.is_leap:
					var id := _play.fielders[fielder.fielder_index].player_id
					if fielder.is_wall_jump:
						_hud.show_callout(_wall_call(), _name(id), 1.4)
					_highlight(id, 0.9 if fielder.is_wall_jump else 0.7)
			"fielded", "throw_caught":
				if e.type == "fielded" and _play.fielding.is_block:
					_hud.show_callout("BLOCKED", "", 0.55)
				_view.sfx.play(&"glove")
			"safe":
				_view.sfx.play(&"bag")


func _field_focus(t: float) -> Vector3:
	var ball := _play.ball_position() if _play != null else _bip.trajectory.position_at(t)
	var focus := Vector3(ball.x, 0.0, ball.z)
	# Frame the ball with whoever is going for it.
	if _live != null and not _live.is_secured() and _live.controlled >= 0:
		var ahead := _bip.trajectory.position_at(t + 0.18)
		focus = focus.lerp(Vector3(ahead.x, 0, ahead.z), 0.65)
		var feet := _live.positions[_live.controlled]
		var share := 0.5 - 0.22 * clampf((focus.z - feet.z) / 40.0, -1, 1)
		focus = focus.lerp(feet, share)
		focus.y = ball.y * (1.0 - share)
		return focus
	elif _play != null and _play.ball == LivePlay.Ball.LOOSE and _bip.fielding.has_fielder():
		var chaser := _view.fielder_position(_bip.fielding.fielder_index)
		focus = focus.lerp(Vector3(chaser.x, 0.0, chaser.z), 0.4)
	elif _play != null and _play.ball == LivePlay.Ball.FLIGHT:
		# A throw: frame where it is going, so a long one in from the wall
		# shows the man taking it, not empty grass behind the ball.
		var to: Vector3 = _play.flight["to"]
		focus = focus.lerp(Vector3(to.x, 0.0, to.z), THROW_FRAME_LEAN)
	# Leaning toward the infield keeps the runners in the shot; a deep play
	# leans less (it framed empty grass).
	var deep := clampf((focus.length() - 40.0) / 50.0, 0.0, 1.0)
	# Follow a throw all the way home. Pulling toward the infield here
	# otherwise puts the tag behind the controls below the diamond.
	var lean := lerpf(0.35, 0.12, deep)
	if _play != null and _play.ball != LivePlay.Ball.LOOSE:
		lean *= smoothstep(0.0, 24.0, focus.length())
	focus = focus.lerp(Vector3(0.0, 0.0, -30.0), lean)
	focus.y = ball.y  # the camera tilts up to keep a fly ball in frame
	return focus


## A timed pivot alone earns no extra cheer. Finish the force at first.
func _no_look_double_play() -> bool:
	return ShowMeter.no_look(_outcome)


func _wall_call() -> String:
	return "HOME RUN ROBBERY!" if _bip.trajectory.result == BallTrajectory.Result.HOME_RUN else "WALL CATCH!"


func _highlight(id: StringName, level: float) -> void:
	if level > 0.0 and roster != null and roster.has_trait(id, &"showboat"):
		level = minf(level + 0.15, 1.0)
	_view.cheer(level)


func _finish_play(outcome: PlayOutcome) -> void:
	_outcome = outcome
	if _bench_contact and _bip.fielding.is_dive:
		print("[bench] diving ", _bip.fielding.caught_in_air)
	_log({"outcome": _outcome.kind, "throws": _outcome.throws.map(func(leg: Dictionary) -> int: return leg["base"]), "runs": _outcome.runs.size(), "outs": _outcome.outs.size()})
	# Savant units: exit velocity in mph, launch angle, distance in feet.
	var detail := ""
	if not _bip.is_runner_play():
		detail = "%d mph  %d°  %d ft" % [roundi(_contact.exit_velocity * ContactFeedback.MPH), roundi(_contact.launch_angle), roundi(_bip.trajectory.distance() * 3.28084)]
		if user_is_batting():
			var feedback := ContactFeedback.describe(_contact, tuning)
			var timing := "On time" if absf(_contact.timing_norm) < ContactFeedback.PERFECT_NORM else ("Early" if _contact.timing_offset < 0.0 else "Late")
			detail = "%s · %s" % [timing if feedback["headline"] == "" else feedback["headline"], detail]
	var text := String(_outcome.kind).replace("_", " ").to_upper()
	if _bip.is_pickoff():
		text = "PICKED OFF!" if not _outcome.outs.is_empty() else "SAFE"
		detail = "%s %s" % [_name(_bip.bases_before[_bip.pickoff_base - 1]), "was leaning" if not _outcome.outs.is_empty() else "dives back in time"]
	elif _bip.is_steal():
		var names := PackedStringArray()
		for base: int in _bip.steal_heads:
			names.append(_name(_bip.bases_before[base - 1]))
		text = "CAUGHT STEALING" if not _outcome.outs.is_empty() else "STOLEN BASE!"
		detail = ", ".join(names)
	elif _no_look_double_play():
		text = "NO-LOOK DOUBLE PLAY!"
		if _before_drill != null:
			_view.cheer(0.9)
	elif _outcome.kind == PlayOutcome.KIND_DOUBLE_PLAY or _outcome.kind == PlayOutcome.KIND_TRIPLE_PLAY:
		text += "!"
	elif _play != null and _play.fielding != null and _play.fielding.is_wall_jump:
		text = _wall_call()
		var id := _play.fielders[_play.fielding.fielder_index].player_id
		detail = "%s  ·  %s" % [_name(id), detail]
	elif _play != null and _play.fielding != null and _play.fielding.is_dive and _play.fielding.caught_in_air:
		text = "DIVING CATCH!"
	if _before_drill == null and not _bip.is_runner_play():
		var history := _rivals.observe(outcome, _bip, state)
		var performer := _performer(outcome)
		var gain := _show.award(outcome, _bip.fielding, user_is_batting(), performer)
		if user_is_batting() and not history.answers.is_empty():
			var replies := PackedStringArray()
			for id: StringName in history.answers:
				_show.credit_player(roster.player(id), Rivals.BONUS)
				replies.append("%s +%d SHOW" % [history.answers[id], Rivals.BONUS])
			detail = "  /  ".join(replies)
			_hud.arcade.crowd(_show, gain > 0)
			_view.cheer(0.9)
		if not user_is_batting() and history.turns > 0:
			_partner_index = history.partner
			_shared_turns = history.turns
		if gain > 0 and (_shared_turns > 0 or _show.headline not in ["QUICK HANDS", "POWER THROW"]):
			_featured_player = performer
		if gain > 0:
			_hud.arcade.crowd(_show)
			_view.cheer(minf(1.0, 0.45 + _show.points * 0.004 + gain * 0.007))
	elif _rush.active:
		_play_done_at = _phase_time
		if _rush_engaged and _live != null and _live.controlled == _bip.fielding.fielder_index:
			if ShowMeter.highlight(outcome, _bip.fielding) in ["FROM ONE KNEE", "NO-LOOK TURN", "WALL ROBBERY"]:
				_featured_player = _performer(outcome)
	_hud.show_callout(text, detail, 2.0)
	_hud.show_prompt(_hud_prompt_suffix())


# --- Game over / events / debug --------------------------------------------

func _enter_game_over() -> void:
	_set_phase(Phase.GAME_OVER)
	_view.set_camera_mode(MatchView.CameraMode.FIELD)
	_hud.show_pitching(false)
	var reason: StringName = state.events[state.events.size() - 1].data.get("reason", &"")
	if state.winner() >= 0:
		_series[state.winner()] += 1
	var rhe := []
	for team in [MatchState.AWAY, MatchState.HOME]:
		rhe.append([state.score[team], state.hits[team], state.errors[team]])
	_hud.show_final("FINAL%s" % ("  ·  MERCY RULE" if reason == &"mercy" else ""), [roster.teams[0], roster.teams[1]], rhe, state.winner(), _show, _series_line())
	_hud.show_prompt(_hud_prompt_suffix())
	print("[match] final %s  line %s" % [state.score, state.line_score])


func _drain_events() -> void:
	while _event_cursor < state.events.size():
		var event := state.events[_event_cursor]
		_event_cursor += 1
		_debug.push_event(event)
		match event.type:
			DomainEvent.PLATE_APPEARANCE_ENDED:
				var result: StringName = event.data["result"]
				var performer: StringName = event.data["pitcher"] if result == &"strikeout" else event.data["batter"]
				if result in [PlayOutcome.KIND_DOUBLE_PLAY, PlayOutcome.KIND_TRIPLE_PLAY]:
					_view.cheer(CROWD[result])
				else:
					_highlight(performer, CROWD.get(result, 0.0))
				if event.data["result"] == &"strikeout":
					_strikeout_moment()
					if _before_drill == null:
						var reversed := _rivals.duel(event.data.batter, performer, false)
						_rivals.save()
						if reversed and user_team == _call_team:
							_show.credit_player(roster.player(performer), Rivals.BONUS)
							_hud.show_callout("STRIKE THREE", "PAYBACK   +%d SHOW" % Rivals.BONUS, 1.5)
							_view.cheer(0.95)
				elif event.data["result"] == &"walk":
					_hud.show_callout("WALK")
			DomainEvent.RUN_SCORED:
				_view.cheer(0.75)
			DomainEvent.STOLEN_BASE:
				_view.cheer(0.4)
			DomainEvent.PICKED_OFF, DomainEvent.CAUGHT_STEALING:
				_view.cheer(0.5)
			DomainEvent.HALF_INNING_ENDED:
				_hud.show_callout("SIDE RETIRED", "%d run%s" % [event.data["runs"], "" if event.data["runs"] == 1 else "s"])
			DomainEvent.SUBSTITUTION:
				var who := _name(event.data["in"])
				if event.data["position"] == &"p":
					_hud.show_callout("PITCHING CHANGE", "%s replaces %s" % [who, _name(event.data["out"])], 2.0)
				else:
					_hud.show_callout("SUBSTITUTION", "%s for %s" % [who, _name(event.data["out"])], 2.0)
				_log({"sub": event.data["in"], "for": event.data["out"]})
			DomainEvent.RUNNER_PLACED:
				_hud.show_callout("EXTRA INNINGS", "%s starts on second" % _name(event.data["runner"]), 2.0)


## Strike three: the K stamped on the screen (backwards when he took it),
## a burst at the mitt, a beat of slow motion, the pitcher's count today.
func _strikeout_moment() -> void:
	var club: TeamDef = roster.teams[_call_team]
	var looking := _last_call == MatchState.PitchCall.CALLED_STRIKE
	var ks: int = GameLines.pitcher(state, state.pitcher(_call_team))["k"]
	var caption := "%s · %d K TODAY" % ["LOOKING" if looking else "SWINGING", ks] if ks > 1 else ("STRUCK OUT LOOKING" if looking else "STRUCK OUT SWINGING")
	_hud.show_strikeout(looking, club.primary_color.lerp(MenuStyle.GOLD, 0.35), club.secondary_color.lerp(Color.WHITE, 0.5), caption)
	_hud.show_callout("STRIKE THREE", _timing_detail(), 1.4)
	_view.strikeout_moment(_pitch.location if _pitch != null else Vector2(0, 0.8), club.primary_color)
	_view.board_moment(&"strikeout", {"team": club})
	_slow_motion(K_SLOWMO_TIME, K_SLOWMO_SCALE)


## The batter's streak: his bat on fire from StreakFlames.HOT_FROM hits in
## a row, announced the first pitch he sees.
func _show_streak() -> void:
	var batter := state.current_batter()
	var streak := GameLines.hit_streak(state, batter)
	_view.set_hot_streak(streak)
	if batter == _streak_batter:
		return
	_streak_batter = batter
	if streak >= StreakFlames.HOT_FROM:
		_hud.show_callout("ON FIRE!" if streak < StreakFlames.BLAZING_FROM else "BLAZING!", "%s · %d hits in a row" % [_name(batter), streak], 2.0)


func _update_debug() -> void:
	if _debug == null or not _debug.visible:
		return
	var snap := state.snapshot()
	snap["phase"] = Phase.keys()[_phase]
	snap["user_team"] = "AWAY" if user_team == MatchState.AWAY else "HOME"
	snap["seed"] = rng.seed_value
	_debug.set_section("match", snap)
	if _pitch != null:
		var p := _pitch.to_dict()
		p["travel_time"] = snappedf(_pitch.travel_time, 0.001)
		_debug.set_section("pitch", p)
	if _contact != null:
		_debug.set_section("contact", _contact.to_dict())
	if _bip != null:
		_debug.set_section("flight", _bip.trajectory.to_dict())
		var f := _bip.fielding.to_dict()
		var candidates := _bip.fielding.candidates.duplicate()
		candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["time"] < b["time"])
		f["next_best"] = candidates.slice(1, 3).map(func(c: Dictionary) -> String: return "%s %.2fs" % [c["id"], c["time"]])
		_debug.set_section("fielding", f)
		if _play != null:
			_debug.set_section("runners", _play.runners.map(func(r: LivePlay.Runner) -> String: return "%s %s->%d s=%.1f%s%s" % [r.id, LivePlay.State.keys()[r.state], r.target, r.s, " forced" if r.forced else "", " retouch" if r.must_retouch else ""]))
		if _outcome != null:
			_debug.set_section("outcome", {"kind": _outcome.kind, "throws": _outcome.throws.map(func(leg: Dictionary) -> String: return "%s@%.2f" % [FieldLayout.base_name(leg["base"]), leg["arrival"]]), "runs": _outcome.runs, "outs": _outcome.outs.map(func(o: Dictionary) -> String: return "%s %s@%s" % [o["runner_id"], o["kind"], FieldLayout.base_name(o["base"])])})


func _timing_detail() -> String:
	if _contact == null or _contact.swing_type == SwingIntent.Type.NONE or not _release_grade.is_empty():
		return ""
	return "timing %+d ms" % roundi(_contact.timing_offset * 1000.0)


## Prompt text with {action} tokens; the HUD draws them as the player's own
## key or button icons.
func _field_prompt() -> String:
	if _waiting_for_break and _rush.active:
		return "%s    {move} or {pitch_primary} Start    {switch_fielder} Exit" % Rush.HINTS[_rush.rows.size()]
	if _waiting_for_break and _practicing:
		return "%s    {move} or {pitch_primary} Start    {switch_fielder} Back" % Practice.TIPS[_practice.mode]
	if _waiting_for_break:
		return "Hold {sprint} and move left to start    {switch_fielder} Back"
	if (_dive_drill or (_rush.active and _rush.rows.size() == Rush.DIVE)) and _live != null and not _live.is_secured():
		return "Keep sprinting left    {dive} Dive    {throw_base_1} Queue first just before the catch"
	if _live != null and not _live.is_secured() and (_live.wall_missed or _live.is_jumping(_live.controlled)):
		return ""
	if _live != null and _live.jump_available():
		return "{move} Get to the wall    Hold {show_play} + tap {dive} on gold to jump"
	if _play != null and _play.no_look_available():
		return "{throw_base_1} Relay to first    Hold {show_play} + tap {throw_base_1} on gold for a no-look"
	if _live == null or _live.is_secured():
		return "{move} Aim    {throw_ball} Throw    Hold {show_play}+{throw_ball} Power    {throw_base_1}{throw_base_2}{throw_base_3}{throw_base_4} Base"
	return "{move} Move   {sprint} Sprint   {dive} Dive   {show_play}+{dive} Block / leap   {switch_fielder} Switch   {throw_ball} Throw   {throw_base_1}{throw_base_2}{throw_base_3}{throw_base_4} Base"


func _hud_prompt_suffix() -> String:
	if _phase == Phase.GAME_OVER:
		return "{show_play} Rematch    {restart_match} Change teams"
	var role := "BATTING" if user_is_batting() else "PITCHING / FIELDING"
	var base := ""
	match _phase:
		Phase.PRE_PITCH, Phase.PITCH_FLIGHT:
			if user_is_batting():
				base = "Swing as the ring closes: {swing_contact} contact   {swing_power} power   {swing_bunt} bunt      {move} while swinging: aim, lift, chop\nBefore the pitch: {runner_advance} steal   {runner_retreat} call it off   (hold 1-2 for one runner)      {open_subs} pinch hit"
			else:
				base = "{move} aim   {pitch_prev}{pitch_next} pitch   {pitch_primary} start the meter      {pickoff} pickoff   {slide_step} slide step   {open_subs} pitching change"
		Phase.BALL_IN_PLAY:
			if _outcome != null:
				if _rush.active:
					return "{pitch_primary} Continue"
				return "{skip} Skip replay" if _replay_start >= 0.0 else "{skip} Skip"
			if user_is_batting():
				return "{runner_advance} Advance    {runner_retreat} Retreat    Hold a base to select"
			var exit_hint := "    {switch_side} Exit run" if _rush.active else "    {switch_side} End rep"
			return _field_prompt() + (exit_hint if _practicing and not _waiting_for_break else "")
	var assist := "Rookie assist %s {toggle_assist}" % ("ON" if tuning.rookie_assist else "OFF")
	return "%s\n%s      {switch_side} switch side   {toggle_debug} debug   {restart_match} restart   %s" % [base, role, assist]


## The marker tracks the edge. The arrow previews the full steering input.
func _show_stick_marker() -> Vector2:
	var stick := Input.get_vector(&"aim_left", &"aim_right", &"aim_down", &"aim_up")
	var half := Vector2(tuning.zone_half_width, (tuning.zone_top - tuning.zone_bottom) * 0.5)
	var tracking := stick.length() > 0.25
	_view.set_cursor(PitchResolver.zone_center(tuning) + stick * half, 0.092 if tracking else 0.05, 0.028 if tracking else 0.0, Color(1.0, 0.85, 0.2))
	_view.set_aim_preview(true, stick.x * tuning.stick_spray, stick.y)
	return stick


func _move_cursor(delta: float) -> void:
	var dir := Input.get_vector(&"aim_left", &"aim_right", &"aim_down", &"aim_up")
	_cursor += dir * CURSOR_SPEED * delta
	_cursor = _cursor.clamp(tuning.cursor_min, tuning.cursor_max)


# --- Steals ----------------------------------------------------------------

## The human orders a steal before the pitch: the runner on `base`, or with
## no base held every runner who has an open base ahead (lead runner first).
func _order_steal(base: int) -> void:
	var picked := PackedStringArray()
	for b in [2, 1]:
		if (base > 0 and b != base) or state.runner_on(b) == &"":
			continue
		if state.runner_on(b + 1) != &"" and not _steal_orders.has(b + 1):
			continue
		if not _steal_orders.has(b):
			_steal_orders[b] = _phase_time
			# The pitcher may read the lean and throw over.
			var windup_start := AI_PRE_PITCH_DELAY - WINDUP_TIME
			if _ai_pickoff_at < 0.0 and state.can_pickoff() and _phase_time + 0.3 < windup_start and rng.chance(tuning.ai_pickoff_read):
				_ai_pickoff_at = _phase_time + 0.3
				_ai_pickoff_base = b
		picked.append(_name(state.runner_on(b)))
	if picked.is_empty():
		_hud.show_callout("NO BASE TO STEAL", "", 0.8)
	else:
		_hud.show_callout("RUNNER GOING", "%s on the pitch · Q / LB to call it off" % " & ".join(picked), 1.4)


## At the release: the human's orders (a late order costs jump) or the AI's.
func _decide_steals() -> void:
	_steals.clear()
	if user_is_batting():
		var windup_start := AI_PRE_PITCH_DELAY - WINDUP_TIME
		for base: int in _steal_orders:
			var late := maxf(_steal_orders[base] - windup_start, 0.0)
			_steals[base] = Ratings.steal_jump(_player(state.runner_on(base)), tuning) + late + rng.randfn(0.0, tuning.steal_jump_sigma * 0.6)
	else:
		_steals = _ai_steal_plan.duplicate()
		if not _steals.is_empty():
			_hud.show_callout("RUNNER GOING!", "throw to the base he is stealing", 1.0)
	_steal_orders.clear()
	if not _steals.is_empty():
		_log({"steal": _steals.keys()})


func _steal_head(base: int, flight: float) -> float:
	var id := state.runner_on(base)
	var speed := Ratings.runner_speed(_player(id), tuning)
	return LivePlay.steal_head_start(speed, flight, _steals[base], tuning, BallInPlay.lead_for(state, id, tuning), _pitch.slide_step)


## Runners who were going still go after a pitch not put in play.
func _start_steal_play(bases_before: Array[StringName]) -> void:
	var still := {}
	for base: int in _steals:
		if bases_before[base - 1] != &"" and state.bases[base - 1] == bases_before[base - 1]:
			still[base] = _steals[base]
	if still.is_empty():
		return
	var bip := BallInPlay.create_steal(state, tuning, roster, still, _pitch.travel_time, _pitch.slide_step)
	if bip == null:
		return
	_bip = bip
	_play = bip.start_live(false, rng)
	_play.human_defense = not user_is_batting()
	_live = null
	_outcome = null
	_play_event_cursor = 0
	_play_done_at = -1.0
	_view.set_camera_mode(MatchView.CameraMode.FIELD)
	_view.set_cursor(Vector2.ZERO, 0.0, 0.0, Color.WHITE)
	_set_phase(Phase.BALL_IN_PLAY)
	_hud.show_prompt(_hud_prompt_suffix())


# --- Pickoffs and leads -----------------------------------------------------

## Everyone on base takes his lead; a runner about to steal leans farther.
func _show_leads() -> void:
	for base in [1, 2, 3]:
		var id := state.runner_on(base)
		if id == &"":
			continue
		var lean := _steal_orders.has(base) or _ai_steal_plan.has(base)
		_view.set_runner_off_base(id, base, BallInPlay.lead_for(state, id, tuning) + (tuning.lean_distance if lean else 0.0), false)


## The human pitcher throws over: to the base the stick points at, or the
## runner most likely to run.
func _human_pickoff() -> void:
	if not state.can_pickoff():
		_hud.show_callout("NO MORE PICKOFFS", "%d per batter" % content.rules.pickoff_limit, 1.0)
		return
	var base := ThrowAim.base_for(Input.get_vector(&"aim_left", &"aim_right", &"aim_down", &"aim_up"))
	if base < 1 or base > 3 or state.runner_on(base) == &"":
		base = _likely_stealer()
	if base == 0:
		return
	_start_pickoff(base)


## Lead runner with an open base ahead, else whoever is on base.
func _likely_stealer() -> int:
	for b in [2, 1]:
		if state.runner_on(b) != &"" and state.runner_on(b + 1) == &"":
			return b
	for b in [1, 2, 3]:
		if state.runner_on(b) != &"":
			return b
	return 0


func _start_pickoff(base: int) -> void:
	var leaning := _steal_orders.has(base) or _ai_steal_plan.has(base)
	var bip := BallInPlay.create_pickoff(state, tuning, roster, base, leaning, rng)
	if bip == null:
		_ai_pickoff_at = -1.0
		return
	state.record_pickoff_attempt(state.runner_on(base), tuning.pickoff_lead_shrink)
	_log({"pickoff": base, "leaning": leaning})
	_steal_orders.clear()
	_ai_steal_plan.clear()
	_ai_pickoff_at = -1.0
	_bip = bip
	_play = bip.start_live(false, rng)
	_play.human_defense = not user_is_batting()
	_live = null
	_outcome = null
	_play_event_cursor = 0
	_play_done_at = -1.0
	_hud.set_clock(-1.0)
	_hud.show_pitching(false)
	_view.set_camera_mode(MatchView.CameraMode.FIELD)
	_view.set_cursor(Vector2.ZERO, 0.0, 0.0, Color.WHITE)
	_hud.show_callout("PICKOFF THROW", "to %s" % FieldLayout.base_name(base), 0.8)
	_set_phase(Phase.BALL_IN_PLAY)
	_hud.show_prompt(_hud_prompt_suffix())


# --- Roster helpers ------------------------------------------------------

func _player(id: StringName) -> PlayerDef:
	return roster.player(id) if roster != null else null


func _club(team: int) -> TeamDef:
	return roster.teams[team] if roster != null else null


func _name(id: StringName) -> String:
	var p := _player(id)
	return p.display_name if p != null else String(id)


## Pitches the current pitcher throws.
func _repertoire() -> Array[PitchFamilyDef]:
	var p := _player(state.pitcher(state.fielding_team()))
	var list: Array[PitchFamilyDef] = []
	for f in content.pitches:
		if p == null or p.pitches.has(f.id):
			list.append(f)
	return list if not list.is_empty() else content.pitches


## The AI manages whichever side the human is not.
func _ai_pitching_change() -> void:
	if state.fielding_team() == user_team:
		return
	var reliever := AiManager.pitching_change(state, roster, tuning)
	if reliever != &"":
		state.substitute(state.fielding_team(), state.pitcher(state.fielding_team()), reliever)


func _announce_whos_on_first() -> void:
	var first := state.runner_on(1)
	var p := _player(first)
	var there := p != null and p.display_name == "Who"
	if there and not _who_on_first:
		var up := _name(state.current_batter())
		_hud.show_callout("WHO'S ON FIRST", "and %s is at the plate" % up if up in ["What", "I Don't Know"] else "naturally", 2.5)
	_who_on_first = there


# --- Substitutions ----------------------------------------------------------

## Pitching change when fielding, pinch hitter when batting.
func _open_sub_menu() -> void:
	_sub_options.clear()
	var club := _club(user_team)
	if club == null:
		return
	var pitching := state.fielding_team() == user_team
	var current := state.pitcher(user_team) if pitching else state.current_batter()
	_sub_options.append(current)
	if pitching:
		for id in club.bullpen:
			if state.can_substitute(user_team, current, id):
				_sub_options.append(id)
	else:
		for p in club.bench():
			if state.can_substitute(user_team, current, p.id):
				_sub_options.append(p.id)
	_hud.dugout.open(roster, state, tuning, user_team, _sub_options, _hud.gamepad)


func _process_sub_menu() -> void:
	if Input.is_action_just_pressed(&"switch_side"):
		# Global input already reset the pitch for the other side.
		_close_sub_menu()
		return
	if Input.is_action_just_pressed(&"open_subs"):
		_close_sub_menu()
		return
	var dx := int(Input.is_action_just_pressed(&"aim_right")) - int(Input.is_action_just_pressed(&"aim_left"))
	var dy := int(Input.is_action_just_pressed(&"aim_down")) - int(Input.is_action_just_pressed(&"aim_up"))
	if dx != 0 or dy != 0:
		_hud.dugout.navigate(dx, dy, _hud.gamepad)
		_view.sfx.play(&"ui_tick")
	if Input.is_action_just_pressed(&"pitch_primary") or Input.is_action_just_pressed(&"swing_contact"):
		var pick := _hud.dugout.choice()
		if pick != &"" and pick in _sub_options and state.substitute(user_team, _sub_options[0], pick):
			_view.sfx.play(&"ui_confirm")
			_close_sub_menu()
			_drain_events()
			_enter_pre_pitch()


func _close_sub_menu() -> void:
	_sub_options.clear()
	_hud.dugout.close()


func _now_usec() -> int:
	return Time.get_ticks_usec() - _paused_usec if use_wall_clock else _virtual_usec


## The game was paused this long (s): the wall clock skips it, so a pitch
## in the air when he paused is still in the air when he resumes.
func add_pause(seconds: float) -> void:
	_paused_usec += roundi(seconds * 1000000.0)
	_last_frame_usec = -1


## Leaves the match for the menu: nothing runs until the next start.
func stop_match() -> void:
	_leave_cage()
	_practicing = false
	_hud.practice_board.hide()
	_end_field()
	_before_drill = null
	_dive_drill = false
	_waiting_for_break = false
	state = null
	_hud.show_card([])
	_hud.show_prompt("")
	_hud.show_pitching(false)
	_hud.show_batting(false, [])


func is_running() -> bool:
	return state != null


func _tick_clock(delta: float) -> void:
	_virtual_usec += roundi(delta * 1000000.0)
	var now := _now_usec()
	if _last_frame_usec >= 0:
		_frame_interval = float(now - _last_frame_usec) / 1000000.0
	_last_frame_usec = now


func _end_field() -> void:
	_partner_index = -1
	_partner = null
	_shared_turns = 0
	_featured_player = null
	_feature_at = -1.0
	_response_at = -1.0
	_view.end_spotlight()
	_hud.show_prompt("")
	_hud.arcade.hide()
	_clear_play_input()
	_hit_stop = 0.0
	_replay_start = -1.0
	_view.clear_replay()
	_view.clear_field_ball()
	_hud.set_live_field(false)


func _set_phase(phase: Phase) -> void:
	_hud.arcade.clear_rematch()
	if _phase == Phase.BALL_IN_PLAY:
		_end_field()
	_phase = phase
	if _debug != null and _debug.visible:
		_debug.mark(Phase.keys()[phase])
	if OS.has_feature("web"):
		print("[sportball] ", Phase.keys()[phase].to_lower())
	_phase_time = 0.0
	if in_cage():
		return
	# Keep batting controls and the F / LT scouting hold through pitch flight.
	var batting := state != null and user_is_batting() and phase in [Phase.PRE_PITCH, Phase.PITCH_FLIGHT]
	var scouting: Array[PitchFamilyDef] = []
	if batting:
		scouting = _repertoire()
	_hud.show_batting(batting, scouting)
	if phase == Phase.BALL_IN_PLAY:
		if _before_drill == null:
			_hud.arcade.crowd(_show, false)
		_hud.set_live_field(true)
		_hud.update_live_field(_play, _live, _view.field_ball_position(), 0, &"")


func _log(entry: Dictionary) -> void:
	_input_log.append(entry)
	print("[play] ", entry)
