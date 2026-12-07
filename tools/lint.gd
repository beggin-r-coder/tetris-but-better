extends SceneTree
## Loads every GDScript in the project to surface parse errors.
##   godot --headless --path . -s res://tools/lint.gd

func _initialize() -> void:
	var bad := 0
	var count := 0
	for path in _walk("res://"):
		count += 1
		var s := load(path)
		if s == null:
			bad += 1
			printerr("FAILED ", path)
	print("checked %d scripts, %d failed" % [count, bad])
	quit(1 if bad else 0)


func _walk(dir_path: String) -> PackedStringArray:
	var out := PackedStringArray()
	var d := DirAccess.open(dir_path)
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir_path.path_join(f))
	for sub in d.get_directories():
		if sub.begins_with("."):
			continue
		out.append_array(_walk(dir_path.path_join(sub)))
	return out
