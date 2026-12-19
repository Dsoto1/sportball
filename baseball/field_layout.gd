class_name FieldLayout
extends RefCounted
## Field geometry. Base distance is a rule of the game; fence shape is
## stadium balance and comes from tuning.
## Base indices: 0 = home (batter), 1 = first, 2 = second, 3 = third,
## 4 = home again (scored).

const BASE_DISTANCE := 27.43
## The bags at first, second and third: 15 in square, 4 in tall, turned
## 45 degrees to the baselines (home plate lies flush with the ground).
const BASE_SIZE := 0.381
const BASE_HEIGHT := 0.1016
const HOME := 0
const FIRST := 1
const SECOND := 2
const THIRD := 3
const SCORED := 4
const COVER_PREFERENCE := {1: [&"1b", &"p", &"2b"], 2: [&"2b", &"ss"], 3: [&"3b", &"ss"], 4: [&"c", &"p"]}


## The receiver in the rules must be the same player shown on the bag.
static func cover_assignments(tuning: BaseballTuning, fielder_index: int, cutoff: int = -1) -> Dictionary:
	var covers := {}
	var used := {fielder_index: true, cutoff: true}
	for base in [1, 2, 3, 4]:
		for id: StringName in COVER_PREFERENCE[base]:
			var i := tuning.fielder_ids.find(id)
			if i >= 0 and not used.has(i):
				covers[base] = i
				used[i] = true
				break
	return covers


static func base_position(base: int) -> Vector3:
	var half := BASE_DISTANCE / sqrt(2.0)
	match base % 4:
		FIRST:
			return Vector3(half, 0.0, -half)
		SECOND:
			return Vector3(0.0, 0.0, -2.0 * half)
		THIRD:
			return Vector3(-half, 0.0, -half)
		_:
			return Vector3.ZERO


## Horizontal spray angle of a field point: 0 = straight to center field,
## positive toward the first-base (right field) line.
static func spray_angle_of(point: Vector3) -> float:
	return rad_to_deg(atan2(point.x, -point.z))


static func direction_for_spray(spray_deg: float) -> Vector3:
	var s := deg_to_rad(spray_deg)
	return Vector3(sin(s), 0.0, -cos(s))


static func fence_distance(spray_deg: float, tuning: BaseballTuning) -> float:
	if tuning.field_shape != null:
		return tuning.field_shape.distance_at(spray_deg)
	var t := clampf(absf(spray_deg) / tuning.foul_line_angle, 0.0, 1.0)
	return lerpf(tuning.fence_center, tuning.fence_line, t * t)


## Where fielder `index` stands before the pitch. Outfielders play at the
## same share of the wall distance as they do in the default park, so a
## deep park pushes them back and a short porch pulls them in.
static func fielder_spot(index: int, tuning: BaseballTuning) -> Vector3:
	var spot := tuning.fielder_spots[index]
	if tuning.field_shape == null or not tuning.fielder_ids[index] in [&"lf", &"cf", &"rf"]:
		return spot
	var angle := spray_angle_of(spot)
	var t := clampf(absf(angle) / tuning.foul_line_angle, 0.0, 1.0)
	var default_fence := lerpf(tuning.fence_center, tuning.fence_line, t * t)
	var depth := Vector2(spot.x, spot.z).length() / default_fence
	return direction_for_spray(angle) * fence_distance(angle, tuning) * depth


## Wall height at a spray angle (a park's tall wall stops would-be homers).
static func fence_height(spray_deg: float, tuning: BaseballTuning) -> float:
	return tuning.field_shape.height_at(spray_deg) if tuning.field_shape != null else tuning.fence_height


## Air drag in this park (thin air carries the ball).
## Ground-ball roll slowdown (m/s²) on this park's surface.
static func roll_deceleration(tuning: BaseballTuning) -> float:
	return tuning.roll_deceleration / _surface(tuning)


## Share of ground speed a bounce keeps on this park's surface.
static func bounce_friction(tuning: BaseballTuning) -> float:
	return minf(tuning.bounce_friction * (1.0 + (_surface(tuning) - 1.0) * 0.5), 0.98)


static func _surface(tuning: BaseballTuning) -> float:
	return tuning.field_shape.surface_speed if tuning.field_shape != null else 1.0


static func drag(tuning: BaseballTuning) -> float:
	return tuning.drag * (tuning.field_shape.air_drag_scale if tuning.field_shape != null else 1.0)


static func is_fair_angle(spray_deg: float, tuning: BaseballTuning) -> bool:
	return absf(spray_deg) <= tuning.foul_line_angle


