extends SkeletonModifier3D
## Layer posture on the captured clip before feet and bat IK. In skeleton
## space the player faces +Z. The head bone drives hair and gear too.
const HEAD_SCALE := 1.28
const MAX_BANK := 0.26
var angles := Vector3.ZERO # chest pitch, head scan, bank
var _heading := 0.0
var _running := false
var _stride_time := 0.0


func step(heading: float, delta: float, running: bool, ready: float, phase: float, scan: bool, speed: float = 0.0) -> void:
	var target := Vector3.ZERO
	if running:
		# Lean into the turn, including across the +/- PI seam. Filter the
		# response so a sudden change of direction never snaps the spine.
		if _running and delta > 0.0:
			var rate := angle_difference(_heading, heading) / delta
			target.z = clampf(-rate * 0.14, -MAX_BANK, MAX_BANK)
		# Push out of the first step and drive the chest lower at full speed.
		target.x = lerpf(0.052, 0.18, smoothstep(2.0, 8.0, speed))
		# Sustain the drive for one stride, independent of render frequency.
		_stride_time = _stride_time + delta if _running else 0.0
		target.x += 0.17 * smoothstep(3.0, 6.0, speed) * (1.0 - smoothstep(0.08, 0.36, _stride_time))
	elif ready > 0.0:
		target.x = ready * (0.036 + 0.035 * sin(phase))
		target.z = ready * 0.046 * cos(phase * 0.5)
		if scan:
			target.y = 0.16 * sin(phase * 0.7) * smoothstep(-0.5, 0.8, sin(phase * 0.42))
	_heading = heading
	_running = running
	# Contact, throwing, dives and tags use the authored poses exactly.
	angles = angles.lerp(target, 1.0 - exp(-delta * 13.0)) if running or ready > 0.0 else Vector3.ZERO


func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	var head := sk.find_bone("Head")
	if head < 0:
		return
	if angles != Vector3.ZERO:
		var spine := sk.find_bone("spine_01")
		var chest := sk.get_bone_global_pose(spine)
		chest.basis = Basis(Vector3.BACK, angles.z) * Basis(Vector3.RIGHT, angles.x) * chest.basis
		sk.set_bone_global_pose(spine, chest)
	var face := sk.get_bone_global_pose(head)
	# Counter the lean to keep the eyes near level.
	face.basis = Basis(Vector3.UP, angles.y) * Basis(Vector3.BACK, -angles.z * 0.65) * Basis(Vector3.RIGHT, -angles.x * 0.7) * face.basis.scaled(Vector3.ONE * HEAD_SCALE)
	sk.set_bone_global_pose(head, face)
