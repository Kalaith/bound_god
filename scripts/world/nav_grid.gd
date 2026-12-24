extends RefCounted
## Where people can stand and how they get there. A cell is standable when it
## and the cell above are passable and the cell below is a solid floor. Points
## live in an AStar3D keyed by the voxel index; edits reconnect only the
## columns around them. Pure data: no nodes, no physics.
const Registry = preload("res://scripts/world/block_registry.gd")

const HORIZONTAL: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1),
]
const CLIMB_COST: float = 0.5
## A worn path's cost to stand on, against 1 for any other ground.
const PATH_WEIGHT: float = 0.85

var world: RefCounted
## The worn path block, looked up when the graph is built.
var _path_block: int = -1
var astar := AStar3D.new()
## Paths found this tick, reset by the sim; agents over the cap wait.
var paths_this_tick: int = 0
var path_cap: int = 12
## Whether the graph has been edited since it was last built whole.
var _touched: bool = true


func _init(target: RefCounted) -> void:
	world = target


## Feet go on opaque solid blocks: not bushes, leaves, fences or beds.
func is_floor(cell: Vector3i) -> bool:
	var block: int = world.get_block(cell)
	return Registry.solid[block] == 1 and Registry.opaque[block] == 1


func is_clear(cell: Vector3i) -> bool:
	return world.in_bounds(cell) and Registry.passable[world.get_block(cell)] == 1


func standable(cell: Vector3i) -> bool:
	return is_clear(cell) and is_clear(cell + Vector3i.UP) and is_floor(cell + Vector3i.DOWN)


func is_walkable(cell: Vector3i) -> bool:
	return astar.has_point(world.index_of(cell)) if world.in_bounds(cell) else false


## A graph as `build` would leave it, without the work when it already is
## (a save rebuilds every region's, and most have not changed since the last).
func settle() -> void:
	if _touched:
		build()


## Full build from the grid with flat index arithmetic: GDScript call
## overhead dominates here, so the hot loops avoid helper functions. Points
## are added and linked in ascending index order, and a point's links in
## HORIZONTAL order: AStar3D breaks ties between equal paths by that order, so
## changing it would change who walks where.
func build() -> void:
	_touched = false
	_path_block = Registry.id("path")
	astar.clear()
	var size: Vector3i = world.size
	var stride_z: int = size.x
	var stride_y: int = size.x * size.z
	var blocks: PackedByteArray = world.blocks
	var clear := PackedByteArray()
	var floor := PackedByteArray()
	clear.resize(256)
	floor.resize(256)
	for id in range(Registry.passable.size()):
		clear[id] = Registry.passable[id]
		floor[id] = 1 if Registry.solid[id] == 1 and Registry.opaque[id] == 1 else 0
	var stand := PackedByteArray()
	stand.resize(blocks.size())
	var points: PackedInt32Array = _standing_places(blocks, clear, floor, stand, stride_y)
	if points.size() > astar.get_point_capacity():
		astar.reserve_space(points.size())
	for index in points:
		var rest: int = index % stride_y
		astar.add_point(index, Vector3(rest % stride_z, index / stride_y, rest / stride_z),
			PATH_WEIGHT if blocks[index - stride_y] == _path_block else 1.0)
	var last_x: int = size.x - 1
	var last_z: int = size.z - 1
	var last_y: int = size.y - 2
	for index in points:
		var y: int = index / stride_y
		var rest: int = index - y * stride_y
		var x: int = rest % stride_z
		var z: int = rest / stride_z
		var inner: bool = x > 0 and z > 0 and x < last_x and z < last_z
		for direction in HORIZONTAL:
			var dx: int = direction.x
			var dz: int = direction.y * stride_z
			if not inner and (x + dx < 0 or x + dx > last_x or z + direction.y < 0 or z + direction.y > last_z):
				continue
			# A column has at most one standing place within a step of this
			# one, since each needs a floor under it and two clear cells.
			var other: int = index + dx + dz
			var top: int = index
			if stand[other] == 0:
				if y < last_y and stand[other + stride_y] == 1:
					# Climbing needs headroom here, dropping needs it there.
					if clear[blocks[index + 2 * stride_y]] == 0:
						continue
					other += stride_y
					top += stride_y
				elif y > 1 and stand[other - stride_y] == 1:
					if clear[blocks[other + stride_y]] == 0:
						continue
					other -= stride_y
				else:
					continue
			# Diagonals need both sides open.
			if dx != 0 and dz != 0 and (clear[blocks[top + dx]] == 0 or clear[blocks[top + dx + stride_y]] == 0 \
					or clear[blocks[top + dz]] == 0 or clear[blocks[top + dz + stride_y]] == 0):
				continue
			astar.connect_points(index, other, false)


