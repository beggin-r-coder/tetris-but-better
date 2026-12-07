extends TestCase

const S := GameSession.State


static func _configure_no_gravity(c: GameModeConfig) -> void:
	c.gravity_enabled = false


func _beam_session(rows: PackedStringArray, gravity: bool = false) -> GameSession:
	var cfg := GameModeConfig.new()
	cfg.gravity_enabled = gravity
	cfg.initial_rows = rows
	cfg.piece_sequence = PackedStringArray(["beam", "beam", "beam"])
	var s := GameSession.new(cfg, 5)
	s.start()
	return s


func test_start_spawns_active_piece_at_top_centre() -> void:
	var s := make_session()
	s.start()
	assert_eq(s.state, S.ACTIVE)
	assert_true(s.active != null)
	var minv := 99
	for c in s.active.cells():
		minv = mini(minv, c.y)
	assert_eq(minv, 0, "spawns on the top row")
	assert_eq(s.validate(), "")


func test_movement_and_walls() -> void:
	var s := make_session(1, _configure_no_gravity)
	s.start()
	for i in 20:
		s.queue_command(GameCommand.MOVE_LEFT)
		s.step()
	var minu := 99
	for c in s.active.cells():
		minu = mini(minu, c.x)
	assert_eq(minu, 0, "stops at left wall")
	for i in 20:
		s.queue_command(GameCommand.MOVE_RIGHT)
		s.step()
	var maxu := -1
	for c in s.active.cells():
		maxu = maxi(maxu, c.x)
	assert_eq(maxu, s.board.size - 1, "stops at right wall")
	assert_eq(s.validate(), "")


func test_every_piece_rotates_through_all_states() -> void:
	var lib := PieceLibrary.load_default()
	for t in lib.count():
		var cfg := GameModeConfig.new()
		cfg.gravity_enabled = false
		cfg.piece_sequence = PackedStringArray([String(lib.get_piece(t).id)])
		var s := GameSession.new(cfg, 3)
		s.start()
		# Move off the top so rotations have room.
		for i in 4:
			s.queue_command(GameCommand.SOFT_DROP_STEP)
		s.step()
		var expected := 0
		for r in 4:
			s.queue_command(GameCommand.ROTATE_CW)
			s.step()
			if lib.get_piece(t).can_rotate:
				expected = (expected + 1) % 4
			assert_eq(s.active.rotation, expected, "%s cw %d" % [lib.get_piece(t).id, r])
			assert_eq(s.validate(), "")
		s.queue_command(GameCommand.ROTATE_CCW)
		s.step()
		if lib.get_piece(t).can_rotate:
			assert_eq(s.active.rotation, 3, "%s ccw" % lib.get_piece(t).id)


func test_wall_kick_against_wall() -> void:
	var s := _beam_session(PackedStringArray())
	# Vertical beam pushed against the right wall, then rotated back.
	for i in 3:
		s.queue_command(GameCommand.SOFT_DROP_STEP)
	s.queue_command(GameCommand.ROTATE_CW)
	s.step()
	for i in 12:
		s.queue_command(GameCommand.MOVE_RIGHT)
		s.step()
	var before_rot := s.active.rotation
	s.queue_command(GameCommand.ROTATE_CW)
	s.step()
	assert_ne(s.active.rotation, before_rot, "rotation succeeded via kick")
	assert_eq(s.validate(), "")


func test_hard_drop_locks_and_clears_line() -> void:
	var s := _beam_session(PackedStringArray(["#...........", "####....####"]))
	var cleared := []
	s.lines_cleared.connect(func(e: Dictionary) -> void: cleared.append(e))
	s.queue_command(GameCommand.HARD_DROP)
	s.step()
	assert_eq(cleared.size(), 1)
	assert_eq(cleared[0]["count"], 1)
	assert_eq(s.stats["lines"], 1)
	# 11 rows hard-dropped * 2 + single line 100 * level 1
	assert_eq(s.score(), 122)
	assert_eq(s.state, S.RESOLVING_LINES)
	assert_true(run_until_state(s, S.ACTIVE, 200), "next piece spawns after clear")
	assert_eq(s.board.occupied_count(), 1)


