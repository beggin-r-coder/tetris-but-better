class_name EffectsLayer
extends Node2D
## Pooled, allocation-light particle and flash system. All particles are
## emitted as one triangle array per frame (a single draw call). Purely
## cosmetic: nothing here can affect the simulation.

enum Shape { TRI, SQUARE, DIAMOND, DOT, SPARK, PETAL, STAR, SHARD }

## Irregular glass-shard outlines (Shape.SHARD picks one per particle).
const SHARD_VARIANTS := 6

const MAX_BY_QUALITY: PackedInt32Array = [140, 360, 640, 900]

var quality: int = 2
var max_particles: int = 640
var gravity_px: float = 900.0
var time_scale: float = 1.0

# Structure-of-arrays particle pool.
var _count := 0
var _pos := PackedVector2Array()
var _vel := PackedVector2Array()
var _life := PackedFloat32Array()
var _max_life := PackedFloat32Array()
var _size := PackedFloat32Array()
var _rot := PackedFloat32Array()
var _rot_vel := PackedFloat32Array()
var _color := PackedColorArray()
var _shape := PackedByteArray()
var _grav := PackedFloat32Array()
var _drag := PackedFloat32Array()

# Reused triangle buffers.
var _pts := PackedVector2Array()
var _cols := PackedColorArray()
var _idx := PackedInt32Array()
# Glass shards render with normal blending (they are glass, not light).
var _shard_item: Node2D
var _spts := PackedVector2Array()
var _scols := PackedColorArray()
var _sidx := PackedInt32Array()
var _variant := PackedByteArray()

# Rings, beams and trails: small arrays of dictionaries (few at a time).
var _rings: Array[Dictionary] = []
var _beams: Array[Dictionary] = []
var _trails: Array[Dictionary] = []
var _time := 0.0
var _was_busy := false
var _rng := RandomNumberGenerator.new()

static var _unit_shapes: Array = []
static var _shard_shapes: Array = []


func _ready() -> void:
	_rng.randomize()
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat
	_shard_item = Node2D.new()
	_shard_item.use_parent_material = false
	_shard_item.show_behind_parent = true
	var smat := CanvasItemMaterial.new()
	smat.blend_mode = CanvasItemMaterial.BLEND_MODE_MIX
	_shard_item.material = smat
	add_child(_shard_item)
	_alloc(MAX_BY_QUALITY[MAX_BY_QUALITY.size() - 1])
	if _unit_shapes.is_empty():
		_build_unit_shapes()
	set_quality(quality)


func set_quality(q: int) -> void:
	quality = clampi(q, 0, 3)
	max_particles = MAX_BY_QUALITY[quality]
	_count = mini(_count, max_particles)


func particle_count() -> int:
	return _count


func clear_all() -> void:
	_count = 0
	_rings.clear()
	_beams.clear()
	_trails.clear()
	queue_redraw()


func _alloc(n: int) -> void:
	_pos.resize(n)
	_vel.resize(n)
	_life.resize(n)
	_max_life.resize(n)
	_size.resize(n)
	_rot.resize(n)
	_rot_vel.resize(n)
	_color.resize(n)
	_shape.resize(n)
	_grav.resize(n)
	_drag.resize(n)
	_variant.resize(n)


