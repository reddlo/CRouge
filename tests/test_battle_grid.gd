extends "res://tests/test_case.gd"

const BattleGrid := preload("res://scripts/combat/battle_grid.gd")


func test_bounds_and_obstacles() -> void:
	var grid := BattleGrid.new(4, 3, [Vector2i(1, 1)])
	assert_true(grid.in_bounds(Vector2i(0, 0)))
	assert_true(grid.in_bounds(Vector2i(3, 2)))
	assert_false(grid.in_bounds(Vector2i(4, 0)))
	assert_false(grid.in_bounds(Vector2i(0, -1)))
	assert_true(grid.is_blocked(Vector2i(1, 1)))
	assert_false(grid.is_walkable(Vector2i(1, 1)))
	assert_true(grid.is_walkable(Vector2i(2, 1)))


func test_manhattan_distance() -> void:
	assert_eq(BattleGrid.distance(Vector2i(0, 0), Vector2i(3, 4)), 7)
	assert_eq(BattleGrid.distance(Vector2i(2, 2), Vector2i(2, 2)), 0)


func test_reachable_respects_range() -> void:
	var grid := BattleGrid.new(10, 10)
	var cells := grid.reachable_cells(Vector2i(5, 5), 2, {})
	assert_false(cells.has(Vector2i(5, 5)), "起点不算可到达格")
	assert_eq(cells.get(Vector2i(5, 3)), 2)
	assert_eq(cells.get(Vector2i(6, 6)), 2)
	assert_false(cells.has(Vector2i(5, 2)), "超出移动力")
	assert_eq(cells.size(), 12, "菱形范围 2 内共 12 格")


func test_reachable_goes_around_obstacles_and_units() -> void:
	# 起点 (0,0)，(1,0) 是障碍，(0,1) 有单位：完全被堵死。
	var grid := BattleGrid.new(5, 5, [Vector2i(1, 0)])
	var cells := grid.reachable_cells(Vector2i(0, 0), 4, {Vector2i(0, 1): true})
	assert_true(cells.is_empty(), "四周被障碍与单位堵住时无处可去")
	# 去掉单位后需要绕路：(1,0) 被堵，走到 (2,0) 要绕 (0,1)->(1,1)->(2,1)->(2,0) 共 4 步。
	cells = grid.reachable_cells(Vector2i(0, 0), 4, {})
	assert_eq(cells.get(Vector2i(2, 0)), 4)
	assert_false(cells.has(Vector2i(1, 0)), "障碍格不可停留")


func test_distance_field() -> void:
	var grid := BattleGrid.new(5, 1, [Vector2i(2, 0)])
	var field := grid.distance_field([Vector2i(0, 0)], {})
	assert_eq(field.get(Vector2i(1, 0)), 1)
	assert_false(field.has(Vector2i(3, 0)), "被障碍隔开的格子不可达")
