class_name InputManager
extends Node
## Converts every input source (keyboard, controller, touch buttons, gestures)
## into abstract GameCommands. Implements delayed auto-shift (DAS) and
## auto-repeat (ARR) for horizontal movement, shared by keyboard and buttons.

signal command(cmd: int)
signal pause_requested

const ACTIONS := {
	"gs_left": [KEY_LEFT, KEY_A],
	"gs_right": [KEY_RIGHT, KEY_D],
	"gs_soft": [KEY_DOWN, KEY_S],
	"gs_hard": [KEY_SPACE, KEY_W],
	"gs_cw": [KEY_UP, KEY_X, KEY_K],
	"gs_ccw": [KEY_Z, KEY_CTRL, KEY_J],
	"gs_hold": [KEY_C, KEY_SHIFT, KEY_L],
	"gs_pause": [KEY_ESCAPE, KEY_P],
}
const PAD := {
	"gs_left": [JOY_BUTTON_DPAD_LEFT],
	"gs_right": [JOY_BUTTON_DPAD_RIGHT],
	"gs_soft": [JOY_BUTTON_DPAD_DOWN],
	"gs_hard": [JOY_BUTTON_DPAD_UP],
	"gs_cw": [JOY_BUTTON_A],
	"gs_ccw": [JOY_BUTTON_B],
	"gs_hold": [JOY_BUTTON_X, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER],
	"gs_pause": [JOY_BUTTON_START],
}

var enabled := true
var das_ms: float = 140.0
var arr_ms: float = 40.0
var board_size: int = 12

var _dir_stack: Array[int] = []  # -1 / +1, last pressed wins
var _dir_sources: Dictionary = {}  # dir -> count of sources holding it
var _das_timer := 0.0
var _arr_timer := 0.0
var _charged := false
var _soft_sources := 0
## Last few commands, for the debug overlay.
var recent: Array[String] = []


func _ready() -> void:
	_ensure_actions()
	apply_settings()
	SettingsManager.setting_changed.connect(func(_k: StringName, _v: Variant) -> void: apply_settings())


func apply_settings() -> void:
	das_ms = float(SettingsManager.get_value(&"das_ms"))
	arr_ms = float(SettingsManager.get_value(&"arr_ms"))


static func _ensure_actions() -> void:
	for action in ACTIONS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.2)
		for key in ACTIONS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
		for btn in PAD.get(action, []):
			var jb := InputEventJoypadButton.new()
			jb.button_index = btn
			InputMap.action_add_event(action, jb)


func _emit(cmd: int) -> void:
	if not enabled:
		return
	recent.append(GameCommand.name_of(cmd))
	if recent.size() > 6:
		recent.pop_front()
	command.emit(cmd)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).echo:
		return
	if event.is_action_pressed("gs_pause"):
		pause_requested.emit()
		get_viewport().set_input_as_handled()
		return
	if not enabled:
		return
	if event.is_action_pressed("gs_left"):
		press_dir(-1)
	elif event.is_action_released("gs_left"):
		release_dir(-1)
	elif event.is_action_pressed("gs_right"):
		press_dir(1)
	elif event.is_action_released("gs_right"):
		release_dir(1)
	elif event.is_action_pressed("gs_soft"):
		press_soft()
	elif event.is_action_released("gs_soft"):
		release_soft()
	elif event.is_action_pressed("gs_hard"):
		_emit(GameCommand.HARD_DROP)
	elif event.is_action_pressed("gs_cw"):
		_emit(GameCommand.ROTATE_CW)
	elif event.is_action_pressed("gs_ccw"):
		_emit(GameCommand.ROTATE_CCW)
	elif event.is_action_pressed("gs_hold"):
		_emit(GameCommand.HOLD)
	else:
		return
	get_viewport().set_input_as_handled()


# --- Shared movement with DAS / ARR -----------------------------------------

func press_dir(dir: int) -> void:
	_dir_sources[dir] = int(_dir_sources.get(dir, 0)) + 1
	_dir_stack.erase(dir)
	_dir_stack.append(dir)
	_das_timer = das_ms
	_arr_timer = 0.0
	_charged = false
	_emit(GameCommand.MOVE_LEFT if dir < 0 else GameCommand.MOVE_RIGHT)


func release_dir(dir: int) -> void:
	var c := int(_dir_sources.get(dir, 0)) - 1
	if c > 0:
		_dir_sources[dir] = c
		return
	_dir_sources.erase(dir)
	var was_current: bool = not _dir_stack.is_empty() and _dir_stack.back() == dir
	_dir_stack.erase(dir)
	if was_current and not _dir_stack.is_empty():
		# Fall back to the other held direction with a fresh DAS.
		_das_timer = das_ms
		_charged = false


func press_soft() -> void:
	_soft_sources += 1
	if _soft_sources == 1:
		_emit(GameCommand.SOFT_DROP_ON)


func release_soft() -> void:
	_soft_sources = maxi(0, _soft_sources - 1)
	if _soft_sources == 0:
		_emit(GameCommand.SOFT_DROP_OFF)


func tap(cmd: int) -> void:
	_emit(cmd)


## Releases everything (pause, focus loss) so nothing stays stuck.
func reset() -> void:
	_dir_stack.clear()
	_dir_sources.clear()
	if _soft_sources > 0:
		_soft_sources = 0
		command.emit(GameCommand.SOFT_DROP_OFF)


func held_direction() -> int:
	return 0 if _dir_stack.is_empty() else _dir_stack.back()


func _process(delta: float) -> void:
	if _dir_stack.is_empty() or not enabled:
		return
	var ms := delta * 1000.0
	var dir: int = _dir_stack.back()
	var cmd := GameCommand.MOVE_LEFT if dir < 0 else GameCommand.MOVE_RIGHT
	if not _charged:
		_das_timer -= ms
		if _das_timer > 0.0:
			return
		_charged = true
		_arr_timer = 0.0
		if arr_ms <= 0.0:
			for i in board_size:
				_emit(cmd)
			return
		_emit(cmd)
		return
	if arr_ms <= 0.0:
		for i in board_size:
			_emit(cmd)
		return
	_arr_timer += ms
	var guard := 0
	while _arr_timer >= arr_ms and guard < board_size:
		_arr_timer -= arr_ms
		_emit(cmd)
		guard += 1
