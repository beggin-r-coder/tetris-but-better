class_name BoardView
extends Node2D
## Presentation of the arena, locked cells, the active piece, ghost, and all
## board-space effects. Reads the GameSession read-only and reacts to its
## signals. Every animation here is cosmetic and runs within the durations the
## simulation dictates; nothing here can alter gameplay.

signal popup_requested(text: String, local_pos: Vector2, color: Color, scale: float)

const MOVE_ANIM_S := 0.06
const ROTATE_ANIM_S := 0.1
const SPAWN_ANIM_S := 0.09
const LAND_SQUASH_S := 0.16
const LOCK_FLASH_S := 0.28
const HARD_STREAK_S := 0.07

var session: GameSession
var theme: ThemeDefinition
var quality: int = 2
var reduced_motion: bool = false
var shake_scale: float = 0.5
var show_ghost: bool = true
var glyphs: bool = false
var calm: bool = false

var n: int = 12
var cell: float = 48.0
var side: float = 576.0
var top_left: Vector2 = Vector2.ZERO

var _t := 0.0
var _paused := false
var _content: Node2D
var _arena_layer: CallbackLayer
var _locked_layer: CallbackLayer
var _dying_layer: CallbackLayer
var _ghost_layer: CallbackLayer
var _active_layer: CallbackLayer
var _overlay_layer: CallbackLayer
var effects: EffectsLayer

var _block_mat: ShaderMaterial    # locked cells
var _active_mat: ShaderMaterial   # falling piece (stronger highlights)
var _ghost_mat: ShaderMaterial    # holographic landing projection
var _dying_mat: ShaderMaterial    # cells breaking apart
var _arena_mat: ShaderMaterial
static var _white: Texture2D

# Per-cell animation state (indexed by logical flat index).
var _off: PackedVector2Array
var _off_t0: PackedFloat32Array
var _off_delay: PackedFloat32Array
var _off_dur: PackedFloat32Array
var _off_mode: PackedByteArray
var _land_t: PackedFloat32Array
var _flash_t: PackedFloat32Array
var _dying: Array[Dictionary] = []
var _landings: Array[Vector2] = []   # (logical index, land time) for settle dust
var _clear_glow := 0.0
var _clear_glow_t0 := -10.0
var _perfect_t0 := -10.0

# Board rotation.
var _vis_angle := 0.0
var _rot_from := 0.0
var _rot_to := 0.0
var _rot_t0 := -10.0
var _rot_dur := 0.0
var _charge := 0.0
var _charge_t0 := -10.0
var _shift_dir_screen := Vector2.DOWN
var _warning := false
var _danger := 0.0
var _game_over_t0 := -1.0

# Active piece visual state (relative cell units).
var _piece_type := -1
var _vis_pos := Vector2.ZERO
var _from_pos := Vector2.ZERO
var _to_pos := Vector2.ZERO
var _move_t0 := -10.0
var _rot_anim_from := 0.0
var _rot_anim_t0 := -10.0
var _spawn_t0 := -10.0
var _blocked_t0 := -10.0
var _blocked_dir := 0.0
var _hard_flag := false
var _hard_t0 := -10.0
var _hard_cells: PackedVector2Array = PackedVector2Array()  # relative cell centres at landing
var _hard_dist := 0
var _hard_slot := 0
var _hard_rot := 0
var _move_dir := 0.0
var _impact := 0.0
var _impact_t0 := -10.0

# Camera shake (spring).
var _shake_off := Vector2.ZERO
var _shake_vel := Vector2.ZERO
var _breath := 1.0


func _ready() -> void:
	if _white == null:
		var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_white = ImageTexture.create_from_image(img)
	_content = Node2D.new()
	add_child(_content)
	_arena_layer = _make_layer(_draw_arena)
	_locked_layer = _make_layer(_draw_locked)
	_dying_layer = _make_layer(_draw_dying)
	_ghost_layer = _make_layer(_draw_ghost)
	_active_layer = _make_layer(_draw_active)
	effects = EffectsLayer.new()
	_content.add_child(effects)
	_overlay_layer = _make_layer(_draw_overlay)
	_arena_mat = ShaderMaterial.new()
	_arena_mat.shader = preload("res://assets/shaders/arena.gdshader")
	_arena_layer.material = _arena_mat


func _make_layer(cb: Callable) -> CallbackLayer:
	var l := CallbackLayer.new()
	l.draw_callback = cb
	_content.add_child(l)
	return l


