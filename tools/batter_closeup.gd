extends SceneTree
## Close-up shots of the batter (kit, helmet, grip) and a fielder from
## around the plate, with the match running behind. Needs a display:
##   godot --path . --resolution 800x800 --fixed-fps 60 -s res://tools/batter_closeup.gd -- /tmp/shots [swing [style]]
## Pass `swing` for a swing sequence from the pitcher's side instead of
## stills around his stance: stance, load (a fake windup), stride (a fake
## pitch), then the swing through contact to the finish. A style
## (BattingStyles.ORDER) overrides the batter's own. Pass `flip` as the
## style argument's neighbour (swing <style> flip) to barrel it and watch
## the bat flip after contact, `pitcher` to watch from the mound, or
## `chest` or `rear` for the swing from the book's camera angles,
## `sideline` for the on-deck batter and the dugouts,
## `umpire` for the home-plate umpire's set and strike call,
## `walkup` for the next batter walking into the box,
## `strike` for his reaction to a called strike,
## `bunt` to square around and bunt instead of swinging,
## `slowmo` for the whip from the press to contact at quarter speed.
## `style:<name>` overrides the batter's style for the stills too;
## `hands` frames the grip tight instead of the whole batter.
const AROUND := [0, 1, 2, 3]
const SWING_FROM := Vector3(3.2, 1.3, -1.4)
## Frames (at 60 fps) of the sequence: windup from WINDUP_FROM, the pitch
## from PITCH_FROM, the press at PRESS; shots saved at SHOTS.
const WINDUP_FROM := 60
const PITCH_FROM := 120
const PRESS := 136
const SHOTS := [70, 104, 132, 137, 140, 146, 160]
## With `umpire`: the umpire's set and a called strike (shot frames,
## the call pressed at 90), from the mound side then from first base.
const UMP_SHOTS := [80, 100, 115, 130, 150, 175, 200]
## With `walkup`: a new batter walking up into the box (no pitch).
const WALKUP_SHOTS := [61, 80, 98, 116, 134, 152, 175, 240]
## With `strike`: a called strike at the press, his reaction to it.
const STRIKE_SHOTS := [134, 170, 205, 240, 275, 310, 345, 380]
## With `bunt`: squaring around from the press, held squared.
const BUNT_SHOTS := [132, 138, 142, 146, 150, 156, 166]
var _out := ""
var _frames := 0
var _cam: Camera3D
var _view: MatchView
var _shot := 0
var _swing := false
var _style: StringName = &""
var _flip := false
const FLIP_SHOTS := [140, 150, 160, 172, 186, 205, 230]
## With `slowmo`: from the press to just past contact at quarter speed.
const SLOWMO_SHOTS := [132, 137, 139, 141, 143, 145, 147, 150, 156]


func _initialize() -> void:
	_out = OS.get_cmdline_user_args()[0]
	_swing = OS.get_cmdline_user_args().size() > 1 and OS.get_cmdline_user_args()[1] == "swing"
	if _swing and OS.get_cmdline_user_args().size() > 2:
		_style = StringName(OS.get_cmdline_user_args()[2])
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("style:"):
			_style = StringName(a.substr(6))
	_flip = OS.get_cmdline_user_args().has("flip")
	root.add_child(load("res://app/main.tscn").instantiate())


