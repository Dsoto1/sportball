extends SceneTree
## godot --headless -s res://tools/practice_sweep.gd
## Check the feeds in every park. Projected fielding, no random errors
## and an ideal power release give a repeatable baseline for tuning.
## This is not a measurement of human catch rates or manual jumps.

const Practice := preload("res://app/field_practice.gd")
const SEED := 3575
const ROTATIONS := 5
var session := Practice.new(SEED)


func _initialize() -> void:
	var lib := ContentLibrary.load_default()
	var made := [0, 0, 0, 0, 0, 0]
	var rejected := 0
	for idx in lib.teams.size():
		var away := lib.teams[idx]
		var home := lib.teams[(idx + 1) % lib.teams.size()]
		var tuning := lib.tuning_for(home.stadium_def)
		var roster := MatchRoster.new(away, home, SEED)
		for j in ROTATIONS * (Practice.TITLES.size() - 1):
			session.next()
			var state := MatchState.from_teams(away, home, lib.rules)
			state.is_top = false
			var contact := session.prepare(state, tuning)
			var bip := session.project(contact, state, tuning, roster)
			if not _playable(bip):
				push_error("Unplayable %s in %s, seed %d" % [Practice.TITLES[session.mode], home.stadium, session.rep_seed])
				rejected += 1
			elif session.mode == Practice.WALL or _convert(bip):
				made[session.mode] += 1
	for mode in range(1, Practice.TITLES.size()):
		var measure := "reachable" if mode == Practice.WALL else "converted"
		print("[practice] %s %d/%d %s" % [Practice.TITLES[mode], made[mode], lib.teams.size() * ROTATIONS, measure])
	quit(1 if rejected else 0)


func _playable(bip: BallInPlay) -> bool:
	if not bip.fielding.has_fielder():
		return false
	if session.mode == Practice.WALL:
		return bip.fielding.is_wall_jump and bip.trajectory.result == BallTrajectory.Result.HOME_RUN
	if session.mode in [Practice.GROUND, Practice.TURN, Practice.HOME]:
		return bip.fielding.fielder_id not in [&"cf", &"lf", &"rf"]
	return true


func _convert(bip: BallInPlay) -> bool:
	var play := bip.start_live(true)
	play.human_defense = true
	var base: int = [0, 1, 2, 2, 4][session.mode]
	var offense := {"base": 3, "advance": true} if session.mode == Practice.HOME else {}
	var queued := false
	var relay := false
	while not play.is_done():
		var action := {}
		if not queued and bip.fielding.secure_time - play.time < 0.12:
			action = {"throw": base, "power": "clean"}
			queued = true
		elif session.mode == Practice.TURN and play.ball == LivePlay.Ball.FLIGHT and not relay:
			action = {"throw": 1}
			relay = true
		play.step(bip.tuning.sim_play_step, action, offense)
		offense = {}
	session.score(play.outcome(), bip.fielding)
	return session.success
