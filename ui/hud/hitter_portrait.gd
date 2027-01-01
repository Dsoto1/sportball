extends SubViewport
## A team photo from the same sculpt and cap as the field. Both HUD
## sizes sample this single transparent frame. No live second camera.
const Head := preload("res://presentation/match/ballplayer_head.gd")
const Kit := preload("res://presentation/match/web_kit.gd")
const Marks := preload("res://presentation/club_marks.gd")

var _head := Head.new()
var _machine := Kit.piece("face")
var _paint := ShaderMaterial.new()
var _player_id := &""
var _team_id := &""


func _init() -> void:
	size = Vector2i(192, 192)
	own_world_3d = true
	transparent_bg = true
	gui_disable_input = true
	render_target_update_mode = UPDATE_DISABLED
	add_child(_head)
	add_child(_machine)
	var cap := Kit.piece("cap")
	_paint.shader = preload("res://presentation/match/web_hat.gdshader")
	_paint.set_shader_parameter("marks", Marks.ATLAS)
	_paint.set_shader_parameter("digits", preload("res://presentation/match/jersey_digits.png"))
	cap.material_override = _paint
	cap.transform = ActorView.hat_fit(false)
	add_child(cap)
	var camera := Camera3D.new()
	camera.fov = 21.0
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("b8c9ec")
	camera.environment.ambient_light_energy = 0.75
	var center := Vector3.UP * 0.011
	camera.transform = Transform3D(Basis.IDENTITY, center + Vector3(0.25,-0.05,0.75)).looking_at(center)
	add_child(camera)
	_light(Vector3(-28, 28, 0), Color("ffebd2"), 1.35)
	_light(Vector3(-24, -135, 0), Color("78cdff"), 2.2)


func _light(angles: Vector3, color: Color, energy: float) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = angles
	light.light_color = color
	light.light_energy = energy
	add_child(light)


func bind(badge: Control) -> void:
	var photo := TextureRect.new()
	photo.texture = get_texture()
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(photo)
	photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func pose(player: PlayerDef, team: TeamDef) -> void:
	if _player_id == player.id and _team_id == team.id:
		return
	_player_id = player.id
	_team_id = team.id
	_head.visible = player.body != &"robot"
	_machine.visible = not _head.visible
	_head.dress(player.id)
	_head.set_trim(team.secondary_color)
	_head.express(Vector2(0.21, 0.42))
	# A single exposure must never catch the idle blink.
	_head.skin.set_shader_parameter("focused", true)
	_paint.set_shader_parameter("team", team.primary_color)
	_paint.set_shader_parameter("trim", team.secondary_color)
	_paint.set_shader_parameter("club", Marks.IDS.find(team.id))
	render_target_update_mode = UPDATE_ONCE
