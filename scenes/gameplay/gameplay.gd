extends Control
## Gameplay screen controller. Owns the GameSession and wires it to the board
## view, HUD, input, audio and haptics. The session is advanced from
## _process with real elapsed time; it clamps large deltas internally.

const MODES_DIR := "res://resources/modes/%s.tres"

var mode_id: String = "shift"
var config: GameModeConfig
var session: GameSession
var _governor := PerformanceGovernor.new()
var library: PieceLibrary

var backdrop: Backdrop
var board_view: BoardView
var input_manager: InputManager
var touch_pad: TouchPad
var gestures: GestureRecognizer
var hold_preview: PiecePreview
var next_preview: PiecePreview
var meter: GravityMeter

var _pause_btn: Button
var _hold_btn: Button
var _score_label: Label
var _score_caption: Label
var _best_label: Label
var _level_label: Label
var _level_bar: ProgressBar
var _center_label: Label
var _center_caption: Label
var _combo_label: Label
var _popup_layer: Control
var _overlay_layer: Control
var _toast: Label
var _debug: Control

var _shown_score := 0.0
var _target_score := 0
var _high_score := 0
var _beat_best := false
var _pause_overlay: Control
var _results: Control
var _keys_label: Label
var _ended := false
var _last_tick_second := -1
var _intensity := 0.0
var _seed := 0
var _daily_key := ""
var _speed_debug := 1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UIKit.get_theme()
	mode_id = String(SceneManager.params.get("mode", "shift"))
	library = PieceLibrary.load_default()
	_build_ui()
	_start_session()
	get_viewport().size_changed.connect(_layout)
	_layout.call_deferred()
	SettingsManager.setting_changed.connect(_on_setting_changed)
	ThemeManager.theme_changed.connect(func(_t: ThemeDefinition) -> void: _apply_visual_settings())
	AudioManager.start_music()
	AudioManager.set_muffled(false)


# --- Session lifecycle ----------------------------------------------------------

func _load_config() -> GameModeConfig:
	var path := MODES_DIR % mode_id
	var base: GameModeConfig = load(path) if ResourceLoader.exists(path) else GameModeConfig.new()
	var cfg := base.duplicate(true) as GameModeConfig
	if mode_id == "zen" and not bool(SettingsManager.get_value(&"zen_gravity")):
		cfg.gravity_enabled = false
	return cfg


func _start_session() -> void:
	config = _load_config()
	if config.daily:
		var d := Time.get_date_dict_from_system(true)  # UTC: same puzzle worldwide
		_daily_key = "%04d-%02d-%02d" % [d["year"], d["month"], d["day"]]
		_seed = hash("gravity-shift-daily-" + _daily_key) & 0x7FFFFFFF
	elif config.fixed_seed != 0:
		_seed = config.fixed_seed
	else:
		_seed = randi() & 0x7FFFFFFF
	session = GameSession.new(config, _seed, library)
	var reduced := bool(SettingsManager.get_value(&"reduced_motion"))
	session.set_timing_scale(0.5 if reduced else 1.0)
	_connect_session()
	board_view.setup(session, ThemeManager.current, SettingsManager.quality())
	board_view.calm = config.calm_presentation
	_apply_visual_settings()
	input_manager.board_size = config.board_size
	input_manager.enabled = true
	input_manager.reset()
	hold_preview.set_types(PackedInt32Array([-1]))
	hold_preview.visible = config.hold_enabled
	_hold_btn.visible = config.hold_enabled and _gesture_mode()
	meter.enabled = config.gravity_enabled
	_high_score = SaveManager.high_score(mode_id)
	_beat_best = false
	_target_score = 0
	_shown_score = 0.0
	_ended = false
	_last_tick_second = -1
	_combo_label.modulate.a = 0.0
	_best_label.text = _fmt(_high_score)
	AudioManager.set_intensity_cap(0.55 if config.calm_presentation else 1.0)
	session.start()
	_update_center_info()
	_show_first_time_hints()


