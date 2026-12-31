extends Control
## 地图层：18×14 尖顶六角格网格、地形、道路。
## 单位标注、悬停详情与点选面板由 UnitOverlay 处理。

const GRID_CONFIG_PATH := "res://data/grid.json"
const MAP_DATA_PATH := "res://data/map.json"
## 仅用于 UI 测试的临时放置；单位位置不属于状态生存层。
const DEMO_UNIT_CELL_KEYS := {
	"armor_blank_01": "J10",
	"infantry_blank_01": "K9",
}
const FALLBACK_COLUMNS := 18
const FALLBACK_ROWS := 14
const FALLBACK_ACROSS_FLATS_M := 250.0
const FIT_RATIO := 0.94

const BACKGROUND := Color("#0a0f12")
const CELL_FILL := Color("#5c6249")
const GRID_LINE := Color("#b4b18f")

const FOREST_FILL := Color("#203a2d")
const FOREST_CANOPY := Color("#4b7660")
const FOREST_CANOPY_LIGHT := Color("#608c74")
const FOREST_TRUNK := Color("#80684a")

const HIGHLAND_FILL := Color("#3c352b")
const HIGHLAND_FACE := Color(0.85, 0.72, 0.55, 0.10)
const HIGHLAND_SHADOW := Color("#211c16")
const HIGHLAND_RIDGE := Color("#a38d6c")

const BUILDINGS_FILL := Color("#323c45")
const BUILDING_SHADOW := Color(0.04, 0.07, 0.09, 0.62)
const BUILDING_ROOF := Color("#b9bdb5")
const BUILDING_ROOF_DETAIL := Color("#6f7b83")
const BUILDING_OUTLINE := Color("#1b242a")
const BUILDING_COURTYARD := Color("#2a343b")

const MAIN_ROAD_CASING := Color("#231f17")
const MAIN_ROAD_FILL := Color("#e2c78e")
const SECONDARY_ROAD_CASING := Color("#26231c")
const SECONDARY_ROAD_FILL := Color("#b8a27b")
const MAIN_ROAD_CASING_WIDTH_M := 56.0
const MAIN_ROAD_FILL_WIDTH_M := 34.0
const SECONDARY_ROAD_CASING_WIDTH_M := 42.0
const SECONDARY_ROAD_FILL_WIDTH_M := 20.0

var _grid: HexGrid
var _terrain_cells: Dictionary = {}
var _buildings: Dictionary = {}
var _roads: Array = []
var _overlay: UnitOverlay
var _pixels_per_meter := 0.0
var _board_origin := Vector2.ZERO
var _cell_radius_px := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_window().mode = Window.MODE_MAXIMIZED
	_grid = _load_grid()
	_load_map()
	_add_unit_overlay()
	resized.connect(_update_layout)
	_update_layout()
	_update_layout.call_deferred()


func _add_unit_overlay() -> void:
	var units := UnitRegistry.all_units()
	var placements: Dictionary = {}
	for unit in units:
		if not DEMO_UNIT_CELL_KEYS.has(unit.id):
			continue
		var cell := _parse_cell(str(DEMO_UNIT_CELL_KEYS[unit.id]))
		if _in_bounds(cell):
			placements[unit.id] = cell

	_overlay = UnitOverlay.new()
	_overlay.name = "UnitOverlay"
	_overlay.configure(_grid, units, placements)
	add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _update_layout() -> void:
	if _grid == null or size.x <= 1.0 or size.y <= 1.0:
		return
	_pixels_per_meter = minf(
		size.x / _grid.board_size_m.x,
		size.y / _grid.board_size_m.y
	) * FIT_RATIO
	_board_origin = (size - _grid.board_size_m * _pixels_per_meter) * 0.5
	_cell_radius_px = _grid.circumradius_m * _pixels_per_meter
	if _overlay != null:
		_overlay.update_layout(_board_origin, _pixels_per_meter)
	queue_redraw()


func _load_grid() -> HexGrid:
	if FileAccess.file_exists(GRID_CONFIG_PATH):
		var data = JSON.parse_string(FileAccess.get_file_as_string(GRID_CONFIG_PATH))
		if typeof(data) == TYPE_DICTIONARY:
			return HexGrid.new(
				int(data.get("columns", FALLBACK_COLUMNS)),
				int(data.get("rows", FALLBACK_ROWS)),
				float(data.get("across_flats_m", FALLBACK_ACROSS_FLATS_M))
			)
	push_error("无法读取六角格配置：%s" % GRID_CONFIG_PATH)
	return HexGrid.new(FALLBACK_COLUMNS, FALLBACK_ROWS, FALLBACK_ACROSS_FLATS_M)


