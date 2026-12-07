class_name BoardModel
extends RefCounted
## Authoritative square grid. Stores only gameplay data: 0 = empty, >0 = the
## colour slot (+1) of the locked cell. Storage is in logical coordinates; all
## gameplay queries go through the gravity-relative accessors which use
## precomputed index maps (one per orientation).

var size: int
var orientation: int = 0
var cells: PackedInt32Array

# _rel_maps[k][v * size + u] -> logical flat index
var _rel_maps: Array[PackedInt32Array] = []


func _init(board_size: int = 12) -> void:
	size = board_size
	cells = PackedInt32Array()
	cells.resize(size * size)
	cells.fill(0)
	_build_maps()


func _build_maps() -> void:
	_rel_maps.clear()
	for k in 4:
		var map := PackedInt32Array()
		map.resize(size * size)
		for v in size:
			for u in size:
				var l := Gravity.to_logical(k, Vector2i(u, v), size)
				map[v * size + u] = l.y * size + l.x
		_rel_maps.append(map)


func clone() -> BoardModel:
	var b := BoardModel.new(size)
	b.cells = cells.duplicate()
	b.orientation = orientation
	return b


func clear() -> void:
	cells.fill(0)


# --- Logical access -------------------------------------------------------

func index_of(p: Vector2i) -> int:
	return p.y * size + p.x


func pos_of(index: int) -> Vector2i:
	return Vector2i(index % size, index / size)


func get_logical(p: Vector2i) -> int:
	return cells[p.y * size + p.x]


func set_logical(p: Vector2i, value: int) -> void:
	cells[p.y * size + p.x] = value


# --- Gravity-relative access ---------------------------------------------

func is_inside(u: int, v: int) -> bool:
	return u >= 0 and v >= 0 and u < size and v < size


func rel_index(u: int, v: int) -> int:
	return _rel_maps[orientation][v * size + u]


func get_rel(u: int, v: int) -> int:
	return cells[_rel_maps[orientation][v * size + u]]


func set_rel(u: int, v: int, value: int) -> void:
	cells[_rel_maps[orientation][v * size + u]] = value


func is_free_rel(u: int, v: int) -> bool:
	return is_inside(u, v) and cells[_rel_maps[orientation][v * size + u]] == 0


## True if every cell in the list (relative coordinates) is inside and free.
func fits(rel_cells: Array[Vector2i]) -> bool:
	var map := _rel_maps[orientation]
	for c in rel_cells:
		if c.x < 0 or c.y < 0 or c.x >= size or c.y >= size:
			return false
		if cells[map[c.y * size + c.x]] != 0:
			return false
	return true


func is_rel_row_full(v: int) -> bool:
	var map := _rel_maps[orientation]
	var base := v * size
	for u in size:
		if cells[map[base + u]] == 0:
			return false
	return true


func full_rel_rows() -> PackedInt32Array:
	var rows := PackedInt32Array()
	for v in size:
		if is_rel_row_full(v):
			rows.append(v)
	return rows


func occupied_count() -> int:
	var n := 0
	for c in cells:
		if c != 0:
			n += 1
	return n


func is_empty() -> bool:
	for c in cells:
		if c != 0:
			return false
	return true


## Height of the tallest relative column (number of rows from the floor up to
## and including the highest occupied cell).
func stack_height_rel() -> int:
	for v in size:
		var map := _rel_maps[orientation]
		var base := v * size
		for u in size:
			if cells[map[base + u]] != 0:
				return size - v
	return 0


## Debug/test helper: rows of relative space as strings ('.' empty, '#' filled).
func to_rel_strings() -> PackedStringArray:
	var out := PackedStringArray()
	for v in size:
		var s := ""
		for u in size:
			s += "#" if get_rel(u, v) != 0 else "."
		out.append(s)
	return out


## Test helper: fill relative space from strings ('.' empty, any other char is
## colour slot 1, digits 1-9 use that slot).
func load_rel_strings(rows: PackedStringArray) -> void:
	clear()
	var offset := size - rows.size()
	for r in rows.size():
		var line: String = rows[r]
		for u in mini(line.length(), size):
			var ch := line[u]
			if ch == ".":
				continue
			var val := 1
			if ch.is_valid_int():
				val = maxi(1, ch.to_int())
			set_rel(u, r + offset, val)
