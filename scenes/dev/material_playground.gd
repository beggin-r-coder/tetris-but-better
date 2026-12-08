extends Control
## DEVELOPMENT ONLY - excluded from every export preset (scenes/dev/*).
## Material playground for the optical-glass block shader: every crystal
## colour in each render role (locked, active, ghost, dying), live sliders for
## the material uniforms, and triggers for impact / destruction / light sweep.
## Open it from the editor (F6) or:
##   godot --path . res://scenes/dev/material_playground.tscn

const ROWS := ["LOCKED", "ACTIVE", "GHOST", "DYING"]
const SLIDERS := [
	["glass_opacity", 0.3, 1.0], ["bevel_width", 0.02, 0.5], ["corner_radius", 0.0, 0.5],
	["glass_depth", 0.0, 1.0], ["fresnel_strength", 0.0, 2.0], ["specular_strength", 0.0, 2.0],
	["specular_softness", 0.0, 1.0], ["iridescence_strength", 0.0, 1.0], ["emission_strength", 0.0, 1.0],
	["frost_amount", 0.0, 1.0], ["metallic", 0.0, 1.0], ["shadow_strength", 0.0, 1.0],
	["reflection_offset", 0.0, 6.28],
]

var _mats: Array[ShaderMaterial] = []
var _layers: Array[CallbackLayer] = []
var _t := 0.0
var _impact_t0 := -10.0
var _destroy_t0 := -10.0
var _light_spin := false
var _cell := 72.0
var _origin := Vector2(40, 120)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UIKit.get_theme()
	add_child(Backdrop.new())
	var theme_def := ThemeManager.current
	var q := SettingsManager.quality()
	var roles := [BlockAtlas.Role.LOCKED, BlockAtlas.Role.ACTIVE, BlockAtlas.Role.GHOST, BlockAtlas.Role.DYING]
	for i in ROWS.size():
		var m := BlockAtlas.make_material(theme_def, q, roles[i])
		_mats.append(m)
		var layer := CallbackLayer.new()
		var row := i
		layer.draw_callback = func(l: CanvasItem) -> void: _draw_row(l, row)
		layer.material = m
		add_child(layer)
		_layers.append(layer)
	var labels := CallbackLayer.new()
	labels.draw_callback = _draw_labels
	add_child(labels)
	_build_controls()
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	var cols := maxf(7.0, 1.0)
	_cell = clampf((size.x - 80.0) / (cols + 0.5), 40.0, 96.0)
	_origin = Vector2(40, 90)


func _build_controls() -> void:
	var panel := PanelContainer.new()
	panel.theme_type_variation = "CardPanel"
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_top = -560
	panel.offset_left = 20
	panel.offset_right = -20
	panel.offset_bottom = -20
	add_child(panel)
	var scroll := ScrollContainer.new()
	panel.add_child(scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(v)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	v.add_child(buttons)
	var impact := UIKit.button("IMPACT")
	impact.pressed.connect(func() -> void: _impact_t0 = _t)
	buttons.add_child(impact)
	var destroy := UIKit.button("DESTROY")
	destroy.pressed.connect(func() -> void: _destroy_t0 = _t)
	buttons.add_child(destroy)
	var spin := UIKit.button("LIGHT SPIN")
	spin.toggle_mode = true
	spin.toggled.connect(func(on: bool) -> void: _light_spin = on)
	buttons.add_child(spin)
	var theme_def := ThemeManager.current
	for s in SLIDERS:
		var h := HBoxContainer.new()
		var name_l := UIKit.label(String(s[0]), 20, ThemeManager.TEXT_SECONDARY)
		name_l.custom_minimum_size = Vector2(250, 0)
		h.add_child(name_l)
		var sl := HSlider.new()
		sl.min_value = s[1]
		sl.max_value = s[2]
		sl.step = 0.01
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var key := String(s[0])
		sl.value = float(theme_def.get(key)) if key in theme_def else 0.0
		var val_l := UIKit.label("%.2f" % sl.value, 20)
		val_l.custom_minimum_size = Vector2(70, 0)
		sl.value_changed.connect(func(x: float) -> void:
			val_l.text = "%.2f" % x
			for m in _mats:
				m.set_shader_parameter(key, x))
		h.add_child(sl)
		h.add_child(val_l)
		v.add_child(h)


func _process(delta: float) -> void:
	_t += delta
	var impact := clampf(1.0 - (_t - _impact_t0) / 0.4, 0.0, 1.0)
	for i in _mats.size():
		var m := _mats[i]
		m.set_shader_parameter("time_s", _t)
		m.set_shader_parameter("board_px", _cell * 8.0)
		m.set_shader_parameter("light_angle", _t * 0.8 if _light_spin else 0.0)
		m.set_shader_parameter("impact_intensity", impact)
		m.set_shader_parameter("motion", 0.5 + 0.5 * sin(_t * 2.0) if i == 1 else 0.0)
		_layers[i].queue_redraw()


func _draw_row(layer: CanvasItem, row: int) -> void:
	var pal := ThemeManager.current.piece_colors
	var tex := BlockAtlas.texture()
	var qs := BlockAtlas.quad_size(_cell)
	for k in mini(pal.size(), 7):
		var center := _origin + Vector2((k + 0.5) * _cell * 1.05, (row + 0.5) * _cell * 1.35 + 34.0)
		var col: Color = pal[k]
		if row == 3:
			# Dying: loop the break-up progress (or run once after DESTROY).
			var prog := fmod(_t * 0.5 + k * 0.08, 1.0)
			if _t - _destroy_t0 < 1.2:
				prog = clampf((_t - _destroy_t0) / 1.2, 0.0, 1.0)
			col.a = 1.0 + prog
		layer.draw_texture_rect_region(tex, Rect2(center - Vector2(qs, qs) * 0.5, Vector2(qs, qs)), BlockAtlas.src_rect(k, false), col)


func _draw_labels(layer: CanvasItem) -> void:
	var f := UIKit.body_font("bold", 3)
	layer.draw_string(f, Vector2(40, 50), "MATERIAL PLAYGROUND  (dev only)", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, ThemeManager.HIGHLIGHT)
	for i in ROWS.size():
		layer.draw_string(f, _origin + Vector2(0, i * _cell * 1.35 + 8.0), ROWS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, ThemeManager.TEXT_SECONDARY)
