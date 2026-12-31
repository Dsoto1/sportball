extends SceneTree
## One nine-play card per club in the next club's park. Measure reachability
## and completion under a fixed input strategy. No projection-only pickups.
## godot --headless -s res://tools/rush_sweep.gd

const Rush := preload("res://app/glove_rush.gd")
const BASES := [1, 2, 2, 4, 1, 2, 1, 2, 4]


func _initialize() -> void:
	var lib := ContentLibrary.load_default()
	var made: Array[int] = []
	made.resize(Rush.MODES.size())
	made.fill(0)
	var failed := 0
	for i in lib.teams.size():
		var away := lib.teams[i]
		var home := lib.teams[(i + 1) % lib.teams.size()]
		var tuning := lib.tuning_for(home.stadium_def)
		var roster := MatchRoster.new(away, home, 3575)
		var run := Rush.new()
		run.start(7153 + i)
		for k in Rush.MODES.size():
			run.deal()
			var state := MatchState.from_teams(away, home, lib.rules)
			state.is_top = false
			if not _attempt(run, state, tuning, roster):
				push_error("Unresolved %s in %s, seed %d" % [Rush.NAMES[k], home.stadium, run.seed_value])
				failed += 1
				break
			made[k] += int(run.rows[-1].made)
		print("[rush] ", away.id, " ", run.made, "/9 ", run.total)
	print("[rush] made by play ", made, " unresolved cards ", failed)
	quit(1 if failed else 0)


func _attempt(run: Rush, state: MatchState, t: BaseballTuning, roster: MatchRoster) -> bool:
	var k := run.rows.size()
	var contact := run.prepare(state, t)
	var bip := BallInPlay.create(contact, state, t, roster) if k == Rush.DIVE else run.deck.project(contact, state, t, roster)
	if not bip.fielding.has_fielder() or (k == 8 and not bip.fielding.is_wall_jump):
		return false
	var live := LiveFielding.new(bip.trajectory, bip.fielders, bip.fielding, t, bip.fielding.fielder_index)
	var play := bip.start_live(false)
	play.human_defense = true
	if k == Rush.DIVE:
		live.controlled = t.fielder_ids.find(&"ss")
		live.switch_after = 1.7
	if k == Rush.HIT_RUN:
		play.set_running_start(1, LivePlay.steal_head_start(play.runner(state.bases[0]).speed, 0.48, 0.15, t))
	var sent := 0
	var offense := {"base": 3, "advance": true} if k == 3 else {}
	while not play.is_done() and play.time < 22.0:
		var defense := {}
		var dive := k == Rush.DIVE and play.time >= 1.30 and sent == 0
		if not live.is_secured():
			var move := Vector2.LEFT if k == Rush.DIVE else _steer(live.route_target() - live.positions[live.controlled])
			live.step(t.sim_step, move, dive, live.jump_ready(), true)
			if live.wall_missed:
				return false
			if live.is_secured():
				play.secure(live.result)
		if sent == 0 and (dive or k != Rush.DIVE and play.time > 0.24):
			defense.throw = BASES[k]
			sent = 1
		elif sent == 1 and k in [2, 7] and play.ball == LivePlay.Ball.FLIGHT:
			defense.throw = 1
			sent = 2
		play.step(t.sim_step, defense, offense)
		offense = {}
	if not play.is_done():
		return false
	run.record(play.outcome(), live.result, live.controlled == live.result.fielder_index, true)
	return true


func _steer(offset: Vector3) -> Vector2:
	var move := Vector2.ZERO
	if offset.length() > 0.21:
		if absf(offset.x) > absf(offset.z) * 0.41:
			move.x = signf(offset.x)
		if absf(offset.z) > absf(offset.x) * 0.41:
			move.y = -signf(offset.z)
	return move.normalized()
