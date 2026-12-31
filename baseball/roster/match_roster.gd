class_name MatchRoster
extends RefCounted
## The two clubs and this match's form. Nothing is written back to the
## shared player resources. A placeholder match can still play without a roster.

var teams: Array[TeamDef] = []
var _players := {}
var _club := {}
var _traits := {}
var _opening := {}
var _form := {}
var _batted := {}
var _seen := 0
var _last: DomainEvent


func _init(away: TeamDef, home: TeamDef, seed_value: int = 0) -> void:
	teams = [away, home]
	for team in teams:
		for p in team.roster:
			_players[p.id] = p
			_club[p.id] = team
			_traits[p.id] = PlayerTraits.for_player(p)
			_opening[p.id] = _opening_condition(seed_value, p.id)


## Independent of roster order, sim draws and who bats first.
## 5% at each extreme, 20% either side, half start steady.
static func _opening_condition(seed_value: int, id: StringName) -> int:
	var roll := posmod(hash([seed_value, String(id)]), 20)
	if roll < 5:
		return -2 if roll == 0 else -1
	if roll >= 15:
		return 2 if roll == 19 else 1
	return 0


func player(id: StringName) -> PlayerDef:
	return _players.get(id)


func team_of(id: StringName) -> TeamDef:
	return _club.get(id)


func has_trait(id: StringName, trait_id: StringName) -> bool:
	return _traits.has(id) and _traits[id].has(trait_id)


func condition(id: StringName, state: MatchState) -> int:
	if state == null:
		return _opening.get(id, 0)
	_update_form(state.events)
	return _form.get(id, _opening.get(id, 0))


func _change(id: StringName, amount: int) -> void:
	if _opening.has(id):
		_form[id] = clampi(_form.get(id, _opening[id]) + amount, -2, 2)


## The HUD and the sim read the same event log. Fold each new result once,
## even if a player card is redrawn every frame. A different log starts fresh.
func _update_form(events: Array[DomainEvent]) -> void:
	if _seen > events.size() or (_seen > 0 and events[_seen - 1] != _last):
		_form.clear()
		_batted.clear()
		_seen = 0
	while _seen < events.size():
		_last = events[_seen]
		_seen += 1
		var data := _last.data
		if _last.type == DomainEvent.RUN_SCORED:
			_change(data.get("pitcher", &""), -1)
		elif _last.type == DomainEvent.PLATE_APPEARANCE_ENDED:
			var batter: StringName = data["batter"]
			_batted[batter] = true
			if data["result"] in GameLines.HITS:
				_change(batter, 1)
			elif data["result"] == &"strikeout":
				_change(batter, -1)
				_change(data.get("pitcher", &""), 1)
			elif data["result"] == &"walk":
				_change(data.get("pitcher", &""), -1)


static func _scoring_position(state: MatchState) -> bool:
	return state.runner_on(2) != &"" or state.runner_on(3) != &""


func apply_batter(swing: SwingIntent, p: PlayerDef, state: MatchState, pitch: PitchResult, tuning: BaseballTuning) -> void:
	Ratings.apply_batter(swing, p, tuning)
	if p == null:
		return
	var id := p.id
	swing.window_scale *= 1.0 + condition(id, state) * 0.025
	if swing.type == SwingIntent.Type.BUNT:
		if has_trait(id, &"bunt_artist"):
			swing.window_scale *= 1.15
		return
	if has_trait(id, &"clutch") and _scoring_position(state):
		swing.window_scale *= 1.07
	if has_trait(id, &"fastball_hunter") and pitch.family_id in [&"fastball", &"sinker", &"cutter"]:
		swing.window_scale *= 1.06
	if has_trait(id, &"breaking_ball_specialist") and pitch.family_id in [&"curveball", &"slider"]:
		swing.window_scale *= 1.08
	if has_trait(id, &"first_pitch") and state.balls == 0 and state.strikes == 0:
		swing.power_scale *= 1.04
	if has_trait(id, &"two_strike") and swing.type == SwingIntent.Type.CONTACT and state.strikes == 2:
		swing.window_scale *= 1.08
	if has_trait(id, &"slow_starter") and not _batted.has(id):
		swing.window_scale *= 0.92
	if has_trait(id, &"glass_cannon") and swing.type == SwingIntent.Type.POWER:
		swing.window_scale *= 0.90
		swing.power_scale *= 1.05
	if has_trait(id, &"rival_hunter") and team_of(id).rival == teams[state.fielding_team()].id:
		swing.power_scale *= 1.035


func pitcher_mods(p: PlayerDef, state: MatchState, tuning: BaseballTuning) -> Dictionary:
	if p == null:
		return {}
	var id := p.id
	var mods := Ratings.pitcher_mods(p, state.pitches_thrown(id), tuning)
	mods["scatter"] *= 1.0 - condition(id, state) * 0.04
	if has_trait(id, &"ace") and _scoring_position(state):
		mods["scatter"] *= 0.88
	if state.balls == 0 and state.strikes == 0:
		if has_trait(id, &"high_heat"):
			mods["speed"] *= 1.025
		if has_trait(id, &"corner_painter"):
			mods["scatter"] *= 0.90
	if has_trait(id, &"put_away") and state.strikes == 2:
		mods["break"] *= 1.08
		mods["deception"] += 0.04
	if has_trait(id, &"closer") and state.inning >= state.innings_scheduled:
		mods["speed"] *= 1.03
	if has_trait(id, &"wild_streak") and state.balls == 3:
		mods["scatter"] *= 1.18
	return mods


## Applied after Ratings.apply_fielder to the match's own fielder snapshot.
func apply_defense(f: FielderState, p: PlayerDef, state: MatchState) -> void:
	if p == null:
		return
	var risk := 1.0 - condition(p.id, state) * 0.05
	f.error_scale *= risk
	f.throw_error_scale *= risk
	f.personality = PlayerIdentity.role(p)
	f.wall_climber = has_trait(p.id, &"wall_climber")
	f.cannon_arm = has_trait(p.id, &"cannon_arm")
	f.double_play_artist = has_trait(p.id, &"double_play_artist")
	f.bad_knees = has_trait(p.id, &"bad_knees")