func _load_map() -> void:
	_terrain_cells.clear()
	_buildings.clear()
	_roads.clear()
	if not FileAccess.file_exists(MAP_DATA_PATH):
		push_error("无法读取地图数据：%s" % MAP_DATA_PATH)
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(MAP_DATA_PATH))
	if typeof(data) != TYPE_DICTIONARY:
		push_error("地图数据格式错误：%s" % MAP_DATA_PATH)
		return

	var terrain_data = data.get("terrain", {})
	if typeof(terrain_data) == TYPE_DICTIONARY:
		for kind in terrain_data:
			var keys = terrain_data[kind]
			if typeof(keys) != TYPE_ARRAY:
				continue
			for key in keys:
				var cell := _parse_cell(str(key))
				if _in_bounds(cell):
					_terrain_cells[cell] = str(kind)

	var footprint_data = data.get("building_footprints", {})
	if typeof(footprint_data) == TYPE_DICTIONARY:
		for key in footprint_data:
			var cell := _parse_cell(str(key))
			var footprint = footprint_data[key]
			if _in_bounds(cell) and typeof(footprint) == TYPE_DICTIONARY:
				_buildings[cell] = footprint

	var road_data = data.get("roads", {})
	if typeof(road_data) == TYPE_DICTIONARY:
		for kind in road_data:
			var keys = road_data[kind]
			if typeof(keys) != TYPE_ARRAY:
				continue
			var cells: Array[Vector2i] = []
			for key in keys:
				var cell := _parse_cell(str(key))
				if _in_bounds(cell):
					cells.append(cell)
			if cells.size() >= 2:
				_roads.append({"kind": str(kind), "cells": cells})


func _parse_cell(key: String) -> Vector2i:
	var text := key.strip_edges().to_upper()
	if text.length() < 2:
		return Vector2i(-1, -1)
	var col := text.unicode_at(0) - 65
	var row_text := text.substr(1)
	if col < 0 or col > 25 or not row_text.is_valid_int():
		return Vector2i(-1, -1)
	return Vector2i(col, int(row_text) - 1)


func _in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < _grid.columns and cell.y < _grid.rows


func _cell_center_screen(cell: Vector2i, origin: Vector2, pixels_per_meter: float) -> Vector2:
	return origin + _grid.cell_center_m(cell.x, cell.y) * pixels_per_meter


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACKGROUND)
	if _grid == null or _pixels_per_meter <= 0.0:
		return

	_draw_cell_fills(_board_origin, _pixels_per_meter, _cell_radius_px)
	_draw_terrain_marks(_board_origin, _pixels_per_meter, _cell_radius_px)
	_draw_roads(_board_origin, _pixels_per_meter)
	_draw_grid(_board_origin, _pixels_per_meter, _cell_radius_px)


func _draw_cell_fills(origin: Vector2, pixels_per_meter: float, radius_px: float) -> void:
	for row in range(_grid.rows):
		for col in range(_grid.columns):
			var cell := Vector2i(col, row)
			var center := _cell_center_screen(cell, origin, pixels_per_meter)
			var corners := _grid.cell_corners(center, radius_px)
			draw_colored_polygon(corners, _fill_for(str(_terrain_cells.get(cell, ""))))


func _fill_for(kind: String) -> Color:
	match kind:
		"forest":
			return FOREST_FILL
		"highland":
			return HIGHLAND_FILL
		"buildings":
			return BUILDINGS_FILL
		_:
			return CELL_FILL


func _draw_terrain_marks(origin: Vector2, pixels_per_meter: float, radius_px: float) -> void:
	for cell in _terrain_cells:
		var coord: Vector2i = cell
		var kind := str(_terrain_cells[cell])
		var center := _cell_center_screen(coord, origin, pixels_per_meter)
		match kind:
			"forest":
				_draw_forest_tree(center, radius_px)
			"highland":
				_draw_highland_ridge(center, radius_px)
			"buildings":
				var footprint: Dictionary = _buildings.get(coord, {})
				if not footprint.is_empty():
					_draw_building_footprint(center, footprint, pixels_per_meter)


