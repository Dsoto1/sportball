extends RefCounted
## Give the center fielder time to reach the wall. Use the park's actual
## air and fence to find a ball that just clears it, without changing either.


static func practice_contact(tuning: BaseballTuning) -> ContactResult:
	var contact := ContactResult.new()
	contact.outcome = ContactResult.Outcome.IN_PLAY
	contact.swing_type = SwingIntent.Type.POWER
	contact.quality = 1.0
	contact.launch_angle = 50.0
	contact.spray_angle = 0.0
	var low := tuning.exit_velocity_min
	var high := tuning.power_exit_velocity_max
	for i in 14:
		var speed := (low + high) * 0.5
		var flight := BallTrajectory.simulate(speed, contact.launch_angle, contact.spray_angle, tuning)
		if flight.result == BallTrajectory.Result.HOME_RUN:
			high = speed
			if flight.rest_point().y <= FieldingResolver.JUMP_HEIGHT:
				break  # already reachable without Wall Climber
		else:
			low = speed
	contact.exit_velocity = high
	return contact
