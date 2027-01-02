extends RefCounted
## Cage settings survive changing hitters and restarting a set. No draws
## from the exhibition RNG, even on a mixed bag or a dancing knuckleball.
enum Mode { FREE, TEN, TOUR }
enum Option { MODE, PITCH, SPEED, TARGET, TEAM, BATTER }
const MODES := ["Free swings", "Ten pitches", "Zone tour"]
const TITLES := ["Session", "Pitch", "Velocity", "Location", "Club", "Hitter"]
const NOTES := [
	"Repeat a pitch as often as you like.",
	"Score 7,000 points in ten pitches.",
	"Cover nine spots, then finish where you started.",
]
const COUNT := 10
const CENTER := 4
const MIX := 9
const MIN_MPH := 60
const MAX_MPH := 105
const STEP := 5
const TOUR := [4, 0, 8, 2, 6, 1, 7, 3, 5, 4]

var panel := false
var active := false
var row := 0
var mode := Mode.FREE
var family := 0
var mph := 85
var target := CENTER
var club := 0
var hitter := 0
var reps := 0
var score := 0
var chain := 0
var longest := 0
var fair := 0
var perfects := 0
var peak := 0
var last_points := 0
var bonus := 0
var results: Array[int] = []
var best := 0
var _records := {}
var _key := ""
var location := CENTER
var pitch: PitchResult
var flight: BallTrajectory
var rng: MatchRng
var _content: ContentLibrary
var _deck: MatchRng


func _init(library: ContentLibrary, default_club: int) -> void:
	_content = library
	club = default_club


func team() -> TeamDef:
	return _content.teams[club]


func batter() -> PlayerDef:
	return team().player(team().batting_order[hitter])


func target_name(cell: int) -> String:
	if cell == MIX:
		return "Random"
	var area := ["High", "Middle", "Low"][floori(cell / 3.0)] as String
	var col := cell % 3 - 1
	if col == 0:
		return "Center" if cell == CENTER else area
	var side := "inside" if (col > 0) == batter().bats_left() else "outside"
	return side.capitalize() if cell in [3, 5] else area + " " + side


func value(i: int) -> String:
	match i:
		Option.MODE: return MODES[mode]
		Option.PITCH: return "Mix" if family == _content.pitches.size() else _content.pitches[family].display_name
		Option.SPEED: return "%d mph" % mph
		Option.TARGET: return "All nine" if mode == Mode.TOUR else target_name(target)
		Option.TEAM: return team().full_name()
		Option.BATTER: return batter().display_name
	return ""


func change(i: int, step: int) -> void:
	match i:
		Option.MODE: mode = posmod(mode + step, MODES.size()) as Mode
		Option.PITCH: family = posmod(family + step, _content.pitches.size() + 1)
		Option.SPEED: mph = wrapi(mph + STEP * step, MIN_MPH, MAX_MPH + STEP)
		Option.TARGET:
			if mode != Mode.TOUR:
				target = posmod(target + step, MIX + 1)
		Option.TEAM:
			club = posmod(club + step, _content.teams.size())
			hitter = 0
		Option.BATTER: hitter = posmod(hitter + step, team().batting_order.size())


func start(seed_value: int, assist: bool) -> void:
	panel = false
	active = true
	reps = 0
	fair = 0
	score = 0
	chain = 0
	longest = 0
	perfects = 0
	last_points = 0
	bonus = 0
	peak = 0
	results.clear()
	pitch = null
	flight = null
	_key = str([mode, family, mph, -1 if mode == Mode.TOUR else target, batter().id, assist])
	best = _records.get(_key, 0)
	_deck = MatchRng.new(seed_value)


func complete() -> bool:
	return mode != Mode.FREE and reps >= COUNT


func next_pitch(tuning: BaseballTuning, lefty: bool, repeat := false) -> PitchResult:
	flight = null
	if repeat and pitch != null and mode == Mode.FREE:
		return pitch
	var index := family if family < _content.pitches.size() else _deck.pick_index(_content.pitches.size())
	var kind := _content.pitches[index]
	location = TOUR[reps] if mode == Mode.TOUR else target
	if location == MIX:
		location = _deck.pick_index(9)
	var size := Vector2(tuning.zone_half_width, (tuning.zone_top - tuning.zone_bottom) * 0.5)
	var aim := PitchResolver.zone_center(tuning) + Vector2(location % 3 - 1, 1 - floori(location / 3.0)) * size * 0.85
	var intent := PitchIntent.new(kind.id, aim, 0.0)
	intent.scatter_scale = 0.0
	intent.speed_scale = mph / (ContactFeedback.MPH * kind.speed)
	var seed_value := _deck.pick_index(2147483647)
	rng = MatchRng.new(seed_value)
	pitch = PitchResolver.resolve(intent, kind, tuning, MatchRng.new(seed_value), {"lefty": lefty})
	return pitch


func record(hit: ContactResult) -> void:
	if not active or complete():
		return
	reps += 1
	var in_play := hit.outcome == ContactResult.Outcome.IN_PLAY and not hit.is_bunt
	var perfect := in_play and ContactFeedback.tier(hit) == ContactFeedback.Tier.SWEET and absf(hit.timing_norm) <= ContactFeedback.PERFECT_NORM
	chain = chain + 1 if perfect else 0
	longest = maxi(longest, chain)
	perfects += int(perfect)
	fair += int(in_play)
	if in_play:
		peak = maxi(peak, roundi(hit.exit_velocity * ContactFeedback.MPH))
	bonus = 100 * clampi(chain - 1, 0, 5)
	if mode == Mode.TOUR and in_play and hit.squared_edge:
		bonus += 250
	last_points = roundi(hit.quality * 1000) + bonus if in_play else 0
	score += last_points
	if mode != Mode.FREE:
		results.append(last_points)
	if complete():
		_records[_key] = maxi(best, score)
