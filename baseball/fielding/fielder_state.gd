class_name FielderState
extends RefCounted
## A defender's position and physical abilities for intercept math.

var id: StringName
var start: Vector3
var speed: float
var reaction: float
var reach: float
var dive_reach: float
var player_id: StringName = &""
## Situational abilities for this match, resolved once with the lineup.
var personality := -1
var wall_climber := false
var cannon_arm := false
var double_play_artist := false
var bad_knees := false
## Throw speed multiplier (arm rating).
var arm: float = 1.0
## Multipliers on this fielder's bobble and wild-throw chances.
var error_scale: float = 1.0
var throw_error_scale: float = 1.0


## players: field position id -> PlayerDef (missing = league average).
static func default_defense(tuning: BaseballTuning, players: Dictionary = {}) -> Array[FielderState]:
	var fielders: Array[FielderState] = []
	for i in tuning.fielder_ids.size():
		var f := FielderState.new()
		f.id = tuning.fielder_ids[i]
		f.start = FieldLayout.fielder_spot(i, tuning)
		f.speed = tuning.fielder_speed
		f.reaction = tuning.fielder_reaction
		f.reach = tuning.catch_reach
		f.dive_reach = tuning.dive_reach
		Ratings.apply_fielder(f, players.get(f.id), tuning)
		fielders.append(f)
	return fielders


## Cannon Arm only helps on throws longer than 27 metres. Apply the
## same speed to the runner's read, the AI's choice and the actual leg.
func arm_for_throw(origin: Vector3, target: Vector3) -> float:
	return arm * 1.10 if cannon_arm and origin.distance_squared_to(target) > 27.0 * 27.0 else arm


## Horizontal distance this fielder can cover t seconds after contact.
func coverage_at(t: float) -> float:
	return maxf(t - reaction, 0.0) * speed
