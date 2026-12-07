extends TestCase


func test_default_library_loads_and_is_valid() -> void:
	var lib := PieceLibrary.load_default()
	assert_true(lib != null, "library loads")
	assert_true(lib.count() >= 7, "has pieces")
	var ids := {}
	for p in lib.pieces:
		assert_true(p.is_valid(), "piece %s valid" % p.id)
		assert_false(ids.has(p.id), "unique id %s" % p.id)
		ids[p.id] = true
		assert_true(p.cells.size() >= 3 and p.cells.size() <= 5, "3-5 cells")


func test_all_rotation_states_preserve_shape() -> void:
	var lib := PieceLibrary.load_default()
	for p in lib.pieces:
		var rots := p.get_rotations()
		assert_eq(rots.size(), 4)
		for r in 4:
			var cs: Array = rots[r]
			assert_eq(cs.size(), p.cells.size(), "%s r%d size" % [p.id, r])
			var uniq := {}
			for c in cs:
				uniq[c] = true
			assert_eq(uniq.size(), cs.size(), "%s r%d unique" % [p.id, r])
		# Four clockwise rotations return to the original state.
		var back := p.get_cells(4)
		var orig: Array[Vector2i] = p.cells.duplicate()
		back.sort()
		orig.sort()
		assert_eq(back, orig, "%s full turn" % p.id)


func test_rotation_stays_within_compact_box() -> void:
	# Pieces should rotate in place rather than drift away from their pivot.
	var lib := PieceLibrary.load_default()
	for p in lib.pieces:
		var b0 := p.bounds(0)
		for r in 4:
			var b := p.bounds(r)
			var span := maxi(b0.size.x, b0.size.y)
			assert_true(b.position.x >= -1 and b.position.y >= -1, "%s r%d near origin" % [p.id, r])
			assert_true(b.end.x <= span + 1 and b.end.y <= span + 1, "%s r%d box" % [p.id, r])


func test_generator_is_seed_reproducible() -> void:
	var lib := PieceLibrary.load_default()
	var a := PieceGenerator.new(lib, 42)
	var b := PieceGenerator.new(lib, 42)
	var c := PieceGenerator.new(lib, 43)
	var sa := PackedInt32Array()
	var sb := PackedInt32Array()
	var sc := PackedInt32Array()
	for i in 200:
		sa.append(a.next())
		sb.append(b.next())
		sc.append(c.next())
	assert_eq(sa, sb, "same seed same sequence")
	assert_ne(sa, sc, "different seed differs")


func test_generator_bags_respect_weights() -> void:
	var lib := PieceLibrary.load_default()
	var bag_size := 0
	for p in lib.pieces:
		bag_size += p.spawn_weight
	var g := PieceGenerator.new(lib, 7)
	for bag in 5:
		var counts := {}
		for i in bag_size:
			var t := g.next()
			counts[t] = counts.get(t, 0) + 1
		for i in lib.count():
			assert_eq(counts.get(i, 0), lib.get_piece(i).spawn_weight, "bag %d piece %d" % [bag, i])


func test_peek_does_not_consume() -> void:
	var lib := PieceLibrary.load_default()
	var g := PieceGenerator.new(lib, 9)
	var p := g.peek(3)
	assert_eq(g.next(), p[0])
	assert_eq(g.next(), p[1])
	assert_eq(g.next(), p[2])
