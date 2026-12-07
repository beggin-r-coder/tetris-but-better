extends TestCase


func test_cell_settle_compacts_columns_and_conserves() -> void:
	for k in 4:
		var b := BoardModel.new(5)
		b.orientation = k
		b.load_rel_strings(PackedStringArray(["#.#..", ".....", "..#.#", "#....", "...#."]))
		var before := b.occupied_count()
		var res := CascadeResolver.settle(b)
		assert_eq(b.occupied_count(), before, "conserved k=%d" % k)
		assert_eq(b.to_rel_strings(), PackedStringArray([".....", ".....", ".....", "#.#..", "#.###"]), "k=%d" % k)
		assert_true(res.moved())
		# Settling is idempotent.
		assert_false(CascadeResolver.settle(b).moved(), "idempotent k=%d" % k)


func test_cell_settle_preserves_lane_order() -> void:
	var b := BoardModel.new(4)
	b.load_rel_strings(PackedStringArray(["1...", "....", "2...", "...."]))
	CascadeResolver.settle(b)
	assert_eq(b.get_rel(0, 3), 2)
	assert_eq(b.get_rel(0, 2), 1)


func test_cluster_settle_keeps_shapes() -> void:
	var b := BoardModel.new(5)
	b.load_rel_strings(PackedStringArray(["##...", ".#...", ".....", ".....", "....#"]))
	var before := b.occupied_count()
	CascadeResolver.settle_clusters(b)
	assert_eq(b.occupied_count(), before)
	assert_eq(b.to_rel_strings(), PackedStringArray([".....", ".....", ".....", "##...", ".#..#"]))


func test_cluster_cascade_produces_multi_stage_chain() -> void:
	# Clearing row 1 drops the lone cell into row 3's gap, completing it.
	var b := BoardModel.new(4)
	b.load_rel_strings(PackedStringArray(["#...", "####", ".###", ".###"]))
	var chain := 0
	var total_cleared := 0
	for i in 10:
		CascadeResolver.settle_clusters(b)
		var res := LineClearResolver.clear_rows(b, false)
		if res.count() == 0:
			break
		chain += 1
		total_cleared += res.count()
	assert_eq(chain, 2, "two-stage cascade")
	assert_eq(total_cleared, 2)
	assert_eq(b.to_rel_strings(), PackedStringArray(["....", "....", "....", ".###"]))


func test_cascade_loop_always_terminates() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for trial in 200:
		var b := BoardModel.new(8)
		for i in 64:
			if rng.randf() < 0.55:
				b.cells[i] = 1 + rng.randi_range(0, 7)
		b.orientation = rng.randi_range(0, 3)
		var iterations := 0
		var cells := b.occupied_count()
		while iterations < 100:
			if trial % 2 == 0:
				CascadeResolver.settle(b)
			else:
				CascadeResolver.settle_clusters(b)
			var res := LineClearResolver.clear_rows(b, false)
			cells -= res.cleared_indices.size()
			assert_eq(b.occupied_count(), cells, "conservation")
			if res.count() == 0:
				break
			iterations += 1
		assert_true(iterations <= 8, "terminates (each iteration removes a row)")
