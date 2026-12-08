class_name GlassStructure
extends Control
## Hero sculpture for the title screen: a cluster of optical-glass cubes,
## projected in software and painter-sorted, so it needs no 3D scene.
##
## Behaviour cycle (calm, never busy):
##   float  - drifts up and down, slowly turning.
##   shift  - every few seconds it tumbles a quarter turn (a gravity shift).
##   split  - now and then the cubes drift apart, spin a little, and click
##            back together with a soft overshoot.
## It casts a soft shadow on an imaginary floor, and responds to touch:
## dragging spins it (with inertia), a tap splits it apart.

const CUBES: Array[Vector3] = [
	Vector3(0, 0, 0), Vector3(0, -1, 0), Vector3(0, -2, 0), Vector3(1, -2, 0),
	Vector3(-1, 0, 0), Vector3(-1, 1, 0), Vector3(0, 0, 1),
]
const QUADS := [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]
const CUBE_SCALE := 0.9            # small gaps between cubes read as separate crystals
const SPLIT_PERIOD := 11.0
const SPLIT_S := 2.4

var spin := 0.0
var reduced_motion := false
var _t := 0.0
var _tumble_from := 0.0
var _tumble_t0 := -10.0
var _split_t0 := -100.0
var _spin_vel := 0.0
var _dragging := false
var _drag_dist := 0.0
var _press_glow := 0.0
var _colors: Array[Color] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	reduced_motion = bool(SettingsManager.get_value(&"reduced_motion"))
	_split_t0 = 4.0 - SPLIT_PERIOD   # first split a few seconds in
	_load_colors()
	ThemeManager.theme_changed.connect(func(_t2: ThemeDefinition) -> void: _load_colors())


func _load_colors() -> void:
	_colors.clear()
	var pal: PackedColorArray = ThemeManager.current.piece_colors if ThemeManager.current != null else PackedColorArray()
	var picks := [0, 0, 1, 1, 5, 4, 2]   # aquamarine, amethyst, emerald, sapphire, rose
	for i in CUBES.size():
		if pal.size() > picks[i]:
			_colors.append(pal[picks[i]])
		else:
			_colors.append(ThemeManager.accent())


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_dragging = true
			_drag_dist = 0.0
			_press_glow = 1.0
		else:
			_dragging = false
			if _drag_dist < 12.0:
				split()
	elif event is InputEventMouseMotion and _dragging:
		_drag_dist += absf(event.relative.x)
		var d: float = event.relative.x * 0.01
		spin += d
		_spin_vel = d / maxf(get_process_delta_time(), 0.001)


func split() -> void:
	if _t - _split_t0 > SPLIT_S:
		_split_t0 = _t


func _process(delta: float) -> void:
	_t += delta
	var base_speed := 0.12 if reduced_motion else 0.3
	if not _dragging:
		_spin_vel = lerpf(_spin_vel, 0.0, 1.0 - exp(-delta * 2.5))
		spin += (base_speed + _spin_vel) * delta
	_press_glow = maxf(0.0, _press_glow - delta * 1.6)
	if not reduced_motion:
		if _t - _tumble_t0 > 5.0:
			_tumble_from = _tumble_angle()
			_tumble_t0 = _t
		if _t - _split_t0 > SPLIT_PERIOD:
			_split_t0 = _t
	queue_redraw()


func _tumble_angle() -> float:
	if _tumble_t0 < 0.0:
		return 0.0
	var k := clampf((_t - _tumble_t0) / 0.9, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - k, 3.0) + 0.06 * sin(PI * clampf((k - 0.6) / 0.4, 0.0, 1.0))
	return _tumble_from + e * PI * 0.5


## 0 = assembled, 1 = fully separated. Ease out apart, soft click back.
func _split_amount() -> float:
	var k := (_t - _split_t0) / SPLIT_S
	if k <= 0.0 or k >= 1.0 or reduced_motion:
		return 0.0
	if k < 0.4:
		var a := k / 0.4
		return 1.0 - pow(1.0 - a, 3.0)
	if k < 0.55:
		return 1.0
	var b := (k - 0.55) / 0.45
	# Return with a slight overshoot so the reassembly "clicks".
	return 1.0 - (b * b * (3.0 - 2.0 * b)) - 0.06 * sin(PI * b) * b


