class_name PieceDefinition
extends Resource
## Data definition of a single piece shape. Rotation states are derived from
## `cells` and `pivot2` (the rotation pivot in doubled cell units, so pivots on
## cell centres or cell corners are both representable with integers).

@export var id: StringName = &""
@export var display_name: String = ""
## Cells of rotation state 0, in local coordinates (y down).
@export var cells: Array[Vector2i] = []
## Rotation pivot * 2. A pivot at the centre of cell (1,1) is (3,3); a pivot on
## the corner between cells is an even pair such as (2,2).
@export var pivot2: Vector2i = Vector2i(3, 3)
## Palette slot used by themes (0..7).
@export_range(0, 7) var color_slot: int = 0
## Number of copies of this piece in one randomiser bag (0 = never dealt).
@export_range(0, 8) var spawn_weight: int = 1
@export var can_rotate: bool = true
## Reserved for future functional pieces (e.g. "bomb", "anchor").
@export var special: StringName = &""

var _rotations: Array = []


## Returns the 4 rotation states (Array[Array[Vector2i]]), computed lazily.
func get_rotations() -> Array:
	if _rotations.is_empty():
		_rotations = _compute_rotations()
	return _rotations


func get_cells(rotation: int) -> Array[Vector2i]:
	var rots := get_rotations()
	var out: Array[Vector2i] = []
	out.assign(rots[((rotation % 4) + 4) % 4])
	return out


func _compute_rotations() -> Array:
	var states: Array = []
	var current: Array[Vector2i] = cells.duplicate()
	for r in 4:
		states.append(current.duplicate())
		var next_state: Array[Vector2i] = []
		for c in current:
			# Clockwise on screen (y down): relative (x, y) -> (-y, x)
			var center2 := c * 2 + Vector2i.ONE
			var rel := center2 - pivot2
			var rotated := Vector2i(-rel.y, rel.x)
			var nc2 := pivot2 + rotated - Vector2i.ONE
			next_state.append(Vector2i(nc2.x / 2, nc2.y / 2))
		current = next_state
	return states


## Bounding box (min, max inclusive) of a rotation state.
func bounds(rotation: int) -> Rect2i:
	var cs := get_cells(rotation)
	var mn := Vector2i(1 << 20, 1 << 20)
	var mx := Vector2i(-(1 << 20), -(1 << 20))
	for c in cs:
		mn = Vector2i(mini(mn.x, c.x), mini(mn.y, c.y))
		mx = Vector2i(maxi(mx.x, c.x), maxi(mx.y, c.y))
	return Rect2i(mn, mx - mn + Vector2i.ONE)


func is_valid() -> bool:
	if cells.is_empty() or id == &"":
		return false
	# Pivot must produce integer cells: centre (odd,odd) or corner (even,even).
	if (pivot2.x + pivot2.y) % 2 != 0:
		return false
	# Cells must be unique and 4-connected.
	var seen := {}
	for c in cells:
		if seen.has(c):
			return false
		seen[c] = true
	var stack: Array[Vector2i] = [cells[0]]
	var visited := {cells[0]: true}
	while not stack.is_empty():
		var c: Vector2i = stack.pop_back()
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var nc: Vector2i = c + d
			if seen.has(nc) and not visited.has(nc):
				visited[nc] = true
				stack.append(nc)
	return visited.size() == cells.size()
