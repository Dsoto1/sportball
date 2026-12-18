extends SceneTree
## Frame profiler for the browser presentation, run natively in the staged
## web project (or any checkout with `--web-playtest`):
##   godot --path <staged> --rendering-method gl_compatibility --resolution 960x540 \
##       -s res://tools/web/profile_frames.gd -- --web-playtest [out.json] [hide:<node>,...] [tree]
## Plays the same route as tools/web/benchmark.py without a browser: the
## wall drill twice, then the user bats through a few pitches. Each frame
## records the wall-clock interval, script process time, the viewport's
## CPU and GPU render time, draw calls, primitives and objects. `hide:`
## hides named nodes under the match view to attribute their cost; `tree`
## prints the largest subtrees by mesh instances and primitives.

const SEGMENT_SECONDS := {"drill": 9.0, "batting": 14.0}

var _main: Node
var _director: MatchDirector
var _segment := ""
var _segment_time := 0.0
var _frames: Dictionary = {}
var _last_usec := 0
var _out := ""
var _hide: PackedStringArray = []
var _tree := false
var _step := 0
var _first_frames: Array = []


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.ends_with(".json"):
			_out = arg
		elif arg.begins_with("hide:"):
			_hide = arg.trim_prefix("hide:").split(",")
		elif arg.begins_with("scale:"):
			root.scaling_3d_scale = float(arg.trim_prefix("scale:"))
		elif arg == "no3d":
			# Game scripts, animation and skeletons still run; only the 3D
			# draw is skipped, so the frame interval approximates CPU cost.
			root.disable_3d = true
		elif arg == "tree":
			_tree = true
	_main = load("res://app/main.tscn").instantiate()
	root.add_child(_main)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	_last_usec = Time.get_ticks_usec()


func _process(delta: float) -> bool:
	var now := Time.get_ticks_usec()
	var interval := (now - _last_usec) / 1000.0
	_last_usec = now
	_record(interval)
	_drive(delta)
	return _step < 0


func _record(interval: float) -> void:
	var vp := root.get_viewport_rid()
	var sample := [
		interval,
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu(),
		RenderingServer.viewport_get_measured_render_time_gpu(vp),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
		RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
	]
	if _first_frames.size() < 400:
		_first_frames.append([_segment, snappedf(interval, 0.1)])
	if _segment != "":
		if not _frames.has(_segment):
			_frames[_segment] = []
		_frames[_segment].append(sample)


func _drive(delta: float) -> void:
	if not _hide.is_empty() and Engine.get_process_frames() % 30 == 0:
		_apply_hide()
	if _director == null:
		_director = _main.get("_director")
	_segment_time += delta
	match _step:
		0:
			if _segment_time > 1.0:
				_apply_hide()
				_director.start_wall_drill()
				_begin("drill", 1)
		1, 2:
			Input.action_press(&"aim_up")
			if _segment_time > SEGMENT_SECONDS["drill"]:
				Input.action_release(&"aim_up")
				if _step == 1:
					_director.start_wall_drill()
					_begin("repeat_drill", 2)
				else:
					_begin("", 3)
		3:
			# Back on the matchup card: bat first.
			if _segment_time > 3.0:
				_director.stop_match()
				_director.start_match(7)
				_begin("", 4)
		4:
			if _segment_time > 1.0:
				Input.action_press(&"swing_contact")
				_begin("batting", 5)
		5:
			Input.action_release(&"swing_contact")
			if _tree and _segment_time > 3.0:
				_print_tree()
				_tree = false
			if _segment_time > SEGMENT_SECONDS["batting"]:
				_finish()


func _begin(segment: String, step: int) -> void:
	_apply_hide()
	_segment = segment
	_segment_time = 0.0
	_step = step


func _apply_hide() -> void:
	if OS.get_cmdline_user_args().has("noanim"):
		# Experiment: freeze every animation player to price animation and skinning.
		for player: AnimationPlayer in _main.find_children("*", "AnimationPlayer", true, false):
			player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	if OS.get_cmdline_user_args().has("noui"):
		(_main.get_node("UI") as CanvasLayer).visible = false
	for name in _hide:
		var hit := false
		for node in _main.find_children("*" if name.begins_with("class:") else name, "", true, false):
			var script: Script = node.get_script()
			if name.begins_with("class:") and (script == null or script.get_global_name() != name.trim_prefix("class:")):
				continue
			if node is Node3D:
				node.visible = false
				hit = true
		if not hit and _step == 0:
			push_warning("hide: no Node3D named %s" % name)


