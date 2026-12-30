extends SceneTree
## Stills of the arcade effects, driven straight through the match view
## and HUD (the match loop is paused once the first batter is set):
##   godot --path . --resolution 1600x900 -s res://tools/arcade_fx_shot.gd -- <out_dir> [trails] [k] [flames]
## trails: every pitch family's trail mid-flight, from the batter's view
##         (`<family>_bat.png`) and over the pitcher's shoulder (`_pitch.png`);
## k:      the strikeout stamp swinging and looking, through its slam;
## flames: the batter's bat on fire (2 and 3 straight hits), from the
##         pitcher's view and the batter's, and mid-swing.
## barrel:  a barreled ball: the swing, the impact burst and
##         the slow motion off the bat (frames, and the game speed each
##         frame printed as BARREL lines).
## With no kind given, trails, k and flames. `only:slider,curveball` limits the trails
## to those pitches.

var _out := ""
var _kinds: Array = []
var _director: Node
var _frames := 0
var _queue: Array = []  # [frames to wait after it, Callable]
var _wait := 0
var _waiting_on_bat := false
var _closing := false
var _ready_at := -1
var _only: PackedStringArray = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	for a: String in args:
		if a.begins_with("only:"):
			_only = a.substr(5).split(",")
	for k in ["trails", "k", "flames", "barrel"]:
		if args.has(k):
			_kinds.append(k)
	if _kinds.is_empty():
		_kinds = ["trails", "k", "flames"]
	root.add_child(load("res://app/main.tscn").instantiate())


func _process(_d: float) -> bool:
	if _closing:
		return true
	_frames += 1
	if _director == null:
		_director = root.get_node_or_null("Main/MatchDirector")
		return false
	if _ready_at < 0:
		if _frames == 20:
			var press := InputEventAction.new()
			press.action = &"swing_contact"
			press.pressed = true
			Input.parse_input_event(press)
		if _frames == 23:
			var release := InputEventAction.new()
			release.action = &"swing_contact"
			release.pressed = false
			Input.parse_input_event(release)
		if _frames > 30 and _director.state != null and _director.current_phase() == MatchDirector.Phase.PRE_PITCH and not _director._view.batter_busy():
			_ready_at = _frames
			_director.set_process(false)
			_director._hud.show_callout("", "", 0.0)
			_director._hud.show_prompt("")
			_plan()
		return false
	if _waiting_on_bat:
		if not _director._view.bat_reached_ball():
			return false
		_waiting_on_bat = false
	if _wait > 0:
		_wait -= 1
		return false
	if _queue.is_empty():
		var main := root.get_node_or_null("Main")
		if main != null:
			_closing = true
			main.queue_free()
			return false
		return true
	var step: Array = _queue.pop_front()
	_wait = step[0]
	(step[1] as Callable).call()
	return false


func _then(frames: int, what: Callable) -> void:
	_queue.append([frames, what])


func _shot(name: String) -> void:
	_then(0, func() -> void:
		root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
		print("saved ", name))


func _plan() -> void:
	var view: MatchView = _director._view
	var hud: MatchHud = _director._hud
	var content: ContentLibrary = _director.content
	if "trails" in _kinds:
		for family: PitchFamilyDef in content.pitches:
			if not _only.is_empty() and not String(family.id) in _only:
				continue
			for mode in [MatchView.CameraMode.BAT, MatchView.CameraMode.PITCH]:
				var f := family
				var m: int = mode
				_then(12, func() -> void: view.set_camera_mode(m))
				_then(2, func() -> void:
					var intent := PitchIntent.new(f.id, PitchResolver.zone_center(_director.tuning) + Vector2(0.08, 0.05), 0.0)
					var pitch := PitchResolver.resolve(intent, f, _director.tuning, MatchRng.new(3))
					view.show_pitch(pitch, pitch.travel_time * (0.62 if m == MatchView.CameraMode.BAT else 0.4), f.tell_color, f.tell_trail, f))
				_shot("%s_%s" % [f.id, "bat" if m == MatchView.CameraMode.BAT else "pitch"])
		_then(1, func() -> void:
			view._pitch_trail.hide_trail()
			for ghost: MeshInstance3D in view._trail:
				ghost.visible = false)
	if "k" in _kinds:
		_then(4, func() -> void:
			view.set_camera_mode(MatchView.CameraMode.PITCH)
			view.strikeout_moment(PitchResolver.zone_center(_director.tuning), Color(0.9, 0.2, 0.25))
			hud.show_strikeout(false, MenuStyle.GOLD, Color.WHITE, "SWINGING · 4 K TODAY"))
		for i in [0, 2, 4, 8, 20]:
			var at: int = i
			_then(at if at == 0 else 2, func() -> void: pass)
			_shot("k_swinging_%02d" % at)
		_then(60, func() -> void: pass)
		_then(12, func() -> void: hud.show_strikeout(true, Color(0.4, 0.75, 1.0), Color.WHITE))
		_shot("k_looking")
	if "barrel" in _kinds:
		_then(20, func() -> void: view.set_camera_mode(MatchView.CameraMode.BAT))
		_then(0, func() -> void:
			hud.set_live_field(true)
			view.swing_bat(true, PitchResolver.zone_center(_director.tuning))
			_waiting_on_bat = true)
		_then(0, func() -> void:
			# What the match loop does for a barrel (MatchDirector
			# _show_contact_feedback): burst and punch, slow motion.
			view.contact_feedback(PitchResolver.zone_center(_director.tuning), ContactFeedback.Tier.SWEET)
			_director._slow_motion(MatchDirector.SLOWMO_TIME, MatchDirector.SLOWMO_SCALE)
			_director.set_process(true))
		for i in 24:
			var n: int = i
			_then(0, func() -> void:
				print("BARREL frame %d time_scale %.3f" % [n, Engine.time_scale]))
			if n % 3 == 0:
				_shot("barrel_%02d" % n)
			_then(1, func() -> void: pass)
		_then(0, func() -> void:
			_director.set_process(false)
			hud.set_live_field(false))
	if "flames" in _kinds:
		for streak in [2, 3]:
			var s: int = streak
			_then(2, func() -> void:
				view.set_camera_mode(MatchView.CameraMode.PITCH)
				view.set_hot_streak(s))
			_then(40, func() -> void: pass)
			_shot("flames_%d_pitch" % s)
			_then(2, func() -> void: view.set_camera_mode(MatchView.CameraMode.BAT))
			_then(40, func() -> void: pass)
			_shot("flames_%d_bat" % s)
		_then(2, func() -> void:
			view.set_camera_mode(MatchView.CameraMode.PITCH)
			view.swing_bat(true))
		for i in 4:
			_then(3, func() -> void: pass)
			_shot("flames_swing_%d" % i)
