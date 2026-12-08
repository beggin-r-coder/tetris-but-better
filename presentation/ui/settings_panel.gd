class_name SettingsPanel
extends Control
## Full settings screen, usable as a menu screen or an in-game overlay. Every
## control writes straight to SettingsManager (which persists locally).

signal closed

var _content: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.025, 0.04, 0.94)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var m := UIKit.safe_margins(get_viewport())
	margin.add_theme_constant_override("margin_left", 32 + int(m["left"]))
	margin.add_theme_constant_override("margin_right", 32 + int(m["right"]))
	margin.add_theme_constant_override("margin_top", 28 + int(m["top"]))
	margin.add_theme_constant_override("margin_bottom", 24 + int(m["bottom"]))
	add_child(margin)
	var fit_column := func() -> void:
		var w := get_viewport_rect().size.x if size.x <= 0.0 else size.x
		margin.add_theme_constant_override("margin_left", UIKit.column_margin(w, 32 + float(m["left"])))
		margin.add_theme_constant_override("margin_right", UIKit.column_margin(w, 32 + float(m["right"])))
	resized.connect(fit_column)
	fit_column.call()
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 16)
	margin.add_child(root)
	# Header.
	var header := HBoxContainer.new()
	var back := UIKit.icon_button("back", 68)
	back.pressed.connect(close)
	header.add_child(back)
	var title := UIKit.title_label("SETTINGS", 34, 8)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	header.add_child(UIKit.hspacer(68, false))
	root.add_child(header)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 10)
	scroll.add_child(_content)
	_build()


func close() -> void:
	SettingsManager.save_now()
	AudioManager.ui_back()
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _build() -> void:
	_section("AUDIO", "speaker")
	var audio := _group()
	_slider(audio, "Music", "music", &"music_volume")
	_slider(audio, "Sound Effects", "speaker", &"sfx_volume")
	_slider(audio, "Interface", "ui_tap_icon", &"ui_volume")
	_toggle(audio, "Music Enabled", "music", &"music_enabled")

	_section("FEEDBACK", "vibration")
	var fb := _group()
	_toggle(fb, "Vibration", "vibration", &"haptics_enabled")
	_slider(fb, "Haptic Intensity", "vibration", &"haptic_intensity")
	_slider(fb, "Screen Shake", "sparkle", &"screen_shake")

	_section("CONTROLS", "gamepad")
	var ct := _group()
	_selector(ct, "Control Scheme", "gamepad", &"control_scheme", [["buttons", "Buttons"], ["gestures", "Gestures"]])
	_slider_range(ct, "Gesture Sensitivity", "eye", &"gesture_sensitivity", 0.4, 2.5, 0.1, "%.1f×")
	_slider_range(ct, "Auto-Shift Delay", "time", &"das_ms", 60, 300, 10, "%d ms")
	_slider_range(ct, "Auto-Repeat Rate", "time", &"arr_ms", 0, 120, 5, "%d ms")
	_slider_range(ct, "Button Size", "grid", &"control_size", 0.75, 1.35, 0.05, "%.2f×")
	_toggle(ct, "Left-Handed Layout", "hold", &"left_handed")
	_toggle(ct, "Ghost Piece", "grid", &"ghost_piece")
	_toggle(ct, "Gravity in Zen", "gravity", &"zen_gravity")

	_section("GRAPHICS", "monitor")
	var gr := _group()
	_selector(gr, "Quality", "monitor", &"graphics_quality", [["auto", "Auto"], ["low", "Low"], ["medium", "Medium"], ["high", "High"], ["ultra", "Ultra"]])
	_selector(gr, "Frame Rate", "monitor", &"fps_limit", [[30, "30 FPS"], [60, "60 FPS"], [90, "90 FPS"], [120, "120 FPS"], [0, "Unlimited"]])
	_toggle(gr, "Battery Saver", "bolt", &"battery_saver")
	_toggle(gr, "Studio Intro", "play", &"show_intro")

	_section("ACCESSIBILITY", "eye")
	var ac := _group()
	_toggle(ac, "Reduced Motion", "eye", &"reduced_motion")
	_toggle(ac, "High Contrast", "contrast", &"high_contrast")
	_selector(ac, "Colorblind Mode", "eye", &"colorblind", [["off", "Off"], ["deuteranopia", "Deuteranopia"], ["protanopia", "Protanopia"], ["tritanopia", "Tritanopia"]])

	_section("DATA", "restart")
	var dt := _group()
	var row := _row(dt, "Replay Tutorial Hints", "restart")
	var b := UIKit.button("RESET")
	b.custom_minimum_size = Vector2(150, 56)
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(func() -> void:
		SaveManager.reset_tutorial()
		b.text = "DONE"
		b.disabled = true)
	row.add_child(b)
	var row2 := _row(dt, "Restore Default Settings", "gear")
	var b2 := UIKit.button("RESET")
	b2.custom_minimum_size = Vector2(150, 56)
	b2.add_theme_font_size_override("font_size", 22)
	b2.pressed.connect(func() -> void:
		SettingsManager.reset_to_defaults()
		for c in _content.get_children():
			c.queue_free()
		_build.call_deferred())
	row2.add_child(b2)
	_content.add_child(UIKit.spacer(10))
	var ver := UIKit.caption("GRAVITY//SHIFT v%s  ·  DashPanda Games" % ProjectSettings.get_setting("application/config/version", "0.1.0"), 18)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_content.add_child(ver)
	_content.add_child(UIKit.spacer(20))