func _print_tree() -> void:
	var by_kind := {}
	for g: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		if g.is_visible_in_tree():
			var key := "%s under %s" % [g.get_class(), g.get_parent().name.left(14)]
			by_kind[key] = by_kind.get(key, 0) + 1
	var keys := by_kind.keys()
	keys.sort_custom(func(a, b): return by_kind[a] > by_kind[b])
	var items := {}
	for c: CanvasItem in _main.get_node("UI").find_children("*", "CanvasItem", true, false):
		if c.is_visible_in_tree():
			var k := c.get_class()
			if c is Control and (c as Control).has_theme_stylebox_override("panel"):
				k += "+panel"
			items[k] = items.get(k, 0) + 1
	print("visible canvas items: ", items)
	print("visible geometry instances: ", keys.slice(0, 25).map(func(k): return "%s=%d" % [k, by_kind[k]]))
	var view: Node = _main.get_node("MatchView")
	var rows := []
	for child in view.get_children():
		rows.append(_census(child))
		for grand in child.get_children():
			var c := _census(grand)
			if c[3] >= 1500:
				c[0] = "  " + c[0]
				rows.append(c)
	for actor in view.find_children("Body", "", true, false):
		for n in actor.find_children("*", "", true, false):
			print("  node %s (%s)" % [actor.get_path_to(n), n.get_class()])
		print("one player's meshes:")
		for mi: MeshInstance3D in actor.find_children("*", "MeshInstance3D", true, false):
			print("  %s | %d tris | visible %s | skin %s" % [mi.name, _triangles(mi.mesh) if mi.mesh else 0, mi.is_visible_in_tree(), mi.skin != null])
		break
	print("node | mesh instances | multimesh instances | triangles | skeletons | lights")
	for row in rows:
		print(" | ".join(row.map(func(v): return str(v))))


func _census(node: Node) -> Array:
	var meshes := 0
	var multi := 0
	var tris := 0
	var skeletons := 0
	var lights := 0
	var stack := [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is Node3D and not n.is_visible_in_tree():
			continue
		if n is MeshInstance3D and n.mesh != null:
			meshes += 1
			tris += _triangles(n.mesh)
		elif n is MultiMeshInstance3D and n.multimesh != null and n.multimesh.mesh != null:
			multi += n.multimesh.instance_count
			tris += _triangles(n.multimesh.mesh) * n.multimesh.instance_count
		elif n is Skeleton3D:
			skeletons += 1
		elif n is Light3D:
			lights += 1
	return [node.name, meshes, multi, tris, skeletons, lights]


static func _triangles(mesh: Mesh) -> int:
	var total := 0
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var index = arrays[Mesh.ARRAY_INDEX]
		if index != null and index.size() > 0:
			total += index.size() / 3
		else:
			total += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return total


func _finish() -> void:
	var report := {
		"resolution": str(root.get_visible_rect().size),
		"renderer": RenderingServer.get_video_adapter_name(),
		"hide": _hide,
		"segments": {},
		"first_frames_ms": _first_frames.filter(func(f): return f[1] > 100.0),
	}
	for name in _frames:
		var rows: Array = _frames[name]
		var summary := {"frames": rows.size()}
		var keys := ["interval_ms", "process_ms", "render_cpu_ms", "render_gpu_ms", "draw_calls", "primitives", "objects", "shadow_draws", "canvas_draws"]
		for k in keys.size():
			var values: Array = rows.map(func(r): return r[k])
			values.sort()
			var total := 0.0
			for v in values:
				total += v
			summary[keys[k]] = {
				"mean": snappedf(total / values.size(), 0.01),
				"p95": snappedf(values[int(ceil(0.95 * values.size())) - 1], 0.01),
				"max": snappedf(values[-1], 0.01),
			}
		report["segments"][name] = summary
	var text := JSON.stringify(report, "  ")
	print(text)
	if _out != "":
		var f := FileAccess.open(_out, FileAccess.WRITE)
		f.store_string(text)
	_step = -1