func _connect_session() -> void:
	session.score_changed.connect(_on_score_changed)
	session.level_changed.connect(_on_level_changed)
	session.queue_changed.connect(func(ids: PackedInt32Array) -> void: next_preview.set_types(ids))
	session.hold_changed.connect(_on_hold_changed)
	session.piece_spawned.connect(_on_spawned)
	session.shift_meter_changed.connect(_on_meter_changed)
	session.combo_changed.connect(_on_combo_changed)
	session.piece_moved.connect(_on_moved)
	session.piece_rotated.connect(func(_p: ActivePiece, _d: int, _k: Vector2i) -> void:
		AudioManager.play("rotate", -4.0)
		HapticsManager.pulse("rotate"))
	session.rotation_blocked.connect(func(_p: ActivePiece, _d: int) -> void: AudioManager.play("blocked", -8.0))
	session.piece_hard_dropped.connect(func(_p: ActivePiece, _d: int) -> void:
		AudioManager.play("hard_drop", -1.0)
		HapticsManager.pulse("hard_drop"))
	session.piece_locked.connect(_on_locked)
	session.lines_cleared.connect(_on_lines_cleared)
	session.gravity_shift_started.connect(_on_gravity_shift)
	session.game_over.connect(_on_session_end)
	session.session_completed.connect(_on_session_end)
	session.board_reset.connect(func() -> void:
		show_toast("Board cleared — keep flowing")
		AudioManager.play("ui_whoosh"))


func restart() -> void:
	if _results != null:
		_results.queue_free()
		_results = null
	if _pause_overlay != null:
		_pause_overlay.queue_free()
		_pause_overlay = null
	board_view.queue_free()
	board_view = BoardView.new()
	board_view.popup_requested.connect(_on_popup)
	add_child(board_view)
	move_child(board_view, backdrop.get_index() + 1)
	_start_session()
	_layout()
	AudioManager.set_muffled(false)
	board_view.set_paused(false)


func _process(delta: float) -> void:
	if session == null:
		return
	if not session.is_paused() and not session.is_finished():
		session.advance(delta * 1000.0 * _speed_debug)
		_govern(delta)
	# Score count-up.
	if _shown_score < _target_score:
		_shown_score = minf(_target_score, _shown_score + maxf(40.0, (_target_score - _shown_score) * 12.0) * delta)
		_score_label.text = _fmt(int(_shown_score))
	# Time attack countdown.
	if config.time_limit_ms > 0 and not session.is_finished():
		var rem := session.time_remaining_ms()
		var secs := int(ceil(rem / 1000.0))
		_center_label.text = "%d:%02d" % [secs / 60, secs % 60]
		_center_label.add_theme_color_override("font_color", ThemeManager.DANGER if secs <= 10 else ThemeManager.HIGHLIGHT)
		if secs <= 10 and secs != _last_tick_second and not session.is_paused():
			_last_tick_second = secs
			AudioManager.play("tick", -4.0, 1.0 + (10 - secs) * 0.02, 0.0)
	# Music intensity from combo, level and danger.
	var h := float(session.board.stack_height_rel()) / float(session.board.size)
	var target := 0.25 + 0.06 * session.level() + 0.12 * session.scorer.combo + 0.25 * clampf((h - 0.5) * 2.0, 0.0, 1.0)
	_intensity = move_toward(_intensity, clampf(target, 0.0, 1.0), delta * 0.5)
	if not _ended:
		AudioManager.set_intensity(_intensity)
	backdrop.intensity = _intensity


# --- Session signal handlers -----------------------------------------------------

func _on_score_changed(score: int, _gain: int) -> void:
	_target_score = score
	if not _beat_best and _high_score > 0 and score > _high_score and config.competitive:
		_beat_best = true
		show_toast("NEW PERSONAL BEST")
		AudioManager.play("combo", -2.0, 1.2)
	if score > _high_score:
		_best_label.text = _fmt(score)


func _on_level_changed(level: int) -> void:
	_level_label.text = "LV. %d" % level
	if session != null and level > config.start_level:
		show_toast("LEVEL %d" % level)


func _on_hold_changed(type_id: int) -> void:
	hold_preview.set_types(PackedInt32Array([type_id]))
	hold_preview.dimmed = true
	hold_preview.queue_redraw_all()
	AudioManager.play("hold", -3.0)


func _on_spawned(_p: ActivePiece) -> void:
	if hold_preview.dimmed != session.hold_used:
		hold_preview.dimmed = session.hold_used
		hold_preview.queue_redraw_all()
	_update_level_bar()


func _on_moved(_p: ActivePiece, _d: Vector2i, cause: StringName) -> void:
	if cause == &"input":
		AudioManager.play("move", -9.0)
		HapticsManager.pulse("move")
	elif cause == &"soft":
		AudioManager.play("move", -14.0, 0.8)


func _on_locked(_idx: PackedInt32Array, _v: int, _p: ActivePiece) -> void:
	AudioManager.play("land", -5.0)
	HapticsManager.pulse("land")


