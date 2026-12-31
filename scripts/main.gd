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

const BACKGROUND := Color("#8FA36C")
const GRID_LINE := Color(0.10, 0.16, 0.10, 0.24)
const GRID_LINE_WIDTH := 1.0
const GRID_EXTENSION_COLS := 7
const GRID_EXTENSION_ROWS := 5
const FIELD_BORDER := Color(0.20, 0.27, 0.13, 0.44)

const FOREST_UNDERSTORY := Color(0.09, 0.18, 0.08, 0.15)
const FOREST_CANOPY := Color("#2F5E36")
const FOREST_CANOPY_SHADE := Color("#234A2C")
const FOREST_CANOPY_LIGHT := Color("#4C7D44")
const FOREST_CANOPY_HIGHLIGHT := Color("#739F59")
const FOREST_TRUNK := Color("#5B4A30")

const HIGHLAND_GROUND := Color(0.48, 0.40, 0.25, 0.16)
const HIGHLAND_BASE := Color("#9C8B61")
const HIGHLAND_LIGHT := Color("#B39F72")
const HIGHLAND_SHADOW := Color("#7C6C4D")
const HIGHLAND_LINE := Color("#6B5A3B")

const BUILDING_YARD := Color(0.75, 0.72, 0.60, 0.55)
const BUILDING_SHADOW := Color(0.12, 0.10, 0.07, 0.42)
const BUILDING_ROOF := Color("#B5674B")
const BUILDING_ROOF_STONE := Color("#8E8C81")
const BUILDING_ROOF_TAN := Color("#A78459")
const BUILDING_OUTLINE := Color("#3E332B")
const BUILDING_COURTYARD := Color("#C4B790")

const MAIN_ROAD_CASING := Color("#5A4B37")
const MAIN_ROAD_FILL := Color("#EAD8A6")
const SECONDARY_ROAD_CASING := Color("#5C4F3B")
const SECONDARY_ROAD_FILL := Color("#D7C59A")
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
var _terrain_texture: ImageTexture
var _field_patches: Array = []
var _field_hedges: Array = []
var _terrain_map: TerrainMap


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_window().mode = Window.MODE_MAXIMIZED
	_grid = _load_grid()
	_load_map()
	_generate_terrain_texture()
	_generate_field_patches()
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
	_overlay.configure(_grid, units, placements, _terrain_map)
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
	_terrain_map = TerrainMap.new(_grid.columns, _grid.rows)
	if not FileAccess.file_exists(MAP_DATA_PATH):
		push_error("无法读取地图数据：%s" % MAP_DATA_PATH)
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(MAP_DATA_PATH))
	if typeof(data) != TYPE_DICTIONARY:
		push_error("地图数据格式错误：%s" % MAP_DATA_PATH)
		return

	_terrain_map.load_map_data(data)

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


## 生成整张战术地图的连续田野底色，避免每个六角格各自铺一块深色。
## 田块：递归切分为大小、方向不一的田亩，形成参考图那种乡野拼布感。
func _generate_field_patches() -> void:
	_field_patches.clear()
	_field_hedges.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 59021
	var palette: Array[Color] = [
		Color(0.49, 0.63, 0.32, 0.94), Color(0.57, 0.68, 0.37, 0.92),
		Color(0.69, 0.72, 0.41, 0.90), Color(0.43, 0.58, 0.28, 0.94),
		Color(0.60, 0.66, 0.34, 0.92), Color(0.73, 0.70, 0.43, 0.90),
		Color(0.39, 0.54, 0.25, 0.94), Color(0.66, 0.72, 0.46, 0.92),
		Color(0.72, 0.62, 0.40, 0.91),
	]
	var leaves: Array = []
	_split_field_rect(Rect2(-0.05, -0.05, 1.10, 1.10), 0, rng, leaves)
	for leaf in leaves:
		var rect: Rect2 = leaf
		var jitter_x := 0.014
		var jitter_y := 0.011
		var a_corner := Vector2(rect.position.x + rng.randf_range(-jitter_x, jitter_x), rect.position.y + rng.randf_range(-jitter_y, jitter_y))
		var b_corner := Vector2(rect.end.x + rng.randf_range(-jitter_x, jitter_x), rect.position.y + rng.randf_range(-jitter_y, jitter_y))
		var c_corner := Vector2(rect.end.x + rng.randf_range(-jitter_x, jitter_x), rect.end.y + rng.randf_range(-jitter_y, jitter_y))
		var d_corner := Vector2(rect.position.x + rng.randf_range(-jitter_x, jitter_x), rect.end.y + rng.randf_range(-jitter_y, jitter_y))
		_field_patches.append({
			"points": PackedVector2Array([a_corner, b_corner, c_corner, d_corner]),
			"color": palette[rng.randi_range(0, palette.size() - 1)],
		})
		if rng.randf() < 0.18:
			var corners: Array[Vector2] = [a_corner, b_corner, c_corner, d_corner]
			var edge := rng.randi_range(0, 3)
			_field_hedges.append({"a": corners[edge], "b": corners[(edge + 1) % 4]})