func _process(_d: float) -> bool:
	_frames += 1
	if _view == null:
		_view = root.get_node_or_null("Main/MatchView")
		if _view != null and not OS.get_cmdline_user_args().has("walkup"):
			# Inspect the actual waiting stance, after the entrance animation.
			_view._walkup_until = -1.0
		var hud: Control = root.get_node_or_null("Main/UI/MatchHud")
		if hud != null:
			hud.visible = false
		return false
	if _cam == null:
		_cam = Camera3D.new()
		_cam.fov = 40.0
		_view.add_child(_cam)
		_cam.make_current()
	if _frames < 60:
		return false
	var batter: ActorView = _view._runners.get(_view._batter_id)
	var at := batter.global_position if batter != null else Vector3.ZERO
	if _swing:
		return _swing_sequence(at)
	if batter != null and _style != &"":
		batter.style = _style
	var want_left := OS.get_cmdline_user_args().has("lefty")
	if batter != null and (want_left or OS.get_cmdline_user_args().has("righty")) and _view._bats_left != want_left:
		# The other box, as the match places a hitter who bats that way.
		_view._bats_left = want_left
		batter.set_lefty(want_left)
		batter.position = _view._batter_spot()
		batter.face(batter.position + (Vector3.LEFT if want_left else Vector3.RIGHT))
		at = batter.global_position
	# Nothing between the camera and the batter.
	for f: Node3D in _view._fielders:
		if f.global_position.distance_to(at) < 4.0:
			f.visible = false
	for n: Node in _view.get_children():
		if n is Node3D and n.name.begins_with("Umpire"):
			(n as Node3D).visible = false
	if _shot >= AROUND.size():
		return true
	# From the pitcher, square to his chest (the plate side), from his back
	# side, and high from behind the plate: relative to how he stands.
	var fwd := -batter.global_transform.basis.z if batter != null else Vector3.FORWARD
	fwd = Vector3(fwd.x, 0.0, fwd.z).normalized()
	var side := -1.0 if _view._bats_left else 1.0
	var around := [Vector3(0.9 * side, 1.5, -3.0), fwd * 3.0 + Vector3(0, 1.3, 0), -fwd * 2.8 + Vector3(0, 1.5, -1.0), Vector3(-0.6 * side, 2.6, 3.4)]
	_cam.position = at + around[_shot]
	_cam.look_at(at + Vector3(0, 1.2, 0))
	_cam.near = 0.05
	if OS.get_cmdline_user_args().has("hands") and batter != null:
		# Tight on the grip from three sides.
		var g := batter.grip_position()
		var b := batter.global_transform.basis
		var views := [-b.z, b.x, -b.x - b.z]
		_cam.position = g + (views[_shot] as Vector3).normalized() * 0.5 + Vector3.UP * 0.08
		_cam.look_at(g, Vector3.UP)
	if _frames % 6 == 3:
		root.get_texture().get_image().save_png(_out.path_join("batter_%d.png" % _shot))
		_shot += 1
	return false


