extends Node2D
## A white ball with a dark rim and a short gold streak on the field shot.
## Keep the path in world space, so a tracking camera cannot leave a false
## trail behind a stationary ball. The HUD is on the layer above this one.

const INK := Color("101934")
const GOLD := Color("ffd662")
const RADIUS := 5.0  # At the game's 1600 x 900 design size.
const TRAIL_SECONDS := 0.085
const MAX_LENGTH := 54.0

var _times: Array[float] = []
var _points: Array[Vector3] = []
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
	visible = false
	_times.clear()
	_points.clear()


## An earlier timestamp means a replay or a new play. Each new throw
## begins at the hand, even if the receiver relayed it in one frame.
func track(t: float, point: Vector3, world_radius: float, leg: int) -> void:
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


func _draw() -> void:
	if _points.is_empty():
		return
	var camera := get_viewport().get_camera_3d()
	var ball := _points[-1]
	if camera == null or camera.is_position_behind(ball):
		return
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
