class_name BatGrip
extends SkeletonModifier3D
## Puts the batter's hands on the bat. The swing animation brings his hands
## roughly where they belong; this wraps both hands round the handle as a
## real grip: the handle sits in the fingers, not deep in the palm, the
## wrists cocked back (extension, not locked in flexion),
## thumbs and index fingers toward the barrel, the hands stacked (bottom
## hand at the knob, top hand touching it), fingers and thumbs curled round
## it. Each arm reaches (two-bone IK) to wherever its wrist must be for
## that, and the bat is held there pointing where the swing says. Visual
## only.

## The bat node (handle at its origin, barrel along -Z), placed every frame.
var bat: Node3D
## World direction from the knob to the barrel.
var direction := Vector3.FORWARD
## Distance between the hands along the handle (m, world): choked together
## for a swing, spread for a bunt.
var gap := 0.1
## Lefties: the left hand is on top.
var lefty := false
## The top hand has let go (a one-hand finish).
var one_hand := false
## Captured swings that release the top hand ease onto the bottom
## wrist while the hands are still together.
var release := 0.0
## Hands choked up the handle (m): the knob sits this far below the
## bottom hand.
var choke := 0.0
## Where the middle of the grip must be (world), and how much that wins
## over where the animation brought the hands (0..1): the swing path's
## hands on the way into contact.
var anchor := Vector3.ZERO
var anchor_weight := 0.0
## The elbows' shape by phase (VanSuch, Baseball Swing Mechanics): `set_up`
## 1 while he waits, loads and strides, 0 once the swing is under way;
## `cocked` 0 in the stance, 1 at the top of the load.
##   stance: back elbow down, pointing down and back; front elbow down;
##   load: back elbow lifted out to the side near shoulder height
##     (abducted, Fig. 2-11), front arm across the chest, its elbow down;
##   swing: back elbow drops and tucks to his side, the "L" (Fig. 4-38).
var set_up := 0.0
var cocked := 0.0
## The arms are motion capture: each elbow bends the way the animation
## already bends it (the wrist only moves onto the handle), so it can't
## flip or fold into the body.
var follow_elbows := false
## The hands are motion capture and already together on a (captured) bat:
## nothing moves the arms or turns the hands; the bat is fitted to them,
## along the line through both grips, and only the fingers close round it.
var from_hands := false
var ready_weight := 0.0
var waggle := 0.0
var hand_lift := 0.0
## Steering the captured bat onto the ball (with from_hands): both hands
## turned by `steer_turn` about the bottom grip and moved by `steer_shift`
## (in the bottom hand's own frame), `steer_weight` (0..1) of the way. ActorView.bat_steer
## works them out so the sweet spot meets the ball at contact.
var steer_turn := Quaternion()
var steer_shift := Vector3.ZERO
var steer_weight := 0.0
## The most the steer tips the barrel down past the capture's, degrees, on
## every frame (steer_for holds it at contact; ridden in the hand's frame,
## the same turn tipped it further on the way in and hung the bat straight
## down just before contact).
var steer_max_drop := INF
## Carried, not swung (stepping out, walking up): the top hand holds the
## bat alone, along its fist (barrel out past the thumb), fingers round it.
var carry := false
## Hands farther apart than this (m) are spread along the bat (a bunt):
## the bat runs through both, not along the fists.
const SPREAD_HANDS := 0.18
## Carrying, hands closer than this (m) both hold it (the capture brings
## them together on the handle); farther apart, the top hand alone.
const CARRY_BOTH := 0.12
## Where the handle crosses the palm, in the hand bone's frame (fingers
## along +Y, the index side +Z for the right hand): the base of the
## fingers, a little out from the palm.
const PALM := Vector3(0.0, 0.115, 0.0)
## How far the handle's axis sits off the palm (half a handle and a glove).
const PALM_DEPTH := 0.03
## Extra handle below the bottom hand (the bat mesh already sits its knob
## 6 cm below the grip point).
const KNOB_ROOM := 0.0
## Finger curl round the handle, per joint (degrees).
## A knuckle's distance from the handle's axis when wrapped round it:
## handle radius plus a gloved finger's half thickness.
const WRAP := 0.03
## How far each finger joint may bend (degrees).
const MAX_BEND := [95.0, 110.0, 90.0]
## Wrist extension: the hand bent back from the forearm line (degrees).
const EXTENSION := 28.0
const FINGERS := ["index", "middle", "ring", "pinky"]
## How far a wrist bends from its rest line, degrees: toward the thumb or
## pinky side (deviation; a real wrist goes about 20-35) and toward the palm
## or back of the hand (flexion, about 70). The captures bend the wrists
## 60-67 deg sideways at contact (to 90 in the finish), which snaps the
## hand off the forearm; past these the hand is brought back toward the
## forearm (its roll left alone).
const WRIST_DEVIATION := 32.0
const WRIST_FLEXION := 70.0
## How much of the hand's roll about the forearm the forearm takes.
const FOREARM_ROLL := 0.8


