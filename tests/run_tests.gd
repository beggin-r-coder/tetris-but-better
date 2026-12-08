extends SceneTree
## Headless test runner.
##   godot --headless --path . -s res://tests/run_tests.gd
## Optional filter: -- --filter=gravity

const TEST_DIR := "res://tests/"


func _init() -> void:
	var filter := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--filter="):
			filter = arg.substr(9)
	var files := _collect(TEST_DIR)
	files.sort()
	var total := 0
	var failed := 0
	var assertions := 0
	var start := Time.get_ticks_msec()
	for path in files:
		var script: GDScript = load(path)
		if script == null or not script.can_instantiate():
			printerr("Could not load ", path)
			failed += 1
			continue
		var probe: Object = script.new()
		var methods: Array = []
		for m in probe.get_method_list():
			var name: String = m["name"]
			if name.begins_with("test_") and (filter == "" or name.contains(filter) or path.contains(filter)):
				methods.append(name)
		probe = null
		for name in methods:
			total += 1
			var inst: TestCase = script.new()
			inst.call(name)
			assertions += inst.get_assertion_count()
			var fails := inst.get_failures()
			if fails.is_empty():
				print("  PASS  %s::%s" % [path.get_file(), name])
			else:
				failed += 1
				print("  FAIL  %s::%s" % [path.get_file(), name])
				for f in fails:
					print("        - ", f)
	var elapsed := Time.get_ticks_msec() - start
	print("\n%d tests, %d assertions, %d failed (%d ms)" % [total, assertions, failed, elapsed])
	quit(1 if failed > 0 else 0)


func _collect(dir_path: String) -> PackedStringArray:
	var out := PackedStringArray()
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return out
	for f in dir.get_files():
		if f.begins_with("test_") and f.ends_with(".gd") and f != "test_case.gd":
			out.append(dir_path + f)
	return out