func _build_unit_shapes() -> void:
	# Unit polygons (fan-triangulated around index 0 where needed).
	_unit_shapes.resize(8)
	_unit_shapes[Shape.TRI] = PackedVector2Array([Vector2(0, -1), Vector2(0.9, 0.7), Vector2(-0.8, 0.6)])
	_unit_shapes[Shape.SQUARE] = PackedVector2Array([Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)])
	_unit_shapes[Shape.DIAMOND] = PackedVector2Array([Vector2(0, -1.6), Vector2(0.45, 0), Vector2(0, 1.6), Vector2(-0.45, 0)])
	var dot := PackedVector2Array()
	for i in 6:
		dot.append(Vector2.from_angle(TAU * i / 6.0))
	_unit_shapes[Shape.DOT] = dot
	_unit_shapes[Shape.SPARK] = PackedVector2Array([Vector2(-2.2, -0.18), Vector2(2.2, -0.18), Vector2(2.2, 0.18), Vector2(-2.2, 0.18)])
	var petal := PackedVector2Array()
	for i in 8:
		var a := TAU * i / 8.0
		petal.append(Vector2(cos(a) * 1.0, sin(a) * 0.55))
	_unit_shapes[Shape.PETAL] = petal
	var star := PackedVector2Array()
	for i in 8:
		var a := TAU * i / 8.0 - PI / 2.0
		var r := 1.2 if i % 2 == 0 else 0.35
		star.append(Vector2(cos(a), sin(a)) * r)
	_unit_shapes[Shape.STAR] = star
	# Angular glass fragments: convex 3-5 sided chips with a long axis.
	var r := RandomNumberGenerator.new()
	r.seed = 1337
	_shard_shapes.clear()
	for v in SHARD_VARIANTS:
		var sides := 3 + v % 3
		var poly := PackedVector2Array()
		var a0 := r.randf() * TAU
		for i in sides:
			var a := a0 + TAU * (float(i) + r.randf_range(-0.25, 0.25)) / float(sides)
			var rad := r.randf_range(0.6, 1.25)
			poly.append(Vector2(cos(a) * rad * 1.35, sin(a) * rad * 0.8))
		_shard_shapes.append(poly)
	_unit_shapes[Shape.SHARD] = _shard_shapes[0]


## Spawns one particle. Returns false when the pool is full.
func emit(pos: Vector2, vel: Vector2, life: float, size: float, color: Color, shape: int,
		grav: float = -1.0, drag: float = 0.6, rot_vel: float = 0.0) -> bool:
	if _count >= max_particles:
		return false
	var i := _count
	_count += 1
	_pos[i] = pos
	_vel[i] = vel
	_life[i] = life
	_max_life[i] = life
	_size[i] = size
	_rot[i] = _rng.randf() * TAU
	_rot_vel[i] = rot_vel if rot_vel != 0.0 else _rng.randf_range(-9.0, 9.0)
	_color[i] = color
	_shape[i] = shape
	_grav[i] = gravity_px if grav < 0.0 else grav
	_drag[i] = drag
	_variant[i] = _rng.randi() % SHARD_VARIANTS
	return true


