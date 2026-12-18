extends Control
## The top-right field. Between pitches, show occupancy and the lead
## runner's speed. Once the ball moves, plot the actual play and orders.

const HALF := 43.0  # pixels from the mound to first
const REACH := 146.0  # home to the wall
const TARGET := Color("74ffdc")
const BASES := ["AUTO", "1B", "2B", "3B", "HOME"]

var bases: Array[StringName] = [&"", &"", &""]
var lead_speed := -1
var play: LivePlay
var chase: LiveFielding
var ball_pos := Vector3.ZERO
var aim := 0
var selected: StringName = &""


func set_live(active: bool) -> void:
	play = null
	chase = null
	var dims := Vector2(248, 214) if active else Vector2(216, 176)
	offset_left = -dims.x - 24.0
	offset_right = -24.0
	offset_top = 18.0
	offset_bottom = 18.0 + dims.y
	visible = not active  # wait for live positions; no map on a home run
	queue_redraw()


func set_play(current: LivePlay, live: LiveFielding, ball: Vector3, target: int, runner_id: StringName) -> void:
	play = current
	chase = live
	ball_pos = ball
	aim = target
	selected = runner_id
	visible = play != null
	queue_redraw()


func set_state(state: MatchState, roster: MatchRoster) -> void:
	bases = state.bases.duplicate()
	lead_speed = -1
	for b in [2, 1, 0]:
		if bases[b] != &"" and roster != null:
			var p := roster.player(bases[b])
			if p != null:
				lead_speed = p.speed
			break
	queue_redraw()


## A wedge from `home` out to `r` across fair territory.
static func _fan(home: Vector2, r: float, steps: int = 24) -> PackedVector2Array:
	var pts := PackedVector2Array([home])
	for i in steps + 1:
		var ang := deg_to_rad(-135.0 + 90.0 * i / steps)
		pts.append(home + Vector2(cos(ang), sin(ang)) * r)
	return pts


