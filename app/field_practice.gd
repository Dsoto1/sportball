extends RefCounted
## Independent contact and error streams. A retry restores both.
enum { MIX, GROUND, GAP, TURN, HOME, WALL }
const TITLES := ["Mixed reps", "Ground balls", "Gap shots", "Turn two", "Throw home", "At the wall"]
const GOALS := ["Rotate through all five drills", "Beat the batter to first", "Hold the hitter to a single or less", "Get two outs on one grounder", "Tag the runner at the plate", "Bring back a home run"]
const TIPS := ["", "Queue first as you reach the ball.", "Sprint to the ball. Hold {show_play}+{throw_ball} and release on gold.", "Queue second, then first while the ball is in flight.", "Queue home before the pickup.", "Stay at the fence and jump on gold."]

var selected := MIX
var mode := MIX
var rep_seed := 0
var attempts := 0
var made := 0
var streak := 0
var feedback := ""
var notice := ""
var success := false
var _random: MatchRng
var _rotation: Array[int] = []


func _init(seed_value: int) -> void:
	_random = MatchRng.new(seed_value)


func next() -> void:
	rep_seed = _random.pick_index(2147483647)
	mode = selected
	if mode == MIX:
		if _rotation.is_empty():
			_rotation.assign(range(1, TITLES.size()))
		mode = _rotation.pop_at(_random.pick_index(_rotation.size()))


func prepare(state: MatchState, tuning: BaseballTuning) -> ContactResult:
	notice = ""
	var random := MatchRng.new(rep_seed)
	if mode == WALL:
		return preload("res://app/wall_drill.gd").practice_contact(tuning)
	var c := ContactResult.new()
	c.outcome = ContactResult.Outcome.IN_PLAY
	c.swing_type = SwingIntent.Type.CONTACT
	var side := -1 if random.chance(0.5) else 1
	match mode:
		GROUND:
			c.exit_velocity = random.randf_range(28, 36)
			c.launch_angle = random.randf_range(-14, -5)
			c.spray_angle = side * random.randf_range(9, 35)
		GAP:
			c.exit_velocity = random.randf_range(33, 37)
			c.launch_angle = random.randf_range(22, 30)
			c.spray_angle = side * random.randf_range(14, 22)
		TURN, HOME:
			var home := mode == HOME
			state.outs = 1 if home else 0
			state.lineup_index[MatchState.HOME] = 3
			state.bases[2 if home else 0] = state.lineups[MatchState.HOME][2]
			c.exit_velocity = random.randf_range(41.8, 42.6) if home else random.randf_range(20, 22)
			c.launch_angle = -4.39 if home else -23.0
			c.spray_angle = random.randf_range(-13, -12) if home else side * random.randf_range(18, 21)
	return c


## A hard feed may beat a slower infield on a fast surface. Put it
## closer to the middle infielder so the assigned play is still viable.
func project(c: ContactResult, state: MatchState, tuning: BaseballTuning, roster: MatchRoster) -> BallInPlay:
	var play := BallInPlay.create(c, state, tuning, roster)
	if mode in [HOME, GROUND] and play.fielding.fielder_id in [&"lf", &"cf", &"rf"]:
		c.spray_angle = signf(c.spray_angle) * 17.0
		play = BallInPlay.create(c, state, tuning, roster)
	return play


func score(outcome: PlayOutcome, fielding: FieldingResult) -> void:
	success = false
	match mode:
		GROUND:
			success = outcome.outs.any(func(out: Dictionary) -> bool: return out.base == 1)
		GAP:
			success = outcome.batter_base <= 1 and outcome.runs.is_empty()
		TURN:
			success = outcome.outs.size() >= 2
		HOME:
			success = outcome.outs.any(func(out: Dictionary) -> bool: return out.base == 4 and out.kind == PlayOutcome.OUT_TAG)
		WALL:
			success = fielding.is_wall_jump and fielding.caught_in_air
	attempts += 1
	made += int(success)
	streak = streak + 1 if success else 0
	var result := outcome.describe().capitalize()
	if success and mode == WALL:
		result = "Home run robbed"
	elif success and mode == HOME:
		result = "Tagged out"
	feedback = "%s   /   %s" % [TITLES[mode], result]
	if fielding.has_fielder():
		feedback += "    ·    Glove %.2fs" % fielding.secure_time
	if not outcome.throws.is_empty():
		feedback += "    ·    First release %.2fs" % outcome.throws[0].release
