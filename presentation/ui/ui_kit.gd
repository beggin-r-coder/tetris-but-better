class_name UIKit
extends RefCounted
## Fonts, the global Control theme and small factory helpers so every screen
## shares one visual language. Colours come from ThemeManager design tokens.

const FONT_DISPLAY := "res://assets/fonts/Orbitron-Variable.ttf"
const FONT_MEDIUM := "res://assets/fonts/Rajdhani-Medium.ttf"
const FONT_SEMIBOLD := "res://assets/fonts/Rajdhani-SemiBold.ttf"
const FONT_BOLD := "res://assets/fonts/Rajdhani-Bold.ttf"

static var _fonts: Dictionary = {}
static var _theme: Theme


static func display_font(weight: int = 700, spacing: int = 0) -> Font:
	var key := "display_%d_%d" % [weight, spacing]
	if _fonts.has(key):
		return _fonts[key]
	var fv := FontVariation.new()
	fv.base_font = load(FONT_DISPLAY)
	var ts := TextServerManager.get_primary_interface()
	fv.variation_opentype = {ts.name_to_tag("wght"): weight}
	fv.spacing_glyph = spacing
	_fonts[key] = fv
	return fv


static func body_font(weight: String = "semibold", spacing: int = 0) -> Font:
	var key := "body_%s_%d" % [weight, spacing]
	if _fonts.has(key):
		return _fonts[key]
	var path := FONT_SEMIBOLD
	match weight:
		"medium": path = FONT_MEDIUM
		"bold": path = FONT_BOLD
	var base: Font = load(path)
	if spacing == 0:
		_fonts[key] = base
		return base
	var fv := FontVariation.new()
	fv.base_font = base
	fv.spacing_glyph = spacing
	_fonts[key] = fv
	return fv


static func stylebox(bg: Color, border: Color = Color.TRANSPARENT, radius: int = 18, border_w: int = 0,
		shadow: Color = Color.TRANSPARENT, shadow_size: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 10
	sb.anti_aliasing = true
	sb.shadow_color = shadow
	sb.shadow_size = shadow_size
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


## Procedural glass nine-patch: a translucent tinted body with a vertical
## light gradient, a soft sheen across the upper half and a rim lit from the
## upper left (bright) fading to the lower right. `pressed` brightens the body
## and moves the sheen downwards, as if the pane tilted under the finger.
## Cached by parameters so every button shares the same textures.
static var _glass_cache: Dictionary = {}


static func glass_box(tint: Color, radius: int = 36, opacity: float = 0.8, rim: float = 1.0,
		pressed: bool = false, margin_h: int = 26, margin_v: int = 14) -> StyleBoxTexture:
	var key := "%s|%d|%.2f|%.2f|%s" % [tint.to_html(), radius, opacity, rim, pressed]
	var tex: Texture2D = _glass_cache.get(key)
	if tex == null:
		tex = _glass_texture(tint, radius, opacity, rim, pressed)
		_glass_cache[key] = tex
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	var m := float(radius + 3)
	sb.texture_margin_left = m
	sb.texture_margin_right = m
	sb.texture_margin_top = m
	sb.texture_margin_bottom = m
	sb.content_margin_left = margin_h
	sb.content_margin_right = margin_h
	sb.content_margin_top = margin_v
	sb.content_margin_bottom = margin_v
	return sb


static func _glass_texture(tint: Color, radius: int, opacity: float, rim: float, pressed: bool) -> Texture2D:
	var r := float(radius)
	var n := radius * 2 + 10
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var half := float(n) * 0.5 - 2.0
	var light := Vector2(-0.55, -0.83).normalized()
	var sheen_y := 0.62 if pressed else 0.3
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5) - Vector2(n, n) * 0.5
			var q := p.abs() - Vector2(half, half) + Vector2(r, r)
			var d := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - r
			var cov := clampf(0.5 - d, 0.0, 1.0)
			if cov <= 0.0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var v := (p.y / half) * 0.5 + 0.5           # 0 top .. 1 bottom
			var body := tint.lerp(Color.WHITE, 0.06 + 0.06 * (1.0 - v))
			body = body.darkened(0.25 * v)
			var a := opacity * (0.92 + 0.08 * (1.0 - v))
			if pressed:
				body = body.lightened(0.08)
				a = minf(1.0, a + 0.06)
			# Sheen: a soft horizontal band of reflected softbox light.
			var sheen := exp(-pow((v - sheen_y) * 4.2, 2.0)) * 0.07
			body = body.lerp(Color.WHITE, sheen)
			# Rim: 2px polished edge, lit from the upper left.
			var rim_w := 1.0 - smoothstep(0.0, 2.2, -d)
			var nrm := p.normalized() if p.length() > 0.001 else Vector2.ZERO
			var lit := clampf(nrm.dot(light) * 0.5 + 0.5, 0.0, 1.0)
			var rim_a := rim * rim_w * (0.1 + 0.42 * pow(lit, 1.8))
			var col := body.lerp(Color(0.9, 0.96, 1.0), clampf(rim_a * 1.4, 0.0, 1.0))
			# Inner shadow just inside the lower-right rim.
			var inner := (1.0 - smoothstep(2.0, 7.0, -d)) * (1.0 - lit) * 0.25
			col = col.darkened(inner)
			img.set_pixel(x, y, Color(col.r, col.g, col.b, clampf(a + rim_a, 0.0, 1.0) * cov))
	return ImageTexture.create_from_image(img)


