extends MeshInstance3D
## A single, camera-facing surface per burst. Bake the rays and broken
## ring once, then animate only scale, position and alpha with the game clock.

enum Kind { PITCH, CONTACT, SWEET, STRIKE, FIREWORK }

var _surface := ImmediateMesh.new()
var _paint := _ink()
## Each burst fades its own copy of the ink, but one copy stays alive for
## the whole game. When the last material with these flags is freed the
## engine frees its shader too, and the next burst (every pitch) would
## compile and link it again: a 100-250 ms hitch in a browser.
static var _keep := _ink()


static func _ink() -> StandardMaterial3D:
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.vertex_color_use_as_albedo = true
	ink.vertex_color_is_srgb = true
	ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ink.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	ink.billboard_keep_scale = true
	return ink


func play(at: Vector3, kind: Kind, tint: Color, radius: float, seconds: float) -> void:
	show()
	_surface.clear_surfaces()
	var ink := _paint
	ink.albedo_color = Color.WHITE
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_surface.surface_begin(Mesh.PRIMITIVE_TRIANGLES, ink)
	match kind:
		Kind.STRIKE:
			_ring(tint, 0.59)
			# Two offset cuts through the mitt.
			var slash := Vector2.from_angle(0.85)
			_streak(slash, 0.0, -1.0, 1.0, 0.087, tint)
			_streak(slash, 0.20, -0.51, 0.74, 0.047, Color.WHITE)
		Kind.FIREWORK:
			_rays(32, 0.25, 0.022, tint)
			_ring(tint.lightened(0.4), 0.42)
		Kind.SWEET:
			_rays(15, 0.09, 0.060, tint)
			_ring(tint, 0.72)
		Kind.CONTACT:
			_rays(9, 0.04, 0.065, tint)
		Kind.PITCH:
			_rays(6, 0.2, 0.078, tint)
	_surface.surface_end()
	mesh = _surface
	global_position = at
	scale = Vector3.ONE * radius * 0.14
	var anim := create_tween().set_parallel()
	anim.tween_property(self, "scale", Vector3.ONE * radius, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	anim.tween_property(ink, "albedo_color:a", 0.0, seconds * 0.72).set_delay(seconds * 0.28)
	if kind == Kind.FIREWORK:
		anim.tween_property(self, "position:y", position.y - 4.0, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	anim.chain().tween_callback(hide)


func _rays(count: int, start: float, width: float, tint: Color) -> void:
	for i in count:
		var axis := Vector2.from_angle(TAU * i / count + 0.2)
		var reach := 1.0 - float(i * 3 % 7) * 0.067
		_streak(axis, 0.0, start, reach, width, tint)
		if i % 3 == 0:
			_streak(axis, 0.0, reach + 0.03, reach + 0.17, width * 0.58, Color.WHITE)


func _streak(axis: Vector2, offset: float, start: float, end: float, width: float, tint: Color) -> void:
	var side := axis.orthogonal()
	var base := side * offset
	var mid := base + axis * lerpf(start, end, 0.33)
	_quad(base + axis * start, mid - side * width, base + axis * end, mid + side * width, Color.WHITE, tint)


func _ring(tint: Color, radius: float) -> void:
	for i in 32:
		if i % 8 == 7:
			continue
		var a := Vector2.from_angle(TAU * i / 32.0)
		var b := Vector2.from_angle(TAU * (i + 1) / 32.0)
		_quad(a * (radius - 0.03), a * radius, b * radius, b * (radius - 0.03), tint, tint)


func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, inner: Color, outer: Color) -> void:
	_surface.surface_set_color(inner)
	_surface.surface_add_vertex(Vector3(a.x, a.y, 0.0))
	_surface.surface_set_color(outer)
	_surface.surface_add_vertex(Vector3(b.x, b.y, 0.0))
	_surface.surface_add_vertex(Vector3(c.x, c.y, 0.0))
	_surface.surface_add_vertex(Vector3(c.x, c.y, 0.0))
	_surface.surface_add_vertex(Vector3(d.x, d.y, 0.0))
	_surface.surface_set_color(inner)
	_surface.surface_add_vertex(Vector3(a.x, a.y, 0.0))
