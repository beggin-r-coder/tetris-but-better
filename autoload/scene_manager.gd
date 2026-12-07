extends Node
## Scene transitions with a short fade, plus a parameter hand-off between
## scenes (e.g. which game mode to start).

const MAIN_MENU := "res://scenes/main_menu/main_menu.tscn"
const GAMEPLAY := "res://scenes/gameplay/gameplay.tscn"

var params: Dictionary = {}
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
