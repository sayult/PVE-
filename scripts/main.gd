extends Control
## 地图层：18×14 尖顶六角格网格、地形、道路。
## 单位标注、悬停详情与点选面板由 UnitOverlay 处理。

const GRID_CONFIG_PATH := "res://data/grid.json"
const MAP_DATA_PATH := "res://data/map.json"
## 仅用于 UI 测试的临时放置；单位位置不属于状态生存层。
const DEMO_UNIT_CELL_KEYS := {
	"armor_blank_01": "J10",
	"infantry_blank_01": "K9",
	"enemy_infantry_01": "K10",
}
const FALLBACK_COLUMNS := 18
const FALLBACK_ROWS := 14
const FALLBACK_ACROSS_FLATS_M := 250.0
const FIT_RATIO := 0.94

const BACKGROUND := Color("#767B6B")
const GRID_LINE := Color(0.09, 0.11, 0.09, 0.30)
const GRID_LINE_WIDTH := 0.8
const GRID_EXTENSION_COLS := 7
const GRID_EXTENSION_ROWS := 5
const FIELD_BORDER := Color(0.17, 0.20, 0.15, 0.24)

# 俯视航拍风格的暗绿树冠：不再画树干/高亮图标，改用小块密集树冠。
const FOREST_UNDERSTORY := Color(0.07, 0.11, 0.07, 0.25)
const FOREST_CANOPY := Color("#3B4738")
const FOREST_CANOPY_SHADE := Color("#2C372D")
const FOREST_CANOPY_LIGHT := Color("#4B5944")
const FOREST_CANOPY_HIGHLIGHT := Color("#58664D")

const HIGHLAND_GROUND := Color(0.40, 0.38, 0.30, 0.18)
const HIGHLAND_BASE := Color("#8D856F")
const HIGHLAND_LIGHT := Color("#A19880")
const HIGHLAND_SHADOW := Color("#6F6856")
const HIGHLAND_LINE := Color("#595244")

# 城镇底色改成低饱和度的灰褐色；建筑屋顶用暗蓝灰/石灰色/土黄。
const BUILDING_YARD := Color(0.58, 0.56, 0.50, 0.64)
const BUILDING_SHADOW := Color(0.06, 0.06, 0.05, 0.30)
const BUILDING_ROOF := Color("#737A7D")
const BUILDING_ROOF_STONE := Color("#8D8D86")
const BUILDING_ROOF_TAN := Color("#A29480")
const BUILDING_ROOF_BRICK := Color("#8F786D")
const BUILDING_OUTLINE := Color(0.11, 0.10, 0.09, 0.82)
const BUILDING_COURTYARD := Color("#ADA28C")

# 200m 参照比例下道路应是很细的深灰带；250m 格中主路约 18m、支路约 10m。
const MAIN_ROAD_CASING := Color("#3E403C")
const MAIN_ROAD_FILL := Color("#6C6C65")
const SECONDARY_ROAD_CASING := Color("#41423E")
const SECONDARY_ROAD_FILL := Color("#828073")
const MAIN_ROAD_CASING_WIDTH_M := 18.0
const MAIN_ROAD_FILL_WIDTH_M := 10.0
const SECONDARY_ROAD_CASING_WIDTH_M := 10.0
const SECONDARY_ROAD_FILL_WIDTH_M := 5.5

var _grid: HexGrid
var _terrain_cells: Dictionary = {}
var _buildings: Dictionary = {}
## 从 map.json 的 building_clusters 读取的街区风格描述。
var _building_cluster_styles: Dictionary = {}
## 每格由程序化生成的小型建筑剪影（位置/尺寸/朝向/屋顶颜色）。
var _building_clusters: Dictionary = {}
## 每格程序化生成的街区内部道路（仅视觉，不改变地形规则）。
var _building_cluster_lanes: Dictionary = {}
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
	_building_cluster_styles.clear()
	_building_clusters.clear()
	_building_cluster_lanes.clear()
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

	var cluster_data = data.get("building_clusters", {})
	if typeof(cluster_data) == TYPE_DICTIONARY:
		for key in cluster_data:
			var cell := _parse_cell(str(key))
			var descriptor = cluster_data[key]
			if _in_bounds(cell) and typeof(descriptor) == TYPE_DICTIONARY:
				_building_cluster_styles[cell] = descriptor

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

	_generate_building_clusters()