func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or bat == null or direction.length() < 0.001:
		return
	if from_hands or carry:
		_fit_to_hands(sk)
		return
	var top_side := "l" if lefty else "r"
	var bottom_side := "r" if lefty else "l"
	var xf := sk.global_transform
	var top_at := sk.get_bone_global_pose(sk.find_bone("hand_" + top_side)).origin
	var bottom_at := sk.get_bone_global_pose(sk.find_bone("hand_" + bottom_side)).origin
	var mid := (top_at + bottom_at) * 0.5
	if anchor_weight > 0.0:
		mid = mid.lerp(xf.affine_inverse() * anchor, clampf(anchor_weight, 0.0, 1.0))
	var d := (xf.basis.inverse() * direction).normalized()
	var spread := gap / maxf((xf.basis * d).length(), 0.001)
	var bottom_target := mid - d * spread * 0.5
	var top_target := mid + d * spread * 0.5
	_grip(sk, bottom_side, bottom_target, d)
	if not one_hand:
		_grip(sk, top_side, top_target, d)
	var up := Vector3.UP if absf(direction.normalized().dot(Vector3.UP)) < 0.98 else Vector3.FORWARD
	# The knob just below the bottom hand (its palm is centered on the axis).
	bat.global_transform = Transform3D(Basis.looking_at(direction, up), xf * bottom_target - direction.normalized() * (choke + KNOB_ROOM))


