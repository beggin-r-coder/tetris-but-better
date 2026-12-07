extends Control
## Studio intro. Short (about 1.6 s), skippable with any tap or key, shown at
## most once per app launch and only when the "Studio Intro" setting is on.

static var _shown_this_launch := false
var _done := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = ThemeManager.BACKGROUND
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	if _shown_this_launch or not bool(SettingsManager.get_value(&"show_intro")):
		_finish.call_deferred()
		return
	_shown_this_launch = true
	var center := VBoxContainer.new()
	center.set_anchors_preset(Control.PRESET_CENTER)
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 10)
	add_child(center)
	var mark := StudioMark.new()
	mark.custom_minimum_size = Vector2(140, 140)
	mark.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	center.add_child(mark)
	var name_l := UIKit.label("DASHPANDA", 40, ThemeManager.HIGHLIGHT, UIKit.display_font(800, 8), HORIZONTAL_ALIGNMENT_CENTER)
	center.add_child(name_l)
	var games := UIKit.label("G A M E S", 20, ThemeManager.TEXT_SECONDARY, UIKit.body_font("bold", 6), HORIZONTAL_ALIGNMENT_CENTER)
	center.add_child(games)
	center.modulate.a = 0.0
	center.position -= Vector2(0, 0)
	center.reset_size()
	center.position = (get_viewport_rect().size - center.size) * 0.5
	var tw := create_tween()
	tw.tween_property(center, "modulate:a", 1.0, 0.35)
	tw.tween_interval(0.9)
	tw.tween_property(center, "modulate:a", 0.0, 0.3)
	tw.tween_callback(_finish)


func _input(event: InputEvent) -> void:
	if (event is InputEventScreenTouch and event.pressed) or (event is InputEventKey and event.pressed) or (event is InputEventMouseButton and event.pressed):
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	SceneManager.goto_menu()


class StudioMark:
	extends Control
	## Geometric studio mark: a dashed panda silhouette from glass circles.
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := size.x * 0.36
		var acc := ThemeManager.PRIMARY
		var mag := ThemeManager.MAGENTA
		var sweep := clampf(_t / 0.6, 0.0, 1.0)
		draw_arc(c, r, -PI / 2.0, -PI / 2.0 + TAU * sweep, 64, acc, 5.0, true)
		draw_circle(c + Vector2(-r * 0.78, -r * 0.78), r * 0.32, Color(mag, 0.9 * sweep))
		draw_circle(c + Vector2(r * 0.78, -r * 0.78), r * 0.32, Color(mag, 0.9 * sweep))
		draw_circle(c + Vector2(-r * 0.36, -r * 0.05), r * 0.2, Color(acc, sweep))
		draw_circle(c + Vector2(r * 0.36, -r * 0.05), r * 0.2, Color(acc, sweep))
		draw_line(c + Vector2(-r * 0.25, r * 0.42), c + Vector2(r * 0.25, r * 0.42), Color(acc, sweep), 5.0, true)
