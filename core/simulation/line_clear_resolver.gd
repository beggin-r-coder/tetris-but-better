class_name LineClearResolver
extends RefCounted
## Detects and removes completed lines (rows perpendicular to gravity in the
## gravity-relative frame) and compresses the remaining rows along gravity.


class Result:
	## Relative row indices that were cleared (ascending).
	var rows: PackedInt32Array = PackedInt32Array()
	## Logical flat indices of removed cells and their colour values.
	var cleared_indices: PackedInt32Array = PackedInt32Array()
	var cleared_values: PackedInt32Array = PackedInt32Array()
	## Pairs of logical flat indices (from, to) for cells that moved.
	var move_from: PackedInt32Array = PackedInt32Array()
	var move_to: PackedInt32Array = PackedInt32Array()

	func count() -> int:
		return rows.size()


## Clears every full relative row and compresses rows above it towards the
## floor. Cells only move along their own column and never pass through each
## other because whole rows shift together.
static func clear_and_compress(board: BoardModel) -> Result:
	return clear_rows(board, true)


## Clears every full relative row. With `compress` false the rows are removed
## and left empty; a settle pass (CascadeResolver) then decides how cells fall.
static func clear_rows(board: BoardModel, compress: bool) -> Result:
	var res := Result.new()
	var n := board.size
	res.rows = board.full_rel_rows()
	if res.rows.is_empty():
		return res
	var full := {}
	for v in res.rows:
		full[v] = true
		for u in n:
			res.cleared_indices.append(board.rel_index(u, v))
			res.cleared_values.append(board.get_rel(u, v))
			board.set_rel(u, v, 0)
	if not compress:
		return res
	# Compress: walk from the floor upwards, copying surviving rows down.
	var write_v := n - 1
	for read_v in range(n - 1, -1, -1):
		if full.has(read_v):
			continue
		if read_v != write_v:
			for u in n:
				var val := board.get_rel(u, read_v)
				if val != 0:
					res.move_from.append(board.rel_index(u, read_v))
					res.move_to.append(board.rel_index(u, write_v))
				board.set_rel(u, write_v, val)
				board.set_rel(u, read_v, 0)
		write_v -= 1
	return res
