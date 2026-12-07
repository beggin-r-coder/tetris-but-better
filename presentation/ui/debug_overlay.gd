class_name DebugOverlay
extends Control
## Development-only overlay (created only when OS.is_debug_build()).
## F3 toggles it. Debug actions while visible:
##   F5 force gravity shift   F6 force next piece (cycles)   F7 fill board
##   F8 clear board           F9 cascade scenario            F10 game speed
##   F11 toggle low quality    F12 simulate game over        F4 perfect-clear setup

var gameplay: Node
var _label: Label
var _next_piece := 0
var _forced_low := false
var _prev_quality := "auto"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = Label.new()
	_label.position = Vector2(12, 110)
	_label.add_theme_font_size_override("font_size", 18)
	_label.add_theme_color_override("font_color", Color(0.6, 1.0, 0.75))
	_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	_label.add_theme_constant_override("shadow_offset_x", 1)
	_label.add_theme_constant_override("shadow_offset_y", 1)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	visible = bool(SettingsManager.get_value(&"debug_overlay"))


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if k.keycode == KEY_F3:
		visible = not visible
		SettingsManager.set_value(&"debug_overlay", visible)
		return
	if not visible or gameplay == null:
		return
	var s: GameSession = gameplay.session
	match k.keycode:
		KEY_F4:
			s.debug_clear_board()
			s.debug_fill_rows(0)
			var n := s.board.size
			for u in n:
				if u < (n - 4) / 2 or u >= (n - 4) / 2 + 4:
					s.board.set_rel(u, n - 1, 1)
			s.debug_force_next(s.library.index_of_id(&"beam"))
		KEY_F5:
			s.debug_force_shift()
		KEY_F6:
			_next_piece = (_next_piece + 1) % s.library.count()
			s.debug_force_next(_next_piece)
		KEY_F7:
			s.debug_fill_rows(6)
		KEY_F8:
			s.debug_clear_board()
		KEY_F9:
			# Cells floating in each column of the next orientation's frame.
			var saved := s.board.orientation
			s.board.orientation = s.next_orientation
			for u in s.board.size:
				var v := (u * 5) % (s.board.size - 2)
				if s.board.get_rel(u, v) == 0:
					s.board.set_rel(u, v, 1 + u % 8)
			s.board.orientation = saved
			s.debug_force_shift()
		KEY_F10:
			gameplay._speed_debug = 0.25 if gameplay._speed_debug >= 2.0 else gameplay._speed_debug * 2.0
		KEY_F11:
			if not _forced_low:
				_prev_quality = str(SettingsManager.get_value(&"graphics_quality"))
				SettingsManager.set_value(&"graphics_quality", "low")
			else:
				SettingsManager.set_value(&"graphics_quality", _prev_quality)
			_forced_low = not _forced_low
		KEY_F12:
			var n2 := s.board.size
			for v in 3:
				for u in n2:
					if u % 2 == 0:
						s.board.set_rel(u, v, 3)
		_:
			return
	get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if not visible or gameplay == null or gameplay.session == null:
		return
	var s: GameSession = gameplay.session
	var lines := PackedStringArray()
	lines.append("FPS %d  frame %.2f ms" % [Engine.get_frames_per_second(), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
	lines.append("mem %.1f MB  draw calls %d" % [OS.get_static_memory_usage() / 1048576.0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	lines.append("state %s  tick %d" % [s.state_name(), s.tick])
	lines.append("gravity %s (k=%d) next %s in %d" % [Gravity.dir_name(s.board.orientation), s.board.orientation, Gravity.dir_name(s.next_orientation), s.pieces_until_shift])
	if s.active != null:
		lines.append("piece %s rot %d at %s" % [s.active.definition.id, s.active.rotation, s.active.position])
	lines.append("seed %d  occupancy %d/%d" % [s.seed_value, s.board.occupied_count(), s.board.size * s.board.size])
	lines.append("input dir %d soft %s gesture %s" % [gameplay.input_manager.held_direction(), s.soft_drop, gameplay.gestures.state_text])
	lines.append("recent %s" % " ".join(gameplay.input_manager.recent))
	lines.append("particles %d  quality %s  speed %.2fx" % [gameplay.board_view.effects.particle_count(), ["LOW", "MEDIUM", "HIGH", "ULTRA"][SettingsManager.quality()], gameplay._speed_debug])
	lines.append("F4 perfect  F5 shift  F6 piece  F7 fill  F8 clear  F9 cascade  F10 speed  F11 low  F12 top-out")
	_label.text = "\n".join(lines)
