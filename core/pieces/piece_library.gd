class_name PieceLibrary
extends Resource
## An ordered collection of piece definitions. The index of a definition in
## `pieces` is its runtime type id.

const DEFAULT_PATH := "res://resources/pieces/default_library.tres"

@export var pieces: Array[PieceDefinition] = []


static func load_default() -> PieceLibrary:
	return load(DEFAULT_PATH) as PieceLibrary


func count() -> int:
	return pieces.size()


func get_piece(type_id: int) -> PieceDefinition:
	return pieces[type_id]


func index_of_id(piece_id: StringName) -> int:
	for i in pieces.size():
		if pieces[i].id == piece_id:
			return i
	return -1
