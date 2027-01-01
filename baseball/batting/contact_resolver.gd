class_name ContactResolver
extends RefCounted
## Timing-first contact. The bat finds the pitch's height automatically.
## Timing sets quality and pull/push; pitch location costs quality the
## farther it is from the heart of the zone (chasing is punished); the
## stick at the swing nudges spray and loft. Mishits scatter more.
## Power trades a smaller timing window and worse coverage for speed.


static func resolve(pitch: PitchResult, swing: SwingIntent, tuning: BaseballTuning, rng: MatchRng) -> ContactResult:
	var result := ContactResult.new()
	result.swing_type = swing.type
	if swing.type == SwingIntent.Type.NONE:
		result.outcome = ContactResult.Outcome.TAKE
		return result

	if swing.type == SwingIntent.Type.BUNT:
		return _bunt(pitch, swing, tuning, rng, result)
	var power := swing.type == SwingIntent.Type.POWER
	var window := (tuning.power_timing_window if power else tuning.contact_timing_window) * swing.window_scale
	result.timing_offset = swing.timing_offset
	result.timing_norm = swing.timing_offset / window
	result.location_norm = location_norm(pitch.location, tuning)

	var t_abs := absf(result.timing_norm)
	# A contact swing with two strikes can spoil a pitch just beyond
	# the normal foul band. No extra fair balls or reach into the dirt.
	if swing.protect and not power and pitch.in_zone and t_abs > tuning.foul_timing_band and t_abs <= tuning.foul_timing_band + 0.28 and result.location_norm <= tuning.reach_limit:
		result.outcome = ContactResult.Outcome.FOUL
		result.fought_off = true
		return result
	if t_abs > 1.0 or result.location_norm > tuning.reach_limit:
		var foul := t_abs <= tuning.foul_timing_band and result.location_norm <= tuning.reach_limit
		result.outcome = ContactResult.Outcome.FOUL if foul else ContactResult.Outcome.WHIFF
		return result

	var coverage := maxf(result.location_norm - tuning.sweet_zone, 0.0) * tuning.location_penalty
	if power:
		coverage *= tuning.power_location_penalty_scale
	var tracking := 0.0
	var timing_error := t_abs
	if swing.track_zone:
		# Time a center cut without steering. On the edges, bringing the
		# yellow marker to the pitch buys back coverage. No magnet on balls.
		if pitch.in_zone and coverage > 0.0:
			var half := Vector2(tuning.zone_half_width, (tuning.zone_top - tuning.zone_bottom) * 0.5)
			var target := (pitch.location - PitchResolver.zone_center(tuning)) / half
			tracking = smoothstep(0.0, 0.64, target.length() - target.distance_to(swing.stick))
			coverage *= 1.0 - 0.88 * tracking
			result.squared_edge = tracking >= 0.65 and t_abs < 0.35
		# A few milliseconds around the sweet spot should feel as solid
		# as frame-perfect contact. Preserve pull, push and the foul limits.
		timing_error *= lerpf(0.32, 1.0, smoothstep(0.09, 0.54, t_abs))
	var error := sqrt(timing_error * timing_error * tuning.timing_weight + coverage * coverage)
	result.quality = clampf(1.0 - error, 0.0, 1.0)
	var ev_max := (tuning.power_exit_velocity_max if power else tuning.contact_exit_velocity_max) * swing.power_scale
	result.exit_velocity = lerpf(tuning.exit_velocity_min, ev_max, pow(result.quality, tuning.exit_velocity_curve))

	var miss := 1.0 - result.quality
	var center := PitchResolver.zone_center(tuning)
	var height := (pitch.location.y - center.y) / ((tuning.zone_top - tuning.zone_bottom) * 0.5)
	var base_launch := tuning.power_base_launch if power else tuning.contact_base_launch
	# His swing: uppercutters lift the ball, flat swings keep it down; a
	# steep swing path follows the pitch height more.
	var per_height := tuning.launch_per_height * (1.0 + (swing.tilt - SwingProfile.LEAGUE_TILT) * tuning.tilt_launch_per_height)
	# Spend part of a matched input reaching the ball. Tracking a low
	# strike can still drive a liner instead of forcing a grounder.
	var steer := swing.stick * (1.0 - 0.62 * tracking)
	var launch := base_launch + steer.y * tuning.stick_lift + height * per_height + pitch.launch_bias
	launch += (swing.attack_angle - SwingProfile.LEAGUE_ATTACK_ANGLE) * tuning.attack_angle_launch
	launch += rng.randfn(0.0, tuning.launch_noise + miss * tuning.mishit_launch_spread)
	result.launch_angle = clampf(launch, -25.0, 80.0)

	# Early swings pull the ball. A right-handed batter pulls to left field (-).
	var hand := -1.0 if swing.bats_left else 1.0
	var spray := result.timing_norm * tuning.spray_per_timing * hand
	spray += pitch.location.x / tuning.zone_half_width * tuning.spray_per_location
	spray += steer.x * tuning.stick_spray
	# Pull hitters pull it, opposite-field swings push it the other way.
	spray -= (swing.attack_pull - SwingProfile.LEAGUE_PULL) * tuning.attack_direction_spray * hand
	spray += rng.randfn(0.0, tuning.spray_noise + miss * tuning.mishit_spray_spread)
	result.spray_angle = spray

	if result.quality < tuning.min_fair_quality or not FieldLayout.is_fair_angle(spray, tuning):
		result.outcome = ContactResult.Outcome.FOUL
	else:
		result.outcome = ContactResult.Outcome.IN_PLAY
	return result