func _draw_forest_tree(center: Vector2, radius_px: float) -> void:
	var positions: Array[Vector2] = [
		Vector2(-0.42, 0.06),
		Vector2(0.10, -0.28),
		Vector2(0.32, 0.20),
	]
	var trunk_width := maxf(radius_px * 0.055, 1.0)
	for offset in positions:
		var p: Vector2 = center + offset * radius_px
		var half_width := radius_px * 0.17
		var base_y := p.y + radius_px * 0.18
		draw_colored_polygon(PackedVector2Array([
			Vector2(p.x - half_width, base_y),
			Vector2(p.x, base_y - radius_px * 0.36),
			Vector2(p.x + half_width, base_y),
		]), FOREST_CANOPY)
		draw_colored_polygon(PackedVector2Array([
			Vector2(p.x - half_width * 0.66, base_y - radius_px * 0.08),
			Vector2(p.x, base_y - radius_px * 0.37),
			Vector2(p.x + half_width * 0.66, base_y - radius_px * 0.08),
		]), FOREST_CANOPY_LIGHT)
		draw_line(
			Vector2(p.x, base_y),
			Vector2(p.x, base_y + radius_px * 0.16),
			FOREST_TRUNK,
			trunk_width,
			true
		)


func _draw_highland_ridge(center: Vector2, radius_px: float) -> void:
	var ridge_width := maxf(radius_px * 0.06, 1.2)
	var first := PackedVector2Array([
		center + Vector2(-0.60, 0.34) * radius_px,
		center + Vector2(-0.28, -0.30) * radius_px,
		center + Vector2(0.02, 0.34) * radius_px,
	])
	var second := PackedVector2Array([
		center + Vector2(-0.08, 0.42) * radius_px,
		center + Vector2(0.25, -0.20) * radius_px,
		center + Vector2(0.60, 0.42) * radius_px,
	])
	draw_colored_polygon(PackedVector2Array([first[0], first[1], first[2]]), HIGHLAND_FACE)
	draw_polyline(first, HIGHLAND_SHADOW, ridge_width * 1.9, true)
	draw_polyline(second, HIGHLAND_SHADOW, ridge_width * 1.9, true)
	draw_polyline(first, HIGHLAND_RIDGE, ridge_width, true)
	draw_polyline(second, HIGHLAND_RIDGE, ridge_width, true)


func _draw_building_footprint(center: Vector2, definition: Dictionary, pixels_per_meter: float) -> void:
	var size_data = definition.get("size_m", [])
	if typeof(size_data) != TYPE_ARRAY or size_data.size() != 2:
		return
	var geometry := _building_geometry(
		str(definition.get("shape", "")),
		float(size_data[0]),
		float(size_data[1]),
		float(definition.get("wing_m", 16.0))
	)
	# 建筑轮廓保持与主路平行/垂直，只允许 90° 的整数倍旋转。
	var rotation_deg := roundf(float(definition.get("rotation_deg", 0.0)) / 90.0) * 90.0
	var rotation := deg_to_rad(rotation_deg)
	var parts: Array = geometry.get("parts", [])
	var holes: Array = geometry.get("holes", [])
	var outlines: Array = geometry.get("outlines", [])
	var details: Array = geometry.get("details", [])
	var edge_width := maxf(1.15, pixels_per_meter * 3.2)
	var detail_width := maxf(0.9, pixels_per_meter * 2.0)

	for part in parts:
		var rect: Rect2 = part
		_fill_local_rect(center + Vector2(2.5, 3.0), rect, rotation, pixels_per_meter, BUILDING_SHADOW)
	for part in parts:
		var rect: Rect2 = part
		_fill_local_rect(center, rect, rotation, pixels_per_meter, BUILDING_ROOF)
	for hole in holes:
		var rect: Rect2 = hole
		_fill_local_rect(center, rect, rotation, pixels_per_meter, BUILDING_COURTYARD)

	for detail in details:
		var local_points: PackedVector2Array = detail
		var screen_points := PackedVector2Array()
		for local in local_points:
			screen_points.append(_local_to_screen(center, local, rotation, pixels_per_meter))
		draw_polyline(screen_points, BUILDING_ROOF_DETAIL, detail_width, true)

	for outline in outlines:
		var local_points: PackedVector2Array = outline
		var screen_points := PackedVector2Array()
		for local in local_points:
			screen_points.append(_local_to_screen(center, local, rotation, pixels_per_meter))
		if not screen_points.is_empty():
			screen_points.append(screen_points[0])
		draw_polyline(screen_points, BUILDING_OUTLINE, edge_width, true)