func _on_lines_cleared(e: Dictionary) -> void:
	var count: int = e["count"]
	var chain: int = e["cascade_chain"]
	AudioManager.play("line_%d" % clampi(count, 1, 4), 0.0, 1.0 + 0.04 * float(e["combo"]))
	if chain > 0:
		AudioManager.play("cascade", -1.0, 1.0 + 0.06 * chain)
		HapticsManager.pulse("combo")
	else:
		HapticsManager.pulse("combo" if count >= 3 else "line")
	if bool(e["perfect"]):
		AudioManager.play("perfect")
		HapticsManager.pulse("perfect")
		show_toast("PERFECT VOID")
	_update_level_bar()


func _on_gravity_shift(from_k: int, to_k: int, duration_ms: int) -> void:
	AudioManager.play("gravity_shift")
	AudioManager.gravity_sweep(duration_ms / 1000.0)
	HapticsManager.pulse("gravity_shift")
	backdrop.shift_pulse()
	board_view.set_shift_warning(false)
	if not bool(SaveManager.profile["tutorial"].get("seen_gravity", false)):
		SaveManager.profile["tutorial"]["seen_gravity"] = true
		SaveManager.mark_dirty()
		show_toast("Gravity shifted — blocks fall to the new floor", 3.0)
	if from_k == to_k:
		pass


func _on_meter_changed(remaining: int, interval: int, next_k: int) -> void:
	var d := Gravity.quarter_delta(session.board.orientation, next_k)
	var was_warning := meter.remaining <= 1
	meter.set_state(remaining, interval, d)
	var warn := remaining <= 1 and config.gravity_enabled
	board_view.set_shift_warning(warn)
	if warn and not was_warning and session.state != GameSession.State.GRAVITY_TRANSITION:
		AudioManager.play("shift_warn", -4.0)


