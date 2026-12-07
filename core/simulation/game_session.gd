class_name GameSession
extends RefCounted
## Authoritative, deterministic gameplay simulation.
##
## The session advances in fixed logical ticks (TICK_MS) independent of the
## render frame rate. It knows nothing about nodes, rendering, audio or input
## devices: it consumes abstract GameCommands and emits signals describing
## what happened. Presentation listens to these signals and animates within the
## fixed durations the simulation defines; animation never feeds back into
## gameplay outcomes.

enum State {
	INITIALIZING,
	SPAWNING,
	ACTIVE,
	LOCKING,
	RESOLVING_LINES,
	CHECK_GRAVITY_SHIFT,
	GRAVITY_TRANSITION,
	SETTLING,
	RESOLVING_CASCADES,
	PAUSED,
	GAME_OVER,
	SESSION_COMPLETE,
}

const STATE_NAMES: PackedStringArray = [
	"INITIALIZING", "SPAWNING", "ACTIVE", "LOCKING", "RESOLVING_LINES",
	"CHECK_GRAVITY_SHIFT", "GRAVITY_TRANSITION", "SETTLING",
	"RESOLVING_CASCADES", "PAUSED", "GAME_OVER", "SESSION_COMPLETE",
]

const TICK_MS := 4
const MAX_STEPS_PER_ADVANCE := 64  # 256 ms: never fast-forward a backlog
const SOFT_DROP_INTERVAL_MS := 32
const MAX_CASCADE_ITERATIONS := 64

# Allowed transitions; anything else is a programming error.
const TRANSITIONS := {
	State.INITIALIZING: [State.SPAWNING, State.GAME_OVER],
	State.SPAWNING: [State.ACTIVE, State.GAME_OVER],
	State.ACTIVE: [State.LOCKING],
	State.LOCKING: [State.RESOLVING_LINES, State.CHECK_GRAVITY_SHIFT],
	State.RESOLVING_LINES: [State.CHECK_GRAVITY_SHIFT],
	State.CHECK_GRAVITY_SHIFT: [State.GRAVITY_TRANSITION, State.SPAWNING],
	State.GRAVITY_TRANSITION: [State.SETTLING],
	State.SETTLING: [State.RESOLVING_CASCADES],
	State.RESOLVING_CASCADES: [State.SETTLING, State.SPAWNING],
	State.GAME_OVER: [],
	State.SESSION_COMPLETE: [],
}

signal state_changed(old_state: int, new_state: int)
signal piece_spawned(piece: ActivePiece)
## cause: &"input", &"gravity", &"soft"
signal piece_moved(piece: ActivePiece, delta: Vector2i, cause: StringName)
signal piece_rotated(piece: ActivePiece, dir: int, kick: Vector2i)
signal rotation_blocked(piece: ActivePiece, dir: int)
signal move_blocked(piece: ActivePiece, delta: Vector2i)
signal piece_hard_dropped(piece: ActivePiece, distance: int)
signal piece_grounded(piece: ActivePiece)
signal piece_locked(indices: PackedInt32Array, value: int, piece: ActivePiece)
signal lines_cleared(event: Dictionary)
signal gravity_shift_started(from_k: int, to_k: int, duration_ms: int)
signal cells_settled(event: Dictionary)
signal hold_changed(type_id: int)
signal queue_changed(ids: PackedInt32Array)
signal score_changed(score: int, gain: int)
signal level_changed(level: int)
signal combo_changed(combo: int)
signal shift_meter_changed(remaining: int, interval: int, next_k: int)
signal game_over(stats: Dictionary)
signal board_reset
signal session_completed(stats: Dictionary)

# --- Configuration -------------------------------------------------------
var config: GameModeConfig
var rules: ScoreRules
var library: PieceLibrary
var seed_value: int

## Cosmetic phase durations (ms). Deterministic for a given session; scaled
## by reduced-motion before the session starts. Never driven by animations.
var line_clear_ms: int = 220
var gravity_transition_ms: int = 560
var settle_ms: int = 260
var cascade_clear_ms: int = 280
var lock_delay_ms: int = 450
var max_lock_resets: int = 15

