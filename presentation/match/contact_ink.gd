extends Node2D
## Two passes of screen-printed ink at the bat. No fullscreen overlay,
## particle nodes or random sampling. The center opens as the ball leaves.
const NAVY := Color("112347")
const AMBER := Color("ff692e")
const GOLD := Color("ffcf36")
const ICE := Color("4defff")
const PAPER := Color("fffde4")
const LIFE := 0.23
var _spot := Vector3.ZERO
var _age := LIFE
var _sweet := false
var _hand := 1.0


func strike(spot: Vector3, sweet: bool, left: bool) -> void:
	_spot = spot
	_age = 0.0
	_sweet = sweet
	_hand = -1.0 if left else 1.0


func clear() -> void:
	_age = LIFE
	hide()


func follow(camera: Camera3D, delta: float) -> void:
	if _age >= LIFE:
		if visible:
			hide()
		return
	if camera.is_position_behind(_spot):
		clear()
		return
	position = camera.unproject_position(_spot)
	var radius := get_viewport_rect().size.y * (0.185 if _sweet else 0.105)
	scale = Vector2(_hand, 1.0) * radius
	modulate.a = 1.0 - smoothstep(0.45, 1.0, _age / LIFE)
	show()
	queue_redraw()
	_age += delta


func _draw() -> void:
	var t := minf(_age / LIFE, 1.0)
	var push := 1.0 - pow(1.0 - t, 3.0)
	var gap := 0.04 + 0.50 * push
	# Broken elliptical shock wave, tipped along the swing plane.
	for side in 2:
		var edge := PackedVector2Array()
		for j in 19:
			var a := PI * (side + j / 22.0) + t * 0.65
			edge.append(Vector2(cos(a), sin(a) * 0.48).rotated(-0.31) * (0.40 + push * 0.73))
		draw_polyline(edge, NAVY, 0.048, true)
		draw_polyline(edge, ICE if side == 0 else PAPER, 0.026, true)
	var count := 14 if _sweet else 8
	for i in count:
		var axis := Vector2.from_angle(TAU * i / count - 0.33)
		var reach := (1.14 if i % 2 == 0 else 0.66) * (0.7 + 0.3 * cos(i * 2.7))
		var tip := axis * (gap + reach * (0.62 + push * 0.35))
		var root := axis * gap
		var width := axis.orthogonal() * (0.073 - t * 0.055)
		var color := GOLD if _sweet else ICE
		draw_colored_polygon(PackedVector2Array([root - width, tip, root + width]), NAVY)
		draw_colored_polygon(PackedVector2Array([root - width * 0.6, tip.lerp(root, 0.13), root + width * 0.7]), color if i % 2 == 0 else PAPER)
		if _sweet and i % 2 == 0:
			var p := tip + axis * 0.14
			draw_colored_polygon(PackedVector2Array([p - width, p + axis * 0.16, p + width, p - axis * 0.07]), AMBER)
	if t < 0.42:
		var size := 1.0 - t / 0.42
		var star := PackedVector2Array()
		for i in 16:
			var length := 0.53 if i % 4 == 0 else (0.30 if i % 2 == 0 else 0.12)
			star.append(Vector2.from_angle(i * TAU / 16.0 - 0.32) * length * size)
		draw_colored_polygon(star, PAPER)
