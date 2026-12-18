extends Control
## A poster for the browser build. A single canvas layer instead of
## animating and lighting the park while the player reads the menus.


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var horizon := h * 0.64
	var top := Color("101e49")
	var dusk := Color("c06489")
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, horizon), Vector2(0, horizon)]),
		PackedColorArray([top, top, dusk, Color("494071")]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 120
	for i in 120:
		draw_circle(Vector2(rng.randf() * w, rng.randf() * horizon), rng.randf_range(0.6, 2.2), Color(1, 0.95, 0.8, 0.65))
	# Neon Heights at dusk, with stepped towers and gold roof lines.
	for layer in 2:
		var x := 0.0
		while x < w:
			var width := rng.randf_range(36, 106)
			var y := horizon - rng.randf_range(66, 275) * (1.0 if layer == 0 else 0.66)
			var face := Color("4a396f") if layer == 0 else Color("252450")
			draw_rect(Rect2(x, y, width, horizon - y), face)
			draw_rect(Rect2(x + 8, y - 14, width - 16, 14), face)
			draw_rect(Rect2(x + 8, y - 15, width - 16, 2), Color("ffad67"))
			if width > 72:
				draw_rect(Rect2(x + width * 0.5, y - 50, 3, 38), face)
				draw_circle(Vector2(x + width * 0.5, y - 50), 3, Color("ff885e"))
			for k in range(8, int(width) - 6, 12):
				draw_rect(Rect2(x + k, y + 9, 4, rng.randf_range(25, horizon - y)), Color(0.99, 0.72, 0.48, rng.randf_range(0.15, 0.7)))
			x += width + rng.randf_range(2, 12)
	# Light banks rake across the bowl behind the crest.
	for x: float in [w * 0.43, w * 0.96]:
		var height := horizon - 300
		draw_line(Vector2(x, height), Vector2(x, horizon), MenuStyle.NAVY, 9)
		draw_rect(Rect2(x - 55, height - 22, 110, 53), MenuStyle.NAVY)
		for i in 24:
			draw_circle(Vector2(x - 43 + (i % 8) * 12.5, height - 10 + floorf(i / 8.0) * 14), 4.6, Color("ffefbb"))
		for i in 8:
			draw_circle(Vector2(x, height), 55 + i * 8, Color(1, 0.84, 0.55, 0.022))
	draw_rect(Rect2(0, horizon, w, h - horizon), MenuStyle.DEEP)
	for band: Array in [[0.0, 5.0, "ffbe49"], [6.0, 49.0, "34285b"], [58.0, 2.0, "a76595"], [66.0, 36.0, "1b2b51"], [108.0, 5.0, "f9a53d"]]:
		draw_rect(Rect2(0, horizon + band[0], w, band[1]), Color(band[2]))
	for i in 560:
		draw_rect(Rect2(rng.randf() * w, horizon + rng.randf_range(12, 51), 3, 4), Color(1, 0.85, 0.55, rng.randf_range(0.1, 0.85)))
	var turf := horizon + 115.0
	draw_rect(Rect2(0, turf, w, h - turf), Color("0a514e"))
	for x in range(-10, 11, 2):
		var start := w * 0.6
		draw_colored_polygon(PackedVector2Array([Vector2(start + x * 128, turf), Vector2(start + (x + 1) * 128, turf),
			Vector2(start + (x + 1) * 220, h), Vector2(start + x * 220, h)]), Color(0, 0.08, 0.24, 0.22))
