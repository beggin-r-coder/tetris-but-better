extends TestCase


func test_to_rel_and_to_logical_are_inverse() -> void:
	for n in [8, 12]:
		for k in 4:
			for y in n:
				for x in n:
					var p := Vector2i(x, y)
					var r := Gravity.to_rel(k, p, n)
					assert_true(r.x >= 0 and r.y >= 0 and r.x < n and r.y < n, "rel in bounds")
					assert_eq(Gravity.to_logical(k, r, n), p, "inverse k=%d" % k)


func test_gravity_vector_points_to_relative_floor() -> void:
	# Moving one step along the logical gravity vector must increase v by 1
	# and keep u unchanged, for every orientation.
	var n := 12
	for k in 4:
		var g := Gravity.vector(k)
		var p := Vector2i(5, 6)
		var a := Gravity.to_rel(k, p, n)
		var b := Gravity.to_rel(k, p + g, n)
		assert_eq(b - a, Vector2i(0, 1), "gravity k=%d" % k)


func test_screen_rotation_matches_relative_frame() -> void:
	# The continuous visual rotation must agree with the discrete frame.
	var n := 12
	for k in 4:
		for p in [Vector2i(0, 0), Vector2i(3, 9), Vector2i(11, 2)]:
			var centre := Vector2(p) + Vector2(0.5, 0.5)
			var screen := Gravity.rotate_about_center(centre, Gravity.screen_angle(k), n)
			var rel := Gravity.to_rel(k, p, n)
			assert_true(screen.distance_to(Vector2(rel) + Vector2(0.5, 0.5)) < 0.001, "k=%d p=%s" % [k, p])


func test_clockwise_sequence_names() -> void:
	assert_eq(Gravity.dir_name(0), "DOWN")
	assert_eq(Gravity.dir_name(1), "RIGHT")
	assert_eq(Gravity.dir_name(2), "UP")
	assert_eq(Gravity.dir_name(3), "LEFT")
	assert_eq(Gravity.dir_name(4), "DOWN")
	assert_eq(Gravity.dir_name(-1), "LEFT")


func test_quarter_delta() -> void:
	assert_eq(Gravity.quarter_delta(0, 1), 1)
	assert_eq(Gravity.quarter_delta(1, 0), -1)
	assert_eq(Gravity.quarter_delta(0, 3), -1)
	assert_eq(Gravity.quarter_delta(3, 1), 2)