func setup(p_session: GameSession, p_theme: ThemeDefinition, p_quality: int) -> void:
	session = p_session
	n = session.board.size
	var total := n * n
	_off = PackedVector2Array()
	_off.resize(total)
	_off_t0 = PackedFloat32Array()
	_off_t0.resize(total)
	_off_delay = PackedFloat32Array()
	_off_delay.resize(total)
	_off_dur = PackedFloat32Array()
	_off_dur.resize(total)
	_off_mode = PackedByteArray()
	_off_mode.resize(total)
	_land_t = PackedFloat32Array()
	_land_t.resize(total)
	_land_t.fill(-10.0)
	_flash_t = PackedFloat32Array()
	_flash_t.resize(total)
	_flash_t.fill(-10.0)
	_dying.clear()
	_landings.clear()
	_vis_angle = Gravity.screen_angle(session.board.orientation)
	_rot_t0 = -10.0
	_game_over_t0 = -1.0
	_piece_type = -1
	effects.clear_all()
	apply_theme(p_theme, p_quality)
	session.piece_spawned.connect(_on_spawned)
	session.piece_moved.connect(_on_moved)
	session.piece_rotated.connect(_on_rotated)
	session.rotation_blocked.connect(_on_rotation_blocked)
	session.move_blocked.connect(_on_move_blocked)
	session.piece_hard_dropped.connect(_on_hard_dropped)
	session.piece_locked.connect(_on_locked)
	session.lines_cleared.connect(_on_lines_cleared)
	session.gravity_shift_started.connect(_on_gravity_shift)
	session.cells_settled.connect(_on_settled)
	session.game_over.connect(func(_s: Dictionary) -> void: play_game_over())


func apply_theme(p_theme: ThemeDefinition, p_quality: int) -> void:
	theme = p_theme
	quality = p_quality
	glyphs = ThemeManager.colorblind_active()
	_block_mat = BlockAtlas.make_material(theme, quality, BlockAtlas.Role.LOCKED)
	_active_mat = BlockAtlas.make_material(theme, quality, BlockAtlas.Role.ACTIVE)
	_ghost_mat = BlockAtlas.make_material(theme, quality, BlockAtlas.Role.GHOST)
	_dying_mat = BlockAtlas.make_material(theme, quality, BlockAtlas.Role.DYING)
	_locked_layer.material = _block_mat
	_active_layer.material = _active_mat
	_ghost_layer.material = _ghost_mat
	_dying_layer.material = _dying_mat
	_arena_mat.set_shader_parameter("accent", theme.accent)
	_arena_mat.set_shader_parameter("accent2", theme.accent2)
	_arena_mat.set_shader_parameter("cells", float(n))
	_arena_mat.set_shader_parameter("frame_glow", 0.55 if quality == 0 else 1.0)
	effects.set_quality(quality)
	effects.gravity_px = theme.particle_gravity
	_redraw_all()


func layout(p_side: float) -> void:
	side = p_side
	cell = side / float(n)
	top_left = Vector2(-side, -side) * 0.5
	_redraw_all()


func set_paused(p: bool) -> void:
	_paused = p
	effects.time_scale = 0.0 if p else 1.0


func set_shift_warning(on: bool) -> void:
	_warning = on


# --- Coordinate helpers -----------------------------------------------------

## Relative (screen-aligned) cell units -> local pixels.
func rel_to_local(rel: Vector2) -> Vector2:
	return top_left + rel * cell


func logical_center_local(index: int) -> Vector2:
	var p := Vector2(index % n, index / n) + Vector2(0.5, 0.5)
	return rel_to_local(Gravity.rotate_about_center(p, _vis_angle, n))


func _piece_color(slot: int) -> Color:
	return ThemeManager.piece_color(slot)


# --- Easing --------------------------------------------------------------------

static func _ease_out_cubic(k: float) -> float:
	return 1.0 - pow(1.0 - k, 3.0)


static func _ease_in_out_cubic(k: float) -> float:
	return 4.0 * k * k * k if k < 0.5 else 1.0 - pow(-2.0 * k + 2.0, 3.0) * 0.5


# --- Signal handlers ------------------------------------------------------------

func _on_spawned(piece: ActivePiece) -> void:
	_piece_type = piece.type_id
	_vis_pos = Vector2(piece.position)
	_from_pos = _vis_pos + Vector2(0, -0.5)
	_to_pos = _vis_pos
	_move_t0 = _t
	_spawn_t0 = _t
	_rot_anim_t0 = -10.0
	_active_layer.queue_redraw()
	_ghost_layer.queue_redraw()


