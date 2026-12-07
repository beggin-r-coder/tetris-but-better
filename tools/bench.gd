extends SceneTree
## Simulation micro-benchmark (headless):
##   godot --headless --path . -s res://tools/bench.gd

func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var total_steps := 0
	var t0 := Time.get_ticks_usec()
	var worst := 0
	for g in 20:
		var cfg := GameModeConfig.new()
		cfg.settle_mode = g % 2
		var s := GameSession.new(cfg, 100 + g)
		s.start()
		for i in 20000:
			if rng.randf() < 0.1:
				s.queue_command(rng.randi_range(1, 9))
			var a := Time.get_ticks_usec()
			s.step()
			worst = maxi(worst, Time.get_ticks_usec() - a)
			total_steps += 1
			if s.is_finished():
				break
	var el := Time.get_ticks_usec() - t0
	print("steps=%d  avg=%.2f us/step  worst=%d us  (%d ticks per 60Hz frame = %.1f us)" % [
		total_steps, float(el) / total_steps, worst, 4, 4.0 * el / total_steps])
	quit()