## Every standable index in ascending order, marked in `stand` too. The grid
## is read eight cells at a time: open sky and unbroken stone or earth, which
## are most of a world, are passed over a word at a time.
func _standing_places(blocks: PackedByteArray, clear: PackedByteArray, floor: PackedByteArray, stand: PackedByteArray, stride_y: int) -> PackedInt32Array:
	var points := PackedInt32Array()
	var end: int = blocks.size() - stride_y
	if stride_y % 8 != 0:
		for index in range(stride_y, end):
			if clear[blocks[index]] == 1 and floor[blocks[index - stride_y]] == 1 and clear[blocks[index + stride_y]] == 1:
				stand[index] = 1
				points.append(index)
		return points
	var words: PackedInt64Array = blocks.to_int64_array()
	var stone: int = Registry.id("stone") * 0x0101010101010101
	var dirt: int = Registry.id("dirt") * 0x0101010101010101
	var layer: int = stride_y / 8
	for word in range(layer, end / 8):
		var here: int = words[word]
		if here == stone or here == dirt or words[word - layer] == 0:
			continue
		for index in range(word * 8, word * 8 + 8):
			if clear[blocks[index]] == 1 and floor[blocks[index - stride_y]] == 1 and clear[blocks[index + stride_y]] == 1:
				stand[index] = 1
				points.append(index)
	return points


func _add_column(x: int, z: int, y_low: int, y_high: int) -> void:
	for y in range(maxi(y_low, 1), mini(y_high, world.size.y - 2) + 1):
		var cell := Vector3i(x, y, z)
		var id: int = world.index_of(cell)
		var stand: bool = standable(cell)
		if stand and not astar.has_point(id):
			astar.add_point(id, Vector3(x, y, z), _weight(cell))
		elif not stand and astar.has_point(id):
			astar.remove_point(id)


## Standing on a worn path costs a little less, so routes drift onto paths.
func _weight(cell: Vector3i) -> float:
	return PATH_WEIGHT if world.get_block(cell + Vector3i.DOWN) == _path_block else 1.0


## After the ground under a standing place changes (grass worn to path).
func set_ground_weight(ground: Vector3i) -> void:
	var id: int = world.index_of(ground + Vector3i.UP)
	if world.in_bounds(ground + Vector3i.UP) and astar.has_point(id):
		_touched = true
		astar.set_point_weight_scale(id, _weight(ground + Vector3i.UP))


func _connect_column(x: int, z: int, y_low: int, y_high: int) -> void:
	for y in range(maxi(y_low, 1), mini(y_high, world.size.y - 2) + 1):
		var cell := Vector3i(x, y, z)
		var id: int = world.index_of(cell)
		if not astar.has_point(id):
			continue
		for direction in HORIZONTAL:
			for dy in [0, 1, -1]:
				var other := Vector3i(x + direction.x, y + dy, z + direction.y)
				if not world.in_bounds(other):
					continue
				var other_id: int = world.index_of(other)
				if not astar.has_point(other_id) or not _can_step(cell, other):
					continue
				if not astar.are_points_connected(id, other_id, false):
					astar.connect_points(id, other_id, false)
				break


## Headroom for climbing and dropping; diagonals need both sides open.
## Steps are at most one block up or down, so every move can be walked back:
## nobody drops into a pit they cannot climb out of.
func _can_step(from: Vector3i, to: Vector3i) -> bool:
	var top: int = maxi(from.y, to.y)
	if to.y > from.y and not is_clear(from + Vector3i(0, 2, 0)):
		return false
	if to.y < from.y:
		for y in range(to.y, from.y + 2):
			if not is_clear(Vector3i(to.x, y, to.z)):
				return false
	if from.x != to.x and from.z != to.z:
		for side in [Vector3i(to.x, top, from.z), Vector3i(from.x, top, to.z)]:
			if not is_clear(side) or not is_clear(side + Vector3i.UP):
				return false
	return true


