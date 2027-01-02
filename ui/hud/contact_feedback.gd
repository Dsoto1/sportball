class_name ContactFeedback
extends RefCounted
## Turns a resolved swing into words a player can learn from: how good the
## contact was, and why (timing, pitch location). Pure, so it can be tested.

enum Tier { MISS, WEAK, OK, SOLID, SWEET }
enum Feel { NORMAL, JAMMED, REACH, UNDER, TOPPED, BARREL }

## Contact quality at or above this is the sweet spot.
const SWEET := 0.9
const SOLID := 0.7
const OK := 0.45
## Timing within this fraction of the swing's window is sweet-spot timing
## ("perfect"); within HAIR it is "a hair" off.
const PERFECT_NORM := 0.12
const HAIR_NORM := 0.35


static func tier(contact: ContactResult) -> Tier:
	if contact.outcome == ContactResult.Outcome.WHIFF or contact.outcome == ContactResult.Outcome.TAKE:
		return Tier.MISS
	if contact.quality >= SWEET:
		return Tier.SWEET
	if contact.quality >= SOLID:
		return Tier.SOLID
	if contact.quality >= OK:
		return Tier.OK
	return Tier.WEAK


## {headline, detail, tier}. headline is empty except for a sweet-spot hit
## (kept rare, per the UI brief); detail always explains the swing.
## Meters per second to miles per hour (display only; physics stays SI).
const MPH := 2.23694


static func describe(contact: ContactResult, tuning: BaseballTuning) -> Dictionary:
	var t := tier(contact)
	var ms := roundi(contact.timing_offset * 1000.0)
	var off := absf(contact.timing_norm)
	var side := "early" if ms < 0 else "late"
	var timing := "PERFECT timing"
	if off > HAIR_NORM:
		timing = "%s %d ms" % [side, absi(ms)]
	elif off > PERFECT_NORM:
		timing = "a hair %s (%d ms)" % [side, absi(ms)]
	var spot := "middle of the zone"
	if contact.location_norm > tuning.reach_limit:
		spot = "way off the plate"
	elif contact.location_norm > 1.05:
		spot = "chased it outside the zone"
	elif contact.location_norm > tuning.sweet_zone:
		spot = "on the edge of the zone"
	if contact.is_bunt:
		var bunt := "BUNT DOWN" if contact.outcome == ContactResult.Outcome.IN_PLAY else ("FOUL BUNT" if contact.outcome == ContactResult.Outcome.FOUL else "MISSED THE BUNT")
		var where := "toward third" if contact.spray_angle < -8.0 else ("toward first" if contact.spray_angle > 8.0 else "back to the pitcher")
		var bunt_detail := "%s · %s" % [bunt, timing]
		if contact.outcome == ContactResult.Outcome.IN_PLAY:
			bunt_detail += " · %s, %d mph" % [where, roundi(contact.exit_velocity * MPH)]
		return {"headline": "", "detail": bunt_detail, "tier": Tier.MISS if contact.outcome != ContactResult.Outcome.IN_PLAY else Tier.OK}
	var label: String = {
		Tier.MISS: "MISSED",
		Tier.WEAK: "WEAK contact",
		Tier.OK: "OK contact",
		Tier.SOLID: "SOLID contact",
		Tier.SWEET: "SWEET SPOT",
	}[t]
	var headline := ""
	if t == Tier.SWEET and contact.outcome == ContactResult.Outcome.IN_PLAY:
		headline = "CRUSHED!" if contact.swing_type == SwingIntent.Type.POWER else "BARRELED!"
	var detail := "%s · %s · %s" % [label, timing, spot]
	if t != Tier.MISS and contact.outcome == ContactResult.Outcome.IN_PLAY:
		# Exit velocity and launch angle, in the units fans read them in.
		detail += " · %d mph, %d°" % [roundi(contact.exit_velocity * MPH), roundi(contact.launch_angle)]
	return {"headline": headline, "detail": detail, "tier": t}


## Describe the ball that actually came off the bat. Never turn a squared
## inside strike into a jam just because of where it crossed the plate.
static func feel(hit: ContactResult, pitch: PitchResult, lefty: bool, tuning: BaseballTuning) -> Feel:
	if hit.is_bunt or hit.outcome not in [ContactResult.Outcome.FOUL, ContactResult.Outcome.IN_PLAY]:
		return Feel.NORMAL
	if hit.outcome == ContactResult.Outcome.IN_PLAY and tier(hit) == Tier.SWEET:
		return Feel.BARREL
	var across := pitch.location.x * (-1.0 if lefty else 1.0) / tuning.zone_half_width
	if not hit.squared_edge and hit.quality < SOLID:
		if across < -0.56 and hit.timing_norm >= -PERFECT_NORM:
			return Feel.JAMMED
		if across > 0.56:
			return Feel.REACH
	if hit.exit_velocity > 0.0:
		if hit.launch_angle >= 42.0:
			return Feel.UNDER
		if hit.launch_angle <= -4.0:
			return Feel.TOPPED
	return Feel.NORMAL


static func contact_word(kind: Feel) -> String:
	return ["", "JAMMED", "REACHING", "UNDER IT", "TOPPED", "BARRELED"][kind]