## 为每个建筑格生成一簇小尺度俯视建筑剪影；旧建筑标志（building_footprints）
## 保留为街区中的大型地标，其周围由程序化生成的小建筑围绕。
func _generate_building_clusters() -> void:
	_building_clusters.clear()
	_building_cluster_lanes.clear()
	var roof_colors := _roof_palette()
	for cell in _terrain_cells:
		if str(_terrain_cells[cell]) != "buildings":
			continue
		var coord: Vector2i = cell
		var descriptor: Dictionary = _building_cluster_styles.get(coord, {})
		var style := str(descriptor.get("style", "residential"))
		var density := clampf(float(descriptor.get("density", 0.9)), 0.0, 1.0)
		var cluster_rotation := deg_to_rad(float(descriptor.get("rotation_deg", 0.0)))
		var rng := RandomNumberGenerator.new()
		rng.seed = absi(coord.x * 73856093 + coord.y * 19349663 + 83492791)
		cluster_rotation += deg_to_rad(rng.randf_range(-3.0, 3.0))
		var slots: Array = []
		var lanes_local: Array = []
		match style:
			"industrial":
				_append_shed_row(slots, rng, density, -40.0, [-58.0, 0.0, 58.0], roof_colors)
				_append_shed_row(slots, rng, density, 40.0, [-58.0, 0.0, 58.0], roof_colors)
				lanes_local.append({"position": Vector2(0.0, 0.0), "size": Vector2(190.0, 7.0)})
			"mixed":
				_append_house_row(slots, rng, density, -57.0, roof_colors)
				_append_house_row(slots, rng, density, 57.0, roof_colors)
				_append_shed_row(slots, rng, density, 0.0, [-38.0, 38.0], roof_colors)
				lanes_local.append({"position": Vector2(0.0, -27.0), "size": Vector2(190.0, 5.5)})
				lanes_local.append({"position": Vector2(0.0, 27.0), "size": Vector2(190.0, 5.5)})
			_:
				_append_house_row(slots, rng, density, -57.0, roof_colors)
				_append_house_row(slots, rng, density, -19.0, roof_colors)
				_append_house_row(slots, rng, density, 19.0, roof_colors)
				_append_house_row(slots, rng, density, 57.0, roof_colors)
				lanes_local.append({"position": Vector2(0.0, -38.0), "size": Vector2(190.0, 5.0)})
				lanes_local.append({"position": Vector2(0.0, 0.0), "size": Vector2(190.0, 5.0)})
				lanes_local.append({"position": Vector2(0.0, 38.0), "size": Vector2(190.0, 5.0)})
		var clearance := _landmark_clearance(coord)
		var entries: Array = []
		for slot in slots:
			var entry: Dictionary = slot
			var local_position: Vector2 = entry.get("position", Vector2.ZERO)
			var rotated_position := local_position.rotated(cluster_rotation)
			if rotated_position.length() < clearance:
				continue
			entry["position"] = rotated_position
			entry["rotation"] = cluster_rotation + float(entry.get("rotation", 0.0))
			entries.append(entry)
		_building_clusters[coord] = entries
		var lanes: Array = []
		for raw_lane in lanes_local:
			var lane: Dictionary = raw_lane
			var lane_pos: Vector2 = lane.get("position", Vector2.ZERO)
			lanes.append({
				"position": lane_pos.rotated(cluster_rotation),
				"size": lane.get("size", Vector2(180.0, 5.0)),
				"rotation": cluster_rotation,
			})
		_building_cluster_lanes[coord] = lanes


