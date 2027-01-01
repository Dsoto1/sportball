extends Node3D
## A head turns with the animated skull. Features use the same local frame
## as both hats, including in mirrored swings and recorded replays.
const Look := preload("res://presentation/match/roster_look.gd")
const Sculpt := preload("res://presentation/match/head_sculpt.gd")
const Hair := preload("res://presentation/match/player_hair.gd")
const HAIR_SHADER := preload("res://presentation/match/player_hair.gdshader")
const FACE := preload("res://presentation/match/ballplayer_face.gdshader")
const FAR := 25.0

var hair := MeshInstance3D.new()
var strands := ShaderMaterial.new()
var _covered := false
var skin := ShaderMaterial.new()
var face := MeshInstance3D.new()
var distant := MeshInstance3D.new()
var brows := MeshInstance3D.new()
var _brow_paint := StandardMaterial3D.new()
var _far_paint := ShaderMaterial.new()
var _id := ""
var look: Look
var _mood := Vector2.ZERO


func _init() -> void:
	name = "BallplayerHead"
	skin.shader = FACE
	_far_paint.shader = FACE
	_far_paint.set_shader_parameter("distant", true)
	face.material_override = skin
	distant.material_override = _far_paint
	_brow_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_brow_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	brows.material_override = _brow_paint
	face.visibility_range_end = FAR
	distant.visibility_range_begin = FAR
	brows.visibility_range_end = FAR
	strands.shader = HAIR_SHADER
	hair.material_override = strands
	hair.visibility_range_end = 38.0
	hair.extra_cull_margin = 0.05
	for part in [face, distant, brows, hair]:
		add_child(part)
	dress("")


func dress(id: String) -> void:
	if look != null and _id == id:
		return
	_id = id
	look = Look.new(id)
	var profile: Array = Sculpt.PROFILES[look.shape]
	face.mesh = Sculpt.head(look.shape)
	distant.mesh = Sculpt.head(look.shape, true)
	brows.mesh = Sculpt.brows(look.shape, look.character.x)
	hair.mesh = Hair.mesh_for(look.cut, _covered)
	strands.set_shader_parameter("dye", look.hair)
	strands.set_shader_parameter("phase", look.phase)
	_brow_paint.albedo_color = look.hair.darkened(0.48)
	for paint in [skin, _far_paint]:
		paint.set_shader_parameter("skin", UniformLook.skin_for(id))
		paint.set_shader_parameter("hair", look.hair)
		paint.set_shader_parameter("iris", look.iris)
		paint.set_shader_parameter("cut", look.cut)
		paint.set_shader_parameter("beard", look.beard)
		paint.set_shader_parameter("mark", look.mark)
		paint.set_shader_parameter("character", look.character)
		paint.set_shader_parameter("phase", look.phase)
		paint.set_shader_parameter("proportions", Vector3(profile[4], profile[5], profile[1]))
	express(_mood)


func set_covered(value: bool) -> void:
	if value != _covered:
		_covered = value
		hair.mesh = Hair.mesh_for(look.cut, value)


func set_running(value: bool) -> void:
	strands.set_shader_parameter("running", value)


func set_trim(color: Color) -> void:
	strands.set_shader_parameter("trim", color)
	skin.set_shader_parameter("trim", color)


func express(mood: Vector2) -> void:
	_mood = mood
	skin.set_shader_parameter("expression", mood)
	skin.set_shader_parameter("focused", mood.x > 0.5)
	brows.set_blend_shape_value(0, clampf(0.78 - mood.x + maxf(0.0, mood.y), 0.0, 1.0))
