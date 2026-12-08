extends Control
## Title screen and menu hub: Home, Game Modes, Themes, Statistics, Settings.
## Screens are built in code and cross-fade inside this one scene.

const MODE_IDS: PackedStringArray = ["shift", "zen", "time_attack", "daily", "chaos"]

var _backdrop: Backdrop
var _screen_host: Control
var _current: Control
var _margin := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UIKit.get_theme()
	_backdrop = Backdrop.new()
	add_child(_backdrop)
	_screen_host = Control.new()
	_screen_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_screen_host)
	_margin = UIKit.safe_margins(get_viewport())
	SceneManager.orientation_changed.connect(func(_l: bool) -> void:
		if _current != null:
			show_screen(str(_current.name)))
	AudioManager.start_music()
	AudioManager.set_muffled(false)
	AudioManager.set_intensity_cap(1.0)
	AudioManager.set_intensity(0.12)
	var start: String = SceneManager.params.get("screen", "home")
	SceneManager.params = {}
	show_screen(start)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _current != null and _current.name != "home":
		AudioManager.ui_back()
		show_screen("home")
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	# Android back: sub-screen -> home, home -> exit.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _current != null and _current.name != "home":
			AudioManager.ui_back()
			show_screen("home")
		else:
			get_tree().quit()


func show_screen(id: String) -> void:
	var next: Control
	match id:
		"modes": next = _build_modes()
		"themes": next = _build_themes()
		"stats": next = _build_stats()
		"settings":
			var sp := SettingsPanel.new()
			sp.closed.connect(func() -> void: show_screen("home"))
			next = sp
		_: next = _build_home()
	var old := _current
	if old != null:
		old.name = "_leaving"  # free the name so the new screen keeps its id
	next.name = id
	_current = next
	_screen_host.add_child(next)
	if old != null:
		if bool(SettingsManager.get_value(&"reduced_motion")):
			old.queue_free()
		else:
			next.modulate.a = 0.0
			var tw := create_tween().set_parallel(true)
			tw.tween_property(next, "modulate:a", 1.0, 0.2)
			tw.tween_property(old, "modulate:a", 0.0, 0.15)
			tw.chain().tween_callback(old.queue_free)


# --- Shared layout helpers ----------------------------------------------------------

func _page(title: String) -> Array:
	var page := Control.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 32 + int(_margin["left"]))
	margin.add_theme_constant_override("margin_right", 32 + int(_margin["right"]))
	margin.add_theme_constant_override("margin_top", 28 + int(_margin["top"]))
	margin.add_theme_constant_override("margin_bottom", 24 + int(_margin["bottom"]))
	page.add_child(margin)
	page.resized.connect(func() -> void:
		margin.add_theme_constant_override("margin_left", UIKit.column_margin(page.size.x, 32 + float(_margin["left"])))
		margin.add_theme_constant_override("margin_right", UIKit.column_margin(page.size.x, 32 + float(_margin["right"]))))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	margin.add_child(v)
	var header := HBoxContainer.new()
	var back := UIKit.icon_button("back", 68)
	back.pressed.connect(func() -> void:
		AudioManager.ui_back()
		show_screen("home"))
	header.add_child(back)
	var t := UIKit.title_label(title, 34, 8)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(t)
	header.add_child(UIKit.hspacer(68, false))
	v.add_child(header)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 14)
	scroll.add_child(content)
	return [page, content, v]


static func _fmt(v: int) -> String:
	var s := str(v)
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out


# --- Home ---------------------------------------------------------------------------