func _on_moved(piece: ActivePiece, delta: Vector2i, cause: StringName) -> void:
	_from_pos = _current_piece_pos()
	_to_pos = Vector2(piece.position)
	_move_t0 = _t
	_move_dir = float(delta.x)
	if cause == &"soft" and quality > 0 and not reduced_motion:
		# Faint translucent trail behind a soft-dropping piece.
		var rects: Array[Rect2] = []
		var tops := {}
		for c in piece.cells():
			tops[c.x] = mini(int(tops.get(c.x, 1 << 20)), c.y)
		for u in tops:
			rects.append(Rect2(rel_to_local(Vector2(u, int(tops[u]) - 1)), Vector2(cell, cell)).grow_individual(-cell * 0.2, 0, -cell * 0.2, 0))
		effects.trail(rects, _piece_color(piece.definition.color_slot), 0.12, 0.14)


func _on_rotated(piece: ActivePiece, dir: int, _kick: Vector2i) -> void:
	_from_pos = _current_piece_pos()
	_to_pos = Vector2(piece.position)
	_move_t0 = _t
	_rot_anim_from = -dir * PI * 0.5 * (0.6 if reduced_motion else 1.0)
	_rot_anim_t0 = _t


func _on_rotation_blocked(_piece: ActivePiece, dir: int) -> void:
	_blocked_t0 = _t
	_blocked_dir = float(dir)


func _on_move_blocked(_piece: ActivePiece, delta: Vector2i) -> void:
	_blocked_t0 = _t
	_blocked_dir = 0.0
	if not reduced_motion:
		_shake_vel += Vector2(delta.x, 0) * 40.0 * shake_scale


func _on_hard_dropped(piece: ActivePiece, distance: int) -> void:
	_hard_flag = true
	if distance <= 0:
		return
	var col := _piece_color(piece.definition.color_slot)
	var rects: Array[Rect2] = []
	var by_col := {}
	for c in piece.cells():
		var top: int = by_col.get(c.x, 1 << 20)
		by_col[c.x] = mini(top, c.y)
	for u in by_col:
		var v_land: int = by_col[u]
		var v_from := v_land - distance
		var r := Rect2(rel_to_local(Vector2(u, v_from)), Vector2(cell, cell * distance))
		r = r.grow_individual(-cell * 0.12, 0, -cell * 0.12, 0)
		rects.append(r)
	effects.trail(rects, col, 0.18)
	_from_pos = Vector2(piece.position)
	_to_pos = _from_pos
	# Motion streak: the piece visibly accelerates into its landing slot.
	_hard_t0 = _t
	_hard_dist = distance
	_hard_slot = piece.definition.color_slot
	_hard_cells.clear()
	for c in piece.cells():
		_hard_cells.append(Vector2(c) + Vector2(0.5, 0.5))


func _on_locked(indices: PackedInt32Array, value: int, _piece: ActivePiece) -> void:
	var col := _piece_color(value - 1)
	var pts := PackedVector2Array()
	var center := Vector2.ZERO
	for i in indices:
		_land_t[i] = _t
		_flash_t[i] = _t
		_off[i] = Vector2.ZERO
		var p := logical_center_local(i)
		center += p
		pts.append(p + Vector2(0, cell * 0.45))
	center /= maxf(1.0, indices.size())
	var hard := _hard_flag
	_hard_flag = false
	effects.contact(pts, col, cell)
	if hard:
		# Impact: thin energy ripple from the contact line, crystal dust and a
		# brief internal brightening of the landed cells (see _draw_locked).
		var contact := Vector2(center.x, center.y + cell * 0.5)
		for i in indices:
			contact.y = maxf(contact.y, logical_center_local(i).y + cell * 0.5)
		effects.ring(contact, col.lerp(Color.WHITE, 0.45), cell * 2.6, 0.36, 1.6)
		effects.dust(contact, col, cell, 8)
		_impact_t0 = _t
		if not reduced_motion:
			_shake_vel += Vector2(0, 220.0) * shake_scale
	_piece_type = -1
	_redraw_all()
	# Adjacent illumination: light neighbours briefly.
	for i in indices:
		var p := Vector2i(i % n, i / n)
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = p + d
			if q.x >= 0 and q.y >= 0 and q.x < n and q.y < n:
				var qi := q.y * n + q.x
				if session.board.cells[qi] != 0 and not indices.has(qi):
					_flash_t[qi] = _t - 0.08