func _on_combo_changed(combo: int) -> void:
	if combo >= 2:
		_combo_label.text = "COMBO ×%d" % combo
		_combo_label.pivot_offset = _combo_label.size * 0.5
		var tw := create_tween()
		_combo_label.modulate.a = 1.0
		_combo_label.scale = Vector2(1.35, 1.35)
		tw.tween_property(_combo_label, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		AudioManager.play("combo", -3.0, 1.0 + 0.05 * combo)
	else:
		var tw := create_tween()
		tw.tween_property(_combo_label, "modulate:a", 0.0, 0.4)


func _on_session_end(stats: Dictionary) -> void:
	if _ended:
		return
	_ended = true
	input_manager.enabled = false
	input_manager.reset()
	AudioManager.set_muffled(true)
	AudioManager.set_intensity(0.1)
	var completed := bool(stats.get("completed", false))
	if not completed:
		AudioManager.play("game_over")
		HapticsManager.pulse("game_over")
	else:
		AudioManager.play("high_score", -2.0)
	# Persist results.
	var xp := Achievements.xp_for(stats, session.rules)
	var summary := SaveManager.record_session(stats, xp)
	var daily_best := false
	if config.daily:
		daily_best = SaveManager.set_daily_result(_daily_key, int(stats["score"]))
	var earned := Achievements.evaluate(stats, SaveManager.profile["lifetime"], (SaveManager.profile["daily"] as Dictionary).size())
	var new_ach: Array[String] = []
	for id in earned:
		if SaveManager.unlock_achievement(id):
			new_ach.append(id)
	SaveManager.save_profile()
	summary["new_achievements"] = new_ach
	summary["daily_best"] = daily_best
	await get_tree().create_timer(0.6 if bool(SettingsManager.get_value(&"reduced_motion")) else 1.3).timeout
	if not is_inside_tree() or not _ended:
		return
	_show_results(stats, summary)


# --- Input & pause ---------------------------------------------------------------

func _on_command(cmd: int) -> void:
	if session != null and not session.is_paused() and not session.is_finished():
		session.queue_command(cmd)


func toggle_pause() -> void:
	if session == null or session.is_finished():
		return
	if session.is_paused():
		resume()
	else:
		pause()


func pause() -> void:
	if session == null or session.is_paused() or session.is_finished():
		return
	session.pause()
	input_manager.reset()
	board_view.set_paused(true)
	AudioManager.set_muffled(true)
	_show_pause()


func resume() -> void:
	if _pause_overlay != null:
		_pause_overlay.queue_free()
		_pause_overlay = null
	session.resume()
	board_view.set_paused(false)
	AudioManager.set_muffled(false)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			if session != null and not session.is_finished() and not session.is_paused():
				pause()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			# Android back: results -> menu, playing -> pause, paused -> resume.
			if _results != null:
				SceneManager.goto_menu()
			elif session != null and not session.is_finished():
				toggle_pause()


# --- UI construction --------------------------------------------------------------

func _gesture_mode() -> bool:
	return str(SettingsManager.get_value(&"control_scheme")) == "gestures"


func _build_ui() -> void:
	backdrop = Backdrop.new()
	add_child(backdrop)
	board_view = BoardView.new()
	board_view.popup_requested.connect(_on_popup)
	add_child(board_view)

	input_manager = InputManager.new()
	input_manager.command.connect(_on_command)
	input_manager.pause_requested.connect(toggle_pause)
	add_child(input_manager)

	gestures = GestureRecognizer.new()
	gestures.input_manager = input_manager
	add_child(gestures)

	# Top bar.
	_pause_btn = UIKit.icon_button("pause", 72)
	_pause_btn.pressed.connect(pause)
	add_child(_pause_btn)
	_hold_btn = UIKit.icon_button("hold", 72)
	_hold_btn.pressed.connect(func() -> void: input_manager.tap(GameCommand.HOLD))
	add_child(_hold_btn)
	_score_caption = UIKit.caption("SCORE", 20)
	_score_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_score_caption)
	_score_label = UIKit.label("0", 48, ThemeManager.HIGHLIGHT, UIKit.display_font(700, 1), HORIZONTAL_ALIGNMENT_CENTER)
	add_child(_score_label)
	_level_label = UIKit.label("LV. 1", 24, ThemeManager.TEXT_SECONDARY, UIKit.body_font("bold", 2), HORIZONTAL_ALIGNMENT_RIGHT)
	add_child(_level_label)
	_level_bar = ProgressBar.new()
	_level_bar.show_percentage = false
	_level_bar.max_value = 1.0
	_level_bar.add_theme_stylebox_override("background", UIKit.stylebox(Color(1, 1, 1, 0.1), Color.TRANSPARENT, 99))
	_level_bar.add_theme_stylebox_override("fill", UIKit.stylebox(ThemeManager.PRIMARY, Color.TRANSPARENT, 99))
	add_child(_level_bar)

	hold_preview = PiecePreview.new()
	hold_preview.library = library
	hold_preview.title = "HOLD"
	add_child(hold_preview)
	next_preview = PiecePreview.new()
	next_preview.library = library
	next_preview.title = "NEXT"
	next_preview.horizontal = true
	add_child(next_preview)
	_center_caption = UIKit.caption("BEST", 18)
	_center_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_center_caption)
	_center_label = UIKit.label("", 30, ThemeManager.HIGHLIGHT, UIKit.display_font(600), HORIZONTAL_ALIGNMENT_CENTER)
	add_child(_center_label)
	_best_label = UIKit.label("0", 20, ThemeManager.TEXT_SECONDARY, UIKit.body_font("bold", 1), HORIZONTAL_ALIGNMENT_CENTER)
	add_child(_best_label)

	meter = GravityMeter.new()
	add_child(meter)
	_combo_label = UIKit.label("", 30, ThemeManager.accent2(), UIKit.display_font(800, 3), HORIZONTAL_ALIGNMENT_CENTER)
	_combo_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_combo_label)

	touch_pad = TouchPad.new()
	add_child(touch_pad)
	# Keyboard legend, shown in the landscape layout on non-touch screens.
	_keys_label = UIKit.caption("ARROWS  move / drop\nUP, X  rotate   Z  ccw\nSPACE  hard drop\nC  hold   ESC  pause", 18)
	_keys_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_keys_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_keys_label.add_theme_constant_override("line_spacing", 6)
	_keys_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_keys_label.visible = false
	add_child(_keys_label)

	_popup_layer = Control.new()
	_popup_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popup_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_popup_layer)
	_toast = UIKit.label("", 24, ThemeManager.HIGHLIGHT, UIKit.display_font(600, 3), HORIZONTAL_ALIGNMENT_CENTER)
	_toast.modulate.a = 0.0
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.05, 0.9))
	_toast.add_theme_constant_override("outline_size", 10)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popup_layer.add_child(_toast)
	_overlay_layer = Control.new()
	_overlay_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_overlay_layer)
	if OS.is_debug_build():
		_debug = DebugOverlay.new()
		_debug.gameplay = self
		_overlay_layer.add_child(_debug)


func _govern(delta: float) -> void:
	if str(SettingsManager.get_value(&"graphics_quality")) != "auto":
		return
	_governor.target_fps = 60 if Engine.max_fps <= 0 else Engine.max_fps
	if _governor.feed(delta) and SettingsManager.lower_auto_quality():
		print_verbose("PerformanceGovernor: lowered quality (window avg %.1f ms)" % _governor.last_window_ms)