## The bat along the captured hands: through the middle of both grips,
## the knob below the bottom hand; then the fingers close round it.
func _fit_to_hands(sk: Skeleton3D) -> void:
	var top_side := "l" if lefty else "r"
	var bottom_side := "r" if lefty else "l"
	for side: String in ["l", "r"]:
		var hand := sk.find_bone("hand_" + side)
		var local := Basis(sk.get_bone_pose_rotation(hand))
		sk.set_bone_pose_rotation(hand, _wrist_limited(sk.get_bone_rest(hand).basis.orthonormalized(), local).get_rotation_quaternion())
	var bottom := _grip_point(sk, bottom_side)
	var top := _grip_point(sk, top_side)
	var solo := one_hand or release >= 1.0
	if carry and bottom.distance_to(top) > CARRY_BOTH:
		# Carried in the top hand alone.
		solo = true
		bottom_side = top_side
		bottom = top
	# A fist holds the handle across its knuckles (pinky side to index
	# side): the bat runs along both fists' own axis, toward the barrel.
	var d := _fist_axis(sk, bottom_side)
	# Only a bunt uses the line between the hands. During a follow-through
	# that line can reverse as the free hand crosses over the knob.
	if not solo and gap > SPREAD_HANDS and bottom.distance_to(top) > SPREAD_HANDS:
		# Hands spread (a bunt, the top hand up the barrel): along them.
		d = (top - bottom).normalized()
		if d.dot(_fist_axis(sk, bottom_side)) < 0.0:
			d = -d
	elif not solo:
		d = (d + _fist_axis(sk, top_side) * (1.0 - release)).normalized()
		# Through the middle of both grips.
		var mid := bottom.lerp(top, 0.5 * (1.0 - release))
		bottom = mid - d * d.dot(mid - bottom)
	d = d.normalized()
	var xf := sk.global_transform
	if ready_weight > 0.0 and not solo and not carry:
		# The idle capture spreads the fists like a bunt. Stack them beside
		# the rear shoulder, then hand back to the capture before the swing.
		var neck := sk.get_bone_global_pose(sk.find_bone("neck_01")).origin
		var ready := waiting_grip(neck, xf.basis, bottom, d)
		set_up = ready_weight
		follow_elbows = false
		_grip(sk, bottom_side, ready[0], ready[2])
		_grip(sk, top_side, ready[1], ready[2])
		_place_bat(xf, ready[0], ready[2])
		return
	if steer_weight > 0.0 and not solo:
		# Both hands as one with the bat: turned about the bottom grip and
		# moved, so the bat lands where the steer says.
		# The steer rides with the bottom hand (set in its frame at contact),
		# so as the hands turn through the follow-through it stays the same
		# small wrist adjustment instead of twisting the bat.
		var hb := sk.get_bone_global_pose(sk.find_bone("hand_" + bottom_side)).basis.orthonormalized()
		var w := clampf(steer_weight, 0.0, 1.0) * (1.0 - release)
		var q := Quaternion().slerp((hb * Basis(steer_turn) * hb.inverse()).get_rotation_quaternion(), w)
		var turned := q * d
		var floor_elev := asin(clampf(d.y, -1.0, 1.0)) - deg_to_rad(steer_max_drop)
		if asin(clampf(turned.y, -1.0, 1.0)) < floor_elev:
			var flat := Vector3(turned.x, 0.0, turned.z).normalized()
			var lifted := (flat * cos(floor_elev) + Vector3.UP * sin(floor_elev)).normalized()
			q = (Quaternion(turned, lifted) * q).normalized()
		var shift := hb * steer_shift * w
		for side: String in [bottom_side, top_side]:
			var hand := sk.find_bone("hand_" + side)
			var g := sk.get_bone_global_pose(hand)
			_reach(sk, side, bottom + q * (g.origin - bottom) + shift)
			var parent_g := sk.get_bone_global_pose(sk.find_bone("lowerarm_" + side))
			sk.set_bone_pose_rotation(hand, (parent_g.basis.inverse() * (Basis(q) * g.basis)).get_rotation_quaternion())
		d = (q * d).normalized()
		bottom += shift
	# Onto the bat: the captured fists sit side by side, a few cm either
	# side of it; each wrist moves just that far (the arm reaches, its
	# elbow on the captured side) and the hand keeps its captured turn.
	if not solo:
		for side: String in [bottom_side, top_side]:
			var hand := sk.find_bone("hand_" + side)
			var at := _grip_point(sk, side)
			var off := (at - bottom) - d * d.dot(at - bottom)
			if side == top_side:
				off *= 1.0 - release
			if off.length() < 0.002:
				continue
			var hand_g := sk.get_bone_global_pose(hand).basis
			_reach(sk, side, sk.get_bone_global_pose(hand).origin - off)
			var parent_g := sk.get_bone_global_pose(sk.find_bone("lowerarm_" + side))
			sk.set_bone_pose_rotation(hand, (parent_g.basis.inverse() * hand_g).get_rotation_quaternion())
	if OS.has_environment("GRIP_PROBE"):
		var gb := _grip_point(sk, bottom_side)
		var gt := _grip_point(sk, top_side)
		var dist := func(q: Vector3) -> float: return ((q - bottom) - d * d.dot(q - bottom)).length()
		print("GRIP off bottom %.3f top %.3f along %.3f" % [dist.call(gb), dist.call(gt), d.dot(gt - gb)])
	for side: String in ([bottom_side] if solo else [bottom_side, top_side]):
		var at := _grip_point(sk, side)
		var on_axis := bottom + d * d.dot(at - bottom)
		for finger: String in FINGERS:
			for j in 3:
				_wrap(sk, "%s_%02d_%s" % [finger, j + 1, side], "%s_%02d%s_%s" % [finger, j + 2, "_leaf" if j == 2 else "", side], on_axis, d, Vector3(1, 0, 0), 0.0, MAX_BEND[j])
		for j in 3:
			_wrap(sk, "thumb_%02d_%s" % [j + 1, side], "thumb_%02d%s_%s" % [j + 2, "_leaf" if j == 2 else "", side], on_axis, d, Vector3.ZERO, -80.0, 80.0, 1.2)
	_place_bat(xf, bottom, d)