## A bunt: a big timing window (the bat is held out), but the ball comes
## off soft and on the ground. The stick places it: left pushes it down the
## third-base line, right toward first. High pitches pop up; poor bunts come
## off harder and straighter, right at a fielder.
static func _bunt(pitch: PitchResult, swing: SwingIntent, tuning: BaseballTuning, rng: MatchRng, result: ContactResult) -> ContactResult:
	result.is_bunt = true
	var window := tuning.bunt_timing_window * swing.window_scale
	result.timing_offset = swing.timing_offset
	result.timing_norm = swing.timing_offset / window
	result.location_norm = location_norm(pitch.location, tuning)
	var t_abs := absf(result.timing_norm)
	if result.location_norm > tuning.bunt_reach_limit:
		result.outcome = ContactResult.Outcome.WHIFF
		return result
	if t_abs > 1.0:
		result.outcome = ContactResult.Outcome.FOUL
		return result
	var coverage := maxf(result.location_norm - tuning.sweet_zone, 0.0) * tuning.location_penalty
	result.quality = clampf(1.0 - sqrt(t_abs * t_abs * tuning.timing_weight + coverage * coverage), 0.0, 1.0)
	var miss := 1.0 - result.quality
	result.exit_velocity = maxf(tuning.bunt_exit_velocity + miss * tuning.bunt_mishit_velocity + rng.randfn(0.0, tuning.bunt_velocity_noise), 4.0)
	var center := PitchResolver.zone_center(tuning)
	var height := (pitch.location.y - center.y) / ((tuning.zone_top - tuning.zone_bottom) * 0.5)
	var launch := tuning.bunt_launch + maxf(height, 0.0) * tuning.bunt_launch_per_height + rng.randfn(0.0, tuning.bunt_launch_noise + miss * tuning.bunt_mishit_launch)
	result.launch_angle = clampf(launch, -30.0, 75.0)
	var hand := -1.0 if swing.bats_left else 1.0
	var spray := swing.stick.x * tuning.bunt_placement * (1.0 - miss * 0.5) + result.timing_norm * tuning.bunt_spray_per_timing * hand
	spray += rng.randfn(0.0, tuning.bunt_spray_noise + miss * tuning.mishit_spray_spread)
	result.spray_angle = spray
	if result.quality < tuning.bunt_min_fair_quality or not FieldLayout.is_fair_angle(spray, tuning):
		result.outcome = ContactResult.Outcome.FOUL
	else:
		result.outcome = ContactResult.Outcome.IN_PLAY
	return result


## Distance of a pitch from the zone center in zone half-sizes:
## 0 = middle-middle, 1 = on an edge, sqrt(2) = a corner.
static func location_norm(location: Vector2, tuning: BaseballTuning) -> float:
	var center := PitchResolver.zone_center(tuning)
	var half := Vector2(tuning.zone_half_width, (tuning.zone_top - tuning.zone_bottom) * 0.5)
	return Vector2((location.x - center.x) / half.x, (location.y - center.y) / half.y).length()


## Pitch call for anything that is not a ball in play; -1 for in play.
static func call_for(pitch: PitchResult, contact: ContactResult) -> int:
	match contact.outcome:
		ContactResult.Outcome.TAKE:
			return MatchState.PitchCall.CALLED_STRIKE if pitch.in_zone else MatchState.PitchCall.BALL
		ContactResult.Outcome.WHIFF:
			return MatchState.PitchCall.SWINGING_STRIKE
		ContactResult.Outcome.FOUL:
			return MatchState.PitchCall.FOUL_BUNT if contact.is_bunt else MatchState.PitchCall.FOUL
	return -1