func _on_lines_cleared(e: Dictionary) -> void:
	var dur := float(e["duration_ms"]) / 1000.0
	var count: int = e["count"]
	var chain: int = e["cascade_chain"]
	var idx: PackedInt32Array = e["cleared_indices"]
	var vals: PackedInt32Array = e["cleared_values"]
	var power := float(count) + float(chain) * 1.5
	# Staged crystal destruction: a light sweep crosses each row, the glass
	# brightens and fractures, then breaks into shards at its own moment.
	# Everything fits inside the rule-defined clear duration.
	var sweep := 0.0 if reduced_motion else dur * 0.32
	var life := dur * 0.3
	for k in idx.size():
		var col := _piece_color(vals[k] - 1)
		var pos := logical_center_local(idx[k])
		var u := (pos.x - top_left.x) / maxf(side, 1.0)
		_dying.append({"pos": pos, "col": col, "t0": _t + sweep * clampf(u, 0.0, 1.0), "life": life, "power": minf(power, 5.0)})
	var accent := theme.accent if chain == 0 else theme.accent2
	for v in (e["rows"] as PackedInt32Array):
		var r := Rect2(rel_to_local(Vector2(0, v)), Vector2(side, cell))
		effects.beam(r, accent, 0.26 + 0.05 * count, 0.55 + 0.1 * count)
	var rows: PackedInt32Array = e["rows"]
	var mid := rel_to_local(Vector2(n * 0.5, (rows[0] + rows[rows.size() - 1]) * 0.5 + 0.5))
	# Intensity tiers.
	if count >= 2 or chain > 0:
		effects.ring(mid, accent.lerp(Color.WHITE, 0.3), side * (0.32 + 0.08 * count), 0.42, 1.8)
	if count >= 3 or chain > 0:
		_clear_glow_t0 = _t
		_clear_glow = minf(1.0, 0.45 + 0.15 * float(count + chain))
	if count >= 4 or chain > 1:
		effects.ring(mid, theme.accent2, side * 0.6, 0.55, 2.6)
		effects.sparks(mid, accent.lerp(Color.WHITE, 0.5), 10 + count * 3, 650.0, cell * 0.07)
		effects.sparks(mid, theme.accent2.lerp(Color.WHITE, 0.4), 8 + count * 2, 520.0, cell * 0.06)
	if bool(e["perfect"]):
		_perfect_t0 = _t
		effects.ring(Vector2.ZERO, Color.WHITE, side * 0.9, 0.9, 2.4)
		effects.ring(Vector2.ZERO, theme.accent2, side * 0.72, 1.1, 1.8)
		effects.sparks(Vector2.ZERO, theme.accent, 40, 820.0, cell * 0.08)
	if not reduced_motion:
		_shake_vel += Vector2(0, 70.0 + 35.0 * count) * shake_scale
	# Compression of remaining rows starts once the glass has broken.
	_apply_moves(e["move_from"], e["move_to"], dur * 0.62, dur * 0.38, 0)
	# Popup text.
	var rows2: PackedInt32Array = e["rows"]
	var ppos := rel_to_local(Vector2(n * 0.5, rows2[0]))
	var label: String = e["label"]
	var txt := "%s  +%d" % [label, int(e["gain"])]
	popup_requested.emit(txt, ppos, accent if chain == 0 else theme.accent2, 1.0 + 0.12 * minf(count + chain, 5))
	_redraw_all()


func _on_gravity_shift(from_k: int, to_k: int, duration_ms: int) -> void:
	var d := Gravity.quarter_delta(from_k, to_k)
	_rot_from = Gravity.screen_angle(from_k)
	_rot_to = _rot_from + d * PI * 0.5
	_rot_t0 = _t
	_rot_dur = duration_ms / 1000.0 * 0.92
	_charge_t0 = _t
	# New gravity direction expressed in the current screen frame.
	_shift_dir_screen = Vector2.DOWN.rotated(-d * PI * 0.5)
	effects.ring(Vector2.ZERO, theme.accent2, side * 0.8, _rot_dur, 5.0)


func _on_settled(e: Dictionary) -> void:
	var dur := float(e["duration_ms"]) / 1000.0
	if dur <= 0.0:
		return
	_apply_moves(e["move_from"], e["move_to"], 0.0, dur, 1, e.get("distances", PackedInt32Array()))
	_redraw_all()


