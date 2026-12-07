extends SceneTree
## Development capture tool: loads a scene, runs it for a while (optionally
## auto-playing), and saves screenshots. Requires a display (e.g. Xvfb).
##   godot --path . -s res://tools/capture.gd -- --scene=gameplay --mode=shift \
##         --frames=240 --out=/tmp/shot.png [--autoplay] [--shots=60,120,240]

var _args := {}
var _frame := 0
var _shots: PackedInt32Array = PackedInt32Array()
var _rng := RandomNumberGenerator.new()


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			_args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_rng.seed = int(_args.get("seed", "3"))
	_start.call_deferred()


func _start() -> void:
	if _args.has("xp"):
		root.get_node("SaveManager").profile["xp"] = int(_args["xp"])
	var scene: String = _args.get("scene", "gameplay")
	var paths := {
		"gameplay": "res://scenes/gameplay/gameplay.tscn",
		"menu": "res://scenes/main_menu/main_menu.tscn",
		"boot": "res://scenes/boot/boot.tscn",
	}
	if _args.has("settings"):
		for kv in String(_args["settings"]).split(","):
			var p := kv.split(":")
			var v: Variant = p[1]
			if p[1] == "true" or p[1] == "false":
				v = p[1] == "true"
			elif p[1].is_valid_float() and p[1].contains("."):
				v = p[1].to_float()
			elif p[1].is_valid_int():
				v = p[1].to_int()
			root.get_node("SettingsManager").set_value(StringName(p[0]), v)
	root.get_node("SceneManager").params = {"mode": _args.get("mode", "shift"), "screen": _args.get("screen", "home")}
	for s in String(_args.get("shots", _args.get("frames", "120"))).split(","):
		_shots.append(s.to_int())
	change_scene_to_file(paths.get(scene, scene))


func _process(_delta: float) -> bool:
	if _shots.is_empty():
		return false
	_frame += 1
	var cs := current_scene
	if _args.has("autoplay") and cs != null and cs.get("session") != null:
		var s: GameSession = cs.session
		if not s.is_finished() and s.state == GameSession.State.ACTIVE and _frame % 9 == 0:
			var cmds := [GameCommand.MOVE_LEFT, GameCommand.MOVE_RIGHT, GameCommand.ROTATE_CW]
			s.queue_command(cmds[_rng.randi_range(0, 2)])
			if _rng.randf() < float(_args.get("drop_rate", "0.18")):
				s.queue_command(GameCommand.HARD_DROP)
	if _args.has("topout_at") and cs != null and _frame == int(_args["topout_at"]):
		var st: GameSession = cs.session
		st.pieces_until_shift = 99
		for v in 4:
			for u in st.board.size:
				if u % 2 == 0:
					st.board.set_rel(u, v, 3)
		st.queue_command(GameCommand.HARD_DROP)
	if _args.has("shift_at") and cs != null and _frame == int(_args["shift_at"]):
		var s2: GameSession = cs.session
		s2.debug_force_shift()
		s2.queue_command(GameCommand.HARD_DROP)
	if _args.has("ui") and cs != null and _frame == int(_args.get("ui_frame", "60")):
		cs.call(String(_args["ui"]))
	if _shots.has(_frame):
		var img := root.get_texture().get_image()
		var out: String = _args.get("out", "/tmp/shot.png")
		if _shots.size() > 1:
			out = out.get_basename() + "_%d.png" % _frame
		img.save_png(out)
		print("saved ", out)
	if _frame >= _shots[_shots.size() - 1]:
		quit()
	return false