func _apply_visual_settings() -> void:
	var q := SettingsManager.quality()
	board_view.apply_theme(ThemeManager.current, q)
	board_view.reduced_motion = bool(SettingsManager.get_value(&"reduced_motion"))
	board_view.shake_scale = 0.0 if board_view.reduced_motion else float(SettingsManager.get_value(&"screen_shake"))
	board_view.show_ghost = bool(SettingsManager.get_value(&"ghost_piece"))
	backdrop.apply_theme(ThemeManager.current, q)
	hold_preview.refresh_material()
	next_preview.refresh_material()
	var gm := _gesture_mode()
	touch_pad.visible = not gm and (not SceneManager.landscape or DisplayServer.is_touchscreen_available())
	gestures.visible = gm
	gestures.sensitivity = float(SettingsManager.get_value(&"gesture_sensitivity"))
	if config != null:
		_hold_btn.visible = gm and config.hold_enabled
	touch_pad.configure(input_manager, bool(SettingsManager.get_value(&"left_handed")), float(SettingsManager.get_value(&"control_size")))


func _on_setting_changed(key: StringName, _v: Variant) -> void:
	if key in [&"control_scheme", &"left_handed", &"control_size"]:
		_apply_visual_settings()
		_layout()
	elif key in [&"graphics_quality", &"battery_saver", &"reduced_motion", &"screen_shake", &"ghost_piece", &"gesture_sensitivity", &"high_contrast", &"colorblind"]:
		_apply_visual_settings()


func _layout() -> void:
	var vp := get_viewport_rect().size
	var safe := UIKit.safe_margins(get_viewport())
	if SceneManager.landscape:
		_layout_landscape(vp, safe)
		return
	_keys_label.visible = false
	touch_pad.visible = not _gesture_mode()
	if not next_preview.horizontal:
		next_preview.horizontal = true
		next_preview.queue_redraw_all()
	var m := 22.0
	var left := m + float(safe["left"])
	var right := vp.x - m - float(safe["right"])
	var top := 14.0 + float(safe["top"])
	var bottom := vp.y - 16.0 - float(safe["bottom"])
	var w := right - left
	var gm := _gesture_mode()
	var top_h := 92.0
	var prev_h := 118.0
	var meter_h := 70.0
	var gap := 14.0
	var pad_h := 0.0 if gm else touch_pad.preferred_height(w)
	var avail := bottom - top - top_h - prev_h - meter_h - pad_h - gap * 4.0 - (24.0 if gm else 0.0)
	var side := clampf(minf(w, avail), 240.0, w)
	var used := top_h + prev_h + side + meter_h + pad_h + gap * 4.0
	var y := top + maxf(0.0, (bottom - top - used) * (0.5 if gm else 0.35))
	# Top bar.
	_pause_btn.position = Vector2(left, y + 6)
	_pause_btn.size = Vector2(72, 72)
	_hold_btn.position = Vector2(left + 84, y + 6)
	_hold_btn.size = Vector2(72, 72)
	_score_caption.position = Vector2(left, y + 2)
	_score_caption.size = Vector2(w, 24)
	_score_label.position = Vector2(left, y + 26)
	_score_label.size = Vector2(w, 56)
	_level_label.position = Vector2(right - 170, y + 18)
	_level_label.size = Vector2(170, 30)
	_level_bar.position = Vector2(right - 130, y + 56)
	_level_bar.size = Vector2(130, 10)
	y += top_h + gap
	# Hold / info / next row.
	var hold_w := 128.0
	var next_w := minf(300.0, w * 0.44)
	hold_preview.position = Vector2(left, y)
	hold_preview.size = Vector2(hold_w, prev_h)
	next_preview.position = Vector2(right - next_w, y)
	next_preview.size = Vector2(next_w, prev_h)
	var cx := left + hold_w
	var cw := w - hold_w - next_w
	_center_caption.position = Vector2(cx, y + 10)
	_center_caption.size = Vector2(cw, 22)
	_center_label.position = Vector2(cx, y + 34)
	_center_label.size = Vector2(cw, 40)
	_best_label.position = Vector2(cx, y + 78)
	_best_label.size = Vector2(cw, 26)
	y += prev_h + gap
	# Board.
	var board_rect := Rect2(left + (w - side) * 0.5, y, side, side)
	board_view.position = board_rect.get_center()
	board_view.layout(side)
	y += side + gap
	meter.position = Vector2(left, y)
	meter.size = Vector2(w, meter_h)
	_combo_label.position = Vector2(left, board_rect.position.y - 4)
	_combo_label.size = Vector2(w, 40)
	y += meter_h + gap
	touch_pad.position = Vector2(left, bottom - pad_h)
	touch_pad.size = Vector2(w, pad_h)
	# Gesture zone covers the board and everything below the HUD rows.
	gestures.position = Vector2(0, board_rect.position.y - gap)
	gestures.size = Vector2(vp.x, vp.y - gestures.position.y)
	gestures.cell_px = side / float(config.board_size if config else 12)
	_toast.position = Vector2(left, board_rect.position.y + side * 0.32)
	_toast.size = Vector2(w - 40, 110)
	_toast.position.x = left + 20
	_update_center_info()