func _append_house_row(slots: Array, rng: RandomNumberGenerator, density: float, row_y: float, roof_colors: Array) -> void:
	var x := -67.0
	while x < 69.0:
		var width := rng.randf_range(14.0, 24.0)
		var depth := rng.randf_range(10.0, 14.0)
		var roll := rng.randf()
		if roll < 0.18:
			width = rng.randf_range(34.0, 48.0)
			depth = rng.randf_range(11.0, 14.5)
		elif roll < 0.36:
			width = rng.randf_range(25.0, 33.0)
			depth = rng.randf_range(11.0, 15.0)
		var spacing := rng.randf_range(4.0, 10.0)
		var center_x := x + width * 0.5
		if center_x > 72.0:
			break
		if rng.randf() <= density:
			var position := Vector2(
				center_x + rng.randf_range(-2.0, 2.0),
				row_y + rng.randf_range(-4.0, 4.0)
			)
			var shape := "rect" if roll < 0.08 else "pitched"
			var wing := 0.0
			if roll < 0.18 and rng.randf() < 0.35:
				shape = "l_block"
				wing = clampf(depth * 0.30, 3.5, 5.5)
			elif roll < 0.36 and rng.randf() < 0.16:
				shape = "u_block"
				wing = clampf(depth * 0.28, 3.0, 5.0)
			var color: Color = roof_colors[rng.randi_range(0, roof_colors.size() - 1)]
			slots.append(_cluster_entry(
				position, Vector2(width, depth), shape,
				rng.randf_range(-0.06, 0.06), color, wing
			))
		x += width + spacing


func _append_shed_row(slots: Array, rng: RandomNumberGenerator, density: float, row_y: float, columns: Array, roof_colors: Array) -> void:
	for column_x in columns:
		if rng.randf() > density:
			continue
		var width := rng.randf_range(34.0, 46.0)
		var depth := rng.randf_range(18.0, 26.0)
		var position := Vector2(
			float(column_x) + rng.randf_range(-3.5, 3.5),
			row_y + rng.randf_range(-5.0, 5.0)
		)
		var shape_roll := rng.randf()
		var shape := "rect"
		var wing := 0.0
		if shape_roll < 0.35:
			shape = "warehouse"
		elif shape_roll < 0.55:
			shape = "l_block"
			wing = clampf(depth * 0.32, 5.0, 8.0)
		elif shape_roll < 0.68:
			shape = "u_block"
			wing = clampf(depth * 0.30, 4.5, 7.5)
		var color: Color = roof_colors[rng.randi_range(0, mini(roof_colors.size() - 1, 3))]
		slots.append(_cluster_entry(
			position, Vector2(width, depth), shape,
			rng.randf_range(-0.03, 0.03), color, wing
		))


func _cluster_entry(
	position: Vector2, size: Vector2, shape: String,
	rotation: float, color: Color, wing: float = 0.0
) -> Dictionary:
	return {
		"position": position,
		"size": size,
		"shape": shape,
		"rotation": rotation,
		"color": color,
		"wing": wing,
	}


func _roof_palette() -> Array:
	return [
		BUILDING_ROOF, BUILDING_ROOF_STONE, BUILDING_ROOF_TAN,
		BUILDING_ROOF_BRICK, Color("#777B76"), Color("#8C8375"),
	]


func _landmark_clearance(cell: Vector2i) -> float:
	var footprint = _buildings.get(cell, {})
	if typeof(footprint) != TYPE_DICTIONARY:
		return 0.0
	var size_data = (footprint as Dictionary).get("size_m", [])
	if typeof(size_data) == TYPE_ARRAY and size_data.size() >= 2:
		return maxf(float(size_data[0]), float(size_data[1])) * 0.5 + 8.0
	return 0.0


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
		Color(0.56, 0.60, 0.49, 0.62), Color(0.62, 0.63, 0.53, 0.60),
		Color(0.69, 0.65, 0.55, 0.58), Color(0.50, 0.55, 0.46, 0.64),
		Color(0.65, 0.66, 0.55, 0.58), Color(0.72, 0.67, 0.57, 0.54),
		Color(0.47, 0.52, 0.43, 0.64), Color(0.66, 0.67, 0.57, 0.56),
		Color(0.70, 0.62, 0.51, 0.54),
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
			"crop_lanes": rng.randf() < 0.68,
			"crop_vertical": rng.randf() < 0.5,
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
		var count := maxi(int(length / 8.0), 3)
		for i in range(count + 1):
			var t := float(i) / float(count)
			var center_point := start.lerp(end, t)
			var wobble := sin(float(i) * 2.13 + start.x * 0.07 + start.y * 0.03)
			var offset := normal * (wobble * 2.2)
			var radius := 1.7 + sin(float(i) * 1.73 + start.y * 0.05) * 0.5
			draw_circle(center_point + offset + normal * 1.4 + Vector2(0.4, 1.1), radius + 0.5, Color(0.08, 0.12, 0.08, 0.72))
			draw_circle(center_point + offset, radius, Color(0.19, 0.26, 0.17, 0.88))
			if i % 4 == 0:
				var side := 1.0 if wobble > 0.0 else -1.0
				var second := center_point - offset * 0.3 + normal * (3.4 * side) + Vector2(0.0, 0.6)
				draw_circle(second, radius * 0.64, Color(0.28, 0.35, 0.23, 0.82))


