class_name HexGrid
extends RefCounted
## 尖顶六角格几何：odd-r 偏移坐标，尺寸单位为米。

const SQRT3 := 1.7320508075688772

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