## Fakes a windup and a pitch so he loads and strides, presses swing, and
## saves frames from his stance to his finish.
func _swing_sequence(at: Vector3) -> bool:
	# Face him whichever side he bats from (or watch from the pitcher).
	var from := SWING_FROM * Vector3(-1.0 if _view._bats_left else 1.0, 1.0, 1.0)
	if OS.get_cmdline_user_args().has("pitcher"):
		from = Vector3(0.9 if _view._bats_left else -0.9, 1.4, -3.4)
	var batter: ActorView = _view._runners.get(_view._batter_id)
	var want_left := OS.get_cmdline_user_args().has("lefty")
	if batter != null and (want_left or OS.get_cmdline_user_args().has("righty")) and _view._bats_left != want_left:
		_view._bats_left = want_left
		batter.set_lefty(want_left)
		batter.position = _view._batter_spot()
		batter.face(batter.position + (Vector3.LEFT if want_left else Vector3.RIGHT))
		at = batter.global_position
	# The book's views (docs/swing_mechanics_refs): "chest" square to his
	# chest from across the plate (Fig. 1-1, 2-14), "rear" from behind him
	# toward the pitcher (Fig. 2-15).
	if batter != null and (OS.get_cmdline_user_args().has("chest") or OS.get_cmdline_user_args().has("rear")):
		var fwd := -batter.global_transform.basis.z
		fwd = Vector3(fwd.x, 0.0, fwd.z).normalized()
		if OS.get_cmdline_user_args().has("chest"):
			from = fwd * 3.0 + Vector3(0, 0.2, 0)
		else:
			from = Vector3(0, 0.35, 2.6) - fwd * 1.0
		# Only him: no guides, catcher or umpire in the way.
		for n: Node3D in [_view._zone, _view._timing_ring, _view._aim]:
			if n != null:
				n.visible = false
		for f: Node3D in _view._fielders:
			if f.global_position.distance_to(at) < 4.0:
				f.visible = false
	_cam.position = at + from
	_cam.look_at(at + Vector3(0, 1.05, 0))
	if OS.get_cmdline_user_args().has("hands") and batter != null:
		# Tight on both hands through the swing, from his chest side.
		var mid := (batter.grip_position() + batter.hand_position()) * 0.5
		var chest := -batter.global_transform.basis.z
		_cam.position = mid + Vector3(chest.x, 0.0, chest.z).normalized() * 1.1 + Vector3(0, 0.15, 0)
		_cam.look_at(mid)
	if batter != null and _style != &"":
		batter.style = _style
	if not OS.get_cmdline_user_args().has("walkup"):
		# (The match opens with the leadoff man walking up; skip it.)
		_view._walkup_until = -1.0
	if OS.get_cmdline_user_args().has("sideline") and _view._on_deck != null:
		# The on-deck batter warming up (four times, 3 s apart), then each
		# dugout's rail.
		var deck: ActorView = _view._on_deck
		var shot := (_frames - 60) / 180 + (4 if OS.get_cmdline_user_args().has("dugouts") else 0)
		if shot >= 6:
			return true
		if shot < 4:
			_cam.position = deck.global_position + Vector3(0.0, 1.4, 0.0) - deck.global_position.normalized() * 3.6
			_cam.look_at(deck.global_position + Vector3(0, 1.0, 0))
		else:
			var dug: Node3D = _view._stadium.find_children("Dugout_*", "", true, false)[shot - 4]
			_cam.global_position = dug.global_transform * Vector3(0.0, 1.6, -7.5)
			_cam.look_at(dug.global_transform * Vector3(0.0, 0.8, 0.8))
		if (_frames - 60) % 180 == 170:
			root.get_texture().get_image().save_png(_out.path_join("side_%d.png" % shot))
		return false
	if OS.get_cmdline_user_args().has("umpire") and _view._umpire != null:
		# The umpire from the mound side and from first base: his set, then
		# a called strike.
		var ump: ActorView = _view._umpire
		var side := 1.0 if (_frames / 400) % 2 == 0 else 0.0
		_cam.position = ump.global_position + (Vector3(0.0, 1.4, -3.6) if side > 0.0 else Vector3(3.4, 1.3, 0.0))
		_cam.look_at(ump.global_position + Vector3(0, 0.95, 0))
		if _frames == 90 or _frames == 490:
			_view.umpire_call_strike()
		var shot := _frames % 400
		if shot in UMP_SHOTS:
			root.get_texture().get_image().save_png(_out.path_join("ump_%d_%d.png" % [_frames / 400, UMP_SHOTS.find(shot)]))
		return _frames > 400 + UMP_SHOTS[-1]
	if OS.get_cmdline_user_args().has("walkup"):
		# A new batter walks up into the box; no pitch. Wide, from the
		# mound side, so the whole walk is in frame.
		_cam.position = at + Vector3(0.0, 2.2, -6.5)
		_cam.look_at(at + Vector3(0, 0.9, 0))
		if _frames == WINDUP_FROM:
			_view._walkup_until = _view._view_clock + BaseballMoves.WALKUP_TIME
		var walker: ActorView = _view._runners.get(_view._batter_id)
		if walker != null and _frames % 20 == 1:
			var sk: Skeleton3D = walker._skeleton
			print("WALK f=%d pelvis %s spot %s" % [_frames, (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("pelvis")).origin).snapped(Vector3.ONE * 0.01), walker.global_position.snapped(Vector3.ONE * 0.01)])
		if _frames in WALKUP_SHOTS:
			root.get_texture().get_image().save_png(_out.path_join("walkup_%d.png" % WALKUP_SHOTS.find(_frames)))
		return _frames > WALKUP_SHOTS[-1]
	if _frames >= WINDUP_FROM and _frames < PITCH_FROM:
		_view._windup = float(_frames - WINDUP_FROM) / (PITCH_FROM - WINDUP_FROM)
	elif _frames >= PITCH_FROM:
		_view._windup = -1.0
		_view._pitch_u = minf(float(_frames - PITCH_FROM) / (PRESS - PITCH_FROM), 1.0)
	var bunt := OS.get_cmdline_user_args().has("bunt")
	var strike := OS.get_cmdline_user_args().has("strike")
	if _frames == PRESS:
		if strike:
			_view.batter_react_strike()
		elif bunt:
			_view.bunt_bat()
		else:
			_view.swing_bat()
	var shots: Array = FLIP_SHOTS if _flip else SHOTS
	if bunt:
		shots = BUNT_SHOTS
	if strike:
		shots = STRIKE_SHOTS
	if OS.get_cmdline_user_args().has("launch"):
		# Every frame from the press to contact.
		shots = [PRESS - 1, PRESS, PRESS + 1, PRESS + 2, PRESS + 3, PRESS + 4, PRESS + 5]
	if OS.get_cmdline_user_args().has("slowmo"):
		# Quarter speed from just before the press: the whip, frame by frame.
		Engine.time_scale = 0.25 if _frames >= PRESS - 1 else 1.0
		shots = SLOWMO_SHOTS
	if _flip and _frames == PRESS + 4:
		_view.contact_feedback(Vector2(0.0, 0.8), ContactFeedback.Tier.SWEET)
	if _flip and _frames == PRESS + 18:
		_view._toss_bat()
	if shots.has(_frames):
		root.get_texture().get_image().save_png(_out.path_join("swing_%d.png" % _shot))
		_shot += 1
	return _shot >= shots.size()