func _split_field_rect(rect: Rect2, depth: int, rng: RandomNumberGenerator, leaves: Array) -> void:
	var effective_w := rect.size.x * 1.87
	var effective_h := rect.size.y
	if depth >= 6 or (effective_w < 0.11 and effective_h < 0.075):
		leaves.append(rect)
		return
	var split_vertical := false
	if effective_w > effective_h * 1.30:
		split_vertical = true
	elif effective_h > effective_w * 1.30:
		split_vertical = false
	else:
		split_vertical = rng.randf() < 0.56
	if split_vertical and effective_w < 0.09:
		if effective_h > 0.08:
			split_vertical = false
		else:
			leaves.append(rect)
			return
	if not split_vertical and effective_h < 0.065:
		if effective_w > 0.11:
			split_vertical = true
		else:
			leaves.append(rect)
			return
	var ratio := rng.randf_range(0.38, 0.62)
	if split_vertical:
		_split_field_rect(Rect2(rect.position, Vector2(rect.size.x * ratio, rect.size.y)), depth + 1, rng, leaves)
		_split_field_rect(Rect2(rect.position + Vector2(rect.size.x * ratio, 0.0), Vector2(rect.size.x * (1.0 - ratio), rect.size.y)), depth + 1, rng, leaves)
	else:
		_split_field_rect(Rect2(rect.position, Vector2(rect.size.x, rect.size.y * ratio)), depth + 1, rng, leaves)
		_split_field_rect(Rect2(rect.position + Vector2(0.0, rect.size.y * ratio), Vector2(rect.size.x, rect.size.y * (1.0 - ratio))), depth + 1, rng, leaves)


func _draw_field_hedges() -> void:
	if size.x <= 1.0 or size.y <= 1.0:
		return
	for hedge in _field_hedges:
		var a: Vector2 = hedge["a"]
		var b: Vector2 = hedge["b"]
		var start := Vector2(a.x * size.x, a.y * size.y)
		var end := Vector2(b.x * size.x, b.y * size.y)
		var length := start.distance_to(end)
		var direction := (end - start).normalized()
		var normal := Vector2(-direction.y, direction.x)
		var count := maxi(int(length / 7.0), 3)
		for i in range(count + 1):
			var t := float(i) / float(count)
			var center_point := start.lerp(end, t)
			var wobble := sin(float(i) * 2.13 + start.x * 0.07 + start.y * 0.03)
			var offset := normal * (wobble * 3.0)
			var radius := 3.5 + sin(float(i) * 1.73 + start.y * 0.05) * 1.2
			draw_circle(center_point + offset + normal * 2.0 + Vector2(0.5, 1.4), radius + 0.8, Color(0.15, 0.27, 0.12, 0.84))
			draw_circle(center_point + offset, radius, Color(0.24, 0.40, 0.20, 0.92))
			if i % 4 == 0:
				var side := 1.0 if wobble > 0.0 else -1.0
				var second := center_point - offset * 0.3 + normal * (5.0 * side) + Vector2(0.0, 0.8)
				draw_circle(second, radius * 0.68, Color(0.29, 0.46, 0.23, 0.88))


func _draw_field_patches() -> void:
	if size.x <= 1.0 or size.y <= 1.0:
		return
	for patch in _field_patches:
		var normalized: PackedVector2Array = patch["points"]
		var screen_points := PackedVector2Array()
		for point in normalized:
			screen_points.append(Vector2(point.x * size.x, point.y * size.y))
		draw_colored_polygon(screen_points, patch["color"])
		var outline := PackedVector2Array(screen_points)
		outline.append(screen_points[0])
		draw_polyline(outline, FIELD_BORDER, 1.0, true)


