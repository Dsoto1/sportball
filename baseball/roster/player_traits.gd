class_name PlayerTraits
extends RefCounted
## The card and the simulation share one set of trait IDs. The defaults
## depend on baseball skills, never a player's form or the current seed.

const DESCRIPTIONS := {
	&"clutch": "Wider swing window with a runner on second or third.",
	&"fastball_hunter": "Wider swing window on fastballs, cutters and sinkers.",
	&"breaking_ball_specialist": "Wider swing window on sliders and curveballs.",
	&"first_pitch": "Hits harder on the first pitch of an at-bat.",
	&"two_strike": "A wider contact swing window with two strikes.",
	&"bunt_artist": "More time to square up a bunt.",
	&"rival_hunter": "Hits harder against the club’s rival.",
	&"glass_cannon": "Power swings hit harder but need more precise timing.",
	&"slow_starter": "Tighter swing timing in the first plate appearance.",
	&"wall_climber": "Reaches higher with more time to jump at the wall.",
	&"cannon_arm": "Throws over 27 m travel 10% faster.",
	&"double_play_artist": "An extra 50 ms to time the no-look turn at second.",
	&"bad_knees": "Takes 0.2 s longer to get up after a dive.",
	&"ace": "Better command with runners on second or third.",
	&"put_away": "More break and deception with two strikes.",
	&"closer": "Extra velocity in the final inning and extras.",
	&"high_heat": "Extra velocity on the first pitch of an at-bat.",
	&"corner_painter": "Better command on the first pitch of an at-bat.",
	&"wild_streak": "Less control with three balls.",
	&"showboat": "Highlight plays draw a louder cheer.",
}

# The cleanup hitter kept his original player ID when he became Axle.
const SIGNATURES := {
	&"iss_mcallister": [&"fastball_hunter", &"clutch", &"glass_cannon"],
	&"nhg_who": [&"rival_hunter", &"first_pitch", &"showboat", &"slow_starter"],
	&"nhg_vandermeer": [&"clutch", &"cannon_arm", &"fastball_hunter"],
	&"nhg_tomorrow": [&"high_heat", &"put_away", &"showboat", &"wild_streak"],
	&"rwg_hollerith": [&"ace", &"corner_painter", &"put_away"],
	&"rwg_calloway": [&"wall_climber", &"bunt_artist", &"two_strike"],
	&"rwg_brightwater": [&"double_play_artist", &"two_strike", &"bunt_artist"],
	&"rwg_paskett": [&"breaking_ball_specialist", &"clutch", &"bunt_artist"],
}


static func for_player(p: PlayerDef) -> Array[StringName]:
	var list: Array[StringName] = []
	if p == null:
		return list
	if not p.traits.is_empty():
		return p.traits.duplicate()
	if SIGNATURES.has(p.id):
		list.assign(SIGNATURES[p.id])
		return list
	if p.is_pitcher():
		list.append(&"high_heat" if p.velocity > p.control else &"corner_painter")
		if p.stamina <= 30:
			list.append(&"closer")
		else:
			list.append(&"put_away" if p.stuff > p.control else &"ace")
		if p.control < 55:
			list.append(&"wild_streak")
		return list

	# A pitch or count the hitter likes, then a role in the lineup.
	if p.power >= 70:
		list.append(&"fastball_hunter")
	elif p.eye >= 60:
		list.append(&"breaking_ball_specialist")
	else:
		list.append(&"two_strike" if p.contact >= 60 else &"first_pitch")
	if p.speed >= 70:
		list.append(&"bunt_artist")
	elif p.power >= 78 and p.contact < 65:
		list.append(&"glass_cannon")
	else:
		list.append(&"clutch" if p.contact >= p.power else &"rival_hunter")

	var pos := p.positions[0] if not p.positions.is_empty() else &""
	if pos in [&"lf", &"cf", &"rf"] and p.glove >= 65:
		list.append(&"wall_climber")
	elif pos in [&"ss", &"2b"] and p.glove >= 70:
		list.append(&"double_play_artist")
	if p.arm >= 74:
		list.append(&"cannon_arm")
	if list.size() < 4:
		if p.power >= 80:
			list.append(&"showboat")
		elif p.speed < 35:
			list.append(&"bad_knees")
		elif p.eye < 50:
			list.append(&"slow_starter")
	return list


static func title(id: StringName) -> String:
	match id:
		&"two_strike":
			return "Two-Strike Eye"
		&"put_away":
			return "Putaway Pitch"
	return String(id).capitalize()


static func description(id: StringName) -> String:
	return DESCRIPTIONS.get(id, "")


static func condition_name(level: int) -> String:
	return ["Cold", "Off", "Steady", "Sharp", "Hot"][clampi(level, -2, 2) + 2]


static func is_flaw(id: StringName) -> bool:
	return id in [&"bad_knees", &"slow_starter", &"wild_streak"]
