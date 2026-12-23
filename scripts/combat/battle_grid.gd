extends RefCounted
## 战斗网格：尺寸、障碍与寻路。纯数据，可无界面测试。
## 坐标用 Vector2i，x 向右、y 向下；距离用曼哈顿距离（只走上下左右）。

const DIRECTIONS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]

var width: int
var height: int
var _blocked := {}  # Vector2i -> true


func _init(p_width: int, p_height: int, blocked_cells: Array = []) -> void:
	assert(p_width > 0 and p_height > 0, "网格尺寸必须为正")
	width = p_width
	height = p_height
	for c in blocked_cells:
		_blocked[c] = true


func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < width and c.y < height


func is_blocked(c: Vector2i) -> bool:
	return _blocked.has(c)


func is_walkable(c: Vector2i) -> bool:
	return in_bounds(c) and not is_blocked(c)


func blocked_cells() -> Array:
	return _blocked.keys()


static func distance(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


## 从 start 出发最多走 max_steps 步能停留的格子 -> 步数（不含起点）。
## occupied 里的格子既不能经过也不能停留（单位之间不可穿过）。
func reachable_cells(start: Vector2i, max_steps: int, occupied: Dictionary) -> Dictionary:
	var costs := {start: 0}
	var frontier: Array[Vector2i] = [start]
	while not frontier.is_empty():
		var current: Vector2i = frontier.pop_front()
		var cost: int = costs[current]
		if cost >= max_steps:
			continue
		for d in DIRECTIONS:
			var next: Vector2i = current + d
			if costs.has(next) or not is_walkable(next) or occupied.has(next):
				continue
			costs[next] = cost + 1
			frontier.append(next)
	costs.erase(start)
	return costs


## 多源 BFS：每个可走格子到 sources 中最近一格的步数。
## sources 自身记为 0；occupied 里的格子不可经过（sources 例外）。
func distance_field(sources: Array, occupied: Dictionary) -> Dictionary:
	var dist := {}
	var frontier: Array[Vector2i] = []
	for s in sources:
		dist[s] = 0
		frontier.append(s)
	while not frontier.is_empty():
		var current: Vector2i = frontier.pop_front()
		for d in DIRECTIONS:
			var next: Vector2i = current + d
			if dist.has(next) or not is_walkable(next) or occupied.has(next):
				continue
			dist[next] = dist[current] + 1
			frontier.append(next)
	return dist