func _apply_moves(from: PackedInt32Array, to: PackedInt32Array, delay: float, dur: float, mode: int, distances: PackedInt32Array = PackedInt32Array()) -> void:
	var max_d := 1
	for d in distances:
		max_d = maxi(max_d, d)
	for k in from.size():
		var a := from[k]
		var b := to[k]
		var pa := Vector2(a % n, a / n)
		var pb := Vector2(b % n, b / n)
		_off[b] = pa - pb
		_off_t0[b] = _t
		_off_delay[b] = delay
		var cd := dur
		if mode == 1 and distances.size() == from.size():
			cd = dur * (0.45 + 0.55 * sqrt(float(distances[k]) / float(max_d)))
		_off_dur[b] = maxf(cd, 0.001)
		_off_mode[b] = mode
		_land_t[b] = _t + delay + cd
		if mode == 1 and k < 24:
			_landings.append(Vector2(b, _t + delay + cd))
	# Cells that did not move but were the source of a move must not inherit
	# stale offsets: sources that are now empty don't matter.


func play_game_over() -> void:
	_game_over_t0 = _t
	_piece_type = -1


# --- Per-frame update ------------------------------------------------------------

func _process(delta: float) -> void:
	if session == null:
		return
	if not _paused:
		_t += delta
	# Board rotation.
	if _rot_t0 >= 0.0 and _t - _rot_t0 <= _rot_dur + 0.001:
		var p := clampf((_t - _rot_t0) / maxf(_rot_dur, 0.001), 0.0, 1.0)
		var e: float
		if reduced_motion:
			e = _ease_in_out_cubic(p)
		else:
			var anticip := 0.16
			if p < anticip:
				e = -0.035 * sin(p / anticip * PI)
			else:
				var q := (p - anticip) / (1.0 - anticip)
				e = _ease_in_out_cubic(q) + 0.045 * sin(PI * clampf((q - 0.62) / 0.38, 0.0, 1.0))
		_vis_angle = lerpf(_rot_from, _rot_to, e)
		_breath = 1.0 if reduced_motion else 1.0 - 0.22 * sin(PI * clampf(p, 0.0, 1.0))
	else:
		var target := Gravity.screen_angle(session.board.orientation)
		_vis_angle = target
		_breath = 1.0
	# Charge glow (anticipation and warning).
	var charge := 0.0
	if _t - _charge_t0 < 0.9:
		var c := (_t - _charge_t0) / 0.9
		charge = sin(PI * minf(1.0, c * 1.4)) * (1.0 - c * 0.3)
	if _warning:
		charge = maxf(charge, 0.22 + 0.12 * sin(_t * 6.0))
	_charge = charge
	# Danger from stack height.
	var h := float(session.board.stack_height_rel()) / float(n)
	_danger = move_toward(_danger, clampf((h - 0.62) / 0.3, 0.0, 1.0), delta * 2.0)
	# Camera spring.
	var k := 260.0
	var damp := 22.0
	_shake_vel += (-_shake_off * k - _shake_vel * damp) * delta
	_shake_off += _shake_vel * delta
	_shake_off = _shake_off.limit_length(cell * 0.35)
	_content.position = _shake_off
	_content.scale = Vector2.ONE * _breath
	# Piece interpolation.
	var mk := clampf((_t - _move_t0) / MOVE_ANIM_S, 0.0, 1.0)
	_vis_pos = _from_pos.lerp(_to_pos, _ease_out_cubic(mk))
	# Dying cells break into shards when their fracture completes.
	if not _dying.is_empty():
		var keep: Array[Dictionary] = []
		for dd in _dying:
			if _t - float(dd["t0"]) >= float(dd["life"]):
				effects.shatter_cell(dd["pos"], cell, dd["col"], theme.shatter, float(dd["power"]))
			else:
				keep.append(dd)
		_dying = keep
	# Cells settling after a gravity shift: small dust puffs on contact.
	if not _landings.is_empty():
		var pts := PackedVector2Array()
		var rest: Array[Vector2] = []
		for l in _landings:
			if l.y <= _t:
				var i := int(l.x)
				if session.board.cells[i] != 0:
					pts.append(logical_center_local(i) + Vector2(0, cell * 0.46))
			else:
				rest.append(l)
		_landings = rest
		if not pts.is_empty():
			effects.contact(pts, theme.accent, cell)
	_impact = maxf(0.0, 1.0 - (_t - _impact_t0) / 0.2) if not reduced_motion else 0.0
	var glow := _clear_glow * maxf(0.0, 1.0 - (_t - _clear_glow_t0) / 0.6)
	_update_block_uniforms()
	_arena_mat.set_shader_parameter("clear_glow", glow)
	_arena_mat.set_shader_parameter("wave", clampf((_t - _perfect_t0) / 1.1, 0.0, 1.0) if _t - _perfect_t0 < 1.1 else 0.0)
	_arena_mat.set_shader_parameter("warn", 1.0 if _warning else 0.0)
	_arena_mat.set_shader_parameter("next_dir", _next_dir_screen())
	_arena_mat.set_shader_parameter("charge", _charge)
	_arena_mat.set_shader_parameter("danger", _danger)
	_arena_mat.set_shader_parameter("time_s", _t)
	_arena_mat.set_shader_parameter("rot", _residual_angle())
	_arena_mat.set_shader_parameter("dim", clampf((_t - _game_over_t0) / 1.2, 0.0, 0.7) if _game_over_t0 >= 0.0 else 0.0)
	_redraw_all()


