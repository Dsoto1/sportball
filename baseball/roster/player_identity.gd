class_name PlayerIdentity
extends RefCounted
## A persistent scouting read. Match form, team order and game RNG never
## change a player's habits. Explicit roles take priority over defaults.
enum { STEADY, SPARK, POWER, FLAIR }
const NAMES := ["Technician", "Sparkplug", "Enforcer", "Showman"]
const MOVES := ["Salute", "Pump", "Flex", "Wings"]
const TITLES := ["CAP SALUTE", "FIST PUMP", "POWER FLEX", "WINGS UP"]
const BAT := ["Waits for strikes. Plays the safe base.", "Pounces early. Tests the relay.", "Sells out for power when ahead.", "Attacks the first pitch. Takes risks."]
const PITCH := ["Works the edges when ahead.", "Changes speeds after a strike.", "Challenges hitters with heat.", "Hunts strikeouts with breaking balls."]
const NAMED := {
	&"rwg_brightwater": STEADY, &"rwg_paskett": SPARK, &"rwg_calloway": SPARK,
	&"rwg_hollerith": STEADY, &"nhg_vandermeer": POWER, &"iss_mcallister": POWER,
	&"nhg_who": FLAIR, &"nhg_tomorrow": FLAIR,
}


static func role(p: PlayerDef) -> int:
	if p == null:
		return STEADY
	if NAMED.has(p.id):
		return NAMED[p.id]
	if p.traits.has(&"showboat"):
		return FLAIR
	if p.is_pitcher():
		if p.stuff >= 76 and p.control < p.stuff:
			return FLAIR
		if p.velocity >= 70 and p.velocity > p.control:
			return POWER
		return SPARK if p.stuff > p.control else STEADY
	if p.power >= 80:
		return FLAIR
	if p.speed >= 70 and p.speed > p.power:
		return SPARK
	if p.power >= 65 or p.arm >= 76:
		return POWER
	return STEADY


static func charisma(p: PlayerDef) -> int:
	if p == null:
		return 0
	if p.charisma >= 0:
		return p.charisma
	var presence := 17 if PlayerTraits.for_player(p).has(&"showboat") else 0
	return mini(100, 38 + posmod(hash(String(p.id)), 38) + presence + (6 if p.nickname != "" else 0))


static func swing_scale(kind: int, strike: bool, balls: int, strikes: int) -> float:
	if strikes == 2:
		return 1.0
	match kind:
		STEADY:
			return 1.0 if strike else 0.58
		SPARK:
			return 1.20 if strike and strikes == 0 else 1.0
		FLAIR:
			return 1.30 if balls + strikes == 0 else 1.0
	return 1.0


static func pitch_scale(kind: int, category: StringName, balls: int, strikes: int, last: StringName, id: StringName) -> float:
	if balls >= 3:
		return 1.0
	match kind:
		SPARK:
			if strikes > 0 and last != id and category == &"offspeed":
				return 1.85
		POWER:
			if category == &"fastball":
				return 1.55
		FLAIR:
			if strikes == 2 and category == &"breaking":
				return 2.1
	return 1.0


## Seconds that a runner is willing to give up on a discretionary advance.
static func risk(kind: int) -> float:
	return [-0.11, 0.14, -0.035, 0.09][kind]


## Break close decisions only after the ordinary safe-out filters pass.
static func defense_bias(kind: int, base: int, turn: bool) -> float:
	if turn:
		return [0.16, 0.24, 0.0, 0.22][kind]
	if base == 4:
		return [0.0, 0.08, 0.35, 0.22][kind]
	if base == 1 and kind == STEADY:
		return 0.12
	return 0.0