func _build_home() -> Control:
	var page := Control.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 48 + int(_margin["left"]))
	margin.add_theme_constant_override("margin_right", 48 + int(_margin["right"]))
	margin.add_theme_constant_override("margin_top", 28 + int(_margin["top"]))
	margin.add_theme_constant_override("margin_bottom", 32 + int(_margin["bottom"]))
	page.add_child(margin)
	var land := SceneManager.landscape
	# Portrait: one column. Landscape: logo + sculpture left, menu right.
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	var art := v
	if land:
		var cols := HBoxContainer.new()
		cols.add_theme_constant_override("separation", 48)
		margin.add_child(cols)
		art = VBoxContainer.new()
		art.add_theme_constant_override("separation", 10)
		art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_child(art)
		v.custom_minimum_size = Vector2(500, 0)
		cols.add_child(v)
	else:
		margin.add_child(v)
	# Top row: profile badge + statistics.
	var top := HBoxContainer.new()
	var profile := UIKit.icon_button("user", 72)
	profile.pressed.connect(func() -> void: show_screen("stats"))
	top.add_child(profile)
	var lvl := SaveManager.player_level()
	var xp := int(SaveManager.profile["xp"])
	var badge := VBoxContainer.new()
	badge.add_theme_constant_override("separation", 0)
	badge.add_child(UIKit.label("LEVEL %d" % lvl, 24, ThemeManager.HIGHLIGHT, UIKit.body_font("bold", 2)))
	var need_lo := SaveManager.xp_for_level(lvl)
	var need_hi := SaveManager.xp_for_level(lvl + 1)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(150, 8)
	bar.max_value = 1.0
	bar.value = float(xp - need_lo) / float(maxi(1, need_hi - need_lo))
	bar.add_theme_stylebox_override("background", UIKit.stylebox(Color(1, 1, 1, 0.1), Color.TRANSPARENT, 99))
	bar.add_theme_stylebox_override("fill", UIKit.stylebox(ThemeManager.PRIMARY, Color.TRANSPARENT, 99))
	badge.add_child(bar)
	var badge_m := MarginContainer.new()
	badge_m.add_theme_constant_override("margin_left", 14)
	badge_m.add_child(badge)
	top.add_child(badge_m)
	top.add_child(UIKit.hspacer())
	var stats := UIKit.icon_button("chart", 72)
	stats.pressed.connect(func() -> void: show_screen("stats"))
	top.add_child(stats)
	v.add_child(top)
	if land:
		art.add_child(UIKit.spacer(18))
	else:
		v.add_child(UIKit.spacer(10))
	var logo := UIKit.logo(64)
	art.add_child(logo)
	var tag := UIKit.caption("A NEW DIMENSION OF FALLING BLOCKS", 20)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	art.add_child(tag)
	var sculpture := GlassStructure.new()
	sculpture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sculpture.custom_minimum_size = Vector2(0, 260 if land else 300)
	art.add_child(sculpture)
	if land:
		v.add_child(UIKit.vspacer())
	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 14)
	var play := UIKit.button("PLAY", "play", "PrimaryButton")
	play.custom_minimum_size = Vector2(0, 92)
	play.pressed.connect(func() -> void: SceneManager.start_game("shift"))
	buttons.add_child(play)
	var best := SaveManager.high_score("shift")
	if best > 0:
		var bl := UIKit.caption("SHIFT BEST  %s" % _fmt(best), 20)
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		buttons.add_child(bl)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var modes := UIKit.button("MODES", "grid")
	modes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modes.pressed.connect(func() -> void: show_screen("modes"))
	row.add_child(modes)
	var themes := UIKit.button("THEMES", "palette")
	themes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	themes.pressed.connect(func() -> void: show_screen("themes"))
	row.add_child(themes)
	buttons.add_child(row)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 14)
	var stats_b := UIKit.button("STATS", "trophy")
	stats_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_b.pressed.connect(func() -> void: show_screen("stats"))
	row2.add_child(stats_b)
	var settings := UIKit.button("SETTINGS", "gear")
	settings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings.pressed.connect(func() -> void: show_screen("settings"))
	row2.add_child(settings)
	buttons.add_child(row2)
	v.add_child(buttons)
	v.add_child(UIKit.spacer(6))
	var studio := UIKit.caption("DASHPANDA GAMES", 18)
	studio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	studio.add_theme_color_override("font_color", Color(ThemeManager.TEXT_SECONDARY, 0.6))
	v.add_child(studio)
	play.grab_focus.call_deferred()
	return page


# --- Game modes -----------------------------------------------------------------------