## Destruction burst for one cleared cell, styled by the theme's shatter type.
func shatter_cell(center: Vector2, cell: float, color: Color, style: int, power: float = 1.0) -> void:
	var budget_scale: float = [0.35, 0.7, 1.0, 1.35][quality]
	var n := int(round((5 + 4 * power) * budget_scale))
	for k in n:
		var dir := Vector2.from_angle(_rng.randf() * TAU)
		var spd := _rng.randf_range(90.0, 340.0) * (0.8 + 0.35 * power)
		var off := Vector2(_rng.randf_range(-0.4, 0.4), _rng.randf_range(-0.4, 0.4)) * cell
		var c := color.lightened(_rng.randf_range(0.0, 0.45))
		c.a = _rng.randf_range(0.55, 0.95)
		var life := _rng.randf_range(0.45, 0.9)
		match style:
			ThemeDefinition.Shatter.PIXELS:
				emit(center + off, dir * spd * 0.6 + Vector2(0, -60), life, cell * _rng.randf_range(0.07, 0.13), c, Shape.SQUARE, -1.0, 1.2, 0.001)
			ThemeDefinition.Shatter.CRYSTAL:
				emit(center + off, dir * spd, life, cell * _rng.randf_range(0.08, 0.16), c.lerp(Color.WHITE, 0.35), Shape.DIAMOND)
			ThemeDefinition.Shatter.ENERGY:
				emit(center + off, dir * spd * 0.5 + Vector2(0, -120), life * 1.2, cell * _rng.randf_range(0.05, 0.1), c, Shape.DOT, 0.0, 1.8)
			ThemeDefinition.Shatter.METAL:
				emit(center + off, dir * spd * 1.2, life * 0.8, cell * _rng.randf_range(0.05, 0.1), c.lerp(Color.WHITE, 0.5), Shape.SPARK, 1400.0, 0.4)
			ThemeDefinition.Shatter.LAVA:
				if k % 2 == 0:
					emit(center + off, dir * spd * 0.4, life * 1.3, cell * _rng.randf_range(0.06, 0.12), c, Shape.DOT, 700.0, 0.8)
				else:
					emit(center + off, Vector2(dir.x * 40, -_rng.randf_range(60, 200)), life * 1.4, cell * 0.05, Color(1.0, 0.75, 0.3, 0.9), Shape.DOT, -80.0, 0.9)
			ThemeDefinition.Shatter.PETALS:
				emit(center + off, dir * spd * 0.45 + Vector2(0, -40), life * 1.8, cell * _rng.randf_range(0.09, 0.15), c, Shape.PETAL, 160.0, 1.6)
			ThemeDefinition.Shatter.STARS:
				emit(center + off, dir * spd * 0.5, life * 1.5, cell * _rng.randf_range(0.06, 0.12), c.lerp(Color.WHITE, 0.4), Shape.STAR, 40.0, 1.4)
			_:
				# Optical glass: angular shards that keep the crystal colour,
				# tumble, decelerate and fade; fine dust follows.
				var shard := color.lerp(Color.WHITE, _rng.randf_range(0.0, 0.25))
				shard.a = _rng.randf_range(0.75, 0.95)
				emit(center + off, dir * spd * 0.85 + Vector2(0, -70), life * 1.1, cell * _rng.randf_range(0.1, 0.22),
					shard, Shape.SHARD, -1.0, 1.4, _rng.randf_range(-11.0, 11.0))
	if style == ThemeDefinition.Shatter.GLASS and quality >= 1:
		for k in int(round((3 + power * 2) * budget_scale)):
			var dc := color.lerp(Color.WHITE, 0.6)
			dc.a = 0.7
			var dd := Vector2.from_angle(_rng.randf() * TAU)
			emit(center, dd * _rng.randf_range(40, 200), _rng.randf_range(0.4, 0.8), cell * _rng.randf_range(0.02, 0.04), dc, Shape.DOT, 120.0, 2.2)
	# A couple of bright sparks for every style.
	if quality >= 1:
		for k in 2:
			var dir := Vector2.from_angle(_rng.randf() * TAU)
			emit(center, dir * _rng.randf_range(250, 520), 0.3, cell * 0.06, color.lerp(Color.WHITE, 0.7), Shape.SPARK, 300.0, 2.0)


func sparks(center: Vector2, color: Color, count: int, speed: float, size: float) -> void:
	var scale: float = [0.4, 0.75, 1.0, 1.3][quality]
	for k in int(count * scale):
		var dir := Vector2.from_angle(_rng.randf() * TAU)
		emit(center, dir * _rng.randf_range(speed * 0.4, speed), _rng.randf_range(0.25, 0.5), size, color, Shape.SPARK, 200.0, 2.5)


## Contact dust when a piece lands (small, fast fading).
func contact(points: PackedVector2Array, color: Color, cell: float) -> void:
	if quality == 0:
		return
	for p in points:
		for k in 2:
			var vx := _rng.randf_range(-120, 120)
			var c := color.lerp(Color.WHITE, 0.4)
			c.a = 0.6
			emit(p, Vector2(vx, _rng.randf_range(-90, -20)), 0.28, cell * 0.05, c, Shape.DOT, 500.0, 2.0)


## Crystal dust: a short, low puff along a contact line (hard-drop impact).
func dust(center: Vector2, color: Color, cell: float, count: int) -> void:
	if quality == 0:
		return
	var scale: float = [0.0, 0.6, 1.0, 1.3][quality]
	for k in int(count * scale):
		var c := color.lerp(Color.WHITE, 0.55)
		c.a = 0.55
		var vx := _rng.randf_range(-1.0, 1.0)
		emit(center + Vector2(vx * cell * 1.2, 0), Vector2(vx * 160.0, _rng.randf_range(-110, -30)), _rng.randf_range(0.25, 0.45),
			cell * _rng.randf_range(0.025, 0.05), c, Shape.DOT, 420.0, 2.4)


