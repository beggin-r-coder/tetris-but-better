class_name RotationResolver
extends RefCounted
## Gravity-relative wall kicks. Because the active piece lives in the
## gravity-relative frame, "up" kicks always push against the current gravity
## and left/right kicks are always relative to the player's screen, in every
## gravity direction.

# Kick offsets tried in order for a clockwise rotation; mirrored for CCW.
const KICKS_CW: Array[Vector2i] = [
	Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0),
	Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, -1),
	Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, -2),
]

# Ceiling kicks: only considered when the rotated piece would poke above the
# top edge (e.g. rotating a freshly spawned Beam). They never apply elsewhere,
# so they cannot be used to tunnel downward through the stack.
const CEILING_KICKS: Array[Vector2i] = [
	Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(-1, 2),
]


class Result:
	var success: bool = false
	var rotation: int = 0
	var position: Vector2i = Vector2i.ZERO
	var kick: Vector2i = Vector2i.ZERO


## Attempts to rotate `piece` by `dir` (+1 = clockwise, -1 = counter-clockwise).
static func try_rotate(board: BoardModel, piece: ActivePiece, dir: int) -> Result:
	var res := Result.new()
	if not piece.definition.can_rotate:
		return res
	var new_rot := ((piece.rotation + dir) % 4 + 4) % 4
	for k in KICKS_CW:
		var offset := k if dir > 0 else Vector2i(-k.x, k.y)
		var pos := piece.position + offset
		if board.fits(piece.cells_at(pos, new_rot)):
			res.success = true
			res.rotation = new_rot
			res.position = pos
			res.kick = offset
			return res
	var min_v := 1 << 20
	for c in piece.cells_at(piece.position, new_rot):
		min_v = mini(min_v, c.y)
	if min_v >= 0:
		return res
	for k in CEILING_KICKS:
		var offset := k if dir > 0 else Vector2i(-k.x, k.y)
		var pos := piece.position + offset
		if board.fits(piece.cells_at(pos, new_rot)):
			res.success = true
			res.rotation = new_rot
			res.position = pos
			res.kick = offset
			return res
	return res
