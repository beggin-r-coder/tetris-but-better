extends TestCase


func test_single_line_compresses_above() -> void:
	var b := BoardModel.new(4)
	b.load_rel_strings(PackedStringArray(["....", "#...", ".#..", "####"]))
	var res := LineClearResolver.clear_and_compress(b)
	assert_eq(res.count(), 1)
	assert_eq(b.to_rel_strings(), PackedStringArray(["....", "....", "#...", ".#.."]))
	assert_eq(res.cleared_indices.size(), 4)
	assert_eq(res.move_from.size(), 2)


func test_non_adjacent_lines_compress_correctly() -> void:
	var b := BoardModel.new(4)
	b.load_rel_strings(PackedStringArray(["#...", "####", "..#.", "####"]))
	var res := LineClearResolver.clear_and_compress(b)
	assert_eq(res.rows, PackedInt32Array([1, 3]))
	assert_eq(b.to_rel_strings(), PackedStringArray(["....", "....", "#...", "..#."]))


func test_line_clear_in_every_orientation_conserves_cells() -> void:
	for k in 4:
		var b := BoardModel.new(6)
		b.orientation = k
		b.load_rel_strings(PackedStringArray(["..#...", "#.##..", "######", ".#.#.#", "######"]))
		var before := b.occupied_count()
		var res := LineClearResolver.clear_and_compress(b)
		assert_eq(res.count(), 2, "k=%d" % k)
		assert_eq(b.occupied_count(), before - res.cleared_indices.size(), "conservation k=%d" % k)
		assert_eq(b.to_rel_strings(), PackedStringArray(["......", "......", "......", "..#...", "#.##..", ".#.#.#"]), "k=%d" % k)


func test_no_full_rows_is_noop() -> void:
	var b := BoardModel.new(4)
	b.load_rel_strings(PackedStringArray(["#.#.", ".#.#"]))
	var before := b.cells.duplicate()
	var res := LineClearResolver.clear_and_compress(b)
	assert_eq(res.count(), 0)
	assert_eq(b.cells, before)


func test_clear_without_compress_leaves_gap() -> void:
	var b := BoardModel.new(4)
	b.load_rel_strings(PackedStringArray(["#...", "####", "..#."]))
	LineClearResolver.clear_rows(b, false)
	assert_eq(b.to_rel_strings(), PackedStringArray(["....", "#...", "....", "..#."]))