func _draw() -> void:
	MatchHud.draw_hud_panel(self, Rect2(Vector2.ZERO, size), MatchHud.PANEL, MatchHud.RIM)
	var home := Vector2(size.x * 0.5, size.y - 22.0)
	var a := HALF if play != null else 38.0
	var reach := REACH if play != null else size.y - 52.0
	var first := home + Vector2(a, -a)
	var second := home + Vector2(0, -2.0 * a)
	var third := home + Vector2(-a, -a)
	var mid := home + Vector2(0, -a)
	draw_colored_polygon(_fan(home, reach), Color(0.12, 0.36, 0.18))
	draw_arc(home, reach - 3.0, deg_to_rad(-135.0), deg_to_rad(-45.0), 24, Color(0.55, 0.4, 0.27), 5.0, true)
	draw_colored_polygon(_fan(home, a * 2.0 * 1.12), Color(0.66, 0.45, 0.29))
	var inset := 0.72
	draw_colored_polygon(PackedVector2Array([mid + (home - mid) * inset, mid + (first - mid) * inset, mid + (second - mid) * inset, mid + (third - mid) * inset]), Color(0.17, 0.46, 0.23))
	draw_circle(mid + Vector2(0, 2), 5.0, Color(0.66, 0.45, 0.29))
	for side: float in [-1.0, 1.0]:
		draw_line(home, home + Vector2(side, -1.0).normalized() * reach, Color(1, 1, 1, 0.85), 1.5, true)
	draw_polyline(PackedVector2Array([home, first, second, third, home]), Color(1, 1, 1, 0.45), 1.0, true)
	var spots := [first, second, third]
	for i in 3:
		var p: Vector2 = spots[i]
		var on := play == null and bases[i] != &""
		var k := 9.0 if on else 6.5
		var d := PackedVector2Array([p + Vector2(0, -k), p + Vector2(k, 0), p + Vector2(0, k), p + Vector2(-k, 0)])
		draw_colored_polygon(d, MatchHud.GOLD if on else Color.WHITE)
		if on:
			var loop := d.duplicate()
			loop.append(d[0])
			draw_polyline(loop, MatchHud.NAVY, 1.5, true)
	draw_colored_polygon(PackedVector2Array([home + Vector2(-5, -3), home + Vector2(5, -3), home + Vector2(5, 2), home + Vector2(0, 5), home + Vector2(-5, 2)]), Color.WHITE)
	if play != null:
		_draw_live()
	elif lead_speed >= 0:
		var font := MatchHud.DISPLAY_FONT
		var at := Vector2(size.x - 34.0, size.y - 30.0)
		draw_circle(at, 17.0, Color(MenuStyle.DEEP, 0.95))
		draw_arc(at, 17.0, 0.0, TAU, 28, MatchHud.GOLD, 2.0, true)
		var t := str(lead_speed)
		var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		draw_string(font, at + Vector2(-w * 0.5, 7), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
		draw_string(MenuStyle.body(700), at + Vector2(-11, -21), "SPD", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, MatchHud.GOLD)


## Keep the diamond to scale so runners cross the bags exactly. Compress
## only the outfield, with this park's wall mapped to the edge of the fan.
func project(pos: Vector3) -> Vector2:
	var home := Vector2(size.x * 0.5, size.y - 22.0)
	var flat := Vector2(pos.x, pos.z)
	var second := FieldLayout.BASE_DISTANCE * sqrt(2.0)
	var dist := flat.length()
	var radius := dist / second * (2.0 * HALF)
	if dist > second:
		var fence := FieldLayout.fence_distance(FieldLayout.spray_angle_of(pos), play.tuning)
		radius = lerpf(2.0 * HALF, REACH, clampf(inverse_lerp(second, fence, dist), 0.0, 1.0))
	var at := home + flat.normalized() * radius
	return at.clamp(Vector2(20, 37), size - Vector2(20, 14))


func _draw_live() -> void:
	var ball := project(ball_pos)
	if not play.is_done():
		_draw_throw_route(ball)
	for runner in play.runners:
		if runner.state == LivePlay.State.OUT or runner.state == LivePlay.State.SCORED:
			continue
		_draw_runner(runner)
	if play.human_defense:
		if play.ball == LivePlay.Ball.HELD:
			_ring(project(play.holder_pos), 10.0, MenuStyle.GOLD)
		elif play.ball == LivePlay.Ball.LOOSE and chase != null and chase.controlled >= 0:
			_ring(project(chase.positions[chase.controlled]), 10.0, MenuStyle.GOLD)
	draw_circle(ball, 6, MenuStyle.DEEP, true, -1.0, true)
	draw_circle(ball, 4.5, Color.WHITE, true, -1.0, true)
	var caption := order_label()
	if caption != "":
		var color := TARGET
		if play.no_look_available() and not play.no_look_queued():
			_draw_relay_meter()
			if play.no_look_ready():
				color = MenuStyle.GOLD
		draw_string(MenuStyle.HEAD_FONT, Vector2(0, 25), caption, HORIZONTAL_ALIGNMENT_CENTER, size.x, 23, color)


## Include the windup so a short toss still gives time to anticipate the
## catch. Gold marks the final window, which can't start before release.
func _draw_relay_meter() -> void:
	var arrival: float = play.flight["arrival"]
	var air_time: float = arrival - play.flight["release"]
	var duration := maxf(air_time + play.windup, 0.001)
	var progress := clampf(1.0 - (arrival - play.time) / duration, 0.0, 1.0)
	var track := Rect2(28, 31, size.x - 56, 6)
	var window := track.size.x * minf(play.tuning.no_look_window, air_time) / duration
	var fill := track.size.x * progress
	draw_rect(track.grow(2.0), MenuStyle.DEEP)
	draw_rect(track, MenuStyle.BLUE)
	draw_rect(Rect2(track.position, Vector2(fill, track.size.y)), TARGET)
	draw_rect(Rect2(track.end.x - window, track.position.y, window, track.size.y), MenuStyle.GOLD)
	draw_rect(Rect2(track.position.x + fill - 2, track.position.y - 3, 4, track.size.y + 6), Color.WHITE)


## Solid to the current receiver, dashed for the next throw. A queued
## throw overrides the stick preview. Zero means "best play", not home.
func _draw_throw_route(ball: Vector2) -> void:
	var source := ball
	if play.ball == LivePlay.Ball.FLIGHT:
		var base: int = play.flight["base"]
		source = project(play.covers[base])
		draw_line(ball, source, Color.WHITE, 2.0, true)
		_ring(source, 6.0 if base == LivePlay.CUTOFF else 10.0, Color.WHITE)
	var queued := play.queued_throw_base()
	var target := queued if queued >= 0 else aim
	if target > 0:
		var bag := project(FieldLayout.base_position(target))
		_ring(bag, 14.0, TARGET)
		if queued > 0 and source.distance_to(bag) > 14.0:
			draw_dashed_line(source, bag.move_toward(source, 14.0), TARGET, 2.5, 5.0)


func order_label() -> String:
	if play == null or play.is_done():
		return ""
	if not play.human_defense:
		return _runner_order()
	var order := _throw_order()
	if play.no_look_queued():
		return order + "  ·  NO LOOK"
	if play.no_look_ready():
		return order + "  ·  NOW"
	if play.ball == LivePlay.Ball.FLIGHT and play.flight.has("no_look"):
		return order + "  ·  " + String(play.flight["no_look"]).to_upper()
	return order


func _throw_order() -> String:
	var queued := play.queued_throw_base()
	var in_flight := play.ball == LivePlay.Ball.FLIGHT
	if queued == LivePlay.AUTO_THROW:
		return "AUTO THROW"
	if queued > 0:
		var receiver: int = play.flight["base"] if in_flight else play.holder_cover
		if receiver == LivePlay.CUTOFF:
			return "RELAY  " + BASES[queued]
		return ("NEXT  " if in_flight else "QUEUED  ") + BASES[queued]
	if aim > 0:
		return "AIM  " + BASES[aim]
	if in_flight:
		return "THROW  " + BASES[play.flight["base"]]
	if play.ball == LivePlay.Ball.HELD:
		return "PICKUP" if play.is_bobbling() else "BALL IN HAND"
	if chase != null and chase.controlled >= 0:
		return "FIELDING  ·  " + String(chase.fielders[chase.controlled].id).to_upper()
	return ""


func _runner_order() -> String:
	var orders := PackedStringArray()
	for r in play.runners:
		if r.tag_queued:
			orders.append(BASES[r.start_base + 1])
	if not orders.is_empty():
		return "TAG UP  ·  " + " / ".join(orders)
	if selected != &"":
		var runner := play.runner(selected)
		if runner != null:
			return ("TO  " if runner.state == LivePlay.State.RUNNING else "ON  ") + BASES[runner.target]
	return "RUNNERS"


## A moving runner points down the current base path, including on the
## return leg of a tag-up. The selected runner has the same ring as in 3D.
func _draw_runner(r: LivePlay.Runner) -> void:
	var at := project(play.runner_position(r))
	if selected == r.id:
		_ring(at, 12.0, MenuStyle.GOLD)
	if r.tag_queued:
		_ring(project(FieldLayout.base_position(r.start_base + 1)), 14.0, TARGET)
	draw_circle(at, 8, MenuStyle.DEEP, true, -1.0, true)
	draw_circle(at, 6, MenuStyle.GOLD, true, -1.0, true)
	if r.state == LivePlay.State.RUNNING:
		var step := r.s / LivePlay.BASE
		if absf(step - r.target) < 0.001:
			return  # Reached the bag, waiting for the fly ball to come down.
		var leg := floori(step) + 1 if r.target > step else ceili(step) - 1
		var dir := (project(FieldLayout.base_position(leg)) - at).normalized()
		var wing := dir.orthogonal() * 4.0
		draw_colored_polygon(PackedVector2Array([at + dir * 5.0, at - dir * 2.5 + wing, at - dir * 2.5 - wing]), MenuStyle.DEEP)


func _ring(at: Vector2, radius: float, color: Color) -> void:
	draw_circle(at, radius, MenuStyle.DEEP, false, 5.0, true)
	draw_circle(at, radius, color, false, 2.5, true)
