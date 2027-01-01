class_name PitchIntent
extends RefCounted
## What the pitcher (human or AI) asked for.

var family_id: StringName
## Intended finishing point in the plate plane (x, height).
var aim: Vector2
## 0 = perfect meter, 1 = fully missed.
var meter_error: float
var scatter_scale := 1.0
var movement_scale := 1.0
var deception_bonus := 0.0
## Power releases and assist can change speed (1 = normal).
var speed_scale: float = 1.0
## Quick delivery from the stretch: less time for a base stealer, at the
## cost of command and a little velocity.
var slide_step: bool = false


func _init(p_family_id: StringName, p_aim: Vector2, p_meter_error: float) -> void:
	family_id = p_family_id
	aim = p_aim
	meter_error = clampf(p_meter_error, 0.0, 1.0)
