extends RefCounted
## Player-controlled releases and reads. The AI simulation and its seeded
## random stream are unchanged. All offsets below are seconds, late positive.
const COMMAND := 0.055
const POWER := 0.024
const REPEAT := &"repeat"
const CHANGE := &"change"


static func release(family: PitchFamilyDef, aim: Vector2, offset: float, power: bool, tuning: BaseballTuning) -> PitchIntent:
	var off := absf(offset)
	var miss := clampf((off - COMMAND) / (tuning.pitch_meter_sweep_time * tuning.pitch_meter_sweet_spot - COMMAND), 0.0, 1.0)
	# The short end of the meter cannot be a safe automatic release.
	if offset > COMMAND:
		miss = maxf(miss, 0.5 * smoothstep(COMMAND, tuning.pitch_meter_sweep_time * (1.0 - tuning.pitch_meter_sweet_spot), off))
	var intent := PitchIntent.new(family.id, aim, miss)
	if not power:
		intent.scatter_scale = lerpf(0.28, 1.0, smoothstep(0.0, COMMAND, off))
		return intent
	var fast := family.category == &"fastball"
	if off <= POWER:
		intent.speed_scale = 1.048 if fast else 1.0
		intent.movement_scale = 1.12 if fast else 1.32
		intent.deception_bonus = 0.13
	else:
		# Lose movement and command. An early yank can still miss the plate.
		intent.meter_error = maxf(miss, lerpf(0.20, 0.62, smoothstep(POWER, 0.13, off)))
		intent.movement_scale = 0.58
		intent.deception_bonus = -0.18
	return intent


## The hitter remembers the previous pitch of this plate appearance.
## Compare actual locations and speeds, not the pitcher's intended target.
static func read(last: PitchResult, family: StringName, location: Vector2, speed: float) -> StringName:
	if last == null:
		return &""
	var gap := last.location.distance_to(location)
	if last.family_id == family:
		return REPEAT if gap < 0.18 else &""
	if gap < 0.43 and absf(last.speed - speed) >= 4.0:
		return CHANGE
	return &""


static func adjust(swing: SwingIntent, last: PitchResult, pitch: PitchResult, cue: StringName) -> void:
	if swing.type not in [SwingIntent.Type.CONTACT, SwingIntent.Type.POWER]:
		return
	if cue == REPEAT:
		swing.timing_offset *= 0.70
		swing.power_scale *= 1.04
	elif cue == CHANGE:
		# Sitting on heat makes the batter early on a changeup, and vice versa.
		swing.timing_offset += clampf((last.travel_time - pitch.travel_time) * 0.52, -0.044, 0.044)


## A stalled frame can jump over the entire target. In that case show
## one early frame inside the band and resume from there. A stop delivered
## after a long frame while gold was visible uses that displayed position.
## Never correct a stop pressed outside the band or auto-stop the sweep.
static func meter_time(previous: float, elapsed: float, sweet: float, pressed: bool) -> float:
	if elapsed - previous <= 2.0 * POWER:
		return elapsed
	if pressed:
		return previous if absf(previous - sweet) <= POWER else elapsed
	if previous < sweet - POWER and elapsed > sweet + POWER:
		return sweet - POWER * 0.75
	return elapsed