## Screen direction gravity will point after the next shift (for the
## anticipation light wave along that edge of the arena).
func _next_dir_screen() -> Vector2:
	if session == null:
		return Vector2.DOWN
	var d := Gravity.quarter_delta(session.board.orientation, session.next_orientation)
	return Vector2.DOWN.rotated(-d * PI * 0.5)


func _update_block_uniforms() -> void:
	var res := _residual_angle()
	# Reflections lag the arena slightly during a shift: visual inertia.
	var lag := res * (0.8 if not reduced_motion else 1.0)
	for m in [_block_mat, _dying_mat]:
		m.set_shader_parameter("light_angle", lag)
		m.set_shader_parameter("time_s", _t)
		m.set_shader_parameter("board_px", side)
	var mk := clampf((_t - _move_t0) / MOVE_ANIM_S, 0.0, 1.0)
	var motion := (1.0 - mk) * 0.7
	if session.soft_drop:
		motion = maxf(motion, 0.55)
	_active_mat.set_shader_parameter("motion", 0.0 if reduced_motion else motion)
	_active_mat.set_shader_parameter("time_s", _t)
	_active_mat.set_shader_parameter("board_px", side)
	_ghost_mat.set_shader_parameter("time_s", _t)
	_block_mat.set_shader_parameter("impact_intensity", 0.0)


func _current_piece_pos() -> Vector2:
	return _vis_pos


func _redraw_all() -> void:
	if _arena_layer == null:
		return
	_arena_layer.queue_redraw()
	_locked_layer.queue_redraw()
	_dying_layer.queue_redraw()
	_ghost_layer.queue_redraw()
	_active_layer.queue_redraw()
	_overlay_layer.queue_redraw()


# --- Drawing --------------------------------------------------------------------

func _residual_angle() -> float:
	var q := _vis_angle / (PI * 0.5)
	return (q - round(q)) * PI * 0.5


func _draw_arena(layer: CanvasItem) -> void:
	var pad := 0.03
	var quad := side / (1.0 - 2.0 * pad)
	var res := _residual_angle()
	layer.draw_set_transform(Vector2.ZERO, res, Vector2.ONE)
	layer.draw_texture_rect(_white, Rect2(Vector2(-quad, -quad) * 0.5, Vector2(quad, quad)), false)
	layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _cell_offset(i: int) -> Vector2:
	var o := _off[i]
	if o == Vector2.ZERO:
		return o
	var el := _t - _off_t0[i] - _off_delay[i]
	if el <= 0.0:
		return o
	var k := el / _off_dur[i]
	if k >= 1.0:
		_off[i] = Vector2.ZERO
		return Vector2.ZERO
	var f: float
	if _off_mode[i] == 1:
		if k < 0.82:
			var q := k / 0.82
			f = 1.0 - q * q
		else:
			f = 0.06 * sin(PI * (k - 0.82) / 0.18)
	else:
		f = 1.0 - k * k
	return o * f


