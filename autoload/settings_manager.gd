extends Node
## Player settings with defaults, validation and local persistence.

signal setting_changed(key: StringName, value: Variant)

const PATH := "user://settings.json"
const VERSION := 1

enum Quality { LOW, MEDIUM, HIGH, ULTRA }

const DEFAULTS := {
	"music_volume": 0.75,
	"sfx_volume": 0.9,
	"ui_volume": 0.7,
	"music_enabled": true,
	"haptics_enabled": true,
	"haptic_intensity": 1.0,
	"graphics_quality": "auto",  # auto | low | medium | high | ultra
	"fps_limit": 60,  # 30 | 60 | 90 | 120 | 0 (unlimited)
	"battery_saver": false,
	"control_scheme": "buttons",  # buttons | gestures
	"gesture_sensitivity": 1.0,
	"das_ms": 140,
	"arr_ms": 40,
	"control_size": 1.0,
	"left_handed": false,
	"ghost_piece": true,
	"reduced_motion": false,
	"screen_shake": 0.5,
	"high_contrast": false,
	"colorblind": "off",  # off | deuteranopia | protanopia | tritanopia
	"theme": "optical",
	"show_intro": true,
	"zen_gravity": true,
	"debug_overlay": false,
}

var _values: Dictionary = {}
var _dirty := false
var _save_timer := 0.0
var _auto_cap: int = Quality.ULTRA  # runtime cap set by PerformanceGovernor


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_values = DEFAULTS.duplicate(true)
	_load()
	apply_engine_settings()


func get_value(key: StringName) -> Variant:
	return _values.get(key, DEFAULTS.get(key))


func set_value(key: StringName, value: Variant) -> void:
	if not DEFAULTS.has(key):
		push_warning("Unknown setting %s" % key)
		return
	value = _sanitize(key, value)
	if _values.get(key) == value:
		return
	_values[key] = value
	_dirty = true
	_save_timer = 0.6
	if key in [&"fps_limit", &"battery_saver"]:
		apply_engine_settings()
	setting_changed.emit(key, value)


func reset_to_defaults() -> void:
	for k in DEFAULTS:
		set_value(k, DEFAULTS[k])


func _process(delta: float) -> void:
	if _dirty:
		_save_timer -= delta
		if _save_timer <= 0.0:
			save_now()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if _dirty:
			save_now()


## Resolved quality preset, taking AUTO and battery saver into account.
func quality() -> int:
	if bool(get_value(&"battery_saver")):
		return Quality.LOW
	var q: String = get_value(&"graphics_quality")
	match q:
		"low": return Quality.LOW
		"medium": return Quality.MEDIUM
		"high": return Quality.HIGH
		"ultra": return Quality.ULTRA
	return mini(_auto_quality(), _auto_cap)


## Called by the runtime governor when the "auto" preset misses its frame
## budget. Runtime only (not persisted). Returns false if already at LOW.
func lower_auto_quality() -> bool:
	var current := mini(_auto_quality(), _auto_cap)
	if current <= Quality.LOW:
		return false
	_auto_cap = current - 1
	setting_changed.emit(&"graphics_quality", get_value(&"graphics_quality"))
	return true


func _auto_quality() -> int:
	# Conservative capability heuristic; PerformanceGovernor refines it at
	# runtime from measured frame times (see lower_auto_quality()).
	if OS.has_feature("mobile") or OS.has_feature("android"):
		var cores := OS.get_processor_count()
		if cores >= 8:
			return Quality.HIGH
		if cores >= 6:
			return Quality.MEDIUM
		return Quality.LOW
	return Quality.HIGH


func apply_engine_settings() -> void:
	var fps: int = int(get_value(&"fps_limit"))
	if bool(get_value(&"battery_saver")):
		fps = 30
	Engine.max_fps = fps


func save_now() -> void:
	_dirty = false
	var data := {"version": VERSION, "settings": _values}
	SaveManager.write_json_atomic(PATH, data)


func _load() -> void:
	var data: Variant = SaveManager.read_json_with_backup(PATH)
	if typeof(data) != TYPE_DICTIONARY:
		return
	var s: Variant = data.get("settings", {})
	if typeof(s) != TYPE_DICTIONARY:
		return
	for k in s:
		if DEFAULTS.has(k):
			_values[k] = _sanitize(StringName(k), s[k])


func _sanitize(key: StringName, value: Variant) -> Variant:
	var def: Variant = DEFAULTS[key]
	match typeof(def):
		TYPE_BOOL:
			return bool(value)
		TYPE_INT:
			var i := int(value)
			match key:
				&"das_ms": return clampi(i, 50, 400)
				&"arr_ms": return clampi(i, 0, 200)
				&"fps_limit": return i if i in [0, 30, 60, 90, 120] else 60
			return i
		TYPE_FLOAT:
			var f := float(value)
			match key:
				&"gesture_sensitivity": return clampf(f, 0.4, 2.5)
				&"control_size": return clampf(f, 0.75, 1.35)
			return clampf(f, 0.0, 1.0)
		TYPE_STRING:
			return str(value)
	return value