func test_perfect_clear_bonus() -> void:
	var s := _beam_session(PackedStringArray(["####....####"]))
	var events := []
	s.lines_cleared.connect(func(e: Dictionary) -> void: events.append(e))
	s.queue_command(GameCommand.HARD_DROP)
	s.step()
	assert_true(events[0]["perfect"], "perfect clear flagged")
	assert_eq(s.stats["perfect_clears"], 1)
	assert_eq(s.score(), 22 + 100 + 2500)


func test_combo_increments_and_breaks() -> void:
	var s := _beam_session(PackedStringArray(["####....####", "####....####", "####....####"]))
	s.queue_command(GameCommand.HARD_DROP)
	s.step()
	assert_eq(s.scorer.combo, 1)
	run_until_state(s, S.ACTIVE)
	s.queue_command(GameCommand.HARD_DROP)
	s.step()
	assert_eq(s.scorer.combo, 2)
	assert_eq(s.stats["max_combo"], 2)
	run_until_state(s, S.ACTIVE)
	# Drop on the far left: no line -> combo breaks
	for i in 8:
		s.queue_command(GameCommand.MOVE_LEFT)
	s.queue_command(GameCommand.HARD_DROP)
	s.step()
	assert_eq(s.scorer.combo, 0)


func test_soft_drop_scores_per_cell() -> void:
	var s := make_session(1, _configure_no_gravity)
	s.start()
	for i in 3:
		s.queue_command(GameCommand.SOFT_DROP_STEP)
	s.step()
	assert_eq(s.score(), 3)


func test_lock_delay_timing() -> void:
	var s := make_session(1, _configure_no_gravity)
	s.start()
	for i in 20:
		s.queue_command(GameCommand.SOFT_DROP_STEP)
	s.step()
	var steps := 0
	var pieces: int = s.stats["pieces"]
	while s.stats["pieces"] == pieces and steps < 1000:
		s.step()
		steps += 1
	var expected := int(ceil(450.0 / GameSession.TICK_MS))
	assert_true(absi(steps - expected) <= 2, "locks after ~450ms (got %d steps)" % steps)


func test_lock_delay_resets_are_capped() -> void:
	var s := make_session(1, _configure_no_gravity)
	s.start()
	for i in 20:
		s.queue_command(GameCommand.SOFT_DROP_STEP)
	s.step()
	var pieces: int = s.stats["pieces"]
	var steps := 0
	# Wiggle forever: must still lock thanks to the reset budget.
	while s.stats["pieces"] == pieces and steps < 5000:
		if steps % 40 == 0:
			s.queue_command(GameCommand.MOVE_LEFT if (steps / 40) % 2 == 0 else GameCommand.MOVE_RIGHT)
		s.step()
		steps += 1
	assert_true(s.stats["pieces"] > pieces, "piece eventually locked")
	assert_true(steps < (15 + 2) * 40 + 200, "bounded by reset budget (%d)" % steps)


func test_hold_rules() -> void:
	var s := make_session(11, _configure_no_gravity)
	s.start()
	var first := s.active.type_id
	var upcoming := s.preview()[0]
	s.queue_command(GameCommand.HOLD)
	s.step()
	assert_eq(s.hold_type, first)
	assert_eq(s.active.type_id, upcoming, "next piece comes in")
	# Second hold on the same piece is ignored.
	var current := s.active.type_id
	s.queue_command(GameCommand.HOLD)
	s.step()
	assert_eq(s.active.type_id, current)
	assert_eq(s.hold_type, first)
	# After locking, hold swaps.
	s.queue_command(GameCommand.HARD_DROP)
	s.step()
	run_until_state(s, S.ACTIVE)
	var now := s.active.type_id
	s.queue_command(GameCommand.HOLD)
	s.step()
	assert_eq(s.active.type_id, first)
	assert_eq(s.hold_type, now)


