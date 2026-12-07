class_name PerformanceGovernor
extends RefCounted
## Runtime quality governor for the "auto" graphics preset. Gameplay feeds it
## frame deltas; it averages them over fixed windows and asks for a one-step
## quality reduction when the frame budget is missed for several consecutive
## windows. It only ever steps down within a session (no oscillation), skips a
## warm-up period, and ignores huge deltas caused by pauses or app switches.

const WINDOW_S := 2.0
const WARMUP_S := 3.0
const OVER_BUDGET_FACTOR := 1.2
const WINDOWS_TO_DROP := 2
const SPIKE_IGNORE_S := 0.25

var target_fps := 60
var _elapsed := 0.0
var _acc := 0.0
var _frames := 0
var _bad_windows := 0
var last_window_ms := 0.0


func reset() -> void:
	_elapsed = 0.0
	_acc = 0.0
	_frames = 0
	_bad_windows = 0


## Returns true when quality should be lowered by one step.
func feed(delta: float) -> bool:
	if delta > SPIKE_IGNORE_S or delta <= 0.0:
		return false
	_elapsed += delta
	if _elapsed < WARMUP_S:
		return false
	_acc += delta
	_frames += 1
	if _acc < WINDOW_S:
		return false
	var avg := _acc / float(_frames)
	last_window_ms = avg * 1000.0
	_acc = 0.0
	_frames = 0
	var budget := 1.0 / float(maxi(target_fps, 30))
	if avg > budget * OVER_BUDGET_FACTOR:
		_bad_windows += 1
	else:
		_bad_windows = 0
	if _bad_windows >= WINDOWS_TO_DROP:
		_bad_windows = 0
		return true
	return false
