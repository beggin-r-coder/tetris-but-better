class_name Backdrop
extends ColorRect
## Full-screen animated background plus sparse ambient particles defined by
## the active theme. Detail scales with the graphics quality preset.

var _mat: ShaderMaterial
var _t := 0.0
var _pulse := 0.0
var intensity := 0.0
var quality := 2
var reduced_motion := false
var _motes: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _ambient: int = 1
var _accent := Color.WHITE


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://assets/shaders/background.gdshader")
	material = _mat
	_rng.seed = 7
	apply_theme(ThemeManager.current, SettingsManager.quality())
	ThemeManager.theme_changed.connect(func(t: ThemeDefinition) -> void: apply_theme(t, SettingsManager.quality()))
	resized.connect(_on_resized)
	_on_resized()


func apply_theme(t: ThemeDefinition, q: int) -> void:
	quality = q
	reduced_motion = bool(SettingsManager.get_value(&"reduced_motion"))
	_mat.set_shader_parameter("color_top", t.background_top)
	_mat.set_shader_parameter("color_bottom", t.background_bottom)
	_mat.set_shader_parameter("accent", t.accent)
	_mat.set_shader_parameter("accent2", t.accent2)
	_mat.set_shader_parameter("detail", [0.0, 1.0, 2.0, 2.0][clampi(q, 0, 3)])
	_ambient = t.ambient
	_accent = t.accent
	_build_motes()


func _on_resized() -> void:
	if size.y > 0:
		_mat.set_shader_parameter("aspect", size.x / size.y)
	_build_motes()


func _build_motes() -> void:
	_motes.clear()
	if _ambient == ThemeDefinition.Ambient.NONE or quality == 0 or size.x <= 0:
		return
	var count: int = [0, 10, 18, 28][clampi(quality, 0, 3)]
	for i in count:
		_motes.append(_new_mote(true))


func _new_mote(anywhere: bool) -> Dictionary:
	var y := _rng.randf() * size.y if anywhere else size.y + 10.0
	var vy := -_rng.randf_range(8, 26)
	var vx := _rng.randf_range(-6, 6)
	match _ambient:
		ThemeDefinition.Ambient.SNOW, ThemeDefinition.Ambient.PETALS:
			vy = _rng.randf_range(12, 34)
			if not anywhere:
				y = -10.0
		ThemeDefinition.Ambient.CODE:
			vy = _rng.randf_range(30, 70)
			vx = 0
			if not anywhere:
				y = -10.0
		ThemeDefinition.Ambient.STARS:
			vy = 0
			vx = 0
	return {"p": Vector2(_rng.randf() * size.x, y), "v": Vector2(vx, vy), "s": _rng.randf_range(1.2, 3.4), "ph": _rng.randf() * TAU}


func shift_pulse() -> void:
	_pulse = 1.0


func _process(delta: float) -> void:
	_t += delta * (0.4 if reduced_motion else 1.0)
	_pulse = maxf(0.0, _pulse - delta * 1.3)
	_mat.set_shader_parameter("time_s", _t)
	_mat.set_shader_parameter("pulse", _pulse)
	_mat.set_shader_parameter("intensity", intensity)
	for m in _motes:
		m["p"] += m["v"] * delta
		var p: Vector2 = m["p"]
		if p.y < -12 or p.y > size.y + 12 or p.x < -12 or p.x > size.x + 12:
			var nm := _new_mote(false)
			m["p"] = nm["p"]
			m["v"] = nm["v"]
	if not _motes.is_empty():
		queue_redraw()


func _draw() -> void:
	for m in _motes:
		var tw := 0.5 + 0.5 * sin(_t * 1.7 + float(m["ph"]))
		var c := _accent
		match _ambient:
			ThemeDefinition.Ambient.EMBERS:
				c = Color(1.0, 0.55, 0.2)
			ThemeDefinition.Ambient.SNOW:
				c = Color(0.9, 0.97, 1.0)
			ThemeDefinition.Ambient.PETALS:
				c = Color(1.0, 0.75, 0.86)
		c.a = 0.06 + 0.16 * tw  # dust is felt more than seen
		var p: Vector2 = m["p"]
		var s: float = m["s"]
		if _ambient == ThemeDefinition.Ambient.CODE:
			draw_rect(Rect2(p, Vector2(2, 9)), c)
		elif _ambient == ThemeDefinition.Ambient.PETALS:
			draw_set_transform(p, _t + float(m["ph"]), Vector2(1.6, 0.8))
			draw_circle(Vector2.ZERO, s, c)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			draw_circle(p, s * (0.6 + 0.4 * tw), c)