func test_hold_disabled_in_config() -> void:
	var s := make_session(11, func(c: GameModeConfig) -> void: c.hold_enabled = false)
	s.start()
	var t := s.active.type_id
	s.queue_command(GameCommand.HOLD)
	s.step()
	assert_eq(s.hold_type, -1)
	assert_eq(s.active.type_id, t)


func test_game_over_when_spawn_blocked() -> void:
	var rows := PackedStringArray()
	for i in 12:
		rows.append("#.#.#.#.#.#.")
	var cfg := GameModeConfig.new()
	cfg.initial_rows = rows
	var s := GameSession.new(cfg, 1)
	var over := [false]
	s.game_over.connect(func(_st: Dictionary) -> void: over[0] = true)
	s.start()
	assert_eq(s.state, S.GAME_OVER)
	assert_true(over[0])


func test_spawn_validation_slides_sideways() -> void:
	# Centre columns blocked near the top; spawn should find a free spot.
	var rows := PackedStringArray()
	for i in 12:
		rows.append("....####....")
	var cfg := GameModeConfig.new()
	cfg.initial_rows = rows
	var s := GameSession.new(cfg, 1)
	s.start()
	assert_eq(s.state, S.ACTIVE)
	assert_eq(s.validate(), "")


func test_pause_and_resume() -> void:
	var s := make_session()
	s.start()
	run_steps(s, 10)
	s.pause()
	assert_true(s.is_paused())
	var t := s.tick
	var pos := s.active.position
	s.advance(100000.0)
	run_steps(s, 500)
	assert_eq(s.tick, t, "no ticks while paused")
	assert_eq(s.active.position, pos)
	s.resume()
	assert_eq(s.state, S.ACTIVE)
	s.advance(40.0)
	assert_eq(s.tick, t + 10)


func test_large_delta_is_clamped() -> void:
	var s := make_session()
	s.start()
	s.advance(60000.0)  # one minute in the background
	assert_true(s.tick <= GameSession.MAX_STEPS_PER_ADVANCE, "no fast-forward")
	assert_eq(s.state, S.ACTIVE)


func test_gravity_shift_after_interval() -> void:
	var s := make_session(21, func(c: GameModeConfig) -> void: c.shift_interval = 3)
	s.start()
	var shifts := []
	s.gravity_shift_started.connect(func(a: int, b: int, _d: int) -> void: shifts.append([a, b]))
	for p in 3:
		assert_eq(s.board.orientation, 0, "no shift during active play")
		s.queue_command(GameCommand.HARD_DROP)
		s.step()
		if p < 2:
			run_until_state(s, S.ACTIVE)
	assert_eq(s.state, S.GRAVITY_TRANSITION)
	assert_eq(shifts, [[0, 1]])
	assert_eq(s.board.orientation, 1)
	assert_true(run_until_state(s, S.ACTIVE, 1000))
	assert_eq(s.stats["shifts"], 1)
	assert_eq(s.pieces_until_shift, 3)
	assert_eq(s.next_orientation, 2)
	assert_eq(s.validate(), "")


func test_gravity_shift_settles_cells_into_new_floor() -> void:
	var s := make_session(4, func(c: GameModeConfig) -> void: c.shift_interval = 1)
	s.start()
	s.queue_command(GameCommand.HARD_DROP)
	s.step()
	assert_true(run_until_state(s, S.ACTIVE, 1000))
	# After the shift (to orientation 1) every relative column must be
	# compact (no gaps beneath any cell).
	var b := s.board
	for u in b.size:
		var seen := false
		for v in b.size:
			var filled := b.get_rel(u, v) != 0
			if filled:
				seen = true
			elif seen:
				# allow the active piece's own cells only
				fail("gap under cell in column %d" % u)
				break
	assert_eq(b.occupied_count(), 4)


