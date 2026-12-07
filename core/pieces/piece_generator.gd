class_name PieceGenerator
extends RefCounted
## Seeded, deterministic bag randomiser. Each bag contains every piece repeated
## `spawn_weight` times and is shuffled with a seeded PCG32 generator, which
## bounds droughts while preserving configurable probabilities.

var _library: PieceLibrary
var _rng := RandomNumberGenerator.new()
var _bag: PackedInt32Array = PackedInt32Array()
var _queue: PackedInt32Array = PackedInt32Array()
var seed_value: int


func _init(library: PieceLibrary, p_seed: int) -> void:
	_library = library
	seed_value = p_seed
	_rng.seed = p_seed
	_rng.state = 0x2545F4914F6CDD1D ^ p_seed


## Pops the next piece type id.
func next() -> int:
	_fill_queue(1)
	var t := _queue[0]
	_queue.remove_at(0)
	return t


## Returns the upcoming `count` piece ids without consuming them.
func peek(count: int) -> PackedInt32Array:
	_fill_queue(count)
	return _queue.slice(0, count)


## Force a specific piece to come next (debug / puzzle scripting).
func push_front(type_id: int) -> void:
	_queue.insert(0, type_id)


func _fill_queue(count: int) -> void:
	while _queue.size() < count:
		if _bag.is_empty():
			_refill_bag()
		_queue.append(_bag[_bag.size() - 1])
		_bag.remove_at(_bag.size() - 1)


func _refill_bag() -> void:
	_bag.clear()
	for i in _library.count():
		for w in _library.get_piece(i).spawn_weight:
			_bag.append(i)
	assert(not _bag.is_empty(), "Piece library has no spawnable pieces")
	# Fisher-Yates with seeded generator.
	for i in range(_bag.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp := _bag[i]
		_bag[i] = _bag[j]
		_bag[j] = tmp
