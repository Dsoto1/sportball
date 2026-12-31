extends SceneTree
## Render Binbun3D Stylized Hit FX on black for additive WebGL playback.
## godot --rendering-method gl_compatibility --audio-driver Dummy --fixed-fps 60 -s res://tools/bake_contact_fx.gd

const TILE := 144
const FRAMES := 12
var views: Array[SubViewport] = []
var atlas := Image.create_empty(TILE * FRAMES, TILE * 2, false, Image.FORMAT_RGB8)
var tick := 0


func _initialize() -> void:
	for i in 2:
		var view := SubViewport.new()
		view.size = Vector2i(TILE, TILE)
		view.own_world_3d = true
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(view)
		views.append(view)
		var camera := Camera3D.new()
		camera.environment = Environment.new()
		camera.environment.background_mode = Environment.BG_COLOR
		camera.environment.background_color = Color.BLACK
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 3.0
		camera.position.z = 6.0
		view.add_child(camera)
		var effect := load("res://assets/BinbunVFX_Vol2/StylizedHitFX/effects/impact/vfx_impact_02.tscn").instantiate() as Node3D
		effect.one_shot = true
		effect.autoplay = false
		effect.scale = Vector3.ONE * 0.65
		view.add_child(effect)
		for particle in effect.find_children("*", "GPUParticles3D"):
			# Keep the center open. Only a barrel gets the amber flare.
			particle.visible = particle.name == &"Sparks" or (i == 1 and particle.name == &"Flashes_02")
			particle.use_fixed_seed = true
			particle.seed = 200 + particle.get_index()
		effect.name = "Effect"


func _process(_delta: float) -> bool:
	tick += 1
	if tick == 28:
		for view in views:
			view.get_node("Effect").play()
	var elapsed := tick - 36
	if elapsed < 0 or elapsed % 2:
		return false
	var col := elapsed / 2
	for row in views.size():
		var frame := views[row].get_texture().get_image()
		frame.convert(Image.FORMAT_RGB8)
		atlas.blit_rect(frame, Rect2i(0, 0, TILE, TILE), Vector2i(col, row) * TILE)
	if col == FRAMES - 1:
		var err := atlas.save_png("res://presentation/match/binbun_contact.png")
		quit(err)
	return false