func _draw_field_patches() -> void:
	if size.x <= 1.0 or size.y <= 1.0:
		return
	for patch in _field_patches:
		var normalized: PackedVector2Array = patch["points"]
		var screen_points := PackedVector2Array()
		for point in normalized:
			screen_points.append(Vector2(point.x * size.x, point.y * size.y))
		var fill_color: Color = patch["color"]
		draw_colored_polygon(screen_points, fill_color)
		if bool(patch.get("crop_lanes", false)):
			var lane_color := fill_color.darkened(0.16)
			lane_color.a = 0.20
			var top_length := screen_points[0].distance_to(screen_points[1])
			var side_length := screen_points[0].distance_to(screen_points[3])
			if bool(patch.get("crop_vertical", false)):
				var lane_count := clampi(int(side_length / 16.0), 2, 7)
				for i in range(1, lane_count):
					var t := float(i) / float(lane_count)
					draw_line(
						screen_points[0].lerp(screen_points[1], t),
						screen_points[3].lerp(screen_points[2], t),
						lane_color, 1.0, true
					)
			else:
				var lane_count := clampi(int(top_length / 16.0), 2, 7)
				for i in range(1, lane_count):
					var t := float(i) / float(lane_count)
					draw_line(
						screen_points[0].lerp(screen_points[3], t),
						screen_points[1].lerp(screen_points[2], t),
						lane_color, 1.0, true
					)
		var outline := PackedVector2Array(screen_points)
		outline.append(screen_points[0])
		draw_polyline(outline, FIELD_BORDER, 1.0, true)


