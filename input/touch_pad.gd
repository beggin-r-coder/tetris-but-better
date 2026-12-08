class_name TouchPad
extends Control
## On-screen button controls with true multi-touch. Buttons react on
## touch-down for immediate response. Draws its own glass buttons.

signal layout_changed

var input_manager: InputManager
var left_handed := false
var size_scale := 1.0

var _buttons: Array[Dictionary] = []  # {id, rect, icon, label, pressed}
var _touch_to_button: Dictionary = {}  # touch index -> button index
var _mouse_button := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(_layout)


func configure(im: InputManager, p_left_handed: bool, p_scale: float) -> void:
	input_manager = im
	left_handed = p_left_handed
	size_scale = p_scale
	_layout()


## Height this pad wants for a given width.
func preferred_height(width: float) -> float:
	var big := minf(width / 5.6, 132.0) * size_scale
	return big * 2.0 + 16.0


func _layout() -> void:
	_release_all()
	_buttons.clear()
	var w := size.x
	var gap := 12.0
	var big := minf((w - gap * 4) / 5.0, 132.0 * size_scale)
	var small_h := big * 0.78
	var row2_y := size.y - big
	var row1_y := row2_y - small_h - gap
	# Movement cluster (left thumb) and action cluster (right thumb).
	var move := [["left", "left"], ["right", "right"], ["soft", "down"]]
	var act := [["hard", "hard_drop"], ["cw", "rotate_cw"]]
	var x := 0.0
	var move_x := 0.0 if not left_handed else w - (big * 3 + gap * 2)
	var act_x := w - (big * 2 + gap) if not left_handed else 0.0
	x = move_x
	for m in move:
		_buttons.append({"id": m[0], "rect": Rect2(x, row2_y, big, big), "icon": m[1], "pressed": false})
		x += big + gap
	x = act_x
	for a in act:
		_buttons.append({"id": a[0], "rect": Rect2(x, row2_y, big, big), "icon": a[1], "pressed": false})
		x += big + gap
	# Secondary row: hold above movement cluster edge, CCW above actions.
	var hold_x := move_x if not left_handed else w - big * 1.4
	var ccw_x := w - big * 1.4 if not left_handed else 0.0
	_buttons.append({"id": "hold", "rect": Rect2(hold_x, row1_y, big * 1.4, small_h), "icon": "hold", "label": "HOLD", "pressed": false})
	_buttons.append({"id": "ccw", "rect": Rect2(ccw_x, row1_y, big * 1.4, small_h), "icon": "rotate_ccw", "pressed": false})
	queue_redraw()
	layout_changed.emit()


func _hit(pos: Vector2) -> int:
	for i in _buttons.size():
		var r: Rect2 = _buttons[i]["rect"]
		if r.grow(6).has_point(pos):
			return i
	return -1


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			var b := _hit(st.position)
			if b >= 0:
				_touch_to_button[st.index] = b
				_press(b)
		else:
			if _touch_to_button.has(st.index):
				_release(_touch_to_button[st.index])
				_touch_to_button.erase(st.index)
		accept_event()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		# Sliding a finger between movement buttons switches direction.
		var b := _hit(sd.position)
		var cur: int = _touch_to_button.get(sd.index, -1)
		if b != cur and b >= 0 and cur >= 0:
			var ids := ["left", "right"]
			if ids.has(_buttons[b]["id"]) and ids.has(_buttons[cur]["id"]):
				_release(cur)
				_touch_to_button[sd.index] = b
				_press(b)
		accept_event()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION or mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			var b := _hit(mb.position)
			if b >= 0:
				_mouse_button = b
				_press(b)
		elif _mouse_button >= 0:
			_release(_mouse_button)
			_mouse_button = -1
		accept_event()


func _press(i: int) -> void:
	if _buttons[i]["pressed"]:
		return
	_buttons[i]["pressed"] = true
	queue_redraw()
	if input_manager == null:
		return
	match _buttons[i]["id"]:
		"left": input_manager.press_dir(-1)
		"right": input_manager.press_dir(1)
		"soft": input_manager.press_soft()
		"hard": input_manager.tap(GameCommand.HARD_DROP)
		"cw": input_manager.tap(GameCommand.ROTATE_CW)
		"ccw": input_manager.tap(GameCommand.ROTATE_CCW)
		"hold": input_manager.tap(GameCommand.HOLD)


func _release(i: int) -> void:
	if i < 0 or i >= _buttons.size() or not _buttons[i]["pressed"]:
		return
	_buttons[i]["pressed"] = false
	queue_redraw()
	if input_manager == null:
		return
	match _buttons[i]["id"]:
		"left": input_manager.release_dir(-1)
		"right": input_manager.release_dir(1)
		"soft": input_manager.release_soft()


func _release_all() -> void:
	for i in _buttons.size():
		_release(i)
	_touch_to_button.clear()
	_mouse_button = -1


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		_release_all()


func _draw() -> void:
	var accent := ThemeManager.accent()
	for b in _buttons:
		var r: Rect2 = b["rect"]
		var pressed: bool = b["pressed"]
		var primary: bool = b["id"] in ["hard", "cw"]
		# Glass keys: shared cached nine-patches; a pressed key compresses to
		# 96%, brightens internally and its sheen slides down.
		var tint := ThemeManager.SURFACE.lerp(accent, 0.24 if pressed else (0.07 if primary else 0.0))
		var sb := UIKit.glass_box(tint, 22, 0.9 if pressed else 0.8, 1.6 if pressed else (1.2 if primary else 0.9), pressed, 0, 0)
		if pressed:
			r = Rect2(r.get_center() - r.size * 0.48, r.size * 0.96)
		draw_style_box(sb, r)
		var icon_size := minf(r.size.x, r.size.y) * 0.42
		var tex := Icons.get_icon(b["icon"], 96)
		var col := accent if pressed or primary else ThemeManager.HIGHLIGHT
		if b.has("label"):
			var ir := Rect2(r.position + Vector2(r.size.x * 0.16, (r.size.y - icon_size) * 0.5), Vector2(icon_size, icon_size))
			draw_texture_rect(tex, ir, false, col)
			draw_string(UIKit.body_font("bold", 3), Vector2(ir.end.x + 10, r.get_center().y + 9), b["label"], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, col)
		else:
			draw_texture_rect(tex, Rect2(r.get_center() - Vector2(icon_size, icon_size) * 0.5, Vector2(icon_size, icon_size)), false, col)
