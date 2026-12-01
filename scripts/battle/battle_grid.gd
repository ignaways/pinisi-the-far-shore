extends RefCounted
## Flat isometric battle grid: coordinate conversion, pathfinding and ranges.

const TILE_W := 96.0
const TILE_H := 48.0
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var width: int
var height: int
var obstacles: Dictionary = {} # Vector2i -> true (not walkable)
var terrain: Dictionary = {} # Vector2i -> "block" | "water" (drawing only)
var origin: Vector2 = Vector2.ZERO


func _init(w: int = 9, h: int = 9) -> void:
	width = w
	height = h


## Builds the grid from layout rows: "." floor, "#" block, "~" water.
## Row index is y, column index is x.
func load_layout(rows: Array) -> void:
	height = rows.size()
	width = 0
	for r in rows:
		width = maxi(width, String(r).length())
	obstacles.clear()
	terrain.clear()
	for y in height:
		var row: String = rows[y]
		for x in row.length():
			var ch := row[x]
			var c := Vector2i(x, y)
			if ch == "#":
				obstacles[c] = true
				terrain[c] = "block"
			elif ch == "~":
				obstacles[c] = true
				terrain[c] = "water"


func terrain_at(c: Vector2i) -> String:
	return terrain.get(c, "block" if obstacles.has(c) else "floor")


func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < width and c.y < height


func is_obstacle(c: Vector2i) -> bool:
	return obstacles.has(c)


func is_walkable(c: Vector2i) -> bool:
	return in_bounds(c) and not obstacles.has(c)


func grid_to_world(c: Vector2i) -> Vector2:
	return origin + Vector2((c.x - c.y) * TILE_W * 0.5, (c.x + c.y) * TILE_H * 0.5)


func world_to_grid(p: Vector2) -> Vector2i:
	var l := p - origin
	var fx := l.x / (TILE_W * 0.5)
	var fy := l.y / (TILE_H * 0.5)
	return Vector2i(roundi((fx + fy) * 0.5), roundi((fy - fx) * 0.5))


static func distance(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


## Cells reachable within `move` steps. Units may pass through `occupied`
## cells that are not `impassable` (allies), but cannot end their move there.
## Returns Dictionary cell -> step cost. The start cell is always included.
func reachable(start: Vector2i, move: int, impassable: Dictionary, occupied: Dictionary) -> Dictionary:
	var costs := {start: 0}
	var frontier: Array[Vector2i] = [start]
	while not frontier.is_empty():
		var cur: Vector2i = frontier.pop_front()
		var cost: int = costs[cur]
		if cost >= move:
			continue
		for d in DIRS:
			var n: Vector2i = cur + d
			if not is_walkable(n) or impassable.has(n) or costs.has(n):
				continue
			costs[n] = cost + 1
			frontier.append(n)
	var result := {}
	for c in costs:
		if c == start or not occupied.has(c):
			result[c] = costs[c]
	return result


## Shortest path from start to goal (start excluded). Empty if unreachable.
func find_path(start: Vector2i, goal: Vector2i, impassable: Dictionary) -> Array:
	if start == goal:
		return []
	var parents := {start: start}
	var frontier: Array[Vector2i] = [start]
	while not frontier.is_empty():
		var cur: Vector2i = frontier.pop_front()
		if cur == goal:
			break
		for d in DIRS:
			var n: Vector2i = cur + d
			if not is_walkable(n) or impassable.has(n) or parents.has(n):
				continue
			parents[n] = cur
			frontier.append(n)
	if not parents.has(goal):
		return []
	var path: Array = []
	var c: Vector2i = goal
	while c != start:
		path.push_front(c)
		c = parents[c]
	return path


## Multi-source walking distance from `sources` over walkable cells.
func distance_map(sources: Array, impassable: Dictionary) -> Dictionary:
	var dist := {}
	var frontier: Array[Vector2i] = []
	for s in sources:
		dist[s] = 0
		frontier.append(s)
	while not frontier.is_empty():
		var cur: Vector2i = frontier.pop_front()
		for d in DIRS:
			var n: Vector2i = cur + d
			if not is_walkable(n) or impassable.has(n) or dist.has(n):
				continue
			dist[n] = dist[cur] + 1
			frontier.append(n)
	return dist


func cells_in_range(center: Vector2i, rmin: int, rmax: int) -> Array:
	var out: Array = []
	for dy in range(-rmax, rmax + 1):
		for dx in range(-rmax, rmax + 1):
			var d := absi(dx) + absi(dy)
			if d < rmin or d > rmax:
				continue
			var c := center + Vector2i(dx, dy)
			if in_bounds(c):
				out.append(c)
	return out
