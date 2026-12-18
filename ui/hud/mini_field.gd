extends Control
## The top-right field. Between pitches, show occupancy and the lead
## runner's speed. Once the ball moves, plot the actual play and orders.

const HALF := 43.0  # pixels from the mound to first
const REACH := 146.0  # home to the wall
const JUMP_METER_TIME := 1.5  # seconds to track through wall contact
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
		if _wall_play():
			_draw_wall_cue()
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
	var window := minf(play.no_look_window(), air_time) / duration
	_draw_meter(track, progress, 1.0 - window, 1.0)


func _draw_meter(track: Rect2, progress: float, start: float, end: float) -> void:
	var fill := track.size.x * progress
	draw_rect(track.grow(2.0), MenuStyle.DEEP)
	draw_rect(track, MenuStyle.BLUE)
	draw_rect(Rect2(track.position, Vector2(fill, track.size.y)), TARGET)
	var zone := Rect2(track.position.x + track.size.x * start, track.position.y, track.size.x * (end - start), track.size.y)
	draw_rect(zone, MenuStyle.GOLD)
	draw_rect(Rect2(track.position.x + fill - 2, track.position.y - 3, 4, track.size.y + 6), Color.WHITE)


## The map stays visible while the outfielder runs to a wall outside the
## camera frame. Mark the actual takeoff point, even if the ball will clear it.
func _wall_play() -> bool:
	if play == null or not play.human_defense or play.is_done() or play.ball != LivePlay.Ball.LOOSE:
		return false
	if chase == null or not chase.projection.is_wall_jump or chase.is_secured():
		return false
	return chase.jump_available() or (chase.jump_index >= 0 and chase.time < chase.projection.secure_time)


func _wall_label() -> String:
	var i := chase.jump_index if chase.jump_index >= 0 else chase.controlled
	var title := "WALL CLIMBER" if chase.fielders[i].wall_climber else "WALL JUMP"
	return title + "  ·  " + String(chase.fielders[i].id).to_upper()


func _jump_status() -> String:
	var center := chase.projection.secure_time - FieldingResolver.JUMP_LEAD
	if chase.jump_index >= 0:
		if chase.jump_on_time:
			return "ON TIME"
		return "EARLY" if chase.jump_started < center else "LATE"
	if chase.jump_ready():
		return "JUMP NOW"
	if chase.time > center + chase.jump_window() * 0.5:
		return "LATE"
	if not chase.jump_in_range():
		var gap := chase.positions[chase.controlled].distance_to(chase.projection.secure_point)
		return "%d FT TO GO" % ceili(gap * 3.28084)
	return "HOLD POSITION"


func _draw_wall_cue() -> void:
	var landing := chase.projection.secure_point
	var i := chase.jump_index if chase.jump_index >= 0 else chase.controlled
	var fielder := project(chase.positions[i])
	var goal := project(landing)
	var status := _jump_status()
	var color := TARGET
	if status == "JUMP NOW" or status == "ON TIME":
		color = MenuStyle.GOLD
	elif status == "EARLY" or status == "LATE":
		color = Color("ff9075")
	if fielder.distance_to(goal) > 20.0:
		draw_dashed_line(fielder, goal, color, 2.0, 4.0, true)
	_ring(goal, 14.0, color)
	# No mark over the batter while the camera holds through the swing.
	if chase.time < MatchView.SWING_HOLD:
		return
	# Keep the route above the controls during the run. Bring it under
	# the fielder for the close-up, once he's clear of the panel.
	var viewport := get_viewport_rect()
	var local := get_global_transform_with_canvas().affine_inverse()
	var panel := local * Vector2(viewport.get_center().x, viewport.end.y - 158)
	var camera := get_viewport().get_camera_3d()
	if camera != null and not camera.is_position_behind(landing):
		var screen := camera.unproject_position(landing)
		if viewport.grow(-30).has_point(screen):
			_draw_takeoff_mark(local * screen, color)
		if chase.projection.secure_time - chase.time <= MatchView.WALL_SHOT_LEAD \
				and viewport.grow_individual(-100, -36, -100, -174).has_point(screen):
			panel = local * screen + Vector2(0, 26)
	_draw_jump_panel(Rect2(panel - Vector2(92, 0), Vector2(184, 52)), status, color)


## Mark the takeoff window in gold. Freeze the marker at the actual tap,
## so the player can see which way to correct a missed attempt.
func _draw_jump_panel(box: Rect2, status: String, color: Color) -> void:
	MatchHud.draw_hud_panel(self, box, MatchHud.PANEL, color, 0.0, false, 8.0)
	var indent := 0.0
	if chase.jump_available() and not chase.jump_in_range() and status != "LATE":
		# Match the stick and the map even when the camera turns at the wall.
		var offset := chase.projection.secure_point - chase.positions[chase.controlled]
		var dir := Vector2(offset.x, offset.z).normalized()
		var at := box.position + Vector2(30, 17)
		var wing := dir.orthogonal() * 6
		var tip := at + dir * 8
		draw_line(at - dir * 8, tip, color, 3.0, true)
		draw_polyline(PackedVector2Array([at + wing, tip, at - wing]), color, 3.0, true)
		indent = 24.0
	draw_string(MenuStyle.HEAD_FONT, box.position + Vector2(1 + indent, 25), status,
			HORIZONTAL_ALIGNMENT_CENTER, box.size.x - indent, 24, color)
	var sample := chase.jump_started if chase.jump_index >= 0 else chase.time
	var progress := clampf(1.0 - (chase.projection.secure_time - sample) / JUMP_METER_TIME, 0.0, 1.0)
	var center := 1.0 - FieldingResolver.JUMP_LEAD / JUMP_METER_TIME
	var half := chase.jump_window() * 0.5 / JUMP_METER_TIME
	_draw_meter(Rect2(box.position + Vector2(16, 34), Vector2(box.size.x - 32, 7)), progress, center - half, center + half)


func _draw_takeoff_mark(at: Vector2, color: Color) -> void:
	for sign_x: float in [-1.0, 1.0]:
		var tip := at + Vector2(16 * sign_x, 0)
		var wing := Vector2(10 * sign_x, 8)
		var arrow := PackedVector2Array([tip + wing, tip, tip + Vector2(wing.x, -wing.y)])
		draw_polyline(arrow, MenuStyle.DEEP, 7.0, true)
		draw_polyline(arrow, color, 3.5, true)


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
	if _wall_play():
		return _wall_label()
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
