class_name ThemeSwatch
extends Control
## Small live preview of a theme: its background gradient and a few glass
## blocks rendered with that theme's own block material.

var theme_def: ThemeDefinition
var locked := false
var _blocks: Control

const SHAPE: Array[Vector2i] = [Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2), Vector2i(1, 1), Vector2i(2, 1), Vector2i(2, 0)]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(0, 120)
	_blocks = Control.new()
	_blocks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blocks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_blocks.material = BlockAtlas.make_material(theme_def, SettingsManager.quality())
	_blocks.draw.connect(_draw_blocks)
	add_child(_blocks)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([theme_def.background_top, theme_def.background_top, theme_def.background_bottom, theme_def.background_bottom]))
	if locked:
		var lock := Icons.get_icon("lock", 96)
		draw_texture_rect(lock, Rect2(size * 0.5 - Vector2(24, 24), Vector2(48, 48)), false, Color(1, 1, 1, 0.7))


func _draw_blocks() -> void:
	if locked:
		return
	var cell := minf(size.x / 5.0, size.y / 3.6)
	var origin := Vector2((size.x - cell * 4) * 0.5, (size.y - cell * 3) * 0.5)
	var qs := BlockAtlas.quad_size(cell)
	for i in SHAPE.size():
		var c := SHAPE[i]
		var p := origin + (Vector2(c) + Vector2(0.5, 0.5)) * cell
		_blocks.draw_texture_rect_region(BlockAtlas.texture(), Rect2(p - Vector2(qs, qs) * 0.5, Vector2(qs, qs)), BlockAtlas.src_rect(0, false), theme_def.piece_color(i))