# --- Runtime state ------------------------------------------------------
var board: BoardModel
var generator: PieceGenerator
var scorer: ScoreManager
var difficulty: DifficultyManager
var state: int = State.INITIALIZING
var tick: int = 0
var elapsed_ms: int = 0
var active: ActivePiece = null
var hold_type: int = -1
var hold_used: bool = false
var soft_drop: bool = false
var lines_total: int = 0
var pieces_until_shift: int = 0
var next_orientation: int = 1
var cascade_chain: int = 0
var stats: Dictionary = {}
## (tick << 8) | command, for deterministic replays.
var command_log: PackedInt64Array = PackedInt64Array()
var record_commands: bool = true

var _resume_state: int = State.ACTIVE
var _state_timer: int = 0
var _fall_accum: int = 0
var _lock_timer: int = 0
var _lock_resets: int = 0
var _lowest_v: int = -1
var _was_grounded: bool = false
var _accum_ms: float = 0.0
var _pending: PackedInt32Array = PackedInt32Array()
var _buffered_rotation: int = 0
var _buffered_hold: bool = false
var _cascade_iterations: int = 0
var _gravity_rng := RandomNumberGenerator.new()
var _pendulum_sign: int = 1


func _init(p_config: GameModeConfig, p_seed: int, p_library: PieceLibrary = null, p_rules: ScoreRules = null) -> void:
	config = p_config
	seed_value = p_seed
	library = p_library if p_library != null else PieceLibrary.load_default()
	rules = p_rules if p_rules != null else ScoreRules.load_default()
	lock_delay_ms = config.lock_delay_ms
	max_lock_resets = config.max_lock_resets
	board = BoardModel.new(config.board_size)
	generator = PieceGenerator.new(library, seed_value)
	scorer = ScoreManager.new(rules, config.score_multiplier)
	difficulty = DifficultyManager.new(config.start_level, rules.lines_per_level, config.speed_factor, config.max_level)
	_gravity_rng.seed = seed_value ^ 0x5DEECE66D
	_reset_stats()


## Scale cosmetic phase durations (reduced motion = shorter, simpler phases).
func set_timing_scale(scale: float) -> void:
	line_clear_ms = _quantize(220.0 * scale)
	gravity_transition_ms = _quantize(560.0 * scale)
	settle_ms = _quantize(260.0 * scale)
	cascade_clear_ms = _quantize(280.0 * scale)


func _quantize(ms: float) -> int:
	return maxi(TICK_MS, int(round(ms / TICK_MS)) * TICK_MS)


func start() -> void:
	assert(state == State.INITIALIZING)
	_build_initial_board()
	# Forced opening sequence (reverse so the first id ends up first).
	for i in range(config.piece_sequence.size() - 1, -1, -1):
		var t := library.index_of_id(StringName(config.piece_sequence[i]))
		if t >= 0:
			generator.push_front(t)
	pieces_until_shift = config.shift_interval
	next_orientation = _compute_next_orientation(board.orientation)
	queue_changed.emit(generator.peek(config.preview_count))
	shift_meter_changed.emit(pieces_until_shift, config.shift_interval, next_orientation)
	level_changed.emit(difficulty.level)
	_set_state(State.SPAWNING)
	_spawn()


func _build_initial_board() -> void:
	if not config.initial_rows.is_empty():
		board.load_rel_strings(config.initial_rows)
		return
	if config.garbage_rows <= 0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value ^ 0x1234567
	var n := board.size
	for r in config.garbage_rows:
		var v := n - 1 - r
		var hole_a := rng.randi_range(0, n - 1)
		var hole_b := rng.randi_range(0, n - 1)
		for u in n:
			if u == hole_a or u == hole_b:
				continue
			board.set_rel(u, v, 1 + rng.randi_range(0, 7))


func _reset_stats() -> void:
	stats = {
		"mode": String(config.id),
		"seed": seed_value,
		"score": 0,
		"level": config.start_level,
		"lines": 0,
		"pieces": 0,
		"shifts": 0,
		"max_combo": 0,
		"max_cascade": 0,
		"perfect_clears": 0,
		"hard_drops": 0,
		"quads": 0,
		"cascade_lines": 0,
		"duration_ms": 0,
		"completed": false,
	}


# --- Public control -------------------------------------------------------

func queue_command(cmd: int) -> void:
	_pending.append(cmd)