func _build_modes() -> Control:
	var parts := _page("GAME MODES")
	var content: VBoxContainer = parts[1]
	var level := SaveManager.player_level()
	for id in MODE_IDS:
		var cfg := load("res://resources/modes/%s.tres" % id) as GameModeConfig
		if cfg == null:
			continue
		var locked := cfg.unlock_level > level
		content.add_child(_mode_card(cfg, locked))
	var note := UIKit.caption("Scores are stored on this device.", 18)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(note)
	return parts[0]


func _mode_card(cfg: GameModeConfig, locked: bool) -> Control:
	var b := Button.new()
	b.theme_type_variation = "FlatButton"
	b.custom_minimum_size = Vector2(0, 132)
	b.focus_mode = Control.FOCUS_ALL
	var accent := cfg.accent
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := Color(accent, 0.07) if not locked else Color(0.06, 0.065, 0.085, 0.7)
	var sb := UIKit.stylebox(bg, Color(accent, 0.55 if not locked else 0.12), 22, 2)
	sb.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", sb)
	b.add_child(panel)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 20)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(h)
	var icon_names := {"shift": "gravity", "zen": "zen", "time": "time", "daily": "daily", "chaos": "chaos"}
	h.add_child(UIKit.icon_rect("lock" if locked else icon_names.get(String(cfg.icon), "grid"), 52, accent if not locked else ThemeManager.TEXT_SECONDARY))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(UIKit.label(cfg.display_name, 28, ThemeManager.HIGHLIGHT if not locked else ThemeManager.TEXT_SECONDARY, UIKit.display_font(700, 3)))
	var sub := UIKit.label(cfg.tagline if not locked else "Unlocks at player level %d" % cfg.unlock_level, 22, ThemeManager.TEXT_SECONDARY)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(sub)
	h.add_child(v)
	var best := SaveManager.high_score(String(cfg.id))
	if best > 0 and not locked:
		var bv := VBoxContainer.new()
		bv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bv.add_child(UIKit.label("BEST", 18, ThemeManager.TEXT_SECONDARY, UIKit.body_font("bold", 2), HORIZONTAL_ALIGNMENT_RIGHT))
		bv.add_child(UIKit.label(_fmt(best), 24, accent, UIKit.body_font("bold"), HORIZONTAL_ALIGNMENT_RIGHT))
		h.add_child(bv)
	b.disabled = locked
	b.pressed.connect(func() -> void:
		AudioManager.ui_tap()
		SceneManager.start_game(String(cfg.id)))
	b.tooltip_text = cfg.description
	return b


# --- Themes ------------------------------------------------------------------------------

func _build_themes() -> Control:
	var parts := _page("THEMES")
	var content: VBoxContainer = parts[1]
	var hint := UIKit.caption("Themes are purely cosmetic. Earn experience to unlock more.", 20)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(hint)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	content.add_child(grid)
	for t in ThemeManager.themes:
		grid.add_child(_theme_card(t))
	return parts[0]


func _theme_card(t: ThemeDefinition) -> Control:
	var unlocked := ThemeManager.is_unlocked(t)
	var selected := ThemeManager.current == t
	var b := Button.new()
	b.theme_type_variation = "FlatButton"
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 230)
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var border := t.accent if selected else Color(1, 1, 1, 0.1)
	var sb := UIKit.stylebox(t.background_bottom.lerp(Color.BLACK, 0.2), border, 22, 3 if selected else 2, Color(t.accent, 0.25) if selected else Color.TRANSPARENT, 12)
	sb.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", sb)
	b.add_child(panel)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)
	var swatch := ThemeSwatch.new()
	swatch.theme_def = t
	swatch.locked = not unlocked
	swatch.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(swatch)
	v.add_child(UIKit.label(t.display_name, 24, ThemeManager.HIGHLIGHT, UIKit.display_font(700, 3), HORIZONTAL_ALIGNMENT_CENTER))
	var status := "EQUIPPED" if selected else ("TAP TO EQUIP" if unlocked else "LEVEL %d" % t.unlock_level)
	v.add_child(UIKit.label(status, 18, t.accent if selected else ThemeManager.TEXT_SECONDARY, UIKit.body_font("bold", 2), HORIZONTAL_ALIGNMENT_CENTER))
	b.disabled = not unlocked
	b.tooltip_text = t.description
	b.pressed.connect(func() -> void:
		AudioManager.play("ui_toggle")
		ThemeManager.select(String(t.id))
		show_screen("themes"))
	return b


