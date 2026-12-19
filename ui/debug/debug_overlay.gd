class_name DebugOverlay
extends Control
## Developer overlay: RNG seed, match state, last pitch/contact/flight/
## fielding/runner values, recent domain events and frame time.

const MAX_EVENTS := 10

var _last_tick := 0
var _next_report := 0
var _frames := PackedFloat32Array()
var _event := ""
var _spikes := PackedStringArray()
var _text: Label
var _sections := {}
var _events: PackedStringArray = PackedStringArray()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panel.position = Vector2(-436, 16)
	panel.custom_minimum_size = Vector2(420, 0)
	panel.self_modulate = Color(1, 1, 1, 0.85)
	add_child(panel)
	_text = Label.new()
	_text.add_theme_font_size_override("font_size", 12)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(_text)


func set_section(section: String, values: Variant) -> void:
	_sections[section] = values


func clear_section(section: String) -> void:
	_sections.erase(section)


func push_event(event: DomainEvent) -> void:
	_events.append(str(event))
	if _events.size() > MAX_EVENTS:
		_events.remove_at(0)


func mark(event: String) -> void:
	if visible:
		_event = event if _event.is_empty() else _event + "/" + event


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_inside_tree():
		_last_tick = 0
		_frames.clear()
		_spikes.clear()
		_event = ""
		if RenderingServer.has_method("viewport_set_measure_render_time"):
			RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), visible)


func _process(_delta: float) -> void:
	if not visible:
		return
	var now := Time.get_ticks_usec()
	var ms := float(now - _last_tick) / 1000.0
	var first := _last_tick == 0
	_last_tick = now
	if first or ms <= 0.0:
		return
	_frames.append(ms)
	if _frames.size() > 240:
		_frames.remove_at(0)
	if ms > 50.0:
		var phase: String = _sections.get("match", {}).get("phase", "")
		_spikes.append("%.1f ms  %s  %s" % [ms, phase, _event])
		if _spikes.size() > 3:
			_spikes.remove_at(0)
	_event = ""
	if now < _next_report:
		return
	_next_report = now + 250000
	var sorted := _frames.duplicate()
	sorted.sort()
	var n := sorted.size()
	var total := 0.0
	var low := 0.0
	var count := ceili(n * 0.01)
	for i in n:
		total += sorted[i]
		if i >= n - count:
			low += sorted[i]
	var vp := get_viewport()
	var gpu := RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid())
	var scale_3d := vp.scaling_3d_scale
	var pixels := vp.get_visible_rect().size * scale_3d
	var lines := PackedStringArray()
	lines.append("F1  %.0f FPS   avg %.1f   1%% low %.1f   (%d frames)" % [1000.0/ms, 1000.0*n/total, 1000.0*count/low, n])
	lines.append("Frame %.1f   p95 %.1f   p99 %.1f ms" % [ms, sorted[ceili(n*0.95)-1], sorted[ceili(n*0.99)-1]])
	lines.append("CPU process %.1f ms   GPU %s" % [Performance.get_monitor(Performance.TIME_PROCESS)*1000.0, "%.1f ms" % gpu if gpu > 0.0 else "n/a"])
	lines.append("%dx%d @ %.2f   %d draws   %d objects   %s" % [roundi(pixels.x), roundi(pixels.y), scale_3d, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.OBJECT_COUNT), String.humanize_size(OS.get_static_memory_usage())])
	lines.append_array(_spikes)
	for key in _sections:
		lines.append("— %s —" % key)
		var value: Variant = _sections[key]
		if value is Dictionary:
			for k in value:
				lines.append("  %s: %s" % [k, value[k]])
		else:
			lines.append("  %s" % str(value))
	lines.append("— events —")
	for e in _events:
		lines.append("  " + e)
	_text.text = "\n".join(lines)