## Advance by real elapsed time. Large deltas (backgrounding, hitches) are
## clamped so the game never fast-forwards into an unexpected state.
func advance(delta_ms: float) -> void:
	if is_paused() or is_finished():
		_accum_ms = 0.0
		return
	_accum_ms = minf(_accum_ms + delta_ms, float(TICK_MS * MAX_STEPS_PER_ADVANCE))
	while _accum_ms >= TICK_MS:
		_accum_ms -= TICK_MS
		step()
		if is_paused() or is_finished():
			_accum_ms = 0.0
			break


## Fraction of a tick accumulated, for optional render interpolation.
func tick_alpha() -> float:
	return _accum_ms / float(TICK_MS)


func pause() -> void:
	if is_paused() or is_finished() or state == State.INITIALIZING:
		return
	_resume_state = state
	var old := state
	state = State.PAUSED
	soft_drop = false
	_pending.clear()
	state_changed.emit(old, state)


func resume() -> void:
	if not is_paused():
		return
	state = _resume_state
	_accum_ms = 0.0
	state_changed.emit(State.PAUSED, state)


func is_paused() -> bool:
	return state == State.PAUSED


func is_finished() -> bool:
	return state == State.GAME_OVER or state == State.SESSION_COMPLETE


func state_name() -> String:
	return STATE_NAMES[state]


func level() -> int:
	return difficulty.level


func score() -> int:
	return scorer.score


func time_remaining_ms() -> int:
	if config.time_limit_ms <= 0:
		return -1
	return maxi(0, config.time_limit_ms - elapsed_ms)


## One fixed logical step.
func step() -> void:
	if is_paused() or is_finished() or state == State.INITIALIZING:
		return
	tick += 1
	elapsed_ms += TICK_MS
	if config.time_limit_ms > 0 and elapsed_ms >= config.time_limit_ms:
		_finish(true)
		return

	if not _pending.is_empty():
		var cmds := _pending
		_pending = PackedInt32Array()
		for c in cmds:
			if record_commands:
				command_log.append((tick << 8) | c)
			_apply_command(c)
			if is_finished():
				return

	match state:
		State.ACTIVE:
			_update_active()
		State.RESOLVING_LINES, State.GRAVITY_TRANSITION, State.SETTLING, State.RESOLVING_CASCADES:
			_state_timer -= TICK_MS
			if _state_timer <= 0:
				_advance_timed_state()


# --- Commands --------------------------------------------------------------

func _apply_command(cmd: int) -> void:
	match cmd:
		GameCommand.SOFT_DROP_ON:
			soft_drop = true
			return
		GameCommand.SOFT_DROP_OFF:
			soft_drop = false
			return
	if state != State.ACTIVE or active == null:
		# Input buffering between pieces: remember one rotation and a hold.
		match cmd:
			GameCommand.ROTATE_CW:
				_buffered_rotation = 1
			GameCommand.ROTATE_CCW:
				_buffered_rotation = -1
			GameCommand.HOLD:
				_buffered_hold = true
		return
	match cmd:
		GameCommand.MOVE_LEFT:
			_try_shift(Vector2i(-1, 0), &"input")
		GameCommand.MOVE_RIGHT:
			_try_shift(Vector2i(1, 0), &"input")
		GameCommand.ROTATE_CW:
			_try_rotate(1)
		GameCommand.ROTATE_CCW:
			_try_rotate(-1)
		GameCommand.SOFT_DROP_STEP:
			if _try_shift(Vector2i(0, 1), &"soft"):
				_add_score(scorer.add_drop(1, false))
				_fall_accum = 0
		GameCommand.HARD_DROP:
			_hard_drop()
		GameCommand.HOLD:
			_hold()


func _try_shift(delta: Vector2i, cause: StringName) -> bool:
	var target := active.position + delta
	if not board.fits(active.cells_at(target, active.rotation)):
		if cause == &"input":
			move_blocked.emit(active, delta)
		return false
	active.position = target
	_on_piece_moved(delta.y > 0)
	piece_moved.emit(active, delta, cause)
	return true