## Bottom palm, top palm and barrel axis in skeleton space.
func waiting_grip(neck: Vector3, scale_basis: Basis, captured_bottom: Vector3, captured_axis: Vector3) -> Array[Vector3]:
	var rear := Vector3.RIGHT if lefty else Vector3.LEFT
	var mid := neck + rear * (0.255 + cocked * 0.055) + Vector3.BACK * 0.21 + Vector3.UP * (hand_lift - 0.04)
	var barrel := (Vector3.UP + rear * (0.46 + waggle) + Vector3.FORWARD * 0.38).normalized()
	var d := captured_axis.slerp(barrel, ready_weight).normalized()
	var span := d * gap / (scale_basis * d).length()
	var bottom := captured_bottom.lerp(mid - span * 0.5, ready_weight)
	return [bottom, bottom + span, d]


func _place_bat(xf: Transform3D, bottom: Vector3, d: Vector3) -> void:
	var world_d := (xf.basis * d).normalized()
	var up := Vector3.UP if absf(world_d.dot(Vector3.UP)) < 0.98 else Vector3.FORWARD
	bat.global_transform = Transform3D(Basis.looking_at(world_d, up), xf * bottom - world_d * (choke + KNOB_ROOM))


## The bat as the captured hands hold it `t` s into `anim` (skeleton
## space): {"bottom": the bottom grip on the bat's axis, "d": knob to
## barrel, "hand": the bottom hand's turn}, as _fit_to_hands fits it to two
## hands. Read from the clip's own
## tracks (the rest pose where it has none), so nothing is posed: where the
## swing will have the bat before it gets there.
static func captured_bat(sk: Skeleton3D, anim: Animation, t: float, lefty: bool) -> Dictionary:
	var top_side := "l" if lefty else "r"
	var bottom_side := "r" if lefty else "l"
	var cache := {}
	var hands := {}
	for side: String in [bottom_side, top_side]:
		var hand := sk.find_bone("hand_" + side)
		var g := _clip_global(sk, anim, hand, t, cache)
		# The wrist held within its range, as _fit_to_hands holds it.
		var arm := _clip_global(sk, anim, sk.get_bone_parent(hand), t, cache).basis.orthonormalized()
		var local := arm.inverse() * g.basis.orthonormalized()
		hands[side] = Transform3D(arm * _wrist_limited(sk.get_bone_rest(hand).basis.orthonormalized(), local), g.origin)
	var bottom := _grip_point_of(sk, bottom_side, hands[bottom_side])
	var top := _grip_point_of(sk, top_side, hands[top_side])
	var d := (_fist_axis_of(sk, bottom_side, hands[bottom_side]) + _fist_axis_of(sk, top_side, hands[top_side])).normalized()
	var mid := (bottom + top) * 0.5
	return {"bottom": mid - d * d.dot(mid - bottom), "d": d, "hand": (hands[bottom_side] as Transform3D).basis.orthonormalized()}


## A hand's local rotation (under its forearm) with the wrist's bend held
## within WRIST_DEVIATION / WRIST_FLEXION of its rest line. Fingers run
## +Y, the palm faces +-X and the thumb side is +-Z, so flexion turns the
## fingers toward X and deviation toward Z.
static func _wrist_limited(rest: Basis, local: Basis) -> Basis:
	var bend := rest.inverse() * local
	var f := (bend * Vector3.UP).normalized()
	var flex := atan2(f.x, f.y)
	var dev := atan2(f.z, f.y)
	var held_flex := clampf(flex, -deg_to_rad(WRIST_FLEXION), deg_to_rad(WRIST_FLEXION))
	var held_dev := clampf(dev, -deg_to_rad(WRIST_DEVIATION), deg_to_rad(WRIST_DEVIATION))
	if held_flex == flex and held_dev == dev:
		return local
	var g := Vector3(tan(held_flex), 1.0, tan(held_dev)).normalized()
	return rest * (Basis(Quaternion(f, g)) * bend)


