extends SceneTree
## Regenerate the shared jersey texture using the project's Bungee font.
## godot --path . -s res://tools/jersey_digits.gd
const FONT := preload("res://assets/third_party/fonts/bungee/Bungee-Regular.ttf")


func _initialize() -> void:
	var sheet := SubViewport.new()
	sheet.size = Vector2i(1024, 256)
	sheet.transparent_bg = true
	sheet.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sheet)
	for n in 10:
		var label := Label.new()
		label.text = str(n)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font", FONT)
		label.add_theme_font_size_override("font_size", 132)
		label.add_theme_constant_override("outline_size", 10)
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.size = Vector2(128, 128)
		label.position = Vector2(n % 8, n / 8) * 128 - Vector2(0, 22)
		sheet.add_child(label)
	RenderingServer.frame_post_draw.connect(func() -> void:
		var img := sheet.get_texture().get_image()
		quit(img.save_png("res://presentation/match/jersey_digits.png"))
	, CONNECT_ONE_SHOT)