func ring(center: Vector2, color: Color, radius: float, duration: float, width: float) -> void:
	if _rings.size() > 12:
		_rings.pop_front()
	_rings.append({"c": center, "col": color, "r": radius, "t0": _time, "d": duration, "w": width})


## Horizontal energy beam across a cleared row (screen rect).
func beam(rect: Rect2, color: Color, duration: float, strength: float) -> void:
	_beams.append({"rect": rect, "col": color, "t0": _time, "d": duration, "s": strength})


## Hard-drop motion trail: a column band per piece column.
func trail(columns: Array[Rect2], color: Color, duration: float, strength: float = 0.55) -> void:
	if _trails.size() > 8:
		_trails.pop_front()
	_trails.append({"rects": columns, "col": color, "t0": _time, "d": duration, "s": strength})


func _process(delta: float) -> void:
	var dt := delta * time_scale
	_time += dt
	var i := 0
	while i < _count:
		_life[i] -= dt
		if _life[i] <= 0.0:
			_kill(i)
			continue
		var v := _vel[i]
		v.y += _grav[i] * dt
		v *= maxf(0.0, 1.0 - _drag[i] * dt)
		_vel[i] = v
		_pos[i] += v * dt
		_rot[i] += _rot_vel[i] * dt
		i += 1
	_rings = _rings.filter(func(r: Dictionary) -> bool: return _time - float(r["t0"]) < float(r["d"]))
	_beams = _beams.filter(func(b: Dictionary) -> bool: return _time - float(b["t0"]) < float(b["d"]))
	_trails = _trails.filter(func(t: Dictionary) -> bool: return _time - float(t["t0"]) < float(t["d"]))
	var busy := _count > 0 or not _rings.is_empty() or not _beams.is_empty() or not _trails.is_empty()
	if busy or _was_busy:
		queue_redraw()  # one extra frame clears the last particles
	_was_busy = busy


func _kill(i: int) -> void:
	var last := _count - 1
	if i != last:
		_pos[i] = _pos[last]
		_vel[i] = _vel[last]
		_life[i] = _life[last]
		_max_life[i] = _max_life[last]
		_size[i] = _size[last]
		_rot[i] = _rot[last]
		_rot_vel[i] = _rot_vel[last]
		_color[i] = _color[last]
		_shape[i] = _shape[last]
		_grav[i] = _grav[last]
		_drag[i] = _drag[last]
		_variant[i] = _variant[last]
	_count -= 1


