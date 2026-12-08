extends Node
## Scene transitions with a short fade, plus a parameter hand-off between
## scenes (e.g. which game mode to start).

const MAIN_MENU := "res://scenes/main_menu/main_menu.tscn"
const GAMEPLAY := "res://scenes/gameplay/gameplay.tscn"

## Emitted when the window switches between portrait and landscape layouts.
signal orientation_changed(landscape: bool)

const PORTRAIT_BASE := Vector2i(720, 1280)
const LANDSCAPE_BASE := Vector2i(1280, 720)

var params: Dictionary = {}
## True when the UI uses the landscape layout (wide desktop/web windows).
## The Android build is portrait-locked and always stays false.
var landscape := false
var _overlay: ColorRect
var _layer: CanvasLayer
var _busy := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_layer = CanvasLayer.new()
	_layer.layer = 100
	add_child(_layer)
	_overlay = ColorRect.new()
	_overlay.color = Color("08090d")
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.modulate.a = 0.0
	_layer.add_child(_overlay)
	get_tree().root.size_changed.connect(_update_orientation)
	_update_orientation()


## Picks the base resolution from the window shape: 720x1280 for portrait,
## 1280x720 for landscape, so UI elements keep the same size on screen and
## only the arrangement changes. Hysteresis avoids flicker near square.
func _update_orientation() -> void:
	var win := get_tree().root
	var s := win.size
	if s.x <= 0 or s.y <= 0:
		return
	var l := landscape
	if OS.has_feature("mobile"):
		l = false
	elif s.x > s.y * 1.05:
		l = true
	elif s.x < s.y * 0.95:
		l = false
	var base := LANDSCAPE_BASE if l else PORTRAIT_BASE
	if win.content_scale_size != base:
		win.content_scale_size = base
	if l != landscape:
		landscape = l
		orientation_changed.emit(l)


func goto(path: String, p_params: Dictionary = {}) -> void:
	if _busy:
		return
	_busy = true
	params = p_params
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var fast := bool(SettingsManager.get_value(&"reduced_motion"))
	var tw := create_tween()
	tw.tween_property(_overlay, "modulate:a", 1.0, 0.08 if fast else 0.18)
	await tw.finished
	get_tree().paused = false
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	var tw2 := create_tween()
	tw2.tween_property(_overlay, "modulate:a", 0.0, 0.12 if fast else 0.25)
	await tw2.finished
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false


func goto_menu() -> void:
	goto(MAIN_MENU)


func start_game(mode_id: String, extra: Dictionary = {}) -> void:
	var p := extra.duplicate()
	p["mode"] = mode_id
	goto(GAMEPLAY, p)
