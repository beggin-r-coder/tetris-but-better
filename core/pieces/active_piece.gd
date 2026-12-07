class_name ActivePiece
extends RefCounted
## The piece currently under player control. Lives entirely in
## gravity-relative coordinates (gravity never changes while a piece is active).

var type_id: int
var definition: PieceDefinition
var rotation: int = 0
var position: Vector2i = Vector2i.ZERO


func _init(p_type: int, p_def: PieceDefinition) -> void:
	type_id = p_type
	definition = p_def


func copy() -> ActivePiece:
	var p := ActivePiece.new(type_id, definition)
	p.rotation = rotation
	p.position = position
	return p


func cells() -> Array[Vector2i]:
	return cells_at(position, rotation)


func cells_at(pos: Vector2i, rot: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c in definition.get_cells(rot):
		out.append(c + pos)
	return out


## Rotation pivot in relative cell units (cell centres at +0.5).
func pivot_rel() -> Vector2:
	return Vector2(position) + Vector2(definition.pivot2) * 0.5