func _generate_terrain_texture() -> void:
	var width := 512
	var height := 272
	var palette: Array[Color] = [
		Color("#86A25C"), Color("#96AE66"), Color("#A8B572"),
		Color("#7A9655"), Color("#A0AF63"), Color("#708D4F"), Color("#B5AF78"),
	]
	var broad := FastNoiseLite.new()
	broad.seed = 7319
	broad.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	broad.frequency = 0.006
	broad.fractal_octaves = 4
	var fields := FastNoiseLite.new()
	fields.seed = 9643
	fields.noise_type = FastNoiseLite.TYPE_SIMPLEX
	fields.frequency = 0.018
	fields.fractal_octaves = 2
	var grain := FastNoiseLite.new()
	grain.seed = 557
	grain.noise_type = FastNoiseLite.TYPE_SIMPLEX
	grain.frequency = 0.11
	grain.fractal_octaves = 1
	var image := Image.create(width, height, false, Image.FORMAT_RGB8)
	for y in range(height):
		for x in range(width):
			var n1 := broad.get_noise_2d(float(x), float(y))
			var n2 := fields.get_noise_2d(float(x), float(y))
			var t := clampf(0.5 + n1 * 0.30 + n2 * 0.10, 0.0, 0.9999)
			var bands := 7.0
			var quantized := (floorf(t * bands) + 0.5) / bands
			t = lerpf(t, quantized, 0.60)
			var scaled := t * float(palette.size() - 1)
			var index := mini(int(floorf(scaled)), palette.size() - 2)
			var base: Color = palette[index].lerp(palette[index + 1], scaled - float(index))
			var g := grain.get_noise_2d(float(x), float(y)) * 0.022
			image.set_pixel(x, y, Color(
				clampf(base.r + g, 0.0, 1.0),
				clampf(base.g + g * 1.1, 0.0, 1.0),
				clampf(base.b + g * 0.7, 0.0, 1.0)
			))
	_terrain_texture = ImageTexture.create_from_image(image)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACKGROUND)
	if _grid == null or _pixels_per_meter <= 0.0:
		return
	if _terrain_texture != null:
		draw_texture_rect(_terrain_texture, Rect2(Vector2.ZERO, size), false)
	_draw_field_patches()
	if _terrain_texture != null:
		draw_texture_rect(_terrain_texture, Rect2(Vector2.ZERO, size), false, Color(1.0, 1.0, 1.0, 0.13))
	_draw_field_hedges()

	_draw_terrain_regions(_board_origin, _pixels_per_meter, _cell_radius_px)
	_draw_terrain_marks(_board_origin, _pixels_per_meter, _cell_radius_px)
	_draw_roads(_board_origin, _pixels_per_meter)
	_draw_grid(_board_origin, _pixels_per_meter, _cell_radius_px)


## 在连续地形底图上绘制跨格的自然斑块，不再给每个六角格填一整块深色底。
func _draw_terrain_regions(origin: Vector2, pixels_per_meter: float, radius_px: float) -> void:
	for cell in _terrain_cells:
		var coord: Vector2i = cell
		var kind := str(_terrain_cells[cell])
		var center := _cell_center_screen(coord, origin, pixels_per_meter)
		match kind:
			"forest":
				var blob_offsets: Array[Vector2] = [
					Vector2(-0.38, 0.02), Vector2(0.0, -0.34), Vector2(0.38, 0.04),
					Vector2(0.04, 0.34), Vector2(-0.18, -0.14), Vector2(0.20, 0.18),
				]
				for offset in blob_offsets:
					draw_circle(center + offset * radius_px, radius_px * 0.58, FOREST_UNDERSTORY)
			"highland":
				_fill_ellipse(center + Vector2(0.0, 0.14) * radius_px, Vector2(radius_px * 0.72, radius_px * 0.48), HIGHLAND_GROUND)
			"buildings":
				_fill_ellipse(center, Vector2(radius_px * 0.70, radius_px * 0.62), BUILDING_YARD)


func _draw_terrain_marks(origin: Vector2, pixels_per_meter: float, radius_px: float) -> void:
	for cell in _terrain_cells:
		var coord: Vector2i = cell
		var kind := str(_terrain_cells[cell])
		var center := _cell_center_screen(coord, origin, pixels_per_meter)
		match kind:
			"forest":
				_draw_forest_tree(coord, center, radius_px)
			"highland":
				_draw_highland_ridge(coord, center, radius_px)
			"buildings":
				var footprint: Dictionary = _buildings.get(coord, {})
				if not footprint.is_empty():
					_draw_building_footprint(coord, center, footprint, pixels_per_meter)


