class_name Gravity
extends RefCounted
## Central definition of gravity directions and coordinate frames.
##
## Three coordinate spaces exist in GRAVITY//SHIFT:
##  * Logical board coordinates (x, y): the authoritative storage frame. Never
##    changes when gravity shifts.
##  * Gravity-relative coordinates (u, v): the frame the player sees. v always
##    increases towards the current floor and u towards the player's right.
##    All piece movement, rotation, kicks and line detection happen here.
##  * Screen coordinates: relative coordinates scaled by cell size, plus any
##    purely visual animation transforms.
##
## Orientation k (0..3) is the number of clockwise quarter turns the arena has
## been rotated on screen. The logical gravity vector for orientation k is the
## screen "down" vector rotated back by k quarter turns.

enum Dir { DOWN = 0, RIGHT = 1, UP = 2, LEFT = 3 }

const NAMES: PackedStringArray = ["DOWN", "RIGHT", "UP", "LEFT"]
const VECTORS: Array[Vector2i] = [Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0)]


static func normalize(k: int) -> int:
	return ((k % 4) + 4) % 4


## Logical grid-space gravity vector for orientation k.
static func vector(k: int) -> Vector2i:
	return VECTORS[normalize(k)]


static func dir_name(k: int) -> String:
	return NAMES[normalize(k)]


## Logical -> gravity-relative. Applies k clockwise quarter turns.
static func to_rel(k: int, p: Vector2i, n: int) -> Vector2i:
	var q := p
	for i in normalize(k):
		q = Vector2i(n - 1 - q.y, q.x)
	return q


## Gravity-relative -> logical. Applies k counter-clockwise quarter turns.
static func to_logical(k: int, p: Vector2i, n: int) -> Vector2i:
	var q := p
	for i in normalize(k):
		q = Vector2i(q.y, n - 1 - q.x)
	return q


## Continuous version used only by presentation: rotates a logical cell
## position (in cell units, cell centre at +0.5) about the arena centre by an
## arbitrary angle in radians (clockwise on screen, y-down).
static func rotate_about_center(p: Vector2, angle: float, n: int) -> Vector2:
	var c := Vector2(n, n) * 0.5
	return (p - c).rotated(angle) + c


## Screen rotation (radians) of the arena for orientation k.
static func screen_angle(k: int) -> float:
	return float(k) * PI * 0.5


## Minimal signed quarter-turn delta from a to b, in -1..2 (2 = half turn).
static func quarter_delta(a: int, b: int) -> int:
	var d := normalize(b - a)
	return -1 if d == 3 else d
