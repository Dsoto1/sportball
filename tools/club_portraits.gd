extends SceneTree
## Run with a display. Each panel is a MatchView actor at game scale.
## godot --fixed-fps 60 --resolution 560x560 -s tools/club_portraits.gd -- out.png --web-playtest
## Append --league at 360x360 for a sheet with every crest.
## Append --motion for the two swing sides, sprint, chase and robot fit.
## Append --hair for the nine cuts from behind and in profile.
## The default isolates facial expressions in the same neutral stance.

# Club, player, fielding cap, camera yaw, pose and optional clip time
const VIEWS := [
	["gearheads", "rwg_calloway", true, 21, ActorView.Pose.IDLE],
	["glitterati", "nhg_vandermeer", false, -24, ActorView.Pose.BAT_STANCE],
	["kitsune", "sbk_farrow", true, -6, ActorView.Pose.CELEBRATE],
	["comets", "cmc_wildfire", false, 74, ActorView.Pose.PITCH],
	["glitterati", "nhg_vandermeer", false, 152, ActorView.Pose.BAT_STANCE],
	["aviators", "ska_moreau", true, -64, ActorView.Pose.IDLE],
]
const ACTIONS := [
	["gearheads", "rwg_calloway", false, 44, ActorView.Pose.RUN, 0.23],
	["glitterati", "nhg_vandermeer", false, 87, ActorView.Pose.SWING, 0.56],
	["comets", "cmc_wildfire", false, 171, ActorView.Pose.RUN, 0.12],
	["sentinels", "iss_mcallister", true, -12, ActorView.Pose.IDLE, 0.0],
	["glitterati", "nhg_vandermeer", false, -85, ActorView.Pose.SWING, 0.82],
	["aviators", "ska_moreau", true, -42, ActorView.Pose.CHASE, 0.35],
]
const CUTS := [
	["bankers", "bhb_carraway", true, 92, ActorView.Pose.IDLE],
	["neutrons", "afn_radcliffe", true, -117, ActorView.Pose.IDLE],
	["gulls", "twg_pemberton", true, 126, ActorView.Pose.IDLE],
	["comets", "cmc_wildfire", true, -137, ActorView.Pose.IDLE],
	["gearheads", "rwg_calloway", false, 121, ActorView.Pose.RUN],
	["glitterati", "nhg_vandermeer", false, -155, ActorView.Pose.BAT_STANCE],
	["safecrackers", "vbs_jaramillo", true, 130, ActorView.Pose.IDLE],
	["swans", "ccs_ridley", true, -102, ActorView.Pose.IDLE],
	["scorpions", "cds_hadley", false, 159, ActorView.Pose.BAT_STANCE],
]
var _hair := OS.get_cmdline_user_args().has("--hair")
var _league := OS.get_cmdline_user_args().has("--league")
var _motion := not _hair and not _league and OS.get_cmdline_user_args().has("--motion")
var _views: Array = []
var _cols := 3
var _camera := Camera3D.new()
var _actor := ActorView.new()
var _environment := Environment.new()
var _sheet: Image
var _frame := 0


func _initialize() -> void:
	if _league:
		_cols = 6
		var stars := {&"sentinels": &"iss_mcallister", &"glitterati": &"nhg_vandermeer"}
		for id: StringName in ActorView.Marks.IDS:
			var team := load("res://data/teams/%s.tres" % id) as TeamDef
			var index := _views.size()
			var cap := (index + index / _cols) % 2 == 0
			var yaw: int = [18, -12, 9, -22, 12, -17][index % _cols]
			_views.append([id, stars.get(id, team.roster[0].id), cap, yaw, ActorView.Pose.IDLE if cap else ActorView.Pose.BAT_STANCE])
	elif _hair:
		_views = CUTS
	else:
		_views = ACTIONS if _motion else VIEWS
	var sky := WorldEnvironment.new()
	sky.environment = _environment
	_environment.background_mode = Environment.BG_COLOR
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color("9eb7e0")
	_environment.ambient_light_energy = 0.64
	root.add_child(sky)
	_light(Vector3(-32, 28, 0), Color("ffebd2"), 1.16)
	_light(Vector3(-24, -135, 0), Color("78cdff"), 2.1)
	root.msaa_3d = Viewport.MSAA_4X
	root.add_child(_actor)
	_actor.setup(Color.WHITE, "")
	_actor._player.pause()
	_camera.fov = 26
	root.add_child(_camera)
	_camera.make_current()


func _light(angles: Vector3, color: Color, energy: float) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = angles
	light.light_color = color
	light.light_energy = energy
	root.add_child(light)


func _process(_delta: float) -> bool:
	var i := _frame / 5
	var view: Array = _views[i]
	if _frame == 0:
		_actor.face(Vector3.BACK * 5.0)
	match _frame % 5:
		0:
			var club := load("res://data/teams/%s.tres" % view[0]) as TeamDef
			var player := club.player(view[1])
			_actor.set_look(club.primary_color, "", club.secondary_color, true, club.id)
			_actor.personality = PlayerIdentity.role(player)
			_actor.set_player(player.id, player.number, player.body)
			_actor.set_glove_visible(view[2])
			if _motion:
				_actor.set_lefty(i == 4)
				_actor.animate(view[4], 1.0 / 60.0, 7.0, false, view[5])
				_actor._player.advance(0.14)
				if view[4] in [ActorView.Pose.CHASE, ActorView.Pose.RUN]:
					_actor._player.seek(view[5], true)
			else:
				_actor._pose = view[4]
			_actor._player.pause()
			_environment.background_color = Color("0d1a32").lerp(club.primary_color, 0.25)
		2:
			var sk := _actor._skeleton
			var head := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Head")).origin
			var target := head + Vector3.UP * (0.044 if _motion else 0.106)
			var offset := Vector3(0, 0.01, 1.98) if _motion else Vector3(0, -0.09, 1.44)
			if _hair:
				target = head + Vector3.UP * 0.072
				offset = Vector3(0, 0.054, 1.80 if i == 4 else 1.5)
			elif _league:
				target = head + Vector3.UP * 0.115
				offset = Vector3(0, -0.038, 1.32)
			offset = offset.rotated(Vector3.UP, deg_to_rad(view[3]))
			_camera.look_at_from_position(target + offset, target)
		4:
			var shot := root.get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			var size := shot.get_size()
			if _sheet == null:
				_sheet = Image.create(size.x * _cols, size.y * ceili(float(_views.size()) / _cols), false, Image.FORMAT_RGB8)
			_sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, size), size * Vector2i(i % _cols, i / _cols))
			if i + 1 == _views.size():
				var err := _sheet.save_png(OS.get_cmdline_user_args()[0])
				quit(err)
				return true
	_frame += 1
	return false
