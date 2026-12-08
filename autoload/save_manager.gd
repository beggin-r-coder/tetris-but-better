extends Node
## Versioned local persistence for player progress. Writes are atomic
## (temp file + rename) and keep a backup; corrupted saves fall back to the
## backup and then to safe defaults.

signal profile_changed

const PATH := "user://profile.json"
const SCHEMA_VERSION := 1

var profile: Dictionary = {}
var _dirty := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	profile = load_profile()


static func default_profile() -> Dictionary:
	return {
		"version": SCHEMA_VERSION,
		"xp": 0,
		"high_scores": {},
		"best_stats": {},
		"lifetime": {
			"games": 0, "score": 0, "lines": 0, "pieces": 0, "shifts": 0,
			"perfect_clears": 0, "max_combo": 0, "max_cascade": 0, "play_ms": 0,
			"cascade_lines": 0, "quads": 0,
		},
		"achievements": {},
		"unlocked_themes": ["optical", "aurora"],
		"daily": {},
		"tutorial": {"seen_controls": false, "seen_gravity": false},
	}


# --- Profile API -----------------------------------------------------------

func load_profile() -> Dictionary:
	var data: Variant = read_json_with_backup(PATH)
	return migrate(data)


## Validates and upgrades any loaded data into the current schema.
static func migrate(data: Variant) -> Dictionary:
	var base := default_profile()
	if typeof(data) != TYPE_DICTIONARY:
		return base
	var d: Dictionary = data
	var version := int(d.get("version", 0))
	if version > SCHEMA_VERSION:
		push_warning("Save from a newer version; loading known fields only")
	for key in base:
		if not d.has(key):
			continue
		var expected := typeof(base[key])
		var got := typeof(d[key])
		if expected == TYPE_INT and (got == TYPE_FLOAT or got == TYPE_INT):
			base[key] = maxi(0, int(d[key]))
		elif expected == got:
			if expected == TYPE_DICTIONARY and key == "lifetime":
				for lk in base["lifetime"]:
					if d[key].has(lk):
						base["lifetime"][lk] = maxi(0, int(d[key][lk]))
			else:
				base[key] = d[key]
	for default_theme in ["optical", "aurora"]:
		if not (base["unlocked_themes"] as Array).has(default_theme):
			(base["unlocked_themes"] as Array).append(default_theme)
	base["version"] = SCHEMA_VERSION
	return base


func save_profile() -> void:
	_dirty = false
	write_json_atomic(PATH, profile)


func mark_dirty() -> void:
	_dirty = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if _dirty:
			save_profile()


func high_score(mode_id: String) -> int:
	return int(profile["high_scores"].get(mode_id, 0))


func player_level() -> int:
	return level_for_xp(int(profile["xp"]))


static func level_for_xp(xp: int) -> int:
	# Level n requires 250 * n * (n - 1) / 2 * 1.0 XP (gentle quadratic curve).
	var lvl := 1
	while xp >= xp_for_level(lvl + 1) and lvl < 99:
		lvl += 1
	return lvl


static func xp_for_level(lvl: int) -> int:
	return 125 * lvl * (lvl - 1)


func set_daily_result(key: String, score: int) -> bool:
	var prev := int(profile["daily"].get(key, -1))
	if score > prev:
		profile["daily"][key] = score
		return true
	return false


## Records a finished session. Returns a summary used by the results screen.
func record_session(stats: Dictionary, xp_gain: int) -> Dictionary:
	var mode: String = stats.get("mode", "shift")
	var score := int(stats.get("score", 0))
	var prev_best := high_score(mode)
	var is_best := score > prev_best
	if is_best:
		profile["high_scores"][mode] = score
		profile["best_stats"][mode] = stats.duplicate()
	var lt: Dictionary = profile["lifetime"]
	lt["games"] += 1
	lt["score"] += score
	lt["lines"] += int(stats.get("lines", 0))
	lt["pieces"] += int(stats.get("pieces", 0))
	lt["shifts"] += int(stats.get("shifts", 0))
	lt["perfect_clears"] += int(stats.get("perfect_clears", 0))
	lt["cascade_lines"] += int(stats.get("cascade_lines", 0))
	lt["quads"] += int(stats.get("quads", 0))
	lt["play_ms"] += int(stats.get("duration_ms", 0))
	lt["max_combo"] = maxi(lt["max_combo"], int(stats.get("max_combo", 0)))
	lt["max_cascade"] = maxi(lt["max_cascade"], int(stats.get("max_cascade", 0)))
	var old_level := player_level()
	profile["xp"] = int(profile["xp"]) + xp_gain
	var new_level := player_level()
	save_profile()
	profile_changed.emit()
	return {
		"previous_best": prev_best,
		"is_best": is_best and score > 0,
		"xp_gain": xp_gain,
		"old_level": old_level,
		"new_level": new_level,
	}


func unlock_achievement(id: String) -> bool:
	if profile["achievements"].has(id):
		return false
	profile["achievements"][id] = Time.get_unix_time_from_system()
	mark_dirty()
	return true


func reset_tutorial() -> void:
	profile["tutorial"] = {"seen_controls": false, "seen_gravity": false}
	save_profile()


# --- Low-level JSON IO -------------------------------------------------------

static func write_json_atomic(path: String, data: Variant) -> bool:
	var text := JSON.stringify(data, "\t")
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("Save failed: cannot open %s (%s)" % [tmp, error_string(FileAccess.get_open_error())])
		return false
	f.store_string(text)
	f.flush()
	f.close()
	# Keep the previous good file as a backup, then swap in the new one.
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(path, path + ".bak")
	var err := DirAccess.rename_absolute(tmp, path)
	if err != OK:
		push_error("Save failed: rename %s" % error_string(err))
		return false
	return true


static func read_json_with_backup(path: String) -> Variant:
	for candidate in [path, path + ".bak"]:
		if not FileAccess.file_exists(candidate):
			continue
		var text := FileAccess.get_file_as_string(candidate)
		var json := JSON.new()
		if json.parse(text) == OK and typeof(json.data) == TYPE_DICTIONARY:
			return json.data
		push_warning("Corrupted save %s; trying backup" % candidate)
	return null