func _try_rotate(dir: int) -> bool:
	var res := RotationResolver.try_rotate(board, active, dir)
	if not res.success:
		rotation_blocked.emit(active, dir)
		return false
	active.rotation = res.rotation
	active.position = res.position
	_on_piece_moved(res.kick.y > 0)
	piece_rotated.emit(active, dir, res.kick)
	return true


## Lock-delay bookkeeping after any successful move or rotation.
func _on_piece_moved(_moved_down: bool) -> void:
	if active.position.y > _lowest_v:
		# Reaching a new lowest row refreshes the reset budget.
		_lowest_v = active.position.y
		_lock_resets = 0
		_lock_timer = 0
	elif _is_grounded() or _lock_timer > 0:
		if _lock_resets < max_lock_resets:
			_lock_resets += 1
			_lock_timer = 0


func _hard_drop() -> void:
	var distance := 0
	while board.fits(active.cells_at(active.position + Vector2i(0, distance + 1), active.rotation)):
		distance += 1
	active.position.y += distance
	stats["hard_drops"] += 1
	if distance > 0:
		_add_score(scorer.add_drop(distance, true))
	piece_hard_dropped.emit(active, distance)
	_lock()


func _hold() -> void:
	if not config.hold_enabled or hold_used:
		return
	var current := active.type_id
	hold_used = true
	active = null
	if hold_type < 0:
		hold_type = current
		hold_changed.emit(hold_type)
		_spawn_type(generator.next())
		queue_changed.emit(generator.peek(config.preview_count))
	else:
		var swap := hold_type
		hold_type = current
		hold_changed.emit(hold_type)
		_spawn_type(swap)


# --- Active piece update ---------------------------------------------------

func _is_grounded() -> bool:
	return not board.fits(active.cells_at(active.position + Vector2i(0, 1), active.rotation))


func _update_active() -> void:
	var interval := difficulty.fall_interval_ms()
	if soft_drop:
		interval = mini(interval, SOFT_DROP_INTERVAL_MS)
	if not _is_grounded():
		_fall_accum += TICK_MS
		while _fall_accum >= interval:
			_fall_accum -= interval
			var cause := &"soft" if soft_drop else &"gravity"
			if _try_shift(Vector2i(0, 1), cause):
				if soft_drop:
					_add_score(scorer.add_drop(1, false))
			else:
				break
			if _is_grounded():
				break
	var grounded := _is_grounded()
	if grounded:
		if not _was_grounded:
			piece_grounded.emit(active)
		_fall_accum = 0
		_lock_timer += TICK_MS
		# Exhausted reset budget: lock as soon as the timer expires.
		if _lock_timer >= lock_delay_ms:
			_lock()
			return
	_was_grounded = grounded


# --- Spawning ---------------------------------------------------------------

func _spawn() -> void:
	_spawn_type(generator.next())
	queue_changed.emit(generator.peek(config.preview_count))


func _spawn_type(type_id: int) -> void:
	if state != State.SPAWNING:
		# Hold swaps spawn from ACTIVE; route through SPAWNING for validity.
		state = State.SPAWNING
	var piece := ActivePiece.new(type_id, library.get_piece(type_id))
	var b := piece.definition.bounds(0)
	var base_x := (board.size - b.size.x) / 2 - b.position.x
	var base_y := -b.position.y
	var found := false
	# Spawn validation: centre first, then alternate outward along the top.
	for i in board.size * 2:
		var off := (i + 1) / 2 * (1 if i % 2 == 1 else -1)
		var pos := Vector2i(base_x + off, base_y)
		if board.fits(piece.cells_at(pos, 0)):
			piece.position = pos
			found = true
			break
	if not found and config.reset_on_top_out:
		board.clear()
		stats["resets"] = int(stats.get("resets", 0)) + 1
		board_reset.emit()
		var pos0 := Vector2i(base_x, base_y)
		if board.fits(piece.cells_at(pos0, 0)):
			piece.position = pos0
			found = true
	if not found:
		active = null
		_finish(false)
		return
	active = piece
	_fall_accum = 0
	_lock_timer = 0
	_lock_resets = 0
	_lowest_v = piece.position.y
	_was_grounded = false
	var old := state
	state = State.ACTIVE
	state_changed.emit(old, state)
	piece_spawned.emit(active)
	# Apply buffered inputs (initial rotation / hold).
	if _buffered_hold and not hold_used and config.hold_enabled:
		_buffered_hold = false
		_buffered_rotation = 0
		_hold()
		return
	_buffered_hold = false
	if _buffered_rotation != 0:
		var r := _buffered_rotation
		_buffered_rotation = 0
		_try_rotate(r)