# --- Statistics -----------------------------------------------------------------------------

func _build_stats() -> Control:
	var parts := _page("STATISTICS")
	var content: VBoxContainer = parts[1]
	var p: Dictionary = SaveManager.profile
	var lt: Dictionary = p["lifetime"]
	var lvl := SaveManager.player_level()
	var head := UIKit.label("PLAYER LEVEL %d  ·  %s XP" % [lvl, _fmt(int(p["xp"]))], 24, ThemeManager.PRIMARY, UIKit.display_font(600, 3), HORIZONTAL_ALIGNMENT_CENTER)
	content.add_child(head)
	var card := PanelContainer.new()
	card.theme_type_variation = "CardPanel"
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("v_separation", 8)
	card.add_child(grid)
	var hours := int(lt["play_ms"]) / 1000
	var rows := [
		["Games played", _fmt(int(lt["games"]))],
		["Total score", _fmt(int(lt["score"]))],
		["Lines cleared", _fmt(int(lt["lines"]))],
		["Pieces placed", _fmt(int(lt["pieces"]))],
		["Gravity shifts", _fmt(int(lt["shifts"]))],
		["Cascade lines", _fmt(int(lt["cascade_lines"]))],
		["Perfect clears", _fmt(int(lt["perfect_clears"]))],
		["Best combo", "×%d" % int(lt["max_combo"])],
		["Best cascade", "×%d" % int(lt["max_cascade"])],
		["Time played", "%dh %02dm" % [hours / 3600, (hours / 60) % 60]],
	]
	for r in rows:
		var a := UIKit.label(r[0], 24, ThemeManager.TEXT_SECONDARY)
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(a)
		grid.add_child(UIKit.label(r[1], 24, ThemeManager.HIGHLIGHT, UIKit.body_font("bold"), HORIZONTAL_ALIGNMENT_RIGHT))
	content.add_child(card)
	content.add_child(UIKit.label("HIGH SCORES", 22, ThemeManager.HIGHLIGHT, UIKit.display_font(600, 5)))
	var hs := PanelContainer.new()
	hs.theme_type_variation = "CardPanel"
	var hg := GridContainer.new()
	hg.columns = 2
	hs.add_child(hg)
	for id in MODE_IDS:
		var cfg := load("res://resources/modes/%s.tres" % id) as GameModeConfig
		var a := UIKit.label(cfg.display_name, 24, ThemeManager.TEXT_SECONDARY)
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hg.add_child(a)
		var best := SaveManager.high_score(id)
		hg.add_child(UIKit.label(_fmt(best) if best > 0 else "—", 24, cfg.accent, UIKit.body_font("bold"), HORIZONTAL_ALIGNMENT_RIGHT))
	content.add_child(hs)
	var unlocked: Dictionary = p["achievements"]
	content.add_child(UIKit.label("ACHIEVEMENTS  %d/%d" % [unlocked.size(), Achievements.LIST.size()], 22, ThemeManager.HIGHLIGHT, UIKit.display_font(600, 5)))
	for a in Achievements.LIST:
		var got := unlocked.has(a["id"])
		var row := PanelContainer.new()
		row.theme_type_variation = "CardPanel"
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 16)
		row.add_child(h)
		h.add_child(UIKit.icon_rect(a["icon"] if got else "lock", 36, ThemeManager.WARNING if got else ThemeManager.TEXT_SECONDARY))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(UIKit.label(a["name"], 24, ThemeManager.HIGHLIGHT if got else ThemeManager.TEXT_SECONDARY, UIKit.body_font("bold")))
		var d := UIKit.label(a["desc"], 20, ThemeManager.TEXT_SECONDARY)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(d)
		h.add_child(v)
		content.add_child(row)
	return parts[0]
