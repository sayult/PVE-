class_name HexGrid
extends RefCounted
## 尖顶六角格几何：odd-r 偏移坐标，尺寸单位为米。
## 同时提供邻接、距离、屏幕坐标反算与最短路径（当前每格代价相同）。

const SQRT3 := 1.7320508075688772
const INVALID_CELL := Vector2i(-1, -1)
const DIRS_EVEN: Array = [
	Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, -1),
	Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, 1),
]
const DIRS_ODD: Array = [
	Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1),
	Vector2i(-1, 0), Vector2i(0, 1), Vector2i(1, 1),
]

var columns: int
var rows: int
var across_flats_m: float
var circumradius_m: float
var board_size_m: Vector2


func _init(p_columns: int, p_rows: int, p_across_flats_m: float) -> void:
	columns = maxi(p_columns, 1)
	rows = maxi(p_rows, 1)
	across_flats_m = maxf(p_across_flats_m, 1.0)
	circumradius_m = across_flats_m / SQRT3
	board_size_m = Vector2(
		across_flats_m * (float(columns) + 0.5),
		circumradius_m * (1.5 * float(rows) + 0.5)
	)


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < columns and cell.y < rows


func cell_center_m(col: int, row: int) -> Vector2:
	var row_shift := 0.5 if (row & 1) == 1 else 0.0
	return Vector2(
		across_flats_m * (float(col) + row_shift + 0.5),
		circumradius_m * (1.5 * float(row) + 1.0)
	)


func cell_corners(center: Vector2, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 6:
		var angle := deg_to_rad(-90.0 + 60.0 * float(i))
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)
	return points


func neighbors(cell: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var directions: Array = DIRS_ODD if (cell.y & 1) == 1 else DIRS_EVEN
	for direction in directions:
		var neighbor_cell: Vector2i = cell + direction
		if in_bounds(neighbor_cell):
			result.append(neighbor_cell)
	return result


func to_axial(cell: Vector2i) -> Vector2i:
	return Vector2i(cell.x - floori(float(cell.y) / 2.0), cell.y)


func distance(a: Vector2i, b: Vector2i) -> int:
	var aq := to_axial(a)
	var bq := to_axial(b)
	return (absi(aq.x - bq.x) + absi(aq.y - bq.y) + absi(aq.x + aq.y - bq.x - bq.y)) / 2


## 世界坐标（米）→ 六角格坐标。结果可能越界，调用方用 in_bounds() 判断。
func world_to_cell(world: Vector2) -> Vector2i:
	var px := (world.x - across_flats_m * 0.5) / across_flats_m
	var py := (world.y - circumradius_m) / (circumradius_m * 1.5)
	var fq := px - py * 0.5
	var fr := py
	var fs := -fq - fr

	var rq := roundi(fq)
	var rr := roundi(fr)
	var rs := roundi(fs)
	var dq := absf(rq - fq)
	var dr := absf(rr - fr)
	var ds := absf(rs - fs)
	if dq > dr and dq > ds:
		rq = -rr - rs
	elif dr > ds:
		rr = -rq - rs

	var cell_row := rr
	var cell_col := rq + floori(float(cell_row) / 2.0)
	return Vector2i(cell_col, cell_row)


## 两格之间的最短路径（包含起点与终点）。
## 传入 TerrainMap 时按进入格子的地形通过代价加权；is_vehicle=true 时跳过载具禁入格。
## 不传地形时保持旧的每格代价相同行为。
func shortest_path(
	start: Vector2i,
	goal: Vector2i,
	terrain_map: TerrainMap = null,
	is_vehicle: bool = false
) -> Array[Vector2i]:
	if not in_bounds(start) or not in_bounds(goal):
		return []
	if start == goal:
		return [start]

	var min_step_cost := 1.0
	if terrain_map != null:
		min_step_cost = maxf(terrain_map.minimum_move_multiplier(), 0.0)

	var open: Array[Vector2i] = [start]
	var came_from: Dictionary = {}
	var g_score: Dictionary = {start: 0.0}
	var f_score: Dictionary = {start: float(distance(start, goal)) * min_step_cost}

	while not open.is_empty():
		var best_index := 0
		var best_cell := open[0]
		for i in range(1, open.size()):
			var candidate := open[i]
			var candidate_f := float(f_score.get(candidate, 1e20))
			var best_f := float(f_score.get(best_cell, 1e20))
			if candidate_f < best_f:
				best_index = i
				best_cell = candidate
			elif candidate_f == best_f:
				var candidate_h := distance(candidate, goal)
				var best_h := distance(best_cell, goal)
				if candidate_h < best_h or (candidate_h == best_h and candidate.y < best_cell.y):
					best_index = i
					best_cell = candidate
		open.remove_at(best_index)

		if best_cell == goal:
			var path: Array[Vector2i] = []
			var node := goal
			while node != start:
				path.append(node)
				node = came_from[node]
			path.append(start)
			path.reverse()
			return path

		var current_g := float(g_score.get(best_cell, 0.0))
		for next_cell in neighbors(best_cell):
			if terrain_map != null and not terrain_map.is_passable(next_cell, is_vehicle):
				continue
			var step_cost := 1.0
			if terrain_map != null:
				step_cost = terrain_map.move_multiplier(next_cell)
			var tentative_g := current_g + step_cost
			if not g_score.has(next_cell) or tentative_g < float(g_score[next_cell]) - 0.000001:
				came_from[next_cell] = best_cell
				g_score[next_cell] = tentative_g
				f_score[next_cell] = tentative_g + float(distance(next_cell, goal)) * min_step_cost
				if not open.has(next_cell):
					open.append(next_cell)
	return []


func cell_to_key(cell: Vector2i) -> String:
	return format_key(cell)


static func format_key(cell: Vector2i) -> String:
	return char(65 + cell.x) + str(cell.y + 1)
