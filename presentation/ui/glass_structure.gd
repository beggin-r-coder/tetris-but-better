class_name GlassStructure
extends Control
## Floating glass-cube sculpture for the title screen. Cubes are projected in
## software and painter-sorted, so it needs no 3D scene. The structure slowly
## turns and periodically "shifts gravity": it tumbles a quarter turn.

const CUBES: Array[Vector3] = [
	Vector3(0, 0, 0), Vector3(0, -1, 0), Vector3(0, -2, 0), Vector3(1, -2, 0),
	Vector3(-1, 0, 0), Vector3(-1, 1, 0), Vector3(0, 0, 1),
]

var spin := 0.0
var _t := 0.0
var _tumble := 0.0
var _tumble_from := 0.0
var _tumble_t0 := -10.0
var reduced_motion := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	reduced_motion = bool(SettingsManager.get_value(&"reduced_motion"))


func _process(delta: float) -> void:
	_t += delta
	spin += delta * (0.12 if reduced_motion else 0.35)
	# Every 5 seconds the sculpture tumbles 90 degrees: a gravity shift.
	if not reduced_motion and _t - _tumble_t0 > 5.0:
		_tumble_from = _tumble
		_tumble_t0 = _t
	queue_redraw()


func _tumble_angle() -> float:
	var k := clampf((_t - _tumble_t0) / 0.9, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - k, 3.0) + 0.06 * sin(PI * clampf((k - 0.6) / 0.4, 0.0, 1.0))
	return _tumble_from + e * PI * 0.5 if _tumble_t0 >= 0.0 else 0.0


func _draw() -> void:
	var center := size * 0.5 + Vector2(0, sin(_t * 1.1) * 8.0)
	var unit := minf(size.x, size.y) * 0.13
	var ry := spin
	var rz := _tumble_angle()
	var rx := -0.52
	var faces: Array = []
	var accent := ThemeManager.accent()
	var accent2 := ThemeManager.accent2()
	var violet := ThemeManager.SECONDARY
	var light := Vector3(-0.4, -0.8, -0.5).normalized()
	var pivot := Vector3(0, -0.5, 0.5)
	for ci in CUBES.size():
		var base := CUBES[ci] - pivot
		var verts: Array[Vector3] = []
		for i in 8:
			var v := base + Vector3((i & 1), ((i >> 1) & 1), ((i >> 2) & 1)) - Vector3(0.5, 0.5, 0.5) * 0.0
			verts.append(_rot(v, rx, ry, rz))
		var col: Color = [accent, accent, violet, violet, accent2, accent2, accent][ci]
		var quads := [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]
		for q in quads:
			var a: Vector3 = verts[q[0]]
			var b: Vector3 = verts[q[1]]
			var c: Vector3 = verts[q[2]]
			var d: Vector3 = verts[q[3]]
			var n := (b - a).cross(d - a).normalized()
			var depth := (a.z + b.z + c.z + d.z) * 0.25
			faces.append({"p": [a, b, c, d], "n": n, "z": depth, "col": col})
	faces.sort_custom(func(f1: Dictionary, f2: Dictionary) -> bool: return f1["z"] > f2["z"])
	for f in faces:
		var pts := PackedVector2Array()
		for v in f["p"]:
			pts.append(_project(v, center, unit))
		var n: Vector3 = f["n"]
		var facing := n.z < 0.0
		var lum := clampf(-n.dot(light), 0.0, 1.0)
		var col: Color = f["col"]
		var fill := col.darkened(0.55 - lum * 0.45)
		fill.a = 0.34 if facing else 0.14
		var top := fill.lightened(0.25)
		draw_polygon(pts, PackedColorArray([top, fill, fill.darkened(0.2), fill]))
		var edge := col.lerp(Color.WHITE, 0.35 if facing else 0.0)
		edge.a = 0.95 if facing else 0.3
		pts.append(pts[0])
		draw_polyline(pts, edge, 2.0 if facing else 1.2, true)


func _rot(v: Vector3, rx: float, ry: float, rz: float) -> Vector3:
	var p := v
	p = Vector3(p.x * cos(rz) - p.y * sin(rz), p.x * sin(rz) + p.y * cos(rz), p.z)
	p = Vector3(p.x * cos(ry) + p.z * sin(ry), p.y, -p.x * sin(ry) + p.z * cos(ry))
	p = Vector3(p.x, p.y * cos(rx) - p.z * sin(rx), p.y * sin(rx) + p.z * cos(rx))
	return p


func _project(v: Vector3, center: Vector2, unit: float) -> Vector2:
	var persp := 6.0 / (6.0 + v.z)
	return center + Vector2(v.x, v.y) * unit * persp
