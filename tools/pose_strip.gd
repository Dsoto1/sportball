extends SceneTree
## One baked move (BaseballMoves) frozen at several times, a player per
## time in a row, from the side (or the front), to check a move's keys
## without playing a match. Needs a display:
##   godot --path . --resolution 1600x600 --fixed-fps 30 -s res://tools/pose_strip.gd -- out.png Dive 0,0.1,0.2,0.35,0.8,1.0,1.25 [front]
var _actors: Array = []
var _times: Array = []
var _move := ""
var _frames := 0
var _out := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0]
	_move = args[1]
	for t in args[2].split(","):
		_times.append(float(t))
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.3, 0.34, 0.4)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.55, 0.57, 0.6)
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 25, 0)
	sun.shadow_enabled = true
	world.add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 12)
	ground.mesh = plane
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.25, 0.4, 0.22)
	ground.material_override = gm
	world.add_child(ground)
	var spacing := 2.4
	for i in _times.size():
		var a := ActorView.new()
		world.add_child(a)
		a.setup(Color(0.2, 0.25, 0.5), "")
		a.set_player("strip_%d" % i, 7)
		a.set_glove_visible(_move not in ["BeatIt", "Retired"])
		# The camera looks along +Z, so +X is screen left: first time on the left.
		a.position = Vector3(((_times.size() - 1) * 0.5 - i) * spacing, 0, 0)
		_actors.append(a)
	var cam := Camera3D.new()
	cam.fov = 40
	world.add_child(cam)
	var width := _times.size() * spacing
	# The row runs along X, seen from -Z: their fronts with `front`, else
	# each turned a quarter turn to show his side.
	if not args.has("front"):
		for a: ActorView in _actors:
			a.rotation.y = PI * 0.5
	cam.look_at_from_position(Vector3(0, 1.0, -width * 1.15), Vector3(0, 0.7, 0), Vector3.UP)
	cam.fov = 22
	cam.make_current()


func _process(_delta: float) -> bool:
	_frames += 1
	for k in _actors.size():
		(_actors[k] as ActorView)._scrub(_move, _times[k], 100.0)
	if _frames == 20:
		root.get_texture().get_image().save_png(_out)
		return true
	return false
