class_name WebQuality
extends Node
## Browser-only dynamic resolution. The 3D view renders at a fraction of
## the canvas and is stretched back up; the HUD stays at full resolution.
## The fraction starts from the canvas size (a high-DPI laptop panel holds
## four times the pixels of 1080p) and then follows the measured frame
## time: down a step when frames run long, back up when there is room.
## `?scale=0.8` in the page address fixes the fraction and turns this off,
## which keeps benchmark runs comparable.

const MIN_SCALE := 0.6
const MAX_SCALE := 1.0
## Pixels the 3D view may cover at full scale before it starts lower.
const PIXEL_BUDGET := 1920.0 * 1080.0
## Frame-time targets (ms): above SLOW, step down; below FAST, step up.
const SLOW_MS := 24.0
const FAST_MS := 15.0
## Seconds of frames judged together, and the pause after any change or
## stall (loading or first-use work is not a reason to drop quality).
const WINDOW := 1.0
const SETTLE := 2.0
const STEP_DOWN := 0.1
const STEP_UP := 0.05

static var preset := "balanced"
var _ceiling := MAX_SCALE
var scale := MAX_SCALE
var _fixed := false
var _samples := PackedFloat32Array()
var _since := 0.0
var _quiet := SETTLE


static func requested_scale() -> float:
	if not OS.has_feature("web"):
		return 0.0
	var value = JavaScriptBridge.eval("new URLSearchParams(location.search).get('scale') || ''", true)
	return clampf(float(str(value)), MIN_SCALE, MAX_SCALE) if str(value).is_valid_float() else 0.0


func _ready() -> void:
	if OS.has_feature("web"):
		var query := str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('quality') || 'balanced'", true))
		if query in ["performance", "balanced", "quality"]:
			preset = query
	var wanted := requested_scale()
	if wanted == 0.0 and preset == "quality":
		wanted = MAX_SCALE
	if preset == "performance":
		_ceiling = 0.8
	_fixed = wanted > 0.0
	var viewport := get_viewport()
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	if _fixed:
		_apply(wanted)
		return
	var pixels := float(viewport.get_visible_rect().size.x * viewport.get_visible_rect().size.y)
	if DisplayServer.get_name() != "headless":
		var window := DisplayServer.window_get_size()
		pixels = float(window.x * window.y)
	_apply(minf(_ceiling, start_scale(pixels)))


func _process(delta: float) -> void:
	if _fixed:
		return
	var viewport := get_viewport()
	if viewport.disable_3d or get_tree().paused:
		_restart()
		return
	# A slow-motion highlight is not spare GPU capacity.
	delta /= maxf(Engine.time_scale, 0.01)
	var ms := delta * 1000.0
	# A single long frame is loading or compiling, not a steady cost.
	if ms > 250.0:
		_restart()
		return
	if _quiet > 0.0:
		_quiet -= delta
		return
	_samples.append(ms)
	_since += delta
	if _since < WINDOW:
		return
	var sorted := _samples.duplicate()
	sorted.sort()
	_apply(minf(_ceiling, next_scale(scale, sorted[sorted.size() / 2])))
	_samples.clear()
	_since = 0.0


## The scale after a window whose median frame took `typical_ms`.
static func next_scale(current: float, typical_ms: float) -> float:
	if typical_ms > SLOW_MS:
		return maxf(MIN_SCALE, current - STEP_DOWN)
	if typical_ms < FAST_MS:
		return minf(MAX_SCALE, current + STEP_UP)
	return current


## Where to start for a canvas of `pixels`: full scale up to 1080p.
static func start_scale(pixels: float) -> float:
	return clampf(snappedf(sqrt(PIXEL_BUDGET / maxf(pixels, 1.0)), 0.05), MIN_SCALE, MAX_SCALE)


func _restart() -> void:
	_samples.clear()
	_since = 0.0
	_quiet = SETTLE


func _apply(value: float) -> void:
	if is_equal_approx(value, scale) and is_equal_approx(get_viewport().scaling_3d_scale, value):
		return
	scale = value
	get_viewport().scaling_3d_scale = value
	_restart()
	print("[web quality] 3D scale %.2f" % value)