func _building_geometry(shape: String, width: float, depth: float, wing: float) -> Dictionary:
	var half_width := width * 0.5
	var half_depth := depth * 0.5
	var thickness := clampf(wing, 4.0, minf(width, depth) * 0.4)
	var parts: Array = []
	var holes: Array = []
	var outlines: Array = []
	var details: Array = []
	var outer_rect := _local_rect(-half_width, -half_depth, half_width, half_depth)
	var outer := PackedVector2Array([
		Vector2(-half_width, -half_depth),
		Vector2(half_width, -half_depth),
		Vector2(half_width, half_depth),
		Vector2(-half_width, half_depth),
	])

	match shape:
		"h_block":
			parts = [
				_local_rect(-half_width, -half_depth, half_width, -half_depth + thickness),
				_local_rect(-half_width, half_depth - thickness, half_width, half_depth),
				_local_rect(-thickness * 0.5, -half_depth + thickness, thickness * 0.5, half_depth - thickness),
			]
			outlines = [PackedVector2Array([
				Vector2(-half_width, -half_depth), Vector2(half_width, -half_depth),
				Vector2(half_width, -half_depth + thickness), Vector2(thickness * 0.5, -half_depth + thickness),
				Vector2(thickness * 0.5, half_depth - thickness), Vector2(half_width, half_depth - thickness),
				Vector2(half_width, half_depth), Vector2(-half_width, half_depth),
				Vector2(-half_width, half_depth - thickness), Vector2(-thickness * 0.5, half_depth - thickness),
				Vector2(-thickness * 0.5, -half_depth + thickness), Vector2(-half_width, -half_depth + thickness),
			])]
			details = [
				PackedVector2Array([Vector2(-half_width + 5.0, -half_depth + thickness * 0.5), Vector2(half_width - 5.0, -half_depth + thickness * 0.5)]),
				PackedVector2Array([Vector2(-half_width + 5.0, half_depth - thickness * 0.5), Vector2(half_width - 5.0, half_depth - thickness * 0.5)]),
			]
		"l_block":
			parts = [
				_local_rect(-half_width, -half_depth, -half_width + thickness, half_depth),
				_local_rect(-half_width, half_depth - thickness, half_width, half_depth),
			]
			outlines = [PackedVector2Array([
				Vector2(-half_width, -half_depth), Vector2(-half_width + thickness, -half_depth),
				Vector2(-half_width + thickness, half_depth - thickness), Vector2(half_width, half_depth - thickness),
				Vector2(half_width, half_depth), Vector2(-half_width, half_depth),
			])]
			details = [
				PackedVector2Array([Vector2(-half_width + thickness * 0.5, -half_depth + 6.0), Vector2(-half_width + thickness * 0.5, half_depth - 6.0)]),
				PackedVector2Array([Vector2(-half_width + 6.0, half_depth - thickness * 0.5), Vector2(half_width - 6.0, half_depth - thickness * 0.5)]),
			]
		"u_block":
			parts = [
				_local_rect(-half_width, -half_depth, -half_width + thickness, half_depth),
				_local_rect(half_width - thickness, -half_depth, half_width, half_depth),
				_local_rect(-half_width, half_depth - thickness, half_width, half_depth),
			]
			outlines = [PackedVector2Array([
				Vector2(-half_width, -half_depth), Vector2(-half_width + thickness, -half_depth),
				Vector2(-half_width + thickness, half_depth - thickness), Vector2(half_width - thickness, half_depth - thickness),
				Vector2(half_width - thickness, -half_depth), Vector2(half_width, -half_depth),
				Vector2(half_width, half_depth), Vector2(-half_width, half_depth),
			])]
			details = [
				PackedVector2Array([Vector2(-half_width + thickness * 0.5, -half_depth + 6.0), Vector2(-half_width + thickness * 0.5, half_depth - 6.0)]),
				PackedVector2Array([Vector2(half_width - thickness * 0.5, -half_depth + 6.0), Vector2(half_width - thickness * 0.5, half_depth - 6.0)]),
				PackedVector2Array([Vector2(-half_width + 6.0, half_depth - thickness * 0.5), Vector2(half_width - 6.0, half_depth - thickness * 0.5)]),
			]
		"ring":
			parts = [outer_rect]
			holes = [_local_rect(-half_width + thickness, -half_depth + thickness, half_width - thickness, half_depth - thickness)]
			outlines = [
				outer,
				PackedVector2Array([
					Vector2(-half_width + thickness, -half_depth + thickness),
					Vector2(half_width - thickness, -half_depth + thickness),
					Vector2(half_width - thickness, half_depth - thickness),
					Vector2(-half_width + thickness, half_depth - thickness),
				]),
			]
		"warehouse":
			var gap := 6.0
			var shed_depth := (depth - gap * 2.0) / 3.0
			for i in 3:
				var y0 := -half_depth + float(i) * (shed_depth + gap)
				var y1 := y0 + shed_depth
				parts.append(_local_rect(-half_width, y0, half_width, y1))
				outlines.append(PackedVector2Array([
					Vector2(-half_width, y0), Vector2(half_width, y0),
					Vector2(half_width, y1), Vector2(-half_width, y1),
				]))
				details.append(PackedVector2Array([
					Vector2(-half_width + 8.0, (y0 + y1) * 0.5),
					Vector2(half_width - 8.0, (y0 + y1) * 0.5),
				]))
		_:
			parts = [outer_rect]
			outlines = [outer]

	return {"parts": parts, "holes": holes, "outlines": outlines, "details": details}


