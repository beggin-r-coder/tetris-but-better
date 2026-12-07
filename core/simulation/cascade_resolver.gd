class_name CascadeResolver
extends RefCounted
## Per-cell gravity settling used after a gravity shift. Every locked cell falls
## along its gravity lane (relative column) until it rests on the floor or on
## another cell. Cells keep their order within a lane, so they never pass
## through each other, and the total number of cells is conserved.


class Result:
	var move_from: PackedInt32Array = PackedInt32Array()
	var move_to: PackedInt32Array = PackedInt32Array()
	## Fall distance (in cells) per move, parallel to move_from/move_to.
	var distances: PackedInt32Array = PackedInt32Array()

	func moved() -> bool:
		return not move_from.is_empty()


static func settle(board: BoardModel) -> Result:
	var res := Result.new()
	var n := board.size
	for u in n:
		var write_v := n - 1
		for read_v in range(n - 1, -1, -1):
			var val := board.get_rel(u, read_v)
			if val == 0:
				continue
			if read_v != write_v:
				res.move_from.append(board.rel_index(u, read_v))
				res.move_to.append(board.rel_index(u, write_v))
				res.distances.append(write_v - read_v)
				board.set_rel(u, write_v, val)
				board.set_rel(u, read_v, 0)
			write_v -= 1
	return res


## Cluster settling: 4-connected groups of occupied cells fall rigidly, one row
## per iteration, until nothing can move. Unlike per-cell settling this
## preserves shapes and holes, so clearing a line can leave groups hanging and
## produce genuine multi-stage chain reactions.
static func settle_clusters(board: BoardModel) -> Result:
	var res := Result.new()
	var n := board.size
	var total := n * n
	# origin[rel flat] = original logical index of the cell currently there.
	var origin := PackedInt32Array()
	origin.resize(total)
	for v in n:
		for u in n:
			origin[v * n + u] = board.rel_index(u, v) if board.get_rel(u, v) != 0 else -1
	var guard := 0
	while guard < n * n:
		guard += 1
		var comp := _label_components(board)
		var comp_count: int = comp[1]
		var labels: PackedInt32Array = comp[0]
		if comp_count == 0:
			break
		var can_fall := PackedByteArray()
		can_fall.resize(comp_count)
		can_fall.fill(1)
		for v in n:
			for u in n:
				var id := labels[v * n + u]
				if id < 0 or can_fall[id] == 0:
					continue
				if v == n - 1:
					can_fall[id] = 0
					continue
				var below := labels[(v + 1) * n + u]
				if below >= 0 and below != id:
					can_fall[id] = 0
		var any := false
		for id in comp_count:
			if can_fall[id] == 1:
				any = true
				break
		if not any:
			break
		# Move falling components down by one, bottom-up to avoid overwrites.
		for v in range(n - 2, -1, -1):
			for u in n:
				var id := labels[v * n + u]
				if id < 0 or can_fall[id] == 0:
					continue
				board.set_rel(u, v + 1, board.get_rel(u, v))
				board.set_rel(u, v, 0)
				origin[(v + 1) * n + u] = origin[v * n + u]
				origin[v * n + u] = -1
	# Emit moves from original to final position.
	for v in n:
		for u in n:
			var o := origin[v * n + u]
			if o < 0:
				continue
			var dest := board.rel_index(u, v)
			if o != dest:
				res.move_from.append(o)
				res.move_to.append(dest)
				# Distance in cells along the lane.
				var op := board.pos_of(o)
				var dp := board.pos_of(dest)
				res.distances.append(absi(op.x - dp.x) + absi(op.y - dp.y))
	return res


## Returns [labels: PackedInt32Array (rel flat -> component id or -1), count].
static func _label_components(board: BoardModel) -> Array:
	var n := board.size
	var labels := PackedInt32Array()
	labels.resize(n * n)
	labels.fill(-1)
	var count := 0
	var stack := PackedInt32Array()
	for start in n * n:
		if labels[start] >= 0:
			continue
		if board.get_rel(start % n, start / n) == 0:
			continue
		labels[start] = count
		stack.append(start)
		while not stack.is_empty():
			var cur := stack[stack.size() - 1]
			stack.remove_at(stack.size() - 1)
			var cu := cur % n
			var cv := cur / n
			for d in 4:
				var nu := cu + (1 if d == 0 else (-1 if d == 1 else 0))
				var nv := cv + (1 if d == 2 else (-1 if d == 3 else 0))
				if nu < 0 or nv < 0 or nu >= n or nv >= n:
					continue
				var ni := nv * n + nu
				if labels[ni] >= 0 or board.get_rel(nu, nv) == 0:
					continue
				labels[ni] = count
				stack.append(ni)
		count += 1
	return [labels, count]