# --- Row builders ---------------------------------------------------------------

func _section(text: String, icon: String) -> void:
	_content.add_child(UIKit.spacer(8))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.add_child(UIKit.icon_rect(icon, 26, ThemeManager.PRIMARY))
	var l := UIKit.label(text, 22, ThemeManager.HIGHLIGHT, UIKit.display_font(600, 5))
	h.add_child(l)
	_content.add_child(h)


func _group() -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = "CardPanel"
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	panel.add_child(v)
	_content.add_child(panel)
	return v


func _row(parent: VBoxContainer, text: String, icon: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.custom_minimum_size = Vector2(0, 64)
	h.add_theme_constant_override("separation", 14)
	if Icons.has_icon(icon):
		h.add_child(UIKit.icon_rect(icon, 28, ThemeManager.HIGHLIGHT))
	else:
		h.add_child(UIKit.icon_rect("speaker", 28, ThemeManager.HIGHLIGHT))
	var l := UIKit.label(text, 26)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	h.add_child(l)
	parent.add_child(h)
	return h


func _toggle(parent: VBoxContainer, text: String, icon: String, key: StringName) -> void:
	var row := _row(parent, text, icon)
	var cb := CheckButton.new()
	cb.button_pressed = bool(SettingsManager.get_value(key))
	cb.focus_mode = Control.FOCUS_ALL
	cb.toggled.connect(func(v: bool) -> void:
		SettingsManager.set_value(key, v)
		AudioManager.play("ui_toggle", -3.0)
		HapticsManager.pulse("ui"))
	row.add_child(cb)


func _slider(parent: VBoxContainer, text: String, icon: String, key: StringName) -> void:
	_slider_range(parent, text, icon, key, 0.0, 1.0, 0.05, "%d%%", 100.0)


func _slider_range(parent: VBoxContainer, text: String, icon: String, key: StringName, lo: float, hi: float,
		step: float, fmt: String, display_scale: float = 1.0) -> void:
	var row := _row(parent, text, icon)
	var value_label := UIKit.label("", 22, ThemeManager.TEXT_SECONDARY)
	value_label.custom_minimum_size = Vector2(86, 0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(SettingsManager.get_value(key))
	s.custom_minimum_size = Vector2(220, 40)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var is_int := typeof(SettingsManager.DEFAULTS[key]) == TYPE_INT
	var update := func(v: float) -> void:
		var shown: Variant = int(round(v * display_scale)) if (is_int or display_scale != 1.0) else v
		value_label.text = fmt % shown
	update.call(s.value)
	s.value_changed.connect(func(v: float) -> void:
		update.call(v)
		SettingsManager.set_value(key, int(round(v)) if is_int else v))
	s.drag_ended.connect(func(_c: bool) -> void: AudioManager.play("ui_tap", -6.0))
	row.add_child(s)
	row.add_child(value_label)


func _selector(parent: VBoxContainer, text: String, icon: String, key: StringName, options: Array) -> void:
	var row := _row(parent, text, icon)
	var idx := 0
	var current: Variant = SettingsManager.get_value(key)
	for i in options.size():
		if options[i][0] == current:
			idx = i
	var state := {"i": idx}
	var left := UIKit.icon_button("left", 48)
	var right := UIKit.icon_button("right", 48)
	var value := UIKit.label(options[idx][1], 22, ThemeManager.HIGHLIGHT, null, HORIZONTAL_ALIGNMENT_CENTER)
	var vp := PanelContainer.new()
	vp.add_theme_stylebox_override("panel", UIKit.stylebox(Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.1), 999, 1))
	vp.custom_minimum_size = Vector2(170, 48)
	vp.add_child(value)
	var apply := func(delta: int) -> void:
		state["i"] = wrapi(int(state["i"]) + delta, 0, options.size())
		value.text = options[state["i"]][1]
		SettingsManager.set_value(key, options[state["i"]][0])
	left.pressed.connect(func() -> void: apply.call(-1))
	right.pressed.connect(func() -> void: apply.call(1))
	row.add_child(left)
	row.add_child(vp)
	row.add_child(right)