func test_gravity_shift_induced_cascade_cells_mode() -> void:
	var cfg := GameModeConfig.new()
	cfg.board_size = 8
	cfg.shift_interval = 1
	var s := GameSession.new(cfg, 77)
	# In orientation 1, give every column exactly one floating cell at varying
	# heights. In orientation 0 this is one cell per row (no full lines).
	s.board.orientation = 1
	for u in 8:
		s.board.set_rel(u, (u * 3) % 7, 1 + u % 8)
	s.board.orientation = 0
	assert_eq(s.board.full_rel_rows().size(), 0)
	var events := []
	s.lines_cleared.connect(func(e: Dictionary) -> void: events.append(e))
	s.start()
	var before := s.board.occupied_count()
	s.queue_command(GameCommand.HARD_DROP)
	s.step()
	assert_true(run_until_state(s, S.ACTIVE, 2000))
	var cascade_events := events.filter(func(e: Dictionary) -> bool: return e["cascade_chain"] > 0)
	assert_true(cascade_events.size() >= 1, "shift produced a cascade clear")
	assert_eq(s.stats["max_cascade"] >= 1, true)
	var cleared := 0
	for e in events:
		cleared += (e["cleared_indices"] as PackedInt32Array).size()
	assert_eq(s.board.occupied_count(), before + 4 - cleared, "cell conservation")


func test_gravity_shift_cluster_mode_runs_multi_stage() -> void:
	var cfg := GameModeConfig.new()
	cfg.board_size = 8
	cfg.shift_interval = 1
	cfg.settle_mode = GameModeConfig.SettleMode.CLUSTERS
	cfg.piece_sequence = PackedStringArray(["core"])
	var s := GameSession.new(cfg, 3)
	# Build the cascade scenario in orientation-1 space, away from where the
	# Core piece will land in orientation 0.
	s.board.orientation = 1
	s.board.load_rel_strings(PackedStringArray([
		"........", "........", "........", "........",
		"#.......", "########", ".#######", ".#######",
	]))
	s.board.orientation = 0
	var events := []
	s.lines_cleared.connect(func(e: Dictionary) -> void: events.append(e))
	s.start()
	# Park the Core far left in orientation 0 (it sits on row-relative top).
	for i in 6:
		s.queue_command(GameCommand.MOVE_LEFT)
	s.queue_command(GameCommand.HARD_DROP)
	s.step()
	assert_true(run_until_state(s, S.ACTIVE, 4000))
	assert_true(s.stats["max_cascade"] >= 1, "cascade happened (max %d)" % s.stats["max_cascade"])
	assert_eq(s.validate(), "")


func test_chaos_sequence_is_seeded() -> void:
	var a := make_session(5, func(c: GameModeConfig) -> void: c.gravity_sequence = GameModeConfig.GravitySequence.CHAOS)
	var b := make_session(5, func(c: GameModeConfig) -> void: c.gravity_sequence = GameModeConfig.GravitySequence.CHAOS)
	var sa := []
	var sb := []
	for i in 20:
		sa.append(a._compute_next_orientation(i % 4))
		sb.append(b._compute_next_orientation(i % 4))
	assert_eq(sa, sb)
	for i in 20:
		assert_ne(sa[i], i % 4, "chaos never repeats current orientation")


func test_time_attack_completes() -> void:
	var s := make_session(2, func(c: GameModeConfig) -> void: c.time_limit_ms = 2000)
	var done := [false]
	s.session_completed.connect(func(_st: Dictionary) -> void: done[0] = true)
	s.start()
	run_steps(s, 600)
	assert_eq(s.state, S.SESSION_COMPLETE)
	assert_true(done[0])
	assert_eq(s.stats["completed"], true)


