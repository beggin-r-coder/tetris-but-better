class_name PiecePreview
extends Control
## Draws one or more upcoming / held pieces with the block material.

var library: PieceLibrary
var types: PackedInt32Array = PackedInt32Array()
var dimmed: bool = false
var title: String = ""
var horizontal: bool = false
var _pop_t := 10.0
var _blocks: Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Blocks render in a child so the block shader never touches the panel.
	_blocks = Control.new()
	_blocks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blocks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_blocks.draw.connect(_draw_blocks)
	add_child(_blocks)
	refresh_material()


func refresh_material() -> void:
	if _blocks == null:
		return
	_blocks.material = BlockAtlas.make_material(ThemeManager.current, SettingsManager.quality())
	queue_redraw()


func queue_redraw_all() -> void:
	queue_redraw()
	if _blocks != null:
		_blocks.queue_redraw()


func set_types(p: PackedInt32Array) -> void:
	if p == types:
		return
	types = p
	_pop_t = 0.0
	queue_redraw_all()


func _process(delta: float) -> void:
	if _pop_t < 0.3:
		_pop_t += delta
		queue_redraw_all()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var bg := UIKit.stylebox(Color(0.06, 0.07, 0.1, 0.75), Color(1, 1, 1, 0.08), 18, 2)
	draw_style_box(bg, r)
	if title != "":
		draw_string(UIKit.body_font("bold", 3), Vector2(0, 26), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, ThemeManager.TEXT_SECONDARY)
	if _blocks != null:
		_blocks.queue_redraw()


func _draw_blocks() -> void:
	var c := _blocks
	if library == null or types.is_empty():
		return
	var top := 34.0 if title != "" else 8.0
	var area := Rect2(Vector2(8, top), Vector2(size.x - 16, size.y - top - 8))
	var slots := types.size()
	if horizontal:
		_draw_horizontal(c, area)
		return
	var slot_h := area.size.y / float(slots)
	for k in slots:
		var t := types[k]
		if t < 0:
			continue
		var def := library.get_piece(t)
		var b := def.bounds(0)
		var scale := 0.92 if k == 0 else 0.7
		var max_cells := 4.0
		var cell := minf(area.size.x / max_cells, slot_h / 2.6) * scale
		var center := Vector2(area.get_center().x, area.position.y + slot_h * (k + 0.5))
		var origin := center - Vector2(b.size) * cell * 0.5 - Vector2(b.position) * cell
		var col := ThemeManager.piece_color(def.color_slot)
		if dimmed:
			col = col.darkened(0.55)
			col.a = 0.6
		if k > 0:
			col.a *= 0.75
		var qs := BlockAtlas.quad_size(cell)
		var pop := 1.0
		if k == 0 and _pop_t < 0.2:
			pop = 0.85 + 0.15 * (_pop_t / 0.2)
		for cc in def.cells:
			var p := origin + (Vector2(cc) + Vector2(0.5, 0.5)) * cell
			p = center + (p - center) * pop
			var s := qs * pop
			c.draw_texture_rect_region(BlockAtlas.texture(), Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)), BlockAtlas.src_rect(def.color_slot, ThemeManager.colorblind_active()), col)



func _draw_horizontal(c: Control, area: Rect2) -> void:
	# First piece large on the left, the rest smaller to the right.
	var slots := types.size()
	var weights := PackedFloat32Array()
	var total := 0.0
	for k in slots:
		var w := 1.6 if k == 0 else 1.0
		weights.append(w)
		total += w
	var x := area.position.x
	for k in slots:
		var w := area.size.x * weights[k] / total
		var slot := Rect2(x, area.position.y, w, area.size.y)
		x += w
		var t := types[k]
		if t < 0:
			continue
		var def := library.get_piece(t)
		var b := def.bounds(0)
		var cell := minf(slot.size.x / 4.4, slot.size.y / 2.8) * (1.0 if k == 0 else 0.85)
		var center := slot.get_center()
		var origin := center - Vector2(b.size) * cell * 0.5 - Vector2(b.position) * cell
		var col := ThemeManager.piece_color(def.color_slot)
		if k > 0:
			col.a = 0.7
		var qs := BlockAtlas.quad_size(cell)
		var pop := 1.0
		if k == 0 and _pop_t < 0.2:
			pop = 0.85 + 0.15 * (_pop_t / 0.2)
		for cc in def.cells:
			var p := origin + (Vector2(cc) + Vector2(0.5, 0.5)) * cell
			p = center + (p - center) * pop
			var s := qs * pop
			c.draw_texture_rect_region(BlockAtlas.texture(), Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)), BlockAtlas.src_rect(def.color_slot, ThemeManager.colorblind_active()), col)