## The steer (skeleton space) that brings a bat on `line` (captured_bat)
## onto `ball`: turned about the bottom grip so its line runs through the
## ball (no more than `max_turn` degrees; the wrists roll, the hands stay
## put), then slid along itself toward putting the point `reach` up it from
## the bottom grip (the sweet spot) on the ball, by no more than
## `max_slide` (so the hands never get dragged into the body). Whatever
## the turn can't reach, the hands make up. The turn tips the barrel down
## no more than `max_drop` degrees past the capture's.
static func steer_for(line: Dictionary, ball: Vector3, reach: float, max_turn: float, max_slide: float = INF, max_drop: float = INF) -> Dictionary:
	var bottom: Vector3 = line["bottom"]
	var d: Vector3 = line["d"]
	var to_ball := (ball - bottom).normalized()
	var turn := Quaternion(d, to_ball) if d.dot(to_ball) < 0.9999 else Quaternion()
	var angle := turn.get_angle()
	if angle > deg_to_rad(max_turn):
		turn = Quaternion().slerp(turn, deg_to_rad(max_turn) / angle)
	var d2 := turn * d
	# The barrel tipped down no more than `max_drop` degrees past the
	# capture's (skeleton +Y is up): for a low ball the hands go down to it
	# instead of the bat hanging off them.
	var floor_elev := asin(clampf(d.y, -1.0, 1.0)) - deg_to_rad(max_drop)
	if asin(clampf(d2.y, -1.0, 1.0)) < floor_elev:
		var flat := Vector3(d2.x, 0.0, d2.z).normalized()
		d2 = (flat * cos(floor_elev) + Vector3.UP * sin(floor_elev)).normalized()
		turn = Quaternion(d, d2) if d.dot(d2) < 0.9999 else Quaternion()
	# Off the turned line (a turn held short): the hands carry the bat over.
	var rel := ball - bottom
	var along := rel.dot(d2)
	var across := rel - d2 * along
	var slide := clampf(along - reach, -max_slide, max_slide)
	return {"turn": turn, "shift": across + d2 * slide}


## A bone's pose (skeleton space) `t` s into `anim`, from its tracks.
static func _clip_global(sk: Skeleton3D, anim: Animation, bone: int, t: float, cache: Dictionary) -> Transform3D:
	if cache.has(bone):
		return cache[bone]
	var rest := sk.get_bone_rest(bone)
	var rot := rest.basis.get_rotation_quaternion()
	var pos := rest.origin
	var path := NodePath("%s:%s" % [PoseBaker.SKELETON_PATH, sk.get_bone_name(bone)])
	var rt := anim.find_track(path, Animation.TYPE_ROTATION_3D)
	if rt >= 0:
		rot = anim.rotation_track_interpolate(rt, t)
	var pt := anim.find_track(path, Animation.TYPE_POSITION_3D)
	if pt >= 0:
		pos = anim.position_track_interpolate(pt, t)
	var local := Transform3D(Basis(rot).scaled(rest.basis.get_scale()), pos)
	var parent := sk.get_bone_parent(bone)
	var g := local if parent < 0 else _clip_global(sk, anim, parent, t, cache) * local
	cache[bone] = g
	return g


static func _fist_axis_of(sk: Skeleton3D, side: String, hand: Transform3D) -> Vector3:
	var index_side := signf(sk.get_bone_rest(sk.find_bone("index_01_" + side)).origin.z)
	return (hand.basis.z * index_side).normalized()


static func _grip_point_of(sk: Skeleton3D, side: String, hand: Transform3D) -> Vector3:
	var palm_side := signf(sk.get_bone_rest(sk.find_bone("thumb_01_" + side)).origin.x)
	return hand * (PALM + Vector3(PALM_DEPTH * palm_side, 0.0, 0.0))


## A hand's fist axis, pinky side to index side (skeleton space).
func _fist_axis(sk: Skeleton3D, side: String) -> Vector3:
	return _fist_axis_of(sk, side, sk.get_bone_global_pose(sk.find_bone("hand_" + side)))


## Where a hand holds the handle (skeleton space): the base of its
## fingers, out from the palm, as the hand is posed.
func _grip_point(sk: Skeleton3D, side: String) -> Vector3:
	return _grip_point_of(sk, side, sk.get_bone_global_pose(sk.find_bone("hand_" + side)))