# --- Locking and resolution --------------------------------------------------

func _lock() -> void:
	_set_state(State.LOCKING)
	var piece := active
	var value := piece.definition.color_slot + 1
	var indices := PackedInt32Array()
	for c in piece.cells():
		board.set_rel(c.x, c.y, value)
		indices.append(board.rel_index(c.x, c.y))
	active = null
	hold_used = false
	stats["pieces"] += 1
	piece_locked.emit(indices, value, piece)
	if config.gravity_enabled:
		pieces_until_shift -= 1
		shift_meter_changed.emit(maxi(pieces_until_shift, 0), config.shift_interval, next_orientation)

	var res := LineClearResolver.clear_and_compress(board)
	if res.count() > 0:
		_register_clear(res, 0)
		_set_state(State.RESOLVING_LINES)
		_state_timer = line_clear_ms
	else:
		if scorer.combo > 0:
			scorer.break_combo()
			combo_changed.emit(0)
		_check_gravity_shift()


func _register_clear(res: LineClearResolver.Result, chain: int) -> void:
	var count := res.count()
	lines_total += count
	stats["lines"] = lines_total
	if count >= 4:
		stats["quads"] += 1
	var perfect := board.is_empty()
	if perfect:
		stats["perfect_clears"] += 1
	var lvl := difficulty.level
	var sc := scorer.score_clear(count, lvl, chain, perfect)
	if chain > 0:
		stats["cascade_lines"] += count
		stats["max_cascade"] = maxi(stats["max_cascade"], chain)
	else:
		stats["max_combo"] = maxi(stats["max_combo"], scorer.combo)
		combo_changed.emit(scorer.combo)
	var event := {
		"rows": res.rows,
		"count": count,
		"cleared_indices": res.cleared_indices,
		"cleared_values": res.cleared_values,
		"move_from": res.move_from,
		"move_to": res.move_to,
		"orientation": board.orientation,
		"cascade_chain": chain,
		"combo": scorer.combo,
		"perfect": perfect,
		"gain": sc.gain,
		"multiplier": sc.multiplier,
		"label": sc.label,
		"duration_ms": cascade_clear_ms if chain > 0 else line_clear_ms,
	}
	lines_cleared.emit(event)
	stats["score"] = scorer.score
	score_changed.emit(scorer.score, sc.gain)
	if difficulty.update(lines_total):
		stats["level"] = difficulty.level
		level_changed.emit(difficulty.level)


func _check_gravity_shift() -> void:
	_set_state(State.CHECK_GRAVITY_SHIFT)
	if config.gravity_enabled and pieces_until_shift <= 0:
		var from_k := board.orientation
		var to_k := next_orientation
		board.orientation = to_k
		stats["shifts"] += 1
		pieces_until_shift = config.shift_interval
		next_orientation = _compute_next_orientation(to_k)
		cascade_chain = 0
		_cascade_iterations = 0
		_set_state(State.GRAVITY_TRANSITION)
		_state_timer = gravity_transition_ms
		gravity_shift_started.emit(from_k, to_k, gravity_transition_ms)
		shift_meter_changed.emit(pieces_until_shift, config.shift_interval, next_orientation)
		_add_score(scorer.add_flat(rules.gravity_shift_bonus * difficulty.level))
	else:
		_set_state(State.SPAWNING)
		_spawn()


func _advance_timed_state() -> void:
	match state:
		State.RESOLVING_LINES:
			_check_gravity_shift()
		State.GRAVITY_TRANSITION:
			_begin_settling()
		State.SETTLING:
			_resolve_cascade()
		State.RESOLVING_CASCADES:
			_begin_settling()


func _begin_settling() -> void:
	_set_state(State.SETTLING)
	var res: CascadeResolver.Result
	if config.settle_mode == GameModeConfig.SettleMode.CLUSTERS:
		res = CascadeResolver.settle_clusters(board)
	else:
		res = CascadeResolver.settle(board)
	var event := {
		"move_from": res.move_from,
		"move_to": res.move_to,
		"distances": res.distances,
		"orientation": board.orientation,
		"duration_ms": settle_ms if res.moved() else 0,
	}
	cells_settled.emit(event)
	_state_timer = settle_ms if res.moved() else TICK_MS