static func base_name(base: int) -> String:
	return ["home", "1st", "2nd", "3rd", "home"][clampi(base, 0, 4)]


# --- The mound (presentation: where feet stand; play stays on the flat) ---

## The pitcher's mound to the rulebook: 18 ft across, its center 59 ft
## from the plate's back point, 10 in high at the rubber (whose front edge
## is 60 ft 6 in from the point). Flat from behind the rubber to 6 in in
## front of it, then falling 1 in per ft for 6 ft toward home, then rolling
## off to the grass at its edge all round.
const PLATE_POINT := 0.2159
const MOUND_CENTER := Vector3(0.0, 0.0, PLATE_POINT - 17.983)
const MOUND_RADIUS := 2.743
const MOUND_HEIGHT := 0.254
const RUBBER_FRONT_Z := PLATE_POINT - 18.44
## Flat this far in front of the rubber, then the 1 in/ft slope for 6 ft.
const MOUND_FLAT := 0.1524
const MOUND_SLOPE := 1.0 / 12.0
const MOUND_SLOPE_RUN := 1.8288
## The roll-off to the grass round the edge (m).
const MOUND_ROLL := 0.75


## The surface's normal under a point (straight up off the mound).
static func ground_normal(at: Vector3) -> Vector3:
	var e := 0.05
	if absf(at.z - MOUND_CENTER.z) > MOUND_RADIUS + e + 0.001 or absf(at.x - MOUND_CENTER.x) > MOUND_RADIUS + e + 0.001:
		return Vector3.UP
	var dx := ground_height(at + Vector3(e, 0, 0)) - ground_height(at - Vector3(e, 0, 0))
	var dz := ground_height(at + Vector3(0, 0, e)) - ground_height(at - Vector3(0, 0, e))
	return Vector3(-dx, 2.0 * e, -dz).normalized()


## A ball (its lowest point at `p`, `radius` m round) inside a bag at
## first, second or third: the outward normal of the face it came through
## and how deep it is in (`{}` when it touches none).
static func base_contact(p: Vector3, radius: float) -> Dictionary:
	if p.y > BASE_HEIGHT:
		return {}
	var half_distance := BASE_DISTANCE / sqrt(2.0)
	if absf(p.z + half_distance) > BASE_SIZE + 0.001 and absf(p.z + 2.0 * half_distance) > BASE_SIZE + 0.001:
		return {}
	for base in [FIRST, SECOND, THIRD]:
		var c := base_position(base)
		var d := Vector2(p.x - c.x, p.z - c.z)
		if d.length() > BASE_SIZE:
			continue
		# The bag's own axes (turned 45 degrees).
		var u := (d.x + d.y) * 0.70710678
		var w := (d.x - d.y) * 0.70710678
		var half := BASE_SIZE * 0.5 + radius
		if absf(u) > half or absf(w) > half:
			continue
		var depths := [BASE_HEIGHT - p.y, half - absf(u), half - absf(w)]
		var axis := 0
		for i in range(1, 3):
			if depths[i] < depths[axis]:
				axis = i
		var n := Vector3.UP
		if axis == 1:
			n = Vector3(signf(u), 0.0, signf(u)) * 0.70710678
		elif axis == 2:
			n = Vector3(signf(w), 0.0, -signf(w)) * 0.70710678
		return {"normal": n, "depth": depths[axis], "base": base}
	return {}


## Height of the field's surface under a point (the mound; 0 elsewhere).
static func ground_height(at: Vector3) -> float:
	var d := Vector2(at.x - MOUND_CENTER.x, at.z - MOUND_CENTER.z).length()
	if d >= MOUND_RADIUS:
		return 0.0
	# Toward home (+z) from the rubber's front edge.
	var s := at.z - RUBBER_FRONT_Z
	var h := MOUND_HEIGHT - clampf(s - MOUND_FLAT, 0.0, MOUND_SLOPE_RUN) * MOUND_SLOPE
	if s > MOUND_FLAT + MOUND_SLOPE_RUN:
		# Past the 6 ft slope: on down to the grass at the edge.
		var rest := Vector2(at.x - MOUND_CENTER.x, at.z - MOUND_CENTER.z).length()
		h = minf(h, h * smoothstep(MOUND_RADIUS, MOUND_RADIUS - MOUND_ROLL, rest))
	return minf(h, MOUND_HEIGHT * smoothstep(MOUND_RADIUS, MOUND_RADIUS - MOUND_ROLL, d))