## One hand round the handle at `on_axis` (skeleton space), the handle
## along d: works out the hand's turn (thumb side up the bat, fingers
## across it, carrying on from the forearm), reaches the arm so the palm
## lands there, then sets the hand and curls the fingers.
func _grip(sk: Skeleton3D, side: String, on_axis: Vector3, d: Vector3) -> void:
	var hand := sk.find_bone("hand_" + side)
	var lower := sk.find_bone("lowerarm_" + side)
	# This hand's own sides (the skeleton mirrors left and right).
	var index_side := signf(sk.get_bone_rest(sk.find_bone("index_01_" + side)).origin.z)
	var palm_side := signf(sk.get_bone_rest(sk.find_bone("thumb_01_" + side)).origin.x)
	var forearm := (sk.get_bone_global_pose(hand).origin - sk.get_bone_global_pose(lower).origin).normalized()
	var y := (forearm - d * forearm.dot(d))
	if y.length() < 0.01:
		y = d.cross(Vector3.UP)
	y = y.normalized()
	var z := d * index_side
	var x := y.cross(z).normalized()
	# Cock the wrist back: the fingers tip away from the palm side, about
	# the handle's own line (so the hand stays square to the bat).
	var palm_normal := x * palm_side
	var e := deg_to_rad(EXTENSION)
	y = (y * cos(e) - palm_normal * sin(e)).normalized()
	x = y.cross(z).normalized()
	var basis := Basis(x, y, z).orthonormalized()
	var palm := basis * (PALM + Vector3(PALM_DEPTH * palm_side, 0.0, 0.0))
	_reach(sk, side, on_axis - palm)
	var parent_g := sk.get_bone_global_pose(lower)
	# The hand's roll about the forearm goes mostly to the forearm itself
	# (turning about its own length, so the wrist stays put): this rig has
	# no twist bones, so a whole roll at the wrist wrings its skin.
	var local := (parent_g.basis.inverse() * basis).get_rotation_quaternion()
	var axis := sk.get_bone_rest(hand).origin.normalized()
	var twist := _twist(local, axis)
	var roll := twist.get_angle() * signf(Vector3(twist.x, twist.y, twist.z).dot(axis))
	var lower_rot := sk.get_bone_pose_rotation(lower) * Quaternion(axis, wrapf(roll, -PI, PI) * FOREARM_ROLL)
	sk.set_bone_pose_rotation(lower, lower_rot.normalized())
	parent_g = sk.get_bone_global_pose(lower)
	sk.set_bone_pose_rotation(hand, (parent_g.basis.inverse() * basis).get_rotation_quaternion())
	# Fingers and thumb wrap the handle: each joint bends until the next
	# knuckle sits on the handle's surface (handle plus finger thickness
	# from its axis), so the hand closes round it at any bat angle.
	for finger: String in FINGERS:
		for j in 3:
			_wrap(sk, "%s_%02d_%s" % [finger, j + 1, side], "%s_%02d%s_%s" % [finger, j + 2, "_leaf" if j == 2 else "", side], on_axis, d, Vector3(1, 0, 0), 0.0, MAX_BEND[j])
	# The thumb's joints turn on their own axes: each tries all three and
	# keeps the bend that wraps it best (over the fingers, round the handle).
	for j in 3:
		_wrap(sk, "thumb_%02d_%s" % [j + 1, side], "thumb_%02d%s_%s" % [j + 2, "_leaf" if j == 2 else "", side], on_axis, d, Vector3.ZERO, -80.0, 80.0, 1.2)


## The part of rotation q that turns about `axis` (swing-twist split).
static func _twist(q: Quaternion, axis: Vector3) -> Quaternion:
	var v := Vector3(q.x, q.y, q.z)
	var p := axis * v.dot(axis)
	var t := Quaternion(p.x, p.y, p.z, q.w)
	if t.length_squared() < 1e-9:
		return Quaternion()
	return t.normalized()


