class_name GravityMeter
extends Control
## Shows placements remaining until the next gravity shift and the direction
## blocks will fall, expressed relative to the player's current screen.

var remaining: int = 6
var interval: int = 6
var delta_turns: int = 1  # quarter turns of the upcoming shift (-1, 1, 2)
var enabled: bool = true
var _t := 0.0
var _flash := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(0, 70)


func set_state(p_remaining: int, p_interval: int, p_delta: int) -> void:
	if p_remaining > remaining or p_delta != delta_turns:
		_flash = 1.0
	remaining = p_remaining
	interval = p_interval
	delta_turns = p_delta
	queue_redraw()


## New gravity direction in the current screen frame.
func screen_direction() -> Vector2:
	return Vector2.DOWN.rotated(-delta_turns * PI * 0.5).round()


func direction_word() -> String:
	var d := screen_direction()
	if d.x > 0.5: return "RIGHT"
	if d.x < -0.5: return "LEFT"
	if d.y < -0.5: return "UP"
	return "DOWN"


func _process(delta: float) -> void:
	_t += delta
	_flash = maxf(0.0, _flash - delta * 2.0)
	if remaining <= 1 or _flash > 0.0:
		queue_redraw()


func _draw() -> void:
	if not enabled:
		var f0 := UIKit.body_font("bold", 3)
		draw_string(f0, Vector2(0, 40), "GRAVITY LOCKED", HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, ThemeManager.TEXT_SECONDARY)
		return
	var accent := ThemeManager.accent()
	var warn := remaining <= 1
	var pulse := 0.5 + 0.5 * sin(_t * 8.0)
	var col := accent.lerp(ThemeManager.accent2(), pulse if warn else 0.0)
	var font := UIKit.body_font("bold", 3)
	var done := interval - remaining
	var right := "NEXT: %s" % direction_word()
	if warn:
		right = "SHIFT ON NEXT LOCK"
	# Narrow layouts (landscape side column): drop the caption and shrink the
	# status text so the two never overlap.
	var avail := size.x - 60.0
	var caption := "GRAVITY SHIFT"
	var cap_w := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var fs := 22
	if cap_w + font.get_string_size(right, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 16.0 > avail:
		caption = ""
		while fs > 14 and font.get_string_size(right, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > avail:
			fs -= 1
	if caption != "":
		draw_string(font, Vector2(0, 24), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, ThemeManager.TEXT_SECONDARY)
		draw_string(font, Vector2(0, 24), right, HORIZONTAL_ALIGNMENT_RIGHT, avail, 22, col)
	else:
		draw_string(font, Vector2(0, 24), right, HORIZONTAL_ALIGNMENT_LEFT, avail, fs, col)
	# Segmented bar.
	var bar_y := 40.0
	var bar_h := 12.0
	var w := size.x - 60.0
	var gap := 6.0
	var seg_w := (w - gap * (interval - 1)) / float(interval)
	for i in interval:
		var x := i * (seg_w + gap)
		var filled := i < done
		var c := col if filled else Color(1, 1, 1, 0.09)
		if filled and _flash > 0.0:
			c = c.lerp(Color.WHITE, _flash * 0.5)
		draw_style_box(UIKit.stylebox(c, Color.TRANSPARENT, 6), Rect2(x, bar_y, seg_w, bar_h))
	# Direction arrow badge.
	var center := Vector2(size.x - 26, 38)
	var badge := UIKit.stylebox(Color(col, 0.14), Color(col, 0.7), 14, 2)
	draw_style_box(badge, Rect2(center - Vector2(24, 24), Vector2(48, 48)))
	var d := screen_direction()
	var bob := sin(_t * (9.0 if warn else 3.0)) * (3.0 if warn else 1.5)
	var tip := center + d * (11.0 + bob)
	var tail := center - d * 11.0 + d * bob
	var perp := Vector2(-d.y, d.x)
	draw_line(tail, tip, col, 3.5, true)
	draw_polyline(PackedVector2Array([tip - d * 8 + perp * 8, tip, tip - d * 8 - perp * 8]), col, 3.5, true)