func _local_rect(x0: float, y0: float, x1: float, y1: float) -> Rect2:
	return Rect2(Vector2(x0, y0), Vector2(x1 - x0, y1 - y0))


func _local_to_screen(center: Vector2, local: Vector2, rotation: float, pixels_per_meter: float) -> Vector2:
	return center + local.rotated(rotation) * pixels_per_meter


func _fill_local_rect(center: Vector2, rect: Rect2, rotation: float, pixels_per_meter: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		_local_to_screen(center, rect.position, rotation, pixels_per_meter),
		_local_to_screen(center, Vector2(rect.end.x, rect.position.y), rotation, pixels_per_meter),
		_local_to_screen(center, rect.end, rotation, pixels_per_meter),
		_local_to_screen(center, Vector2(rect.position.x, rect.end.y), rotation, pixels_per_meter),
	]), color)


func _draw_roads(origin: Vector2, pixels_per_meter: float) -> void:
	# 先画次级道路，再画主路，让岔路口自然并入主路。
	for want_main in [false, true]:
		for road in _roads:
			var kind := str(road["kind"])
			if (kind == "main") == want_main:
				_draw_one_road(road, origin, pixels_per_meter)


func _draw_one_road(road: Dictionary, origin: Vector2, pixels_per_meter: float) -> void:
	var kind := str(road["kind"])
	var cells: Array = road["cells"]
	var points := PackedVector2Array()
	for cell in cells:
		var coord: Vector2i = cell
		points.append(_cell_center_screen(coord, origin, pixels_per_meter))
	if points.size() < 2:
		return

	var apothem_px := _grid.across_flats_m * 0.5 * pixels_per_meter
	if kind == "main":
		points[0] += (points[0] - points[1]).normalized() * apothem_px
	points[points.size() - 1] += (points[points.size() - 1] - points[points.size() - 2]).normalized() * apothem_px

	var is_main := kind == "main"
	var casing_width := (MAIN_ROAD_CASING_WIDTH_M if is_main else SECONDARY_ROAD_CASING_WIDTH_M) * pixels_per_meter
	var fill_width := (MAIN_ROAD_FILL_WIDTH_M if is_main else SECONDARY_ROAD_FILL_WIDTH_M) * pixels_per_meter
	_stroke_road(points, MAIN_ROAD_CASING if is_main else SECONDARY_ROAD_CASING, casing_width)
	_stroke_road(points, MAIN_ROAD_FILL if is_main else SECONDARY_ROAD_FILL, fill_width)


func _stroke_road(points: PackedVector2Array, color: Color, width: float) -> void:
	for i in range(points.size() - 1):
		draw_line(points[i], points[i + 1], color, width, true)
	for i in range(1, points.size() - 1):
		draw_circle(points[i], width * 0.5, color)


func _draw_grid(origin: Vector2, pixels_per_meter: float, radius_px: float) -> void:
	for row in range(_grid.rows):
		for col in range(_grid.columns):
			var center := _cell_center_screen(Vector2i(col, row), origin, pixels_per_meter)
			var corners := _grid.cell_corners(center, radius_px)
			var outline := PackedVector2Array(corners)
			outline.append(corners[0])
			draw_polyline(outline, GRID_LINE, 1.15, true)
