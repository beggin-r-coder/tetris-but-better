extends SceneTree
## Records per-frame wall time during autoplay with forced gravity shifts.
## Headless + uncapped FPS gives CPU cost per frame; with a display it
## includes rendering.
var f := 0
var samples := PackedFloat32Array()
var rng := RandomNumberGenerator.new()
var last := 0
func _initialize() -> void:
	root.get_node("SceneManager").params = {"mode": "shift"}
	(func() -> void: root.get_node("SettingsManager").set_value(&"fps_limit", 0)).call_deferred()
	change_scene_to_file.call_deferred("res://scenes/gameplay/gameplay.tscn")
func _process(_d: float) -> bool:
	f += 1
	var cs := current_scene
	if cs != null and cs.get("session") != null:
		var s: GameSession = cs.session
		if s.state == GameSession.State.ACTIVE and f % 7 == 0:
			s.queue_command([1, 2, 3, 8][rng.randi_range(0, 3)])
		if f % 200 == 0:
			s.debug_force_shift()
	var now := Time.get_ticks_usec()
	if f > 60:
		samples.append((now - last) / 1000.0)
	last = now
	if f >= 1260:
		var arr := Array(samples)
		arr.sort()
		var avg := 0.0
		for x in arr: avg += x
		avg /= arr.size()
		print("frames=%d frame_ms avg=%.3f p50=%.3f p95=%.3f p99=%.3f max=%.3f draw_calls=%d" % [arr.size(), avg, arr[arr.size()/2], arr[int(arr.size()*0.95)], arr[int(arr.size()*0.99)], arr[-1], Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
		quit()
	return false