func _draw_forest_tree(cell: Vector2i, center: Vector2, radius_px: float) -> void:
	var offsets: Array[Vector2] = [
		Vector2(-0.50, 0.04), Vector2(-0.30, -0.25), Vector2(-0.06, -0.38),
		Vector2(0.22, -0.32), Vector2(0.44, -0.12), Vector2(0.43, 0.18),
		Vector2(0.22, 0.39), Vector2(-0.06, 0.38), Vector2(-0.35, 0.25),
		Vector2(-0.02, 0.02),
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(cell.x * 7919 + cell.y * 104729 + 17)
	for offset in offsets:
		var jitter := Vector2(rng.randf_range(-0.05, 0.05), rng.randf_range(-0.05, 0.05))
		var p := center + (offset + jitter) * radius_px
		var canopy := rng.randf_range(0.16, 0.23) * radius_px
		draw_line(
			p + Vector2(0.0, canopy * 0.45), p + Vector2(0.0, canopy * 1.02),
			FOREST_TRUNK, maxf(radius_px * 0.032, 1.0), true
		)
		draw_circle(p + Vector2(canopy * 0.12, canopy * 0.10), canopy, FOREST_CANOPY_SHADE)
		draw_circle(p, canopy, FOREST_CANOPY)
		draw_circle(p + Vector2(-canopy * 0.18, -canopy * 0.22), canopy * 0.70, FOREST_CANOPY_LIGHT)
		draw_circle(p + Vector2(-canopy * 0.32, -canopy * 0.36), canopy * 0.27, FOREST_CANOPY_HIGHLIGHT)


func _draw_highland_ridge(cell: Vector2i, center: Vector2, radius_px: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(cell.x * 3571 + cell.y * 65537 + 91)
	var offsets: Array[Vector2] = [
		Vector2(-0.16, 0.18), Vector2(0.22, 0.30),
	]
	for offset_index in range(offsets.size()):
		var jitter := Vector2(rng.randf_range(-0.05, 0.05), rng.randf_range(-0.04, 0.04))
		var p := center + (offsets[offset_index] + jitter) * radius_px
		var rx := rng.randf_range(0.52, 0.64) * radius_px
		var ry := rng.randf_range(0.25, 0.33) * radius_px
		_fill_ellipse(p + Vector2(rx * 0.10, ry * 0.18), Vector2(rx, ry), HIGHLAND_SHADOW)
		_fill_ellipse(p, Vector2(rx * 0.90, ry * 0.82), HIGHLAND_BASE)
		_fill_ellipse(p + Vector2(-rx * 0.20, -ry * 0.30), Vector2(rx * 0.36, ry * 0.20), HIGHLAND_LIGHT)
		for k in range(2):
			var contour := PackedVector2Array()
			var vertical := ry * (0.06 + 0.28 * float(k))
			for j in range(13):
				var f := float(j) / 12.0
				var xx := lerpf(-rx * 0.70, rx * 0.70, f)
				var yy := vertical - sin(f * PI) * ry * (0.34 - 0.10 * float(k))
				contour.append(p + Vector2(xx, yy))
			draw_polyline(contour, Color(HIGHLAND_LINE, 0.42), maxf(radius_px * 0.014, 1.0), true)


func _fill_ellipse(center: Vector2, radii: Vector2, color: Color, segments: int = 24) -> void:
	var points := PackedVector2Array()
	for i in range(segments):
		var angle := TAU * float(i) / float(segments)
		points.append(center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	draw_colored_polygon(points, color)


func _draw_building_footprint(cell: Vector2i, center: Vector2, definition: Dictionary, pixels_per_meter: float) -> void:
	var roof_choices: Array[Color] = [BUILDING_ROOF, BUILDING_ROOF_STONE, BUILDING_ROOF_TAN]
	var roof_color: Color = roof_choices[posmod(cell.x * 2 + cell.y * 3, roof_choices.size())]
	var size_data = definition.get("size_m", [])
	if typeof(size_data) != TYPE_ARRAY or size_data.size() != 2:
		return
	var building_scale := 1.16
	var geometry := _building_geometry(
		str(definition.get("shape", "")),
		float(size_data[0]) * building_scale,
		float(size_data[1]) * building_scale,
		float(definition.get("wing_m", 16.0)) * building_scale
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
		_fill_local_rect(center, rect, rotation, pixels_per_meter, roof_color)
	for hole in holes:
		var rect: Rect2 = hole
		_fill_local_rect(center, rect, rotation, pixels_per_meter, BUILDING_COURTYARD)

	for detail in details:
		var local_points: PackedVector2Array = detail
		var screen_points := PackedVector2Array()
		for local in local_points:
			screen_points.append(_local_to_screen(center, local, rotation, pixels_per_meter))
		draw_polyline(screen_points, roof_color.darkened(0.35), detail_width, true)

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
	for row in range(-GRID_EXTENSION_ROWS, _grid.rows + GRID_EXTENSION_ROWS):
		for col in range(-GRID_EXTENSION_COLS, _grid.columns + GRID_EXTENSION_COLS):
			var center := _cell_center_screen(Vector2i(col, row), origin, pixels_per_meter)
			var corners := _grid.cell_corners(center, radius_px)
			var outline := PackedVector2Array(corners)
			outline.append(corners[0])
			draw_polyline(outline, GRID_LINE, GRID_LINE_WIDTH, true)