func _draw() -> void:
	# Trails (under everything).
	for t in _trails:
		var k := clampf((_time - float(t["t0"])) / float(t["d"]), 0.0, 1.0)
		var col: Color = t["col"]
		for r in t["rects"]:
			var rect: Rect2 = r
			var top := Color(col.r, col.g, col.b, 0.0)
			var bottom := Color(col.r, col.g, col.b, float(t.get("s", 0.55)) * (1.0 - k))
			var shrink := rect.size.x * 0.18 * k
			var rr := Rect2(rect.position + Vector2(shrink, rect.size.y * k * 0.6), Vector2(rect.size.x - shrink * 2, rect.size.y * (1.0 - k * 0.6)))
			draw_polygon(PackedVector2Array([rr.position, Vector2(rr.end.x, rr.position.y), rr.end, Vector2(rr.position.x, rr.end.y)]),
				PackedColorArray([top, top, bottom, bottom]))
	# Beams.
	for b in _beams:
		var k := clampf((_time - float(b["t0"])) / float(b["d"]), 0.0, 1.0)
		var rect: Rect2 = b["rect"]
		var col: Color = b["col"]
		var grow := rect.size.y * (0.2 + 1.6 * k)
		var core := Rect2(rect.position.x - 8, rect.get_center().y - grow * 0.5, rect.size.x + 16, grow)
		var a := (1.0 - k) * (1.0 - k) * float(b["s"])
		var edge := Color(col.r, col.g, col.b, 0.0)
		var mid := Color(lerpf(col.r, 1.0, 0.5), lerpf(col.g, 1.0, 0.5), lerpf(col.b, 1.0, 0.5), a)
		var y0 := core.position.y
		var y1 := core.get_center().y
		var y2 := core.end.y
		draw_polygon(PackedVector2Array([Vector2(core.position.x, y0), Vector2(core.end.x, y0), Vector2(core.end.x, y1), Vector2(core.position.x, y1)]),
			PackedColorArray([edge, edge, mid, mid]))
		draw_polygon(PackedVector2Array([Vector2(core.position.x, y1), Vector2(core.end.x, y1), Vector2(core.end.x, y2), Vector2(core.position.x, y2)]),
			PackedColorArray([mid, mid, edge, edge]))
		# Bright core line sweeping outward from the centre.
		var half := rect.size.x * 0.5 * minf(1.0, k * 3.0)
		var cx := rect.get_center().x
		draw_line(Vector2(cx - half, y1), Vector2(cx + half, y1), Color(1, 1, 1, a), 2.0)
	# Rings.
	for r in _rings:
		var k := clampf((_time - float(r["t0"])) / float(r["d"]), 0.0, 1.0)
		var e := 1.0 - pow(1.0 - k, 3.0)
		var col: Color = r["col"]
		col.a *= (1.0 - k)
		draw_arc(r["c"], float(r["r"]) * e, 0.0, TAU, 40, col, float(r["w"]) * (1.0 - k * 0.6), true)
	# Particles: one additive triangle array plus one mix-blend array for
	# glass shards (two draw calls total).
	_spts.clear()
	_scols.clear()
	_sidx.clear()
	if _count == 0:
		_flush_shards()
		return
	_pts.clear()
	_cols.clear()
	_idx.clear()
	for i in _count:
		if _shape[i] == Shape.SHARD:
			_append_shard(i)
			continue
		var shape: PackedVector2Array = _unit_shapes[_shape[i]]
		var lk := _life[i] / _max_life[i]
		var c := _color[i]
		c.a *= minf(1.0, lk * 1.8)
		var s := _size[i] * (0.55 + 0.45 * lk)
		var rot := _rot[i]
		if _shape[i] == Shape.SPARK:
			rot = _vel[i].angle()
		var cs := cos(rot)
		var sn := sin(rot)
		var base := _pts.size()
		var p0 := _pos[i]
		for v in shape:
			_pts.append(p0 + Vector2(v.x * cs - v.y * sn, v.x * sn + v.y * cs) * s)
			_cols.append(c)
		for t in range(1, shape.size() - 1):
			_idx.append(base)
			_idx.append(base + t)
			_idx.append(base + t + 1)
	if not _idx.is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _idx, _pts, _cols)
	_flush_shards()


func _append_shard(i: int) -> void:
	var shape: PackedVector2Array = _shard_shapes[_variant[i]]
	var lk := _life[i] / _max_life[i]
	var c := _color[i]
	c.a *= minf(1.0, lk * 2.2)
	var s := _size[i] * (0.7 + 0.3 * lk)
	var cs := cos(_rot[i])
	var sn := sin(_rot[i])
	var base := _spts.size()
	var p0 := _pos[i]
	# Facet shading: one vertex catches the light (it glints as the shard
	# tumbles), one sits in deep absorption, the rest carry the body colour.
	var hi := c.lerp(Color.WHITE, 0.6 + 0.3 * absf(sn))
	var deep := Color(c.r * c.r * 0.6, c.g * c.g * 0.6, c.b * c.b * 0.6, c.a * 0.9)
	_spts.append(p0)
	_scols.append(c)
	for k in shape.size():
		var v: Vector2 = shape[k]
		_spts.append(p0 + Vector2(v.x * cs - v.y * sn, v.x * sn + v.y * cs) * s)
		_scols.append(hi if k == 0 else (deep if k == 2 else c))
	for k in shape.size():
		_sidx.append(base)
		_sidx.append(base + 1 + k)
		_sidx.append(base + 1 + (k + 1) % shape.size())


func _flush_shards() -> void:
	RenderingServer.canvas_item_clear(_shard_item.get_canvas_item())
	if not _sidx.is_empty():
		RenderingServer.canvas_item_add_triangle_array(_shard_item.get_canvas_item(), _sidx, _spts, _scols)
