extends SceneTree
## Studio loop of the real game rigs. Capture the ready loop, three
## strides and a slowed throw on the same timeline for fit checks.
## Run with --fixed-fps 30 --resolution 1200x480 -s tools/athlete_motion.gd
## followed by -- /absolute/path/to/frames --web-playtest
## Add --cut for a tracking shot of a fielder changing direction.
## Use --rhythm for a defender, a hitter and a pitcher between pitches.

## Use --reactions for the four roles on the same called strike.
const HITTERS := [
	["gearheads", "rwg_brightwater", false, 32],
	["gearheads", "rwg_calloway", false, -32],
	["glitterati", "nhg_vandermeer", false, 32],
	["glitterati", "nhg_who", false, -32],
]
const PLAYERS := [
	["gearheads", "rwg_calloway", true, -17, ActorView.Pose.IDLE],
	["glitterati", "nhg_vandermeer", false, 42, ActorView.Pose.RUN],
	["aviators", "ska_moreau", true, 32, ActorView.Pose.THROW],
]
const FRAMES := 60
var actors: Array[ActorView] = []
var frame := -8 # settle animation blends before capturing
var output: String
var reactions := OS.get_cmdline_user_args().has("--reactions")
var rhythm := not reactions and OS.get_cmdline_user_args().has("--rhythm")
var cut := not (rhythm or reactions) and OS.get_cmdline_user_args().has("--cut")
var camera := Camera3D.new()
var path := PackedVector3Array()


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
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.4
	root.add_child(camera)
	camera.look_at_from_position(Vector3(0, 1.84, 6), Vector3(0, 0.99, 0))
	camera.make_current()
	if rhythm or reactions:
		camera.size = 2.70
		camera.look_at_from_position(Vector3(0, 1.68, 6), Vector3(0, 1.13, 0))
	elif cut:
		_build_lane()
	var lineup := HITTERS if reactions else PLAYERS
	for i in (1 if cut else lineup.size()):
		var view: Array = lineup[i]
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
		actor.set_lefty(reactions and player.bats_left())
		if reactions:
			actor.position.x = (i - 1.5) * 2.75
			actor.carry_bat(true)
		elif rhythm:
			actor.position.x = (i - 1) * 2.16
			if i == 1:
				actor.carry_bat(true)
			if i == 2:
				actor.full_windup = true
		actor._player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL


## Precompute a two-second S curve with constant arc speed. The lane
## markers repeat once around the loop so the camera can follow each
## footfall across the frame boundary.
func _build_lane() -> void:
	camera.size = 2.38
	path.append(Vector3.ZERO)
	for i in FRAMES:
		var heading := 0.78 * sin(TAU * i / FRAMES)
		path.append(path[-1] + Vector3.RIGHT.rotated(Vector3.UP, heading) * ActorView.SPRINT_SPEED * 2.0 / FRAMES)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	ground.mesh = plane
	var paint := ShaderMaterial.new()
	paint.shader = Shader.new()
	paint.shader.code = """
shader_type spatial;
render_mode unshaded;
uniform float length_m;
varying vec2 field;
void vertex() {
	field = VERTEX.xz;
}
void fragment() {
	float x = field.x / length_m;
	float stripe = smoothstep(-0.035, 0.035, sin(x * 37.6991));
	vec3 grass = mix(vec3(0.038,0.267,0.21), vec3(0.051,0.31,0.238), stripe);
	float sideline = abs(abs(field.y + 1.662) - 2.50);
	float mark = 1.0 - smoothstep(0.02, 0.038, sideline);
	float tick = abs(fract(x * 24.0 + 0.5) - 0.5);
	mark = max(mark, (1.0 - smoothstep(0.025,0.05,tick)) * (1.0 - smoothstep(0.16,0.19,sideline)));
	ALBEDO = mix(grass, vec3(0.62,0.86,0.70), mark) * (0.48 + 0.52 * smoothstep(-7.0,0.0,field.y));
}
"""
	paint.set_shader_parameter("length_m", path[-1].x)
	ground.material_override = paint
	root.add_child(ground)


func _cut_frame(actor: ActorView) -> void:
	var i := posmod(frame, FRAMES)
	var direction := path[i + 1] - path[i]
	actor.position = path[i] - (path[-1] if frame < 0 else Vector3.ZERO)
	actor.face(actor.position + direction)
	actor.animate(ActorView.Pose.CHASE, 2.0 / FRAMES, ActorView.SPRINT_SPEED)
	if frame < 0:
		actor._player.advance(2.0 / FRAMES)
	actor._player.seek(fposmod(i * 3.0 / FRAMES, 1.0) * actor._player.current_animation_length, true)
	var center := actor.position + Vector3(0.12, 0.95, 0)
	camera.look_at_from_position(center + Vector3(0.3, 1.74, 5.0), center)


func _light(angles: Vector3, color: Color, energy: float) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = angles
	light.light_color = color
	light.light_energy = energy
	root.add_child(light)


func _between_pitches(actor: ActorView, i: int, t: float) -> void:
	const DT := 1.0 / 30.0
	match i:
		0:
			var windup := smoothstep(0.42, 0.70, t)
			actor.relaxed = t < 0.42 or t > 0.90
			actor.watch_plate(DT, windup if t < 0.90 else -1.0)
		1:
			actor.animate(ActorView.Pose.BAT_STANCE, DT)
			actor.grip_bat(actor._carried_bat)
		2:
			actor.animate(ActorView.Pose.PITCH, DT)
	actor._player.advance(DT)


func _strike(actor: ActorView) -> void:
	const DT := 1.0 / 30.0
	const CALL := 63
	if frame < CALL:
		actor.animate(ActorView.Pose.BAT_STANCE, DT)
		actor.grip_bat(actor._carried_bat)
	else:
		actor.animate(ActorView.Pose.TAKE_STRIKE, DT, 0.0, false, (frame - CALL) * DT)
		actor.carry_bat(true)
	actor._player.advance(DT)


func _process(_delta: float) -> bool:
	if frame > 0:
		var shot := root.get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		if shot.save_png(output.path_join("%03d.png" % (frame - 1))) != OK:
			quit(1)
			return true
	var length := 174 if reactions else (108 if rhythm else FRAMES)
	if frame == length:
		quit()
		return true
	var t := maxf(0.0, float(frame) / FRAMES)
	for i in actors.size():
		var actor := actors[i]
		if reactions:
			_strike(actor)
			continue
		if rhythm:
			_between_pitches(actor, i, float(frame) / length)
			continue
		if cut:
			_cut_frame(actor)
			continue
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