func _draw_locked(layer: CanvasItem) -> void:
	if session == null:
		return
	var tex := BlockAtlas.texture()
	var qs := BlockAtlas.quad_size(cell)
	var res := _residual_angle()
	var rotating := absf(res) > 0.0005
	var cells := session.board.cells
	var go := _game_over_t0 >= 0.0
	for i in cells.size():
		var v := cells[i]
		if v == 0:
			continue
		var lp := Vector2(i % n, i / n) + Vector2(0.5, 0.5) + _cell_offset(i)
		var sp := rel_to_local(Gravity.rotate_about_center(lp, _vis_angle, n))
		var col := _piece_color(v - 1)
		var energy := 0.0
		var scale := Vector2.ONE
		var lt := _t - _land_t[i]
		if lt >= 0.0 and lt < LAND_SQUASH_S:
			var s := sin(lt / LAND_SQUASH_S * PI) * (1.0 - lt / LAND_SQUASH_S)
			if not reduced_motion:
				scale = Vector2(1.0 + 0.07 * s, 1.0 - 0.09 * s)  # compress along the impact axis
			energy = maxf(energy, 0.35 * s)
		var ft := _t - _flash_t[i]
		if ft >= 0.0 and ft < LOCK_FLASH_S:
			var k := 1.0 - ft / LOCK_FLASH_S
			energy = maxf(energy, k * k * (1.0 + 0.6 * _impact))
		if go:
			var g := _t - _game_over_t0
			var row_from_bottom := float(n) - lp.y
			var wave := exp(-pow((g * 9.0 - row_from_bottom), 2.0) * 0.3)
			energy = maxf(energy, wave * 0.8)
			var fade := clampf((g - 0.4) / 1.0, 0.0, 1.0)
			col = col.lerp(col.darkened(0.6), fade)
		col = BlockAtlas.energize(col, energy)
		var size := Vector2(qs, qs) * scale
		var src := BlockAtlas.src_rect(v - 1, glyphs)
		if rotating:
			layer.draw_set_transform(sp, res, Vector2.ONE)
			layer.draw_texture_rect_region(tex, Rect2(-size * 0.5, size), src, col)
		else:
			# Squash anchored to the floor side of the cell.
			var c := sp + Vector2(0, (qs - size.y) * 0.5 * 0.6)
			layer.draw_texture_rect_region(tex, Rect2(c - size * 0.5, size), src, col)
	if rotating:
		layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Cleared cells: brighten under the sweep, fracture, then break (shards are
## spawned from _process at the end of each cell's life).
func _draw_dying(layer: CanvasItem) -> void:
	if _dying.is_empty():
		return
	var tex := BlockAtlas.texture()
	var qs := BlockAtlas.quad_size(cell)
	for d in _dying:
		var el := _t - float(d["t0"])
		var prog := clampf(el / float(d["life"]), 0.0, 1.0)
		if el < 0.0:
			prog = 0.0
		var col: Color = d["col"]
		col.a = 1.0 + prog  # destruction-mode progress (see block.gdshader)
		var s := qs * (1.0 + 0.07 * prog * prog)
		var p: Vector2 = d["pos"]
		layer.draw_texture_rect_region(tex, Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)), BlockAtlas.src_rect(0, false), col)


func _draw_ghost(layer: CanvasItem) -> void:
	if session == null or session.active == null or not show_ghost or _piece_type < 0:
		return
	var piece := session.active
	var gpos := session.ghost_position()
	if gpos == piece.position:
		return
	var tex := BlockAtlas.texture()
	var qs := BlockAtlas.quad_size(cell)
	var col := _piece_color(piece.definition.color_slot)
	for c in piece.definition.get_cells(piece.rotation):
		var center := rel_to_local(Vector2(gpos + c) + Vector2(0.5, 0.5))
		layer.draw_texture_rect_region(tex, Rect2(center - Vector2(qs, qs) * 0.5, Vector2(qs, qs)), BlockAtlas.src_rect(0, false), col)