## Landscape: the board fills the height in the middle, score/hold/mode on
## the left, next queue and gravity meter on the right. Touch screens get the
## control pad under the right column (the board shifts left to make room).
func _layout_landscape(vp: Vector2, safe: Dictionary) -> void:
	var gm := _gesture_mode()
	var touch := DisplayServer.is_touchscreen_available()
	var pad := not gm and touch
	var m := 28.0
	var left := m + float(safe["left"])
	var right := vp.x - m - float(safe["right"])
	var top := 20.0 + float(safe["top"])
	var bottom := vp.y - 20.0 - float(safe["bottom"])
	var gap := 28.0
	var side := bottom - top
	var lw := clampf((right - left - side) * 0.5 - gap, 210.0, 320.0)
	var rw := lw
	if pad:
		rw = clampf(right - left - side - lw - gap * 2.0, 300.0, 560.0)
	side = maxf(240.0, minf(side, right - left - lw - rw - gap * 2.0))
	var bx := (vp.x - side) * 0.5
	if pad:
		bx = left + lw + gap + maxf(0.0, (right - left - lw - rw - side - gap * 2.0) * 0.5)
	var by := top + (bottom - top - side) * 0.5
	var board_rect := Rect2(bx, by, side, side)
	board_view.position = board_rect.get_center()
	board_view.layout(side)
	var lx := bx - gap - lw
	var rx := bx + side + gap
	# Left column.
	var y := by
	_pause_btn.position = Vector2(lx, y)
	_pause_btn.size = Vector2(72, 72)
	_hold_btn.position = Vector2(lx + 84, y)
	_hold_btn.size = Vector2(72, 72)
	_level_label.position = Vector2(lx, y + 12)
	_level_label.size = Vector2(lw, 30)
	_level_bar.position = Vector2(lx + lw - 130, y + 50)
	_level_bar.size = Vector2(130, 10)
	y += 96
	_score_caption.position = Vector2(lx, y)
	_score_caption.size = Vector2(lw, 24)
	_score_label.position = Vector2(lx, y + 24)
	_score_label.size = Vector2(lw, 56)
	y += 96
	var hold_w := minf(lw, 200.0)
	hold_preview.position = Vector2(lx + (lw - hold_w) * 0.5, y)
	hold_preview.size = Vector2(hold_w, 140)
	y += 140 + 18
	_center_caption.position = Vector2(lx, y)
	_center_caption.size = Vector2(lw, 22)
	_center_label.position = Vector2(lx, y + 24)
	_center_label.size = Vector2(lw, 40)
	_best_label.position = Vector2(lx, y + 66)
	_best_label.size = Vector2(lw, 26)
	_keys_label.visible = not touch
	_keys_label.position = Vector2(lx, by + side - 120)
	_keys_label.size = Vector2(lw, 120)
	_keys_label.add_theme_font_size_override("font_size", 18 if lw >= 260.0 else 16)
	# Right column.
	touch_pad.visible = pad
	var pad_h := touch_pad.preferred_height(rw) if pad else 0.0
	var meter_h := 70.0
	var next_h := clampf(side - pad_h - meter_h - gap * (2.0 if pad else 1.0), 180.0, 380.0)
	var next_w := minf(rw, 220.0)
	if next_preview.horizontal:
		next_preview.horizontal = false
		next_preview.queue_redraw_all()
	next_preview.position = Vector2(rx + (rw - next_w) * 0.5 if pad else rx, by)
	next_preview.size = Vector2(next_w, next_h)
	meter.position = Vector2(rx, by + next_h + gap)
	meter.size = Vector2(rw, meter_h)
	touch_pad.position = Vector2(rx, by + side - pad_h)
	touch_pad.size = Vector2(rw, pad_h)
	# Board overlays.
	_combo_label.position = Vector2(bx, by - 4)
	_combo_label.size = Vector2(side, 40)
	gestures.position = Vector2(bx, 0)
	gestures.size = Vector2(side, vp.y)
	gestures.cell_px = side / float(config.board_size if config else 12)
	_toast.position = Vector2(bx + 20, by + side * 0.32)
	_toast.size = Vector2(side - 40, 110)
	_update_center_info()