func test_buffered_rotation_applies_on_spawn() -> void:
	var s := _beam_session(PackedStringArray(["#...........", "####....####"]))
	s.queue_command(GameCommand.HARD_DROP)
	s.step()
	assert_eq(s.state, S.RESOLVING_LINES)
	s.queue_command(GameCommand.ROTATE_CW)
	s.step()
	assert_true(run_until_state(s, S.ACTIVE, 200))
	assert_eq(s.active.rotation, 1, "initial rotation applied")


func test_replay_reproduces_session() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	var a := make_session(555)
	a.start()
	for i in 6000:
		if rng.randf() < 0.08:
			a.queue_command(rng.randi_range(1, 9))
		a.step()
		if a.is_finished():
			break
	var b := make_session(555)
	b.start()
	var log := a.command_log
	var li := 0
	while b.tick < a.tick and not b.is_finished():
		while li < log.size() and (log[li] >> 8) == b.tick + 1:
			b.queue_command(int(log[li] & 0xFF))
			li += 1
		b.step()
	assert_eq(b.board.cells, a.board.cells, "identical board")
	assert_eq(b.score(), a.score(), "identical score")
	assert_eq(b.stats["pieces"], a.stats["pieces"])
	assert_eq(b.board.orientation, a.board.orientation)


func test_randomized_play_preserves_invariants() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31337
	var allowed: Dictionary = GameSession.TRANSITIONS
	for seed_i in 12:
		var cfg := GameModeConfig.new()
		cfg.shift_interval = 1 + seed_i % 6
		cfg.gravity_sequence = seed_i % 4
		cfg.settle_mode = seed_i % 2
		var s := GameSession.new(cfg, 1000 + seed_i)
		var expected := [0]
		var bad_transition := [""]
		s.piece_locked.connect(func(idx: PackedInt32Array, _v: int, _p: ActivePiece) -> void: expected[0] += idx.size())
		s.lines_cleared.connect(func(e: Dictionary) -> void: expected[0] -= (e["cleared_indices"] as PackedInt32Array).size())
		s.state_changed.connect(func(o: int, n: int) -> void:
			if o == S.PAUSED or n == S.PAUSED or n == S.GAME_OVER or n == S.SESSION_COMPLETE:
				return
			if o == S.SPAWNING and n == S.ACTIVE:
				return
			if o == S.ACTIVE and n == S.SPAWNING:
				return  # hold swap re-spawn
			if not (allowed.get(o, []) as Array).has(n):
				bad_transition[0] = "%s->%s" % [GameSession.STATE_NAMES[o], GameSession.STATE_NAMES[n]])
		s.start()
		for i in 8000:
			if rng.randf() < 0.15:
				s.queue_command(rng.randi_range(1, 9))
			s.step()
			var err := s.validate()
			if err != "":
				fail("seed %d step %d: %s" % [seed_i, i, err])
				return
			if s.board.occupied_count() != expected[0]:
				fail("seed %d step %d: cell conservation %d vs %d" % [seed_i, i, s.board.occupied_count(), expected[0]])
				return
			if s.is_finished():
				break
		assert_eq(bad_transition[0], "", "seed %d transitions" % seed_i)


func test_beam_can_rotate_immediately_after_spawn() -> void:
	var s := _beam_session(PackedStringArray())
	s.queue_command(GameCommand.ROTATE_CW)
	s.step()
	assert_eq(s.active.rotation, 1, "ceiling kick allows rotation at the top")
	assert_eq(s.validate(), "")


func test_zen_reset_on_top_out_continues() -> void:
	var rows := PackedStringArray()
	for i in 12:
		rows.append("#.#.#.#.#.#.")
	var cfg := GameModeConfig.new()
	cfg.initial_rows = rows
	cfg.reset_on_top_out = true
	var s := GameSession.new(cfg, 1)
	s.start()
	assert_eq(s.state, S.ACTIVE, "zen keeps playing")
	assert_eq(s.board.occupied_count(), 0)
	assert_eq(s.stats["resets"], 1)