func _generate_terrain_texture() -> void:
	var width := 512
	var height := 272
	var palette: Array[Color] = [
		Color("#858B79"), Color("#929683"), Color("#A09E8A"),
		Color("#7C8371"), Color("#989B87"), Color("#757D6C"), Color("#A8A28E"),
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
		draw_texture_rect(_terrain_texture, Rect2(Vector2.ZERO, size), false, Color(1.0, 1.0, 1.0, 0.18))
	_draw_field_hedges()

	_draw_terrain_regions(_board_origin, _pixels_per_meter, _cell_radius_px)
	_draw_terrain_marks(_board_origin, _pixels_per_meter, _cell_radius_px)
	_draw_roads(_board_origin, _pixels_per_meter)
	_draw_grid(_board_origin, _pixels_per_meter, _cell_radius_px)
	_draw_scale_bar()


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
			"sparse_forest":
				var sparse_offsets: Array[Vector2] = [
					Vector2(-0.30, -0.08), Vector2(0.26, 0.12), Vector2(0.02, -0.30),
				]
				for offset in sparse_offsets:
					draw_circle(
						center + offset * radius_px, radius_px * 0.36,
						Color(FOREST_UNDERSTORY, 0.14)
					)
			"highland":
				_fill_ellipse(center + Vector2(0.0, 0.14) * radius_px, Vector2(radius_px * 0.72, radius_px * 0.48), HIGHLAND_GROUND)
			"buildings":
				var yard_rng := RandomNumberGenerator.new()
				yard_rng.seed = absi(coord.x * 15485863 + coord.y * 32452843 + 7)
				var yard_color := BUILDING_YARD.lerp(
					Color(0.64, 0.60, 0.53, 0.62), yard_rng.randf_range(0.0, 0.55)
				)
				_fill_irregular_blob(
					center, Vector2(radius_px * 1.08, radius_px * 0.90),
					yard_color, yard_rng
				)


func _draw_terrain_marks(origin: Vector2, pixels_per_meter: float, radius_px: float) -> void:
	for cell in _terrain_cells:
		var coord: Vector2i = cell
		var kind := str(_terrain_cells[cell])
		var center := _cell_center_screen(coord, origin, pixels_per_meter)
		match kind:
			"forest":
				_draw_forest_tree(coord, center, radius_px)
			"sparse_forest":
				_draw_sparse_forest(coord, center, radius_px)
			"highland":
				_draw_highland_ridge(coord, center, radius_px)
			"buildings":
				_draw_building_cluster(coord, center, pixels_per_meter)
				var footprint: Dictionary = _buildings.get(coord, {})
				if not footprint.is_empty():
					_draw_building_footprint(coord, center, footprint, pixels_per_meter)


func _draw_forest_tree(cell: Vector2i, center: Vector2, radius_px: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(cell.x * 7919 + cell.y * 104729 + 23)
	var canopy_palette: Array[Color] = [
		FOREST_CANOPY_SHADE, FOREST_CANOPY, FOREST_CANOPY_LIGHT,
	]
	for i in range(26):
		var angle := rng.randf_range(0.0, TAU)
		var distance := sqrt(rng.randf()) * radius_px * 0.64
		var p := center + Vector2(cos(angle), sin(angle)) * distance
		var canopy := rng.randf_range(0.045, 0.085) * radius_px
		var canopy_color: Color = canopy_palette[rng.randi_range(0, canopy_palette.size() - 1)]
		draw_circle(p + Vector2(canopy * 0.22, canopy * 0.28), canopy, FOREST_UNDERSTORY)
		draw_circle(p, canopy, canopy_color)
		if rng.randf() < 0.55:
			draw_circle(p + Vector2(-canopy * 0.24, -canopy * 0.26), canopy * 0.55, FOREST_CANOPY_LIGHT)
		if rng.randf() < 0.20:
			draw_circle(p + Vector2(-canopy * 0.34, -canopy * 0.38), canopy * 0.26, FOREST_CANOPY_HIGHLIGHT)


func _draw_sparse_forest(cell: Vector2i, center: Vector2, radius_px: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(cell.x * 6151 + cell.y * 786433 + 41)
	var canopy_palette: Array[Color] = [
		FOREST_CANOPY, FOREST_CANOPY_LIGHT, FOREST_CANOPY_HIGHLIGHT,
	]
	for i in range(10):
		var angle := rng.randf_range(0.0, TAU)
		var distance := sqrt(rng.randf()) * radius_px * 0.70
		var p := center + Vector2(cos(angle), sin(angle)) * distance
		var canopy := rng.randf_range(0.038, 0.066) * radius_px
		var canopy_color: Color = canopy_palette[rng.randi_range(0, canopy_palette.size() - 1)]
		draw_circle(p + Vector2(canopy * 0.18, canopy * 0.22), canopy, Color(0.07, 0.10, 0.07, 0.20))
		draw_circle(p, canopy, canopy_color)
		if rng.randf() < 0.35:
			draw_circle(p + Vector2(-canopy * 0.22, -canopy * 0.24), canopy * 0.50, FOREST_CANOPY_LIGHT)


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


func _fill_irregular_blob(
	center: Vector2, radii: Vector2, color: Color,
	rng: RandomNumberGenerator, segments: int = 18
) -> void:
	var points := PackedVector2Array()
	for i in range(segments):
		var angle := TAU * float(i) / float(segments)
		var wobble := rng.randf_range(-0.10, 0.10)
		points.append(center + Vector2(
			cos(angle) * radii.x * (1.0 + wobble),
			sin(angle) * radii.y * (1.0 + wobble * 0.7)
		))
	draw_colored_polygon(points, color)


func _draw_building_footprint(cell: Vector2i, center: Vector2, definition: Dictionary, pixels_per_meter: float) -> void:
	var roof_choices := _roof_palette()
	var roof_color: Color = roof_choices[posmod(cell.x * 2 + cell.y * 3, roof_choices.size())]
	var size_data = definition.get("size_m", [])
	if typeof(size_data) != TYPE_ARRAY or size_data.size() != 2:
		return
	var geometry := _building_geometry(
		str(definition.get("shape", "")),
		float(size_data[0]),
		float(size_data[1]),
		float(definition.get("wing_m", 8.0))
	)
	var rotation := deg_to_rad(float(definition.get("rotation_deg", 0.0)))
	_draw_building_shape(center, geometry, rotation, pixels_per_meter, roof_color)


func _draw_building_cluster(cell: Vector2i, center: Vector2, pixels_per_meter: float) -> void:
	var entries = _building_clusters.get(cell, [])
	if typeof(entries) != TYPE_ARRAY:
		return
	for raw_entry in entries:
		if typeof(raw_entry) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = raw_entry
		var local: Vector2 = entry.get("position", Vector2.ZERO)
		_draw_cluster_lot(center + local * pixels_per_meter, entry, pixels_per_meter)
	_draw_cluster_lanes(cell, center, pixels_per_meter)
	_draw_town_greenery(cell, center, pixels_per_meter)
	for raw_entry in entries:
		if typeof(raw_entry) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = raw_entry
		var local: Vector2 = entry.get("position", Vector2.ZERO)
		_draw_cluster_building(center + local * pixels_per_meter, entry, pixels_per_meter)


func _draw_town_greenery(cell: Vector2i, center: Vector2, pixels_per_meter: float) -> void:
	var radius_px := _grid.circumradius_m * pixels_per_meter
	var style := str((_building_cluster_styles.get(cell, {}) as Dictionary).get("style", "residential"))
	var tree_count := 9
	if style == "industrial":
		tree_count = 4
	elif style == "mixed":
		tree_count = 7
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(cell.x * 83492791 + cell.y * 297121507 + 131)
	for i in range(tree_count):
		var angle := rng.randf_range(0.0, TAU)
		var distance := sqrt(rng.randf()) * radius_px * 0.80
		var p := center + Vector2(cos(angle), sin(angle)) * distance
		var canopy := rng.randf_range(0.032, 0.060) * radius_px
		draw_circle(p + Vector2(canopy * 0.20, canopy * 0.24), canopy, Color(0.07, 0.10, 0.07, 0.25))
		draw_circle(p, canopy, FOREST_CANOPY)
		if rng.randf() < 0.55:
			draw_circle(p + Vector2(-canopy * 0.22, -canopy * 0.25), canopy * 0.55, FOREST_CANOPY_LIGHT)


func _draw_cluster_lot(center: Vector2, entry: Dictionary, pixels_per_meter: float) -> void:
	var size_data = entry.get("size", Vector2.ZERO)
	if typeof(size_data) != TYPE_VECTOR2:
		return
	var size: Vector2 = size_data
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var shape := str(entry.get("shape", "rect"))
	var pad := Vector2(
		clampf(size.x * 0.24, 4.0, 11.0),
		clampf(size.y * 0.28, 3.5, 8.0)
	)
	if shape == "warehouse":
		pad = Vector2(
			clampf(size.x * 0.18, 6.0, 12.0),
			clampf(size.y * 0.22, 5.0, 10.0)
		)
	var lot_size := size + pad
	var lot_color := Color(0.62, 0.59, 0.52, 0.34)
	_fill_local_rect(
		center, Rect2(-lot_size * 0.5, lot_size),
		float(entry.get("rotation", 0.0)), pixels_per_meter, lot_color
	)


func _draw_cluster_lanes(cell: Vector2i, center: Vector2, pixels_per_meter: float) -> void:
	var lanes = _building_cluster_lanes.get(cell, [])
	if typeof(lanes) != TYPE_ARRAY:
		return
	for raw_lane in lanes:
		if typeof(raw_lane) != TYPE_DICTIONARY:
			continue
		var lane: Dictionary = raw_lane
		var local: Vector2 = lane.get("position", Vector2.ZERO)
		var size_data = lane.get("size", Vector2(180.0, 5.0))
		if typeof(size_data) != TYPE_VECTOR2:
			continue
		var size: Vector2 = size_data
		var lane_center := center + local * pixels_per_meter
		var rotation := float(lane.get("rotation", 0.0))
		var shoulder := Vector2(size.x + 2.4, size.y + 2.0)
		_fill_local_rect(
			lane_center, Rect2(-shoulder * 0.5, shoulder), rotation,
			pixels_per_meter, Color(0.40, 0.39, 0.35, 0.46)
		)
		_fill_local_rect(
			lane_center, Rect2(-size * 0.5, size), rotation,
			pixels_per_meter, Color(0.31, 0.31, 0.29, 0.56)
		)


func _draw_cluster_building(center: Vector2, entry: Dictionary, pixels_per_meter: float) -> void:
	var size_data = entry.get("size", Vector2.ZERO)
	if typeof(size_data) != TYPE_VECTOR2:
		return
	var size: Vector2 = size_data
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var geometry := _building_geometry(
		str(entry.get("shape", "rect")), size.x, size.y,
		float(entry.get("wing", 0.0))
	)
	var roof_color: Color = entry.get("color", BUILDING_ROOF)
	_draw_building_shape(center, geometry, float(entry.get("rotation", 0.0)), pixels_per_meter, roof_color)


func _draw_building_shape(
	center: Vector2, geometry: Dictionary, rotation: float,
	pixels_per_meter: float, roof_color: Color
) -> void:
	var parts: Array = geometry.get("parts", [])
	var holes: Array = geometry.get("holes", [])
	var outlines: Array = geometry.get("outlines", [])
	var details: Array = geometry.get("details", [])
	var shadow_offset := Vector2(maxf(1.2, pixels_per_meter * 2.0), maxf(1.6, pixels_per_meter * 2.6))
	var edge_width := maxf(0.65, pixels_per_meter * 0.9)
	var detail_width := maxf(0.5, pixels_per_meter * 0.65)
	var detail_color := roof_color.darkened(0.38)
	detail_color.a = 0.82

	for part in parts:
		var rect: Rect2 = part
		_fill_local_rect(center + shadow_offset, rect, rotation, pixels_per_meter, BUILDING_SHADOW)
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
		draw_polyline(screen_points, detail_color, detail_width, true)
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
		"pitched":
			parts = [outer_rect]
			outlines = [outer]
			if half_width >= half_depth:
				var inset := maxf(minf(half_width * 0.25, 6.0), 0.5)
				details = [PackedVector2Array([
					Vector2(-half_width + inset, 0.0),
					Vector2(half_width - inset, 0.0),
				])]
			else:
				var inset := maxf(minf(half_depth * 0.25, 6.0), 0.5)
				details = [PackedVector2Array([
					Vector2(0.0, -half_depth + inset),
					Vector2(0.0, half_depth - inset),
				])]
		"warehouse":
			var gap := clampf(depth * 0.12, 2.0, 4.5)
			var shed_depth := (depth - gap * 2.0) / 3.0
			var detail_inset := minf(8.0, width * 0.18)
			for i in 3:
				var y0 := -half_depth + float(i) * (shed_depth + gap)
				var y1 := y0 + shed_depth
				parts.append(_local_rect(-half_width, y0, half_width, y1))
				outlines.append(PackedVector2Array([
					Vector2(-half_width, y0), Vector2(half_width, y0),
					Vector2(half_width, y1), Vector2(-half_width, y1),
				]))
				details.append(PackedVector2Array([
					Vector2(-half_width + detail_inset, (y0 + y1) * 0.5),
					Vector2(half_width - detail_inset, (y0 + y1) * 0.5),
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

## 地图比例尺：以当前六角格 250m 对边距为基准，在底部显示 200m 参照长度。
func _draw_scale_bar() -> void:
	if _pixels_per_meter <= 0.0:
		return
	var bar_length := 200.0 * _pixels_per_meter
	if bar_length <= 1.0:
		return
	var bar_x := size.x * 0.5 - bar_length * 0.5
	var bar_y := size.y - 24.0
	var color := Color(0.08, 0.08, 0.07, 0.82)
	draw_line(Vector2(bar_x, bar_y), Vector2(bar_x + bar_length, bar_y), color, 2.0, true)
	draw_line(Vector2(bar_x, bar_y - 6.0), Vector2(bar_x, bar_y + 2.0), color, 2.0, true)
	draw_line(Vector2(bar_x + bar_length, bar_y - 6.0), Vector2(bar_x + bar_length, bar_y + 2.0), color, 2.0, true)
	var font := ThemeDB.fallback_font
	if font != null:
		draw_string(
			font, Vector2(bar_x, bar_y - 9.0), "200 m",
			HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, color
		)