static func get_theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	var accent := ThemeManager.PRIMARY
	t.default_font = body_font("semibold")
	t.default_font_size = 26
	# Labels
	t.set_color("font_color", "Label", ThemeManager.HIGHLIGHT)
	# Buttons (secondary style by default: dark glass pill)
	var surface := ThemeManager.SURFACE
	var normal := glass_box(surface, 36, 0.82, 1.0)
	var hover := glass_box(surface.lerp(accent, 0.08), 36, 0.88, 1.25)
	var pressed := glass_box(surface.lerp(accent, 0.2), 36, 0.9, 1.4, true)
	var disabled := glass_box(surface, 36, 0.5, 0.35)
	var focus := stylebox(Color.TRANSPARENT, Color(accent, 0.8), 999, 2)
	focus.content_margin_left = 26
	focus.content_margin_right = 26
	focus.content_margin_top = 14
	focus.content_margin_bottom = 14
	t.set_stylebox("normal", "Button", normal)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("pressed", "Button", pressed)
	t.set_stylebox("hover_pressed", "Button", pressed)
	t.set_stylebox("disabled", "Button", disabled)
	t.set_stylebox("focus", "Button", focus)
	t.set_font("font", "Button", body_font("bold", 2))
	t.set_font_size("font_size", "Button", 28)
	t.set_color("font_color", "Button", ThemeManager.HIGHLIGHT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", accent)
	t.set_color("font_focus_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.3))
	t.set_color("icon_normal_color", "Button", ThemeManager.HIGHLIGHT)
	t.set_color("icon_hover_color", "Button", Color.WHITE)
	t.set_color("icon_pressed_color", "Button", accent)
	t.set_color("icon_focus_color", "Button", Color.WHITE)
	t.set_constant("h_separation", "Button", 16)
	t.set_constant("icon_max_width", "Button", 34)
	# Primary button variation
	t.set_type_variation("PrimaryButton", "Button")
	# Primary: cyan optical glass, lit from within.
	var p_normal := glass_box(accent.darkened(0.05), 36, 0.94, 1.5, false, 26, 18)
	var p_hover := glass_box(accent.lightened(0.08), 36, 0.97, 1.7, false, 26, 18)
	var p_pressed := glass_box(accent.lightened(0.16), 36, 1.0, 1.8, true, 26, 18)
	t.set_stylebox("normal", "PrimaryButton", p_normal)
	t.set_stylebox("hover", "PrimaryButton", p_hover)
	t.set_stylebox("pressed", "PrimaryButton", p_pressed)
	t.set_stylebox("hover_pressed", "PrimaryButton", p_pressed)
	t.set_stylebox("focus", "PrimaryButton", focus)
	t.set_color("font_color", "PrimaryButton", Color("061016"))
	t.set_color("font_hover_color", "PrimaryButton", Color("061016"))
	t.set_color("font_pressed_color", "PrimaryButton", Color("061016"))
	t.set_color("font_focus_color", "PrimaryButton", Color("061016"))
	t.set_color("icon_normal_color", "PrimaryButton", Color("061016"))
	t.set_color("icon_hover_color", "PrimaryButton", Color("061016"))
	t.set_color("icon_pressed_color", "PrimaryButton", Color("061016"))
	t.set_color("icon_focus_color", "PrimaryButton", Color("061016"))
	t.set_font_size("font_size", "PrimaryButton", 32)
	# Square icon buttons
	t.set_type_variation("IconButton", "Button")
	var i_normal := glass_box(surface, 18, 0.82, 1.0, false, 12, 12)
	var i_pressed := glass_box(surface.lerp(accent, 0.22), 18, 0.92, 1.4, true, 12, 12)
	t.set_stylebox("normal", "IconButton", i_normal)
	t.set_stylebox("hover", "IconButton", i_normal)
	t.set_stylebox("pressed", "IconButton", i_pressed)
	t.set_stylebox("hover_pressed", "IconButton", i_pressed)
	t.set_stylebox("focus", "IconButton", stylebox(Color.TRANSPARENT, Color(accent, 0.8), 16, 2))
	# Flat text button
	t.set_type_variation("FlatButton", "Button")
	var flat := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		t.set_stylebox(s, "FlatButton", flat)
	# Panels
	t.set_stylebox("panel", "PanelContainer", glass_box(ThemeManager.SURFACE, 26, 0.9, 0.8, false, 18, 10))
	t.set_type_variation("CardPanel", "PanelContainer")
	t.set_stylebox("panel", "CardPanel", glass_box(ThemeManager.SURFACE, 22, 0.78, 0.8, false, 18, 10))
	# Sliders
	var slider_bg := stylebox(Color(1, 1, 1, 0.1), Color.TRANSPARENT, 99)
	slider_bg.content_margin_top = 4
	slider_bg.content_margin_bottom = 4
	var slider_fill := stylebox(ThemeManager.MAGENTA, Color.TRANSPARENT, 99)
	slider_fill.content_margin_top = 4
	slider_fill.content_margin_bottom = 4
	t.set_stylebox("slider", "HSlider", slider_bg)
	t.set_stylebox("grabber_area", "HSlider", slider_fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", slider_fill)
	t.set_icon("grabber", "HSlider", _knob_texture(30, Color.WHITE))
	t.set_icon("grabber_highlight", "HSlider", _knob_texture(34, Color.WHITE))
	# Toggles
	t.set_icon("checked", "CheckButton", _switch_texture(true))
	t.set_icon("unchecked", "CheckButton", _switch_texture(false))
	t.set_icon("checked_disabled", "CheckButton", _switch_texture(true))
	t.set_icon("unchecked_disabled", "CheckButton", _switch_texture(false))
	for s in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		t.set_stylebox(s, "CheckButton", StyleBoxEmpty.new())
	t.set_font("font", "CheckButton", body_font("semibold"))
	t.set_font_size("font_size", "CheckButton", 26)
	t.set_color("font_color", "CheckButton", ThemeManager.HIGHLIGHT)
	t.set_color("font_hover_color", "CheckButton", Color.WHITE)
	t.set_color("font_pressed_color", "CheckButton", ThemeManager.HIGHLIGHT)
	t.set_color("font_hover_pressed_color", "CheckButton", Color.WHITE)
	t.set_color("font_focus_color", "CheckButton", Color.WHITE)
	# Scrolling
	var sb_grab := stylebox(Color(1, 1, 1, 0.16), Color.TRANSPARENT, 99)
	sb_grab.content_margin_left = 3
	sb_grab.content_margin_right = 3
	t.set_stylebox("grabber", "VScrollBar", sb_grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", sb_grab)
	t.set_stylebox("grabber_pressed", "VScrollBar", sb_grab)
	t.set_stylebox("scroll", "VScrollBar", StyleBoxEmpty.new())
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	_theme = t
	return t


static func _knob_texture(size: int, color: Color) -> Texture2D:
	var svg := "<svg xmlns='http://www.w3.org/2000/svg' width='%d' height='%d' viewBox='0 0 32 32'><circle cx='16' cy='16' r='12' fill='#%s'/><circle cx='16' cy='16' r='12' fill='none' stroke='#000000' stroke-opacity='0.25' stroke-width='1'/></svg>" % [size, size, color.to_html(false)]
	var img := Image.new()
	img.load_svg_from_string(svg, 1.0)
	return ImageTexture.create_from_image(img)


static func _switch_texture(on: bool) -> Texture2D:
	var track := ThemeManager.PRIMARY.to_html(false) if on else "2a2f3d"
	var knob_x := 50 if on else 22
	var svg := "<svg xmlns='http://www.w3.org/2000/svg' width='72' height='40' viewBox='0 0 72 40'><rect x='2' y='4' width='68' height='32' rx='16' fill='#%s'/><circle cx='%d' cy='20' r='12' fill='#ffffff'/></svg>" % [track, knob_x]
	var img := Image.new()
	img.load_svg_from_string(svg, 1.0)
	return ImageTexture.create_from_image(img)


# --- Factories ------------------------------------------------------------

static func label(text: String, size: int = 26, color: Color = ThemeManager.HIGHLIGHT, font: Font = null,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if font != null:
		l.add_theme_font_override("font", font)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


static func title_label(text: String, size: int = 34, spacing: int = 6) -> Label:
	return label(text, size, ThemeManager.HIGHLIGHT, display_font(700, spacing), HORIZONTAL_ALIGNMENT_CENTER)


static func caption(text: String, size: int = 20) -> Label:
	return label(text, size, ThemeManager.TEXT_SECONDARY, body_font("semibold", 2))


static func button(text: String, icon_name: String = "", variation: String = "") -> Button:
	var b := Button.new()
	b.text = text
	if variation != "":
		b.theme_type_variation = variation
	if icon_name != "":
		b.icon = Icons.get_icon(icon_name, 64)
		b.expand_icon = false
		b.add_theme_constant_override("icon_max_width", 34)
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size = Vector2(0, 76)
	b.pressed.connect(func() -> void:
		AudioManager.ui_tap()
		HapticsManager.pulse("ui"))
	b.button_down.connect(func() -> void: _press_feedback(b))
	return b


static func icon_button(icon_name: String, size: float = 72.0, tooltip: String = "") -> Button:
	var b := Button.new()
	b.theme_type_variation = "IconButton"
	b.icon = Icons.get_icon(icon_name, 64)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(size, size)
	b.tooltip_text = tooltip
	b.pressed.connect(func() -> void:
		AudioManager.ui_tap()
		HapticsManager.pulse("ui"))
	b.button_down.connect(func() -> void: _press_feedback(b))
	return b


static func _press_feedback(c: Control) -> void:
	if bool(SettingsManager.get_value(&"reduced_motion")):
		return
	# Compress to 96%, brighten internally, then spring back.
	c.pivot_offset = c.size * 0.5
	var tw := c.create_tween()
	tw.set_parallel(true)
	tw.tween_property(c, "scale", Vector2(0.96, 0.96), 0.05)
	tw.tween_property(c, "self_modulate", Color(1.12, 1.14, 1.18), 0.05)
	tw.chain().set_parallel(true)
	tw.tween_property(c, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "self_modulate", Color.WHITE, 0.2)


static func spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func vspacer() -> Control:
	var c := Control.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func hspacer(w: float = 0.0, expand: bool = true) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, 0)
	if expand:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func icon_rect(icon_name: String, size: float, color: Color = ThemeManager.HIGHLIGHT) -> TextureRect:
	var r := TextureRect.new()
	r.texture = Icons.get_icon(icon_name, int(size * 2))
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(size, size)
	r.modulate = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Two-tone "GRAVITY//SHIFT" logo as a RichTextLabel.
static func logo(size: int) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_OFF
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_override("normal_font", display_font(800, 2))
	r.add_theme_font_size_override("normal_font_size", size)
	var a := ThemeManager.MAGENTA.to_html(false)
	var b := ThemeManager.PRIMARY.to_html(false)
	r.text = "[center]GRAVITY[color=#%s]/[/color][color=#%s]/[/color]SHIFT[/center]" % [a, b]
	return r


## Safe-area margins in viewport units for the current window.
## Horizontal margin that keeps content in a centred, readable column on
## wide (landscape) screens; returns `base` on narrow ones.
static func column_margin(width: float, base: float, max_content: float = 820.0) -> int:
	return int(maxf(base, (width - max_content) * 0.5))


static func safe_margins(vp: Viewport) -> Dictionary:
	var out := {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}
	var screen := DisplayServer.screen_get_size()
	var safe := DisplayServer.get_display_safe_area()
	if screen.x <= 0 or screen.y <= 0 or safe.size.x <= 0:
		return out
	var vis := vp.get_visible_rect().size
	var sx := vis.x / float(screen.x)
	var sy := vis.y / float(screen.y)
	out["left"] = maxf(0.0, safe.position.x * sx)
	out["top"] = maxf(0.0, safe.position.y * sy)
	out["right"] = maxf(0.0, (screen.x - safe.end.x) * sx)
	out["bottom"] = maxf(0.0, (screen.y - safe.end.y) * sy)
	# Only trust these values on mobile; desktop windows report screen size.
	if not (OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")):
		return {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}
	return out