## Recompute standability around edited cells and reconnect those points.
func update_cells(edits: Array) -> void:
	var relevant: Array = []
	for cell in edits:
		if _matters(cell):
			relevant.append(cell)
	if relevant.is_empty():
		return
	_touched = true
	var columns: Dictionary = {}
	for cell in relevant:
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				var key := Vector2i(cell.x + dx, cell.z + dz)
				var span: Vector2i = columns.get(key, Vector2i(cell.y, cell.y))
				columns[key] = Vector2i(mini(span.x, cell.y), maxi(span.y, cell.y))
	for key in columns:
		if key.x < 0 or key.y < 0 or key.x >= world.size.x or key.y >= world.size.z:
			continue
		_add_column(key.x, key.y, columns[key].x - 3, columns[key].y + 3)
	for key in columns:
		if key.x < 0 or key.y < 0 or key.x >= world.size.x or key.y >= world.size.z:
			continue
		var span: Vector2i = columns[key]
		for y in range(maxi(span.x - 4, 1), mini(span.y + 4, world.size.y - 2) + 1):
			var id: int = world.index_of(Vector3i(key.x, y, key.y))
			if astar.has_point(id):
				for other in astar.get_point_connections(id):
					astar.disconnect_points(id, other, false)
		_connect_column(key.x, key.y, span.x - 4, span.y + 4)
	# Neighbours outside the rebuilt block still need their links back in.
	var ring: Dictionary = {}
	for key in columns:
		for direction in HORIZONTAL:
			var outer: Vector2i = key + direction
			if not columns.has(outer):
				ring[outer] = columns[key]
	for key in ring:
		if key.x >= 0 and key.y >= 0 and key.x < world.size.x and key.y < world.size.z:
			_connect_column(key.x, key.y, ring[key].x - 4, ring[key].y + 4)


## Whether an edit at `cell` can change the graph. Standability reads a
## cell and the ones above and below it; a step's headroom and a diagonal's
## sides read at most two above the lower end. So only points within one
## column of the edit, from two below it to one above, can change: with none
## there before or after (a leaf high in a crown), nothing does.
func _matters(cell: Vector3i) -> bool:
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for y in range(cell.y - 2, cell.y + 2):
				var other := Vector3i(cell.x + dx, y, cell.z + dz)
				if world.in_bounds(other) and (astar.has_point(world.index_of(other)) or standable(other)):
					return true
	return false


## Cells from `from` (exclusive) to `to` (inclusive), or [] when unreachable.
func find_path(from: Vector3i, to: Vector3i) -> Array[Vector3i]:
	var result: Array[Vector3i] = []
	if not is_walkable(from) or not is_walkable(to):
		return result
	paths_this_tick += 1
	var ids: PackedInt64Array = astar.get_id_path(world.index_of(from), world.index_of(to))
	for i in range(1, ids.size()):
		result.append(world.cell_of(ids[i]))
	return result


func can_path() -> bool:
	return paths_this_tick < path_cap


## Closest standable cell to `cell` within `radius` cells, or (-1,-1,-1).
func nearest_walkable(cell: Vector3i, radius: int) -> Vector3i:
	if is_walkable(cell):
		return cell
	var best := Vector3i(-1, -1, -1)
	var best_distance: float = INF
	for dz in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var x: int = cell.x + dx
			var z: int = cell.z + dz
			if x < 0 or z < 0 or x >= world.size.x or z >= world.size.z:
				continue
			for dy in range(-4, 5):
				var other := Vector3i(x, cell.y + dy, z)
				if not is_walkable(other):
					continue
				var distance: float = Vector2(dx, dz).length() + absf(dy) * 0.5
				if distance < best_distance or (distance == best_distance and world.index_of(other) < world.index_of(best)):
					best_distance = distance
					best = other
	return best


## A standable cell on the surface of a column, or (-1,-1,-1).
func surface(x: int, z: int) -> Vector3i:
	var top: int = world.top_solid_y(x, z)
	if top < 0:
		return Vector3i(-1, -1, -1)
	return nearest_walkable(Vector3i(x, top + 1, z), 2)


func move_cost(from: Vector3i, to: Vector3i) -> float:
	var flat: float = 1.41 if from.x != to.x and from.z != to.z else 1.0
	return flat + (CLIMB_COST if to.y > from.y else 0.0)