func _update_center_info() -> void:
	if config == null:
		return
	if config.time_limit_ms > 0:
		_center_caption.text = "TIME"
	elif config.daily:
		_center_caption.text = "DAILY " + _daily_key.substr(5)
		_center_label.text = config.display_name.split(" ")[0]
	else:
		_center_caption.text = "MODE"
		_center_label.text = config.display_name
	_center_label.add_theme_font_size_override("font_size", 30 if config.time_limit_ms > 0 else 24)


func _update_level_bar() -> void:
	var per := session.rules.lines_per_level
	_level_bar.value = float(session.lines_total % per) / float(per)


static func _fmt(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out


# --- Popups and toasts -------------------------------------------------------------

func _on_popup(text: String, local_pos: Vector2, color: Color, scale_f: float) -> void:
	var l := UIKit.label(text, int(26 * scale_f), color, UIKit.display_font(700, 2), HORIZONTAL_ALIGNMENT_CENTER)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popup_layer.add_child(l)
	var gp := board_view.position + local_pos
	l.size = Vector2(600, 50)
	l.position = gp - Vector2(300, 25)
	l.pivot_offset = l.size * 0.5
	l.scale = Vector2(0.7, 0.7)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(l, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position:y", l.position.y - 70.0, 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(l, "modulate:a", 0.0, 0.35).set_delay(0.55)
	tw.chain().tween_callback(l.queue_free)


func show_toast(text: String, hold: float = 1.4) -> void:
	_toast.text = text
	var bs := board_view.side
	_toast.size = Vector2(maxf(200.0, bs - 40.0), 110)
	_toast.position = Vector2(board_view.position.x - _toast.size.x * 0.5, board_view.position.y - bs * 0.22 - 55)
	var tw := create_tween()
	_toast.modulate.a = 0.0
	tw.tween_property(_toast, "modulate:a", 1.0, 0.15)
	tw.tween_interval(hold)
	tw.tween_property(_toast, "modulate:a", 0.0, 0.4)


func _show_first_time_hints() -> void:
	var tut: Dictionary = SaveManager.profile["tutorial"]
	if bool(tut.get("seen_controls", false)):
		return
	tut["seen_controls"] = true
	SaveManager.mark_dirty()
	if _gesture_mode():
		show_toast("Drag to move · Tap to rotate · Flick down to drop", 3.2)
	elif config.gravity_enabled:
		show_toast("Gravity rotates every %d placements" % config.shift_interval, 3.0)


# --- Overlays ---------------------------------------------------------------------

func _overlay_panel(title: String) -> Array:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.025, 0.04, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(minf(560.0, get_viewport_rect().size.x - 48.0), 0)
	var sb := UIKit.stylebox(Color(0.06, 0.07, 0.1, 0.96), Color(ThemeManager.accent(), 0.35), 28, 2, Color(ThemeManager.accent(), 0.12), 24)
	sb.set_content_margin_all(34)
	panel.add_theme_stylebox_override("panel", sb)
	root.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	panel.add_child(v)
	v.add_child(UIKit.title_label(title, 36, 8))
	_overlay_layer.add_child(root)
	# Centre manually and shrink to fit short (landscape) viewports.
	var fit := func() -> void:
		if not is_instance_valid(panel):
			return
		var vp := get_viewport_rect().size
		var k := minf(1.0, (vp.y - 32.0) / maxf(1.0, panel.size.y))
		panel.scale = Vector2(k, k)
		panel.position = ((vp - panel.size * k) * 0.5).floor()
	panel.resized.connect(fit)
	root.resized.connect(fit)
	fit.call_deferred()
	if not bool(SettingsManager.get_value(&"reduced_motion")):
		panel.modulate.a = 0.0
		var tw := create_tween().set_parallel(true)
		tw.tween_property(panel, "modulate:a", 1.0, 0.18)
	return [root, v]


func _show_pause() -> void:
	var parts := _overlay_panel("PAUSED")
	_pause_overlay = parts[0]
	var v: VBoxContainer = parts[1]
	var stats := UIKit.caption("%s  ·  LV. %d  ·  %d LINES" % [config.display_name, session.level(), session.lines_total], 22)
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(stats)
	v.add_child(UIKit.spacer(6))
	var resume_btn := UIKit.button("RESUME", "play", "PrimaryButton")
	resume_btn.pressed.connect(resume)
	v.add_child(resume_btn)
	var restart_btn := UIKit.button("RESTART", "restart")
	restart_btn.pressed.connect(restart)
	v.add_child(restart_btn)
	var settings_btn := UIKit.button("SETTINGS", "gear")
	settings_btn.pressed.connect(func() -> void:
		var sp := SettingsPanel.new()
		_overlay_layer.add_child(sp))
	v.add_child(settings_btn)
	var home_btn := UIKit.button("HOME", "home")
	home_btn.pressed.connect(func() -> void: SceneManager.goto_menu())
	v.add_child(home_btn)
	resume_btn.grab_focus.call_deferred()


func _show_results(stats: Dictionary, summary: Dictionary) -> void:
	var completed := bool(stats.get("completed", false))
	var is_best := bool(summary.get("is_best", false)) and int(summary.get("previous_best", 0)) > 0
	var title := "NEW BEST" if is_best else ("TIME!" if completed else "GAME OVER")
	var parts := _overlay_panel(title)
	_results = parts[0]
	var v: VBoxContainer = parts[1]
	var mode_l := UIKit.caption(config.display_name + ("  ·  " + _daily_key if config.daily else ""), 22)
	mode_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(mode_l)
	var score_l := UIKit.label("0", 64, ThemeManager.accent(), UIKit.display_font(800, 2), HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(score_l)
	var final_score := int(stats["score"])
	var prev := int(summary.get("previous_best", 0))
	var best_l := UIKit.caption(("Previous best  " + _fmt(prev)) if is_best else ("Best  " + _fmt(maxi(prev, final_score))), 22)
	best_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(best_l)
	# Count up.
	var counter := {"v": 0.0}
	var tw := create_tween()
	tw.tween_method(func(x: float) -> void: score_l.text = _fmt(int(x)), 0.0, float(final_score), 0.6 if bool(SettingsManager.get_value(&"reduced_motion")) else 1.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	if is_best:
		tw.tween_callback(func() -> void:
			AudioManager.play("high_score")
			HapticsManager.pulse("perfect")
			board_view.effects.sparks(Vector2.ZERO, ThemeManager.accent(), 60, 900.0, 6.0))
	counter["v"] = 0
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 6)
	var secs := int(stats.get("duration_ms", 0)) / 1000
	var rows := [
		["Level reached", str(stats.get("level", 1))],
		["Lines cleared", str(stats.get("lines", 0))],
		["Gravity shifts survived", str(stats.get("shifts", 0))],
		["Highest combo", "×%d" % int(stats.get("max_combo", 0))],
		["Largest cascade", "×%d" % int(stats.get("max_cascade", 0))],
		["Perfect clears", str(stats.get("perfect_clears", 0))],
		["Session time", "%d:%02d" % [secs / 60, secs % 60]],
		["Experience", "+%d XP" % int(summary.get("xp_gain", 0))],
	]
	for r in rows:
		var a := UIKit.label(r[0], 23, ThemeManager.TEXT_SECONDARY)
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(a)
		grid.add_child(UIKit.label(r[1], 24, ThemeManager.HIGHLIGHT, UIKit.body_font("bold"), HORIZONTAL_ALIGNMENT_RIGHT))
	v.add_child(grid)
	if int(summary.get("new_level", 1)) > int(summary.get("old_level", 1)):
		var lv := UIKit.label("PLAYER LEVEL %d" % int(summary["new_level"]), 24, ThemeManager.accent2(), UIKit.display_font(700, 3), HORIZONTAL_ALIGNMENT_CENTER)
		v.add_child(lv)
	for id in summary.get("new_achievements", []):
		var a := Achievements.find(id)
		var al := UIKit.label("★ " + String(a.get("name", id)), 22, ThemeManager.WARNING, UIKit.body_font("bold", 2), HORIZONTAL_ALIGNMENT_CENTER)
		v.add_child(al)
	v.add_child(UIKit.spacer(4))
	var again := UIKit.button("PLAY AGAIN", "restart", "PrimaryButton")
	again.pressed.connect(restart)
	v.add_child(again)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	var home := UIKit.button("HOME", "home")
	home.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	home.pressed.connect(func() -> void: SceneManager.goto_menu())
	h.add_child(home)
	var share := UIKit.button("SHARE SCORE", "share")
	share.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	share.pressed.connect(func() -> void:
		var txt := "I scored %s in GRAVITY//SHIFT (%s) — level %d, %d lines, cascade ×%d." % [
			_fmt(final_score), config.display_name, int(stats.get("level", 1)), int(stats.get("lines", 0)), int(stats.get("max_cascade", 0))]
		DisplayServer.clipboard_set(txt)
		share.text = "COPIED"
		show_toast("Score copied to clipboard"))
	h.add_child(share)
	v.add_child(h)
	again.grab_focus.call_deferred()
