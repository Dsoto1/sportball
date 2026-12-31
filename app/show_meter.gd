extends RefCounted
## Presentation only. Read the settled result once per exhibition play.
var points := 0
var last: PlayOutcome
var headline := ""
var gain := 0
var charisma_bonus := 0
var artist: PlayerDef
var leader: PlayerDef
var scores := {}
var encore := ""
var tap_at := -1.0
const OPEN := 0.40
const CLOSE := 0.68
const BONUS := 10


static func no_look(outcome: PlayOutcome) -> bool:
	if outcome.kind != PlayOutcome.KIND_DOUBLE_PLAY or outcome.throws.size() != 2 or outcome.outs.size() != 2:
		return false
	if not outcome.errors.is_empty() or outcome.throws[0].get("base") != 2 or outcome.throws[0].get("wild", false):
		return false
	var turn := outcome.throws[1]
	return turn.get("base") == 1 and turn.get("no_look", "") == "clean" and not turn.get("wild", false) \
		and outcome.outs[0].base == 2 and outcome.outs[0].kind == PlayOutcome.OUT_FORCE \
		and outcome.outs[1].base == 1 and outcome.outs[1].kind == PlayOutcome.OUT_FORCE


## Only completed plays earn style credit. Never credit a throw that sailed.
static func highlight(o: PlayOutcome, f: FieldingResult) -> String:
	if o.outs.is_empty() or not o.errors.is_empty():
		return ""
	for leg in o.throws:
		if leg.get("wild", false) or leg.get("no_look", "") == "early":
			return ""
	if no_look(o):
		return "NO-LOOK TURN"
	if f != null:
		if f.is_wall_jump and f.caught_in_air:
			return "WALL ROBBERY"
		if f.is_leap:
			return "SKY HIGH"
		if f.is_block:
			return "STONEWALL"
		if f.manual_dive:
			return "FROM ONE KNEE" if not o.throws.is_empty() and o.throws[0].get("transfer", "") == "knee" else "FULL STRETCH"
	if o.throws.any(func(leg: Dictionary) -> bool: return leg.get("cannon", false)):
		return "CANNON"
	if o.throws.any(func(leg: Dictionary) -> bool: return leg.get("power", "") == "clean"):
		return "POWER THROW"
	if o.outs.any(func(out: Dictionary) -> bool: return out.base == 4 and out.kind == PlayOutcome.OUT_TAG):
		return "PLATE SAVE"
	if o.outs.size() >= 2:
		return "DOUBLE PLAY"
	if o.throws.any(func(leg: Dictionary) -> bool: return leg.get("transfer", "") == "perfect"):
		return "QUICK HANDS"
	return ""


func award(o: PlayOutcome, f: FieldingResult, batting: bool, player: PlayerDef = null) -> int:
	if o == last:
		return 0
	last = o
	artist = player
	charisma_bonus = 0
	encore = ""
	tap_at = -1.0
	headline = ""
	gain = 0
	if batting:
		match o.kind:
			PlayOutcome.KIND_HOME_RUN, PlayOutcome.KIND_INSIDE_PARK_HR:
				headline = "HOME RUN"
			PlayOutcome.KIND_TRIPLE:
				headline = "TRIPLE"
			PlayOutcome.KIND_DOUBLE:
				headline = "DOUBLE"
	else:
		headline = highlight(o, f)
	match headline:
		"NO-LOOK TURN", "WALL ROBBERY", "FROM ONE KNEE", "CANNON":
			gain = 35
		"HOME RUN", "TRIPLE", "SKY HIGH", "FULL STRETCH":
			gain = 25
		"DOUBLE", "QUICK HANDS":
			gain = 10
		"":
			return 0
		_:
			gain = 15
	if artist != null:
		charisma_bonus = roundi(gain * PlayerIdentity.charisma(artist) / 500.0)
		gain += charisma_bonus
	_credit(gain)
	return gain


func _credit(amount: int) -> void:
	credit_player(artist, amount)


## A runner can answer a previous tag on another player's hit. Credit
## the runner without redirecting the hitter's Encore or base award.
func credit_player(player: PlayerDef, amount: int) -> void:
	points += amount
	if player == null:
		return
	scores[player.id] = scores.get(player.id, 0) + amount
	if leader == null or scores[player.id] > scores[leader.id]:
		leader = player


static func partner_bonus(turns: int) -> int:
	return 10 if turns >= 5 else (8 if turns >= 2 else (5 if turns == 1 else 0))


## One press per finished highlight. Keep the original award intact.
func try_encore(progress: float, partner: PlayerDef = null, turns := 0) -> bool:
	if artist == null or gain == 0 or encore != "":
		return false
	tap_at = progress
	if progress < OPEN or progress > CLOSE:
		encore = "EARLY" if progress < OPEN else "LATE"
		return false
	encore = "ENCORE"
	_credit(BONUS)
	if partner != null and partner.id != artist.id and turns > 0:
		credit_player(partner, partner_bonus(turns))
	return true
