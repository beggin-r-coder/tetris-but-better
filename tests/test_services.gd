extends TestCase

const SaveScript := preload("res://autoload/save_manager.gd")


func test_profile_migration_from_garbage_uses_defaults() -> void:
	var p := SaveScript.migrate("not a dict")
	assert_eq(p["version"], 1)
	assert_eq(p["xp"], 0)
	assert_true((p["unlocked_themes"] as Array).has("aurora"))


func test_profile_migration_sanitizes_types() -> void:
	var p := SaveScript.migrate({
		"xp": -50,
		"high_scores": "oops",
		"lifetime": {"games": 3.0, "lines": "x", "score": 900},
		"unlocked_themes": ["cryo"],
		"unknown_key": 1,
	})
	assert_eq(p["xp"], 0, "negative clamped")
	assert_eq(typeof(p["high_scores"]), TYPE_DICTIONARY, "wrong type replaced")
	assert_eq(p["lifetime"]["games"], 3)
	assert_eq(p["lifetime"]["score"], 900)
	assert_true((p["unlocked_themes"] as Array).has("aurora"), "starter theme always unlocked")
	assert_true((p["unlocked_themes"] as Array).has("optical"), "default theme always unlocked")
	assert_false(p.has("unknown_key"))


func test_atomic_write_and_backup_recovery() -> void:
	var path := "user://test_save_%d.json" % Time.get_ticks_usec()
	assert_true(SaveScript.write_json_atomic(path, {"a": 1}))
	assert_true(SaveScript.write_json_atomic(path, {"a": 2}))
	assert_eq(int(SaveScript.read_json_with_backup(path)["a"]), 2)
	# Corrupt the main file: the backup (previous good save) must load.
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("{ corrupted")
	f.close()
	var data: Variant = SaveScript.read_json_with_backup(path)
	assert_eq(int(data["a"]), 1, "fell back to backup")
	# Both corrupted: null -> caller uses defaults.
	var f2 := FileAccess.open(path + ".bak", FileAccess.WRITE)
	f2.store_string("???")
	f2.close()
	assert_eq(SaveScript.read_json_with_backup(path), null)
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(path + ".bak")


func test_level_curve_is_monotonic() -> void:
	var prev := 0
	for lvl in range(1, 30):
		var need := SaveScript.xp_for_level(lvl)
		assert_true(need >= prev)
		prev = need
		assert_eq(SaveScript.level_for_xp(need), lvl)


func test_achievements_evaluation() -> void:
	var stats := {"mode": "chaos", "shifts": 21, "cascade_lines": 2, "max_cascade": 2,
		"perfect_clears": 1, "quads": 1, "max_combo": 5, "level": 10, "score": 30000}
	var got := Achievements.evaluate(stats, {"lines": 10}, 0)
	for id in ["first_shift", "chain_reaction", "cascade_architect", "perfect_void", "quad",
			"combo_5", "gravity_master", "beyond_horizon", "master_of_chaos"]:
		assert_true(got.has(id), id)
	assert_false(got.has("centurion"))
	assert_false(got.has("sprinter"))
	assert_eq(Achievements.evaluate({}, {}, 0).size(), 0)
	for a in Achievements.LIST:
		assert_true(Icons.has_icon(a["icon"]), "icon for %s" % a["id"])


func test_xp_is_positive() -> void:
	assert_eq(Achievements.xp_for({}, ScoreRules.new()), 1)
	assert_eq(Achievements.xp_for({"score": 1000, "lines": 2}, ScoreRules.new()), 14)


func test_ad_policy_frequency_caps() -> void:
	var p := AdPolicy.new()
	# Never right after launch.
	assert_false(p.on_game_finished(100.0, 60.0, 120.0, false))
	assert_false(p.on_game_finished(200.0, 300.0, 120.0, false), "needs 3 games")
	assert_true(p.on_game_finished(300.0, 400.0, 120.0, false))
	p.mark_shown(300.0)
	assert_false(p.on_game_finished(320.0, 420.0, 120.0, false))
	assert_false(p.on_game_finished(340.0, 440.0, 120.0, false))
	assert_false(p.on_game_finished(360.0, 460.0, 120.0, false), "time cap")
	assert_true(p.on_game_finished(600.0, 700.0, 120.0, false))
	# Never during gameplay or after a short failed attempt.
	var q := AdPolicy.new()
	q.min_games_between = 1
	assert_false(q.on_game_finished(1000.0, 1000.0, 120.0, true))
	assert_false(q.on_game_finished(1000.0, 1000.0, 10.0, false))
	q.ads_removed = true
	assert_false(q.on_game_finished(5000.0, 5000.0, 120.0, false))


