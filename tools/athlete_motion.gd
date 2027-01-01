extends SceneTree
## Studio loop of the real game rigs. Capture the ready loop, three
## strides and a slowed throw on the same timeline for fit checks.
## Run with --fixed-fps 30 --resolution 1200x480 -s tools/athlete_motion.gd
## followed by -- /absolute/path/to/frames --web-playtest

const PLAYERS := [
	["gearheads", "rwg_calloway", true, -17, ActorView.Pose.IDLE],
	["glitterati", "nhg_vandermeer", false, 42, ActorView.Pose.RUN],
	["aviators", "ska_moreau", true, 32, ActorView.Pose.THROW],
]
const FRAMES := 60
var actors: Array[ActorView] = []
var frame := -8 # settle animation blends before capturing
var output: String


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or args[0].begins_with("--"):
		printerr("Pass an output folder after --")
		quit(1)
		return
	output = args[0]
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		quit(1)
		return
	var sky := WorldEnvironment.new()
	var env := Environment.new()
	sky.environment = env
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("142340")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("9eb7e0")
	env.ambient_light_energy = 0.64
	root.add_child(sky)
	_light(Vector3(-32, 28, 0), Color("ffebd2"), 1.16)
	_light(Vector3(-24, -135, 0), Color("78cdff"), 2.1)
	root.msaa_3d = Viewport.MSAA_4X
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.4
	root.add_child(camera)
	camera.look_at_from_position(Vector3(0, 1.84, 6), Vector3(0, 0.99, 0))
	camera.make_current()
	for i in PLAYERS.size():
		var view: Array = PLAYERS[i]
		var actor := ActorView.new()
		root.add_child(actor)
		actors.append(actor)
		actor.setup(Color.WHITE, "")
		actor.position.x = (i - 1) * 1.90
		actor.rotation.y = PI + deg_to_rad(view[3])
		var club := load("res://data/teams/%s.tres" % view[0]) as TeamDef
		var player := club.player(view[1])
		actor.set_look(club.primary_color, "", club.secondary_color, true, club.id)
		actor.personality = PlayerIdentity.role(player)
		actor.set_player(player.id, player.number, player.body)
		actor.set_glove_visible(view[2])
		actor.set_lefty(false)
		actor._player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL


func _light(angles: Vector3, color: Color, energy: float) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = angles
	light.light_color = color
	light.light_energy = energy
	root.add_child(light)


func _process(_delta: float) -> bool:
	if frame > 0:
		var shot := root.get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		if shot.save_png(output.path_join("%03d.png" % (frame - 1))) != OK:
			quit(1)
			return true
	if frame == FRAMES:
		quit()
		return true
	var t := maxf(0.0, float(frame) / FRAMES)
	for i in actors.size():
		var actor := actors[i]
		var pose: ActorView.Pose = PLAYERS[i][4]
		actor.animate(pose, 1.84 / FRAMES, 7.0, false, smoothstep(0.03, 0.93, t))
		var player := actor._player
		if frame < 0:
			player.advance(0.04)
		if pose != ActorView.Pose.THROW:
			var phase := t if i == 0 else fposmod(t * 3.0 + 0.12, 1.0)
			player.seek(phase * player.current_animation_length, true)
	frame += 1
	return false
