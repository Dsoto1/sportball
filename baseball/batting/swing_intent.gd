class_name SwingIntent
extends RefCounted
## What the batter (human or AI) did on one pitch.

## BUNT: square around and push the ball soft along the ground.
enum Type { NONE, CONTACT, POWER, BUNT }

var type: Type = Type.NONE
## Seconds relative to the pitch reaching the plate. Negative = early.
var timing_offset: float = 0.0
## Stick held at the swing, each axis -1..1. +X sends the ball toward
## right field, -X toward left; +Y lifts it, -Y chops it down. The bat finds
## the pitch's height on its own. Tracking also improves edge coverage.
var stick: Vector2 = Vector2.ZERO
## Direct control lets the hitter track an edge and fight off a close pitch.
var track_zone := false
var protect := false
var bats_left: bool = false
## Multiplies the timing window (batter's contact rating, Rookie assist).
var window_scale: float = 1.0
## Multiplies the swing's top exit velocity (batter's power rating).
var power_scale: float = 1.0
## The hitter's swing (SwingProfile); league average changes nothing.
var attack_angle: float = SwingProfile.LEAGUE_ATTACK_ANGLE
var attack_pull: float = SwingProfile.LEAGUE_PULL
var tilt: float = SwingProfile.LEAGUE_TILT


static func take() -> SwingIntent:
	return SwingIntent.new()


static func swing(p_type: Type, p_timing_offset: float, p_stick: Vector2 = Vector2.ZERO, p_bats_left: bool = false) -> SwingIntent:
	var intent := SwingIntent.new()
	intent.type = p_type
	intent.timing_offset = p_timing_offset
	intent.stick = p_stick.limit_length(1.0)
	intent.bats_left = p_bats_left
	return intent
