class_name GestureRecognizer
extends Control
## Touch gesture state machine for gesture mode:
##   IDLE -> PENDING (finger down) -> DRAG_H / DRAG_V -> released
## * Short tap with little travel: rotate clockwise (tap the left third to
##   rotate counter-clockwise).
## * Horizontal drag: one move per `cell_px` travelled.
## * Slow downward drag: soft drop one row per `cell_px`.
## * Fast downward flick on release: hard drop.
## * Upward flick: hold.
## Ending a drag never produces a rotation.

enum Phase { IDLE, PENDING, DRAG_H, DRAG_V }

const TAP_MAX_MS := 220
const FLICK_MIN_SPEED := 1.6  # viewport px per ms
const FLICK_MIN_CELLS := 1.2

var input_manager: InputManager
var cell_px := 48.0
var sensitivity := 1.0

var _phase := Phase.IDLE
var _index := -1
var _start := Vector2.ZERO
var _anchor := Vector2.ZERO
var _start_ms := 0
var _samples: Array = []  # [pos, ms]
var state_text: String = "IDLE"


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func _step() -> float:
	return maxf(12.0, cell_px * 0.85 / sensitivity)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed and _phase == Phase.IDLE:
			_begin(st.index, st.position)
		elif not st.pressed and st.index == _index:
			_end(st.position)
		accept_event()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _index:
			_move(sd.position)
		accept_event()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION or mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed and _phase == Phase.IDLE:
			_begin(-2, mb.position)
		elif not mb.pressed and _index == -2:
			_end(mb.position)
		accept_event()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.device != InputEvent.DEVICE_ID_EMULATION and _index == -2:
			_move(mm.position)


func _begin(index: int, pos: Vector2) -> void:
	_phase = Phase.PENDING
	_index = index
	_start = pos
	_anchor = pos
	_start_ms = Time.get_ticks_msec()
	_samples = [[pos, _start_ms]]
	state_text = "PENDING"


func _move(pos: Vector2) -> void:
	var now := Time.get_ticks_msec()
	_samples.append([pos, now])
	while _samples.size() > 6:
		_samples.pop_front()
	var step := _step()
	var d := pos - _anchor
	if _phase == Phase.PENDING:
		var total := pos - _start
		if total.length() < step * 0.45:
			return
		_phase = Phase.DRAG_H if absf(total.x) > absf(total.y) else Phase.DRAG_V
		state_text = "DRAG_H" if _phase == Phase.DRAG_H else "DRAG_V"
	if input_manager == null:
		return
	if _phase == Phase.DRAG_H:
		while absf(d.x) >= step:
			var dir := 1 if d.x > 0 else -1
			input_manager.tap(GameCommand.MOVE_RIGHT if dir > 0 else GameCommand.MOVE_LEFT)
			_anchor.x += dir * step
			d = pos - _anchor
		# Allow switching to a soft drop if the finger clearly heads down.
		if d.y > step * 1.5 and absf(d.y) > absf(d.x) * 2.0:
			_phase = Phase.DRAG_V
			_anchor = pos
	elif _phase == Phase.DRAG_V:
		if _speed().y > FLICK_MIN_SPEED:
			return  # likely a flick: decide on release
		while d.y >= step:
			input_manager.tap(GameCommand.SOFT_DROP_STEP)
			_anchor.y += step
			d = pos - _anchor


func _speed() -> Vector2:
	if _samples.size() < 2:
		return Vector2.ZERO
	var a: Array = _samples[0]
	var b: Array = _samples[_samples.size() - 1]
	var dt := maxf(1.0, float(int(b[1]) - int(a[1])))
	return ((b[0] as Vector2) - (a[0] as Vector2)) / dt


func _end(pos: Vector2) -> void:
	var dur := Time.get_ticks_msec() - _start_ms
	var total := pos - _start
	var spd := _speed()
	var step := _step()
	if input_manager != null:
		if _phase == Phase.PENDING and dur <= TAP_MAX_MS and total.length() < step * 0.45:
			var ccw := pos.x < size.x * 0.28
			input_manager.tap(GameCommand.ROTATE_CCW if ccw else GameCommand.ROTATE_CW)
		elif spd.y > FLICK_MIN_SPEED and total.y > step * FLICK_MIN_CELLS and absf(total.y) > absf(total.x):
			input_manager.tap(GameCommand.HARD_DROP)
		elif spd.y < -FLICK_MIN_SPEED and -total.y > step * FLICK_MIN_CELLS and absf(total.y) > absf(total.x):
			input_manager.tap(GameCommand.HOLD)
	_phase = Phase.IDLE
	_index = -1
	state_text = "IDLE"