## Bends one joint (about its local `axis`, between lo and hi degrees off
## its rest; a zero axis tries the joint's X and Z) so its child knuckle
## lands nearest WRAP from the handle's axis (and, with `across`, near the
## hand's own spot along it: wrapped round, not laid along).
func _wrap(sk: Skeleton3D, bone_name: String, child_name: String, on_axis: Vector3, d: Vector3, axis: Vector3, lo: float, hi: float, across: float = 0.0) -> void:
	var b := sk.find_bone(bone_name)
	var c := sk.find_bone(child_name)
	if b < 0 or c < 0:
		return
	var rest := sk.get_bone_rest(b).basis
	var axes: Array[Vector3] = [Vector3(1, 0, 0), Vector3(0, 0, 1)]
	if axis != Vector3.ZERO:
		axes = [axis]
	var best := Basis()
	var best_err := INF
	for ax in axes:
		var a := lo
		while a <= hi:
			var turn := Basis(ax, deg_to_rad(a))
			sk.set_bone_pose_rotation(b, (rest * turn).get_rotation_quaternion())
			var p := sk.get_bone_global_pose(c).origin - on_axis
			# `across` keeps it wrapping round, not lying along the handle.
			var err := absf((p - d * p.dot(d)).length() - WRAP) + absf(p.dot(d)) * across
			if err < best_err - 0.0005:
				best_err = err
				best = turn
			a += 6.0
	sk.set_bone_pose_rotation(b, (rest * best).get_rotation_quaternion())


## Two-bone IK for one arm: the wrist lands on target, elbow bent down and out.
func _reach(sk: Skeleton3D, side: String, target: Vector3) -> void:
	var upper := sk.find_bone("upperarm_" + side)
	var lower := sk.find_bone("lowerarm_" + side)
	var hand := sk.find_bone("hand_" + side)
	var gu := sk.get_bone_global_pose(upper)
	var gl := sk.get_bone_global_pose(lower)
	var gh := sk.get_bone_global_pose(hand)
	var s := gu.origin
	var a := s.distance_to(gl.origin)
	var b := gl.origin.distance_to(gh.origin)
	# The chest's own frame (it turns through the swing): side, up, front.
	var spine := sk.get_bone_global_pose(sk.find_bone("spine_01")).origin
	var neck := sk.get_bone_global_pose(sk.find_bone("neck_01")).origin
	var across := (sk.get_bone_global_pose(sk.find_bone("upperarm_l")).origin - sk.get_bone_global_pose(sk.find_bone("upperarm_r")).origin).normalized()
	var up := (neck - spine).normalized()
	var front := across.cross(up).normalized()
	# Front is toward the plate (the rig faces +Z), lefties too.
	if front.z < 0.0:
		front = -front
	var out := across * (1.0 if side == "l" else -1.0)
	var rear := side == ("l" if lefty else "r")
	# In the swing: the back elbow tucks down at his side (the "L"), the
	# front one hangs down and a little out toward the pitcher.
	var pole := (out * 0.25 - up - front * 0.15) if rear else (out * 0.6 - up - front * 0.2)
	if set_up > 0.0:
		var waiting: Vector3
		if rear:
			waiting = (out * 0.55 - up - front * 0.45).normalized().slerp((out + up * 0.45 - front * 0.3).normalized(), clampf(cocked, 0.0, 1.0))
		else:
			waiting = -up + front * 0.6 + out * 0.1
		pole = pole.normalized().slerp(waiting.normalized(), clampf(set_up, 0.0, 1.0))
	if follow_elbows:
		# The captured elbow's side of the shoulder-to-wrist line.
		var line := (target - s).normalized()
		var off := gl.origin - s
		off -= line * off.dot(line)
		if off.length() > 0.01:
			pole = off.normalized()
	var elbow := PoseBaker.bend(s, target, a, b, pole, [spine, neck, across, front])
	var parent_g := sk.get_bone_global_pose(sk.get_bone_parent(upper))
	var new_upper := Basis(Quaternion((gl.origin - s).normalized(), (elbow - s).normalized())) * gu.basis
	sk.set_bone_pose_rotation(upper, (parent_g.basis.inverse() * new_upper).get_rotation_quaternion())
	var lower_local := sk.get_bone_pose(lower)
	var new_lower_t := Transform3D(new_upper, s) * lower_local
	var along := new_lower_t.basis * sk.get_bone_pose(hand).origin
	var new_lower := Basis(Quaternion(along.normalized(), (target - new_lower_t.origin).normalized())) * new_lower_t.basis
	sk.set_bone_pose_rotation(lower, (new_upper.inverse() * new_lower).get_rotation_quaternion())