func _draw() -> void:
	var float_y := sin(_t * 1.1) * 8.0
	var center := size * 0.5 + Vector2(0, float_y - size.y * 0.04)
	var unit := minf(size.x, size.y) * 0.13
	var ry := spin
	var rz := _tumble_angle()
	var rx := -0.52
	var split_k := _split_amount()
	var light := Vector3(-0.45, -0.8, -0.45).normalized()
	var view_h := (light + Vector3(0, 0, -1)).normalized()
	var pivot := Vector3(0, -0.5, 0.5)

	# Soft floor shadow: tighter and darker when the sculpture is low.
	var shadow_c := Vector2(size.x * 0.5, size.y * 0.5 + unit * 2.9)
	var lift := (float_y + 8.0) / 16.0
	var sw := unit * (2.6 + split_k * 0.6) * (1.0 - lift * 0.1)
	for i in 6:
		var f := 1.0 - float(i) / 6.0
		draw_set_transform(shadow_c, 0.0, Vector2(1.0, 0.22))
		draw_circle(Vector2.ZERO, sw * (0.45 + 0.55 * (1.0 - f)), Color(0, 0, 0, 0.12 * f * (1.0 - lift * 0.3)))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var glow_c := ThemeManager.accent()
	glow_c.a = 0.012 + 0.05 * _press_glow
	draw_set_transform(shadow_c, 0.0, Vector2(1.0, 0.18))
	draw_circle(Vector2.ZERO, sw * 0.7, glow_c)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var faces: Array = []
	for ci in CUBES.size():
		var offset := CUBES[ci] - pivot
		# Separation: push outward from the centre with a per-cube twist.
		var dir := offset.normalized() if offset.length() > 0.01 else Vector3(0, 0, 1)
		var cube_center := offset + dir * split_k * 0.75
		var twist := split_k * (0.6 if ci % 2 == 0 else -0.6)
		var verts: Array[Vector3] = []
		for i in 8:
			var corner := Vector3((i & 1), ((i >> 1) & 1), ((i >> 2) & 1)) - Vector3(0.5, 0.5, 0.5)
			corner *= CUBE_SCALE
			corner = _rot(corner, twist * 0.5, twist, 0.0)
			verts.append(_rot(cube_center + corner, rx, ry, rz))
		for q in QUADS:
			var a: Vector3 = verts[q[0]]
			var b: Vector3 = verts[q[1]]
			var c: Vector3 = verts[q[2]]
			var d: Vector3 = verts[q[3]]
			var n := (b - a).cross(d - a).normalized()
			faces.append({"p": [a, b, c, d], "n": n, "z": (a.z + b.z + c.z + d.z) * 0.25, "ci": ci})
	faces.sort_custom(func(f1: Dictionary, f2: Dictionary) -> bool: return f1["z"] > f2["z"])

	for f in faces:
		var pts := PackedVector2Array()
		for v in f["p"]:
			pts.append(_project(v, center, unit))
		var n: Vector3 = f["n"]
		var facing := n.z < 0.0
		var col: Color = _colors[f["ci"]] if f["ci"] < _colors.size() else ThemeManager.accent()
		var hi := col.lerp(Color.WHITE, 0.72)
		var lum := clampf(-n.dot(light), 0.0, 1.0)
		var spec := pow(clampf(-n.dot(view_h), 0.0, 1.0), 18.0)
		var fres := pow(1.0 - absf(n.z), 2.0)
		# Body: absorption-tinted glass, lighter towards the lit corner.
		var deep := Color(col.r * col.r * 0.6, col.g * col.g * 0.6, col.b * col.b * 0.6)
		var body := deep.lerp(col, 0.35 + 0.5 * lum)
		body = body.lerp(hi, spec * 0.6 + fres * 0.12 + _press_glow * 0.08)
		var alpha := (0.62 + 0.2 * fres) if facing else 0.16
		var c0 := body.lerp(hi, 0.18)
		c0.a = alpha
		var c1 := body
		c1.a = alpha
		var c2 := body.darkened(0.25)
		c2.a = alpha * 0.9
		draw_polygon(pts, PackedColorArray([c0, c1, c2, c1]))
		if facing:
			# Softbox reflection: an inset sheen strip near the lit edge.
			if spec > 0.05 or lum > 0.6:
				var ctr := (pts[0] + pts[1] + pts[2] + pts[3]) * 0.25
				var sheen := PackedVector2Array()
				for i in [0, 1]:
					sheen.append(pts[i].lerp(ctr, 0.25))
				for i in [1, 0]:
					sheen.append(pts[i].lerp(ctr, 0.45))
				var sc := Color(1, 1, 1, 0.08 + 0.22 * spec)
				draw_polygon(sheen, PackedColorArray([sc, sc, Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.0)]))
			# Polished rim: bright on lit faces, a darker inner groove.
			var edge := hi
			edge.a = 0.55 + 0.4 * lum
			var closed := pts.duplicate()
			closed.append(pts[0])
			draw_polyline(closed, edge, 1.8, true)
			var ctr2 := (pts[0] + pts[1] + pts[2] + pts[3]) * 0.25
			var inner := PackedVector2Array()
			for p in pts:
				inner.append(p.lerp(ctr2, 0.14))
			inner.append(inner[0])
			var groove := col.lerp(Color.WHITE, 0.3)
			groove.a = 0.18 + 0.18 * lum
			draw_polyline(inner, groove, 1.0, true)
		else:
			var back := col
			back.a = 0.22
			var closed2 := pts.duplicate()
			closed2.append(pts[0])
			draw_polyline(closed2, back, 1.0, true)


func _rot(v: Vector3, rx: float, ry: float, rz: float) -> Vector3:
	var p := v
	p = Vector3(p.x * cos(rz) - p.y * sin(rz), p.x * sin(rz) + p.y * cos(rz), p.z)
	p = Vector3(p.x * cos(ry) + p.z * sin(ry), p.y, -p.x * sin(ry) + p.z * cos(ry))
	p = Vector3(p.x, p.y * cos(rx) - p.z * sin(rx), p.y * sin(rx) + p.z * cos(rx))
	return p


func _project(v: Vector3, center: Vector2, unit: float) -> Vector2:
	var persp := 9.0 / (9.0 + v.z)
	return center + Vector2(v.x, v.y) * unit * persp
