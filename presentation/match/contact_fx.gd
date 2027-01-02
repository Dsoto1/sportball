extends MeshInstance3D
## One reusable world-space billboard. Both renderers play the same two
## Binbun3D particle takes baked by tools/bake_contact_fx.gd.
const SHEET := preload("res://presentation/match/binbun_contact.png")
const FRAMES := 12
const WIDTH := [0.38, 0.55, 0.86, 1.18]
const LIFE := [0.10, 0.13, 0.17, 0.21]
var _material := StandardMaterial3D.new()
var _row := 0
var _age := 0.0
var _duration := 0.0


func _init() -> void:
	top_level = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_material.albedo_texture = SHEET
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_material.billboard_keep_scale = true
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_material.uv1_scale = Vector3(1.0 / FRAMES, 0.5, 1.0)
	quad.material = _material
	mesh = quad
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	clear()


func play(at: Vector3, tier: int, club: Color, feel := ContactFeedback.Feel.NORMAL) -> void:
	var index := clampi(tier - 1, 0, WIDTH.size() - 1)
	_row = 1 if tier == ContactFeedback.Tier.SWEET else 0
	position = at
	# Shape the same warmed billboard. Glancing blows are narrow and
	# brief. Only a square hit blooms in both directions.
	var shape := Vector2.ONE
	var tint := Color(1.0, 0.71, 0.38)
	_duration = LIFE[index]
	match feel:
		ContactFeedback.Feel.JAMMED:
			shape = Vector2(0.74, 0.64)
			tint = Color("ff8055")
			_duration *= 0.74
		ContactFeedback.Feel.REACH:
			shape = Vector2(1.04, 0.57)
			tint = Color("acdffa")
		ContactFeedback.Feel.UNDER:
			shape = Vector2(0.68, 1.12)
			tint = Color("ffe597")
		ContactFeedback.Feel.TOPPED:
			shape = Vector2(0.95, 0.52)
			tint = Color("ffa669")
			_duration *= 0.83
		ContactFeedback.Feel.BARREL:
			shape = Vector2(1.13, 1.04)
			tint = Color("ffe480")
	scale = Vector3(shape.x, shape.y, 1.0) * WIDTH[index]
	_age = 0.0
	_material.albedo_color = tint.lerp(club, 0.10)
	_frame(0)
	show()
	set_process(true)


func _frame(index: int) -> void:
	_material.uv1_offset = Vector3(float(index) / FRAMES, _row * 0.5, 0.0)


func _process(delta: float) -> void:
	_age += delta
	if _age >= _duration:
		clear()
	else:
		_frame(int(FRAMES * _age / _duration))


func clear() -> void:
	hide()
	set_process(false)
