extends TestCase


func test_rel_access_writes_correct_logical_cell() -> void:
	var b := BoardModel.new(12)
	for k in 4:
		b.clear()
		b.orientation = k
		b.set_rel(2, 11, 5)
		var l := Gravity.to_logical(k, Vector2i(2, 11), 12)
		assert_eq(b.get_logical(l), 5, "k=%d" % k)
		assert_eq(b.occupied_count(), 1)


func test_fits_respects_bounds_and_cells() -> void:
	var b := BoardModel.new(8)
	b.set_rel(3, 3, 1)
	var a: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0)]
	assert_true(b.fits(a))
	var out: Array[Vector2i] = [Vector2i(-1, 0)]
	assert_false(b.fits(out))
	var out2: Array[Vector2i] = [Vector2i(0, 8)]
	assert_false(b.fits(out2))
	var hit: Array[Vector2i] = [Vector2i(3, 3)]
	assert_false(b.fits(hit))


func test_full_rows_detected_per_orientation() -> void:
	var b := BoardModel.new(8)
	for k in 4:
		b.clear()
		b.orientation = k
		for u in 8:
			b.set_rel(u, 7, 1)
		assert_eq(b.full_rel_rows(), PackedInt32Array([7]), "k=%d" % k)
		# The same cells form a full *column* in the next orientation, not a row.
		b.orientation = Gravity.normalize(k + 1)
		assert_eq(b.full_rel_rows().size(), 0, "rotated k=%d" % k)


func test_load_and_dump_strings_roundtrip() -> void:
	var b := BoardModel.new(4)
	var rows := PackedStringArray(["....", "#...", "##.#", "####"])
	b.load_rel_strings(rows)
	assert_eq(b.to_rel_strings(), rows)
	assert_eq(b.stack_height_rel(), 3)


func test_clone_is_independent() -> void:
	var b := BoardModel.new(8)
	b.set_rel(0, 7, 2)
	var c := b.clone()
	c.set_rel(1, 7, 3)
	assert_eq(b.occupied_count(), 1)
	assert_eq(c.occupied_count(), 2)
