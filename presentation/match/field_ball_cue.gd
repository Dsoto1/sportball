extends Node2D
## A white ball with a dark rim and a short gold streak on the field shot.
## Keep the path in world space, so a tracking camera cannot leave a false
## trail behind a stationary ball. The HUD is on the layer above this one.

const INK := Color("101934")
const GOLD := Color("ffd662")
const RADIUS := 6.8  # At the game's 1600 x 900 design size.
const TRAIL_SECONDS := 0.085
const MAX_LENGTH := 54.0

var _times: Array[float] = []
var _points: Array[Vector3] = []
var _guide := false
var _feet: Vector3
var _target: Vector3
var _reach: float
var _until_glove := INF
var _leg := 0
var _world_radius := 0.0


func _init() -> void:
	visible = false


## A scheduled throw is still in the hand while the fielder winds up.
static func tracks(play: LivePlay) -> bool:
	if play.ball == LivePlay.Ball.FLIGHT:
		return play.time >= float(play.flight["release"])
	return play.ball == LivePlay.Ball.LOOSE or play.is_bobbling()


func clear() -> void:
	_guide = false
	visible = false
	_times.clear()
	_points.clear()


## An earlier timestamp means a replay or a new play. Each new throw
## begins at the hand, even if the receiver relayed it in one frame.
func track(t: float, point: Vector3, world_radius: float, leg: int) -> void:
	_guide = false
	if _leg != leg or (not _times.is_empty() and t < _times.back()):
		clear()
	while not _times.is_empty() and t - _times[0] > TRAIL_SECONDS:
		_times.pop_front()
		_points.pop_front()
	if not _times.is_empty() and t == _times.back():
		_points[-1] = point
	else:
		_times.append(t)
		_points.append(point)
	_leg = leg
	_world_radius = world_radius
	visible = true
	queue_redraw()


## Reproject the chase line every frame so the arrow stays on the grass.
func guide(feet: Vector3, target: Vector3, reach: float, until_glove: float = INF) -> void:
	_guide = true
	_feet = feet
	_target = target
	_reach = reach
	_until_glove = until_glove


func _draw_guide(camera: Camera3D) -> void:
	if camera.is_position_behind(_target) or camera.is_position_behind(_feet):
		return
	var at := camera.unproject_position(_feet)
	var to := camera.unproject_position(_target)
	var distance := at.distance_to(to)
	var set_feet := _feet.distance_to(_target) <= _reach
	var color := Color("62ffbd") if set_feet else GOLD
	if distance > 56:
		var axis := at.direction_to(to)
		var wing := axis.orthogonal() * 8
		var tip := at + axis * 42
		var tail := tip - axis * 11
		for k in mini(18, int((distance - 58) / 18)):
			draw_circle(tip + axis * (14 + k * 18), 2.6, Color(color, 0.82), true, -1, true)
		var chevron := PackedVector2Array([tail + wing, tip, tail - wing])
		draw_polyline(chevron, INK, 8, true)
		draw_polyline(chevron, color, 4, true)
	draw_set_transform(to, 0.0, Vector2(1.0, 0.55))
	# An outer ring meets the marker at the start of the transfer window.
	if _until_glove > 0.0 and _until_glove < 1.0:
		var radius := 19.0 + 38.0 * maxf(0.0, _until_glove - LivePlay.PERFECT_TRANSFER_WINDOW)
		var close := _until_glove <= LivePlay.PERFECT_TRANSFER_WINDOW
		if close:
			draw_circle(Vector2.ZERO, 17, Color(color, 0.55), true, -1, true)
		else:
			draw_arc(Vector2.ZERO, radius, 0, TAU, 48, INK, 5, true)
			draw_arc(Vector2.ZERO, radius, 0, TAU, 48, Color.WHITE, 2.5, true)
	draw_arc(Vector2.ZERO, 19, 0, TAU, 32, INK, 7, true)
	draw_arc(Vector2.ZERO, 19, 0, TAU, 32, color, 4, true)
	draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	if _points.is_empty():
		return
	var camera := get_viewport().get_camera_3d()
	var ball := _points[-1]
	if camera == null or camera.is_position_behind(ball):
		return
	if _guide:
		_draw_guide(camera)
	var p := camera.unproject_position(ball)
	var edge := ball + camera.global_basis.x * _world_radius
	var actual := p.distance_to(camera.unproject_position(edge))
	var radius := maxf(RADIUS, actual)
	_draw_tail(camera, p, radius)
	# At close range let the spinning ball's own seams and lighting show.
	var fill := 1.0 - smoothstep(RADIUS * 0.6, RADIUS * 1.25, actual)
	if fill > 0.0:
		draw_circle(p, radius, Color(Color.WHITE, fill), true, -1.0, true)
	draw_arc(p, radius + 0.8, 0.0, TAU, 32, INK, 2.0, true)


func _draw_tail(camera: Camera3D, head: Vector2, radius: float) -> void:
	var points := PackedVector2Array([head])
	var colors := PackedColorArray([Color.WHITE])
	var length := 0.0
	for i in range(_points.size() - 2, -1, -1):
		if camera.is_position_behind(_points[i]):
			break
		var at := camera.unproject_position(_points[i])
		var gap := points[-1].distance_to(at)
		if gap < 0.5:
			continue
		points.append(points[-1].move_toward(at, MAX_LENGTH - length))
		length += gap
		var age := (_times[-1] - _times[i]) / TRAIL_SECONDS
		var fade := maxf(age, length / MAX_LENGTH)
		colors.append(Color(GOLD, clampf(1.0 - fade, 0.0, 1.0)))
		if length >= MAX_LENGTH:
			break
	if length > radius:
		draw_polyline_colors(points, colors, 4.0, true)