func _resolve_cascade() -> void:
	var rows := board.full_rel_rows()
	_cascade_iterations += 1
	if rows.is_empty() or _cascade_iterations > MAX_CASCADE_ITERATIONS:
		_set_state(State.RESOLVING_CASCADES)
		_set_state(State.SPAWNING)
		_spawn()
		return
	_set_state(State.RESOLVING_CASCADES)
	cascade_chain += 1
	# Clear without compression; the next settle pass moves the cells.
	var res := LineClearResolver.clear_rows(board, false)
	_register_clear(res, cascade_chain)
	_state_timer = cascade_clear_ms


func _compute_next_orientation(current: int) -> int:
	match config.gravity_sequence:
		GameModeConfig.GravitySequence.COUNTER_CLOCKWISE:
			return Gravity.normalize(current - 1)
		GameModeConfig.GravitySequence.PENDULUM:
			var k := Gravity.normalize(current + _pendulum_sign)
			_pendulum_sign = -_pendulum_sign
			return k
		GameModeConfig.GravitySequence.CHAOS:
			var options := [1, -1, 2]
			return Gravity.normalize(current + options[_gravity_rng.randi_range(0, 2)])
		_:
			return Gravity.normalize(current + 1)


func _add_score(gain: int) -> void:
	stats["score"] = scorer.score
	if gain != 0:
		score_changed.emit(scorer.score, gain)


func _set_state(new_state: int) -> void:
	if new_state == state:
		return
	var allowed: Array = TRANSITIONS.get(state, [])
	if not allowed.has(new_state):
		push_error("GameSession: invalid transition %s -> %s" % [STATE_NAMES[state], STATE_NAMES[new_state]])
		assert(false, "Invalid state transition")
	var old := state
	state = new_state
	state_changed.emit(old, new_state)


func _finish(completed: bool) -> void:
	var old := state
	state = State.SESSION_COMPLETE if completed else State.GAME_OVER
	active = null
	stats["score"] = scorer.score
	stats["level"] = difficulty.level
	stats["duration_ms"] = elapsed_ms
	stats["completed"] = completed
	state_changed.emit(old, state)
	if completed:
		session_completed.emit(stats)
	else:
		game_over.emit(stats)


# --- Queries for presentation and debug ----------------------------------------

func ghost_position() -> Vector2i:
	if active == null:
		return Vector2i.ZERO
	var d := 0
	while board.fits(active.cells_at(active.position + Vector2i(0, d + 1), active.rotation)):
		d += 1
	return active.position + Vector2i(0, d)


func preview() -> PackedInt32Array:
	return generator.peek(config.preview_count)


func lock_progress() -> float:
	if lock_delay_ms <= 0:
		return 0.0
	return clampf(float(_lock_timer) / float(lock_delay_ms), 0.0, 1.0)


## Verifies authoritative invariants. Returns an empty string when valid.
func validate() -> String:
	if active != null:
		for c in active.cells():
			if not board.is_inside(c.x, c.y):
				return "active piece out of bounds at %s" % c
			if board.get_rel(c.x, c.y) != 0:
				return "active piece overlaps locked cell at %s" % c
	for v in board.cells:
		if v < 0 or v > 8:
			return "invalid cell value %d" % v
	return ""


# --- Debug hooks (used only by the development overlay and tests) -------------

func debug_force_shift() -> void:
	if state == State.ACTIVE:
		pieces_until_shift = 1


func debug_force_next(type_id: int) -> void:
	generator.push_front(type_id)
	queue_changed.emit(generator.peek(config.preview_count))


func debug_fill_rows(rows: int) -> void:
	var n := board.size
	for r in rows:
		var v := n - 1 - r
		var hole := (r * 5 + 3) % n
		for u in n:
			if u != hole and (active == null or not active.cells().has(Vector2i(u, v))):
				board.set_rel(u, v, 1 + (u + r) % 8)


func debug_clear_board() -> void:
	board.clear()