func _draw_active(layer: CanvasItem) -> void:
	if session == null:
		return
	var tex := BlockAtlas.texture()
	var qs := BlockAtlas.quad_size(cell)
	# Hard-drop streak: translucent copies racing into the landing slot.
	var hk := (_t - _hard_t0) / HARD_STREAK_S
	if hk >= 0.0 and hk < 1.0 and not reduced_motion and _hard_dist > 0:
		var hcol := _piece_color(_hard_slot)
		var src0 := BlockAtlas.src_rect(_hard_slot, glyphs)
		for copy in 4:
			var f := float(copy + 1) / 4.0
			var lag := float(_hard_dist) * (1.0 - hk) * (1.0 - f * f)
			var c2 := hcol
			c2.a = 0.22 * f * (1.0 - hk)
			for cc in _hard_cells:
				var p := rel_to_local(cc - Vector2(0, lag))
				var sz := Vector2(qs * 0.94, qs * (1.0 + 0.12 * (1.0 - hk)))
				layer.draw_texture_rect_region(tex, Rect2(p - sz * 0.5, sz), src0, c2)
	if session.active == null or _piece_type < 0:
		return
	var piece := session.active
	var col := _piece_color(piece.definition.color_slot)
	var energy := 0.0
	# Lock-delay feedback: a soft internal brightening while grounded.
	var lp := session.lock_progress()
	if lp > 0.0:
		energy = lp * 0.35 * (0.6 + 0.4 * sin(_t * 26.0))
	var sk := clampf((_t - _spawn_t0) / SPAWN_ANIM_S, 0.0, 1.0)
	if sk < 1.0:
		col.a = sk
	else:
		col = BlockAtlas.energize(col, energy)
	var spawn_scale := 0.86 + 0.14 * _ease_out_cubic(sk)
	var rk := clampf((_t - _rot_anim_t0) / ROTATE_ANIM_S, 0.0, 1.0)
	var rot := _rot_anim_from * (1.0 - _ease_out_cubic(rk))
	var rot_scale := 1.0 - 0.06 * sin(rk * PI) if rk < 1.0 else 1.0  # subtle compression while turning
	var bk := clampf((_t - _blocked_t0) / 0.12, 0.0, 1.0)
	if bk < 1.0 and _blocked_dir != 0.0:
		rot += 0.08 * sin(bk * PI * 2.0) * _blocked_dir * (1.0 - bk)
	# Directional stretch during a fast sideways move (never more than 5%).
	var mk := clampf((_t - _move_t0) / MOVE_ANIM_S, 0.0, 1.0)
	var stretch := 0.0 if reduced_motion or _move_dir == 0.0 else 0.05 * sin(mk * PI)
	_active_mat.set_shader_parameter("light_angle", rot)
	var pivot := _vis_pos + Vector2(piece.definition.pivot2) * 0.5
	var s := qs * spawn_scale * rot_scale
	var sz := Vector2(s * (1.0 + stretch), s * (1.0 - stretch * 0.4))
	var src := BlockAtlas.src_rect(piece.definition.color_slot, glyphs)
	layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for c in piece.definition.get_cells(piece.rotation):
		var center_rel := _vis_pos + Vector2(c) + Vector2(0.5, 0.5)
		if rot != 0.0:
			center_rel = (center_rel - pivot).rotated(rot) + pivot
		var p := rel_to_local(center_rel)
		if rot != 0.0:
			layer.draw_set_transform(p, rot, Vector2.ONE)
			layer.draw_texture_rect_region(tex, Rect2(-sz * 0.5, sz), src, col)
		else:
			layer.draw_texture_rect_region(tex, Rect2(p - sz * 0.5, sz), src, col)
	layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Soft contact indicator under the ghost: where the piece will touch down.
func _draw_ghost_contact(layer: CanvasItem) -> void:
	if session == null or session.active == null or not show_ghost or _piece_type < 0:
		return
	var piece := session.active
	var gpos := session.ghost_position()
	if gpos == piece.position:
		return
	var col := _piece_color(piece.definition.color_slot).lerp(Color.WHITE, 0.3)
	var bottoms := {}
	for c in piece.definition.get_cells(piece.rotation):
		var q := gpos + c
		bottoms[q.x] = maxi(int(bottoms.get(q.x, -1)), q.y)
	for u in bottoms:
		var y := rel_to_local(Vector2(0, int(bottoms[u]) + 1)).y - cell * 0.03
		var x0 := rel_to_local(Vector2(u, 0)).x + cell * 0.14
		var x1 := x0 + cell * 0.72
		var glow := col
		glow.a = 0.10
		layer.draw_line(Vector2(x0, y), Vector2(x1, y), glow, maxf(4.0, cell * 0.14), true)
		var core := col
		core.a = 0.42
		layer.draw_line(Vector2(x0 + cell * 0.08, y), Vector2(x1 - cell * 0.08, y), core, maxf(1.0, cell * 0.03), true)


func _draw_overlay(layer: CanvasItem) -> void:
	_draw_ghost_contact(layer)
	# Directional chevrons during a gravity shift (and as a warning).
	var show := 0.0
	var dir := _shift_dir_screen
	if _rot_t0 >= 0.0 and _t - _rot_t0 < _rot_dur:
		var p := (_t - _rot_t0) / _rot_dur
		show = sin(PI * minf(1.0, p * 1.3)) * (1.0 - p)
		# Chevrons are drawn in the rotating frame so they swing with the arena.
	if show <= 0.01:
		return
	var col := theme.accent
	col.a = show * 0.85
	layer.draw_set_transform(Vector2.ZERO, _vis_angle - _rot_from, Vector2.ONE)
	var perp := Vector2(-dir.y, dir.x)
	var size := cell * 0.9
	var travel := fmod(_t * 3.0, 1.0)
	for i in 3:
		var off := (float(i) - 1.0 + travel * 0.5) * size * 1.1
		var tip := dir * (off + size * 0.5)
		var a := tip - dir * size * 0.6 + perp * size * 0.6
		var b := tip - dir * size * 0.6 - perp * size * 0.6
		var c2 := col
		c2.a *= 0.4 + 0.6 * float(i) / 2.0
		layer.draw_polyline(PackedVector2Array([a, tip, b]), c2, maxf(3.0, cell * 0.12), true)
	layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
