extends RefCounted
## A fixed sequence of situations with a new seed for each fresh card.
## All scoring is downstream of the ordinary fielding and runner simulation.
const Practice := preload("res://app/field_practice.gd")
const Show := preload("res://app/show_meter.gd")
const MODES := [Practice.GROUND, Practice.GAP, Practice.TURN,
	Practice.HOME, Practice.GROUND, Practice.GAP,
	Practice.GROUND, Practice.TURN, Practice.WALL]
const NAMES := ["FIRST STEP", "THE GAP", "TURN TWO", "SAVE THE RUN", "HIT & RUN", "NO FLY ZONE", "IN THE HOLE", "LAST TWO", "ROB THE HOMER"]
const GOALS := ["Get the out at first", "Hold the batter to a single or less", "Get both force outs",
	"Tag the runner at home", "Runner stealing. Take the out at first", "Catch it before the bounce",
	"Dive and get the out at first", "Turn two to end the inning", "Make the catch at the wall"]
const HINTS := ["{throw_base_1} Queue first as the rings meet", "{sprint} Sprint to the marker and aim for second", "{throw_base_2} Throw to second, then {throw_base_1} first",
	"{throw_base_4} Queue home and let the catcher tag", "Ignore the lead runner and throw {throw_base_1} first", "{sprint} Sprint early and settle under the ball",
	"{sprint} Sprint left, {dive} dive and queue {throw_base_1} first", "Throw {throw_base_2} then {show_play}+{throw_base_1} on gold for a no-look", "Get to the wall and jump {show_play}+{dive} on gold"]
const HIT_RUN := 4
const FLY := 5
const DIVE := 6
const RECORDS := "user://glove_rush.cfg"
const CUTS := [3000, 5500, 8000]
const MEDALS := ["", "BRONZE", "SILVER", "GOLD"]

var active := false
var panel := false
var seed_value := 0
var assisted := false
var key := ""
var best := 0
var new_best := false
var save_error := false
var total := 0
var chain := 0
var longest := 0
var made := 0
var rows: Array[Dictionary] = []
var previous: Array[int] = []
var deck: Practice
var notice := ""
var _seeds: Array[int] = []


func configure(matchup: String, assist: bool) -> void:
	key = matchup
	assisted = assist
	best = read_best()


func read_best() -> int:
	var cfg := ConfigFile.new()
	if key.is_empty() or cfg.load(RECORDS) != OK:
		return 0
	return int(cfg.get_value("assist" if assisted else "manual", key, 0))


func save_best() -> void:
	if not complete() or key.is_empty():
		return
	var cfg := ConfigFile.new()
	var err := cfg.load(RECORDS)
	if err not in [OK, ERR_FILE_NOT_FOUND]:
		save_error = true
		return
	var section := "assist" if assisted else "manual"
	best = int(cfg.get_value(section, key, 0))
	if total <= best:
		return
	cfg.set_value(section, key, total)
	save_error = cfg.save(RECORDS) != OK
	if not save_error:
		new_best = true
		best = total


## Compare against the previous completed run only on an explicit rematch.
func start(value: int, rematch := false) -> void:
	previous.clear()
	if rematch and complete() and value == seed_value:
		var running := 0
		for row in rows:
			running += row.points
			previous.append(running)
	seed_value = value
	var rng := MatchRng.new(value)
	deck = Practice.new(value)
	_seeds.clear()
	for i in MODES.size():
		_seeds.append(rng.pick_index(2147483647))
	notice = ""
	active = true
	panel = false
	new_best = false
	save_error = false
	total = 0
	chain = 0
	longest = 0
	made = 0
	rows.clear()
	deal()


func deal() -> void:
	deck.rep_seed = _seeds[rows.size()]
	deck.mode = MODES[rows.size()]


func complete() -> bool:
	return rows.size() == MODES.size()


func pace() -> String:
	if previous.is_empty() or rows.is_empty():
		return ""
	var diff := total - previous[rows.size() - 1]
	return "EVEN" if diff == 0 else "%+d VS LAST" % diff


func medal() -> String:
	return MEDALS[int(total >= CUTS[0]) + int(total >= CUTS[1]) + int(total >= CUTS[2])]


func prepare(state: MatchState, t: BaseballTuning) -> ContactResult:
	var c := deck.prepare(state, t)
	match rows.size():
		HIT_RUN:
			state.bases[0] = state.lineups[MatchState.HOME][-1]
			c.exit_velocity = 30.0
			c.launch_angle = -6.0
			c.spray_angle = -15.0
		FLY:
			# Plenty of hang time for a good first step on either side.
			c.exit_velocity = 35.0
			c.launch_angle = 34.0
			c.spray_angle = signf(c.spray_angle) * 11.0
		DIVE:
			c.exit_velocity = 36.0
			c.launch_angle = -9.0
			c.spray_angle = -32.0
		7:
			state.outs = 1
	return c


func record(o: PlayOutcome, f: FieldingResult, own_glove: bool, engaged: bool) -> void:
	if not active or complete():
		return
	deck.score(o, f)
	var success := deck.success
	var index := rows.size()
	if index == FLY:
		success = f.caught_in_air and not o.outs.is_empty()
	elif index == DIVE:
		success = success and f.manual_dive
	elif deck.mode == Practice.TURN:
		success = success and o.outs[0].base == 2 and o.outs[1].base == 1
	success = success and engaged
	var style := Show.highlight(o, f) if success and own_glove else ""
	# A throw that stops a double can meet the gap objective without an out.
	if index == 1 and success and own_glove and not o.throws.is_empty():
		var first := o.throws[0]
		if first.get("cannon", false) and first.base == 2 and not first.get("wild", false):
			style = "CANNON"
	var bonus := 0
	if style in ["NO-LOOK TURN", "FROM ONE KNEE", "WALL ROBBERY", "CANNON"]:
		bonus = 500
	elif style != "" and style not in ["DOUBLE PLAY", "PLATE SAVE"]:
		bonus = 250
	if index == 1 and success and own_glove and f.caught_in_air and bonus == 0:
		style = "FLY OUT"
		bonus = 250
	chain = chain + 1 if success else 0
	longest = maxi(longest, chain)
	made += int(success)
	var points := 0
	if success:
		points = (800 if own_glove else 400) + 100 * mini(4, chain - 1) + bonus
		if not own_glove:
			style = "BACKUP"
		elif style.is_empty():
			style = "CLEAN PLAY"
	else:
		style = _miss_reason(index, f, o) if engaged else "NO INPUT"
	total += points
	rows.append({"made": success, "style": style, "points": points, "chain": chain})


func _miss_reason(index: int, f: FieldingResult, o: PlayOutcome) -> String:
	match index:
		FLY:
			return "ON THE BOUNCE"
		DIVE:
			if not f.manual_dive:
				return "DIVE MISSED"
	match deck.mode:
		Practice.WALL:
			return "OVER THE WALL"
		Practice.GAP:
			return "EXTRA BASES"
		Practice.TURN:
			return "ONLY ONE OUT" if o.outs.size() == 1 else "TURN MISSED"
		Practice.HOME:
			return "RUN SCORED" if not o.runs.is_empty() else "NO TAG"
	return "SAFE AT FIRST"