func test_rewarded_continue_never_in_competitive() -> void:
	var cfg := GameModeConfig.new()
	cfg.competitive = true
	assert_false(AdPolicy.can_offer_rewarded_continue(cfg))
	cfg.competitive = false
	assert_true(AdPolicy.can_offer_rewarded_continue(cfg))


func test_monetization_fails_gracefully() -> void:
	var m := MonetizationService.MockProvider.new()
	var results := []
	m.rewarded_completed.connect(func(id: String, ok: bool) -> void: results.append(ok))
	m.request_rewarded("theme_trial")
	assert_eq(results, [false], "no consent -> no reward")
	m.consent = MonetizationService.Consent.GRANTED
	m.online = false
	m.request_rewarded("theme_trial")
	assert_eq(results[1], false, "offline -> no reward")
	m.online = true
	m.request_rewarded("theme_trial")
	assert_eq(results[2], true)
	m.purchase("remove_ads")
	assert_true(m.policy.ads_removed)


func test_mode_and_theme_resources_load() -> void:
	for id in ["shift", "zen", "time_attack", "daily", "chaos"]:
		var cfg := load("res://resources/modes/%s.tres" % id) as GameModeConfig
		assert_true(cfg != null, "mode %s" % id)
		assert_eq(String(cfg.id), id)
	for id in ["optical", "aurora", "obsidian", "cryo", "inferno", "matrix", "sakura", "cosmos", "chromium"]:
		var t := load("res://resources/themes/%s.tres" % id) as ThemeDefinition
		assert_true(t != null, "theme %s" % id)
		assert_eq(t.piece_colors.size(), 8)
	var zen := load("res://resources/modes/zen.tres") as GameModeConfig
	assert_true(zen.reset_on_top_out)
	assert_false(zen.competitive)
	var ta := load("res://resources/modes/time_attack.tres") as GameModeConfig
	assert_eq(ta.time_limit_ms, 120000)


func test_daily_seed_is_stable_per_day() -> void:
	var a := hash("gravity-shift-daily-2026-12-07") & 0x7FFFFFFF
	var b := hash("gravity-shift-daily-2026-12-07") & 0x7FFFFFFF
	var c := hash("gravity-shift-daily-2026-12-08") & 0x7FFFFFFF
	assert_eq(a, b)
	assert_ne(a, c)


func test_performance_governor_drops_only_after_sustained_overrun() -> void:
	var g := PerformanceGovernor.new()
	g.target_fps = 60
	var drops := 0
	for i in 600:  # 10 s at a healthy 60 fps
		if g.feed(1.0 / 60.0):
			drops += 1
	assert_eq(drops, 0, "healthy frames never drop quality")
	# Pause / app-switch spikes are ignored.
	assert_false(g.feed(2.0))
	# Sustained 40 fps (25 ms > 16.7 ms * 1.2) drops after warm-up + two windows.
	g = PerformanceGovernor.new()
	g.target_fps = 60
	var frames_to_drop := -1
	for i in 400:
		if g.feed(0.025):
			frames_to_drop = i
			break
	assert_true(frames_to_drop > 0, "sustained overrun drops quality")
	assert_true(frames_to_drop >= 270, "needs two full windows, got %d" % frames_to_drop)


func test_block_material_roles_share_one_shader() -> void:
	var t := load("res://resources/themes/optical.tres") as ThemeDefinition
	var locked := BlockAtlas.make_material(t, 2, BlockAtlas.Role.LOCKED)
	var ghost := BlockAtlas.make_material(t, 2, BlockAtlas.Role.GHOST)
	var dying := BlockAtlas.make_material(t, 2, BlockAtlas.Role.DYING)
	assert_true(locked.shader == ghost.shader and ghost.shader == dying.shader, "one shared shader")
	assert_true(bool(ghost.get_shader_parameter("ghost")), "ghost role")
	assert_false(bool(locked.get_shader_parameter("ghost")))
	assert_eq(float(dying.get_shader_parameter("clear_intensity")), 1.0, "dying role uses destruction mode")
	assert_eq(float(locked.get_shader_parameter("glass_opacity")), t.glass_opacity)
	var low := BlockAtlas.make_material(t, 0, BlockAtlas.Role.LOCKED)
	assert_eq(float(low.get_shader_parameter("iridescence_strength")), 0.0, "low quality drops iridescence")


func test_energize_encoding() -> void:
	var c := BlockAtlas.energize(Color(0.2, 0.4, 0.6, 1.0), 0.5)
	assert_eq(c.a, 1.5, "alpha above 1 carries energy")
	assert_true(is_equal_approx(BlockAtlas.energize(Color(1, 1, 1, 0.4), 0.0).a, 0.4), "no energy keeps the fade")
	assert_eq(BlockAtlas.energize(Color.WHITE, 9.0).a, 3.0, "energy clamped")
