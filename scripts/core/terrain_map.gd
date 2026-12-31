class_name TerrainMap
extends RefCounted
## 地图地形与通过代价。
## 每个在 18×14 地图范围内的六角格都恰好有一种移动地形：
##   open   开阔地面（耗时 ×1.0，载具可进入）
##   forest 密林（耗时 ×1.8，载具禁止进入）
##   road   道路（耗时 ×0.5，载具可进入）
## 现有 map.json 的 terrain 数组继续承担地图绘制：匹配规则的键（如 forest）
## 直接成为移动地形；其他键（如 highland、buildings）只作为“地物”显示。
## roads 数组最后覆盖地形，因此道路上即使有林地/地物也按道路计算。

const DEFAULT_TERRAIN_ID := "open"
const ROAD_TERRAIN_ID := "road"
const DEFAULT_RULES := {
	"open": {"name": "开阔地面", "move_multiplier": 1.0, "vehicle_allowed": true},
	"forest": {"name": "密林", "move_multiplier": 1.8, "vehicle_allowed": false},
	"road": {"name": "道路", "move_multiplier": 0.5, "vehicle_allowed": true},
}
const FEATURE_NAMES := {
	"highland": "高地",
	"buildings": "建筑群",
}

var columns: int = 0
var rows: int = 0
## terrain_id -> {"id", "name", "move_multiplier", "vehicle_allowed"}
var rules: Dictionary = {}
## Vector2i -> terrain_id，覆盖所有地图内格子。
var cell_terrain: Dictionary = {}
## Vector2i -> 地物名称（如“高地”“建筑群”），不影响通过代价。
var cell_features: Dictionary = {}


func _init(p_columns: int, p_rows: int) -> void:
	columns = maxi(p_columns, 1)
	rows = maxi(p_rows, 1)
	_install_default_rules()
	_fill_open()


## 用 map.json 的 terrain_rules / terrain / roads 覆盖默认地形。
func load_map_data(data: Dictionary) -> void:
	_install_default_rules()
	_apply_rule_overrides(data.get("terrain_rules", data.get("terrain_types", {})))
	_fill_open()

	var terrain_data = data.get("terrain", {})
	if typeof(terrain_data) == TYPE_DICTIONARY:
		for kind in terrain_data:
			var terrain_id := str(kind)
			var keys = terrain_data[kind]
			if typeof(keys) != TYPE_ARRAY:
				continue
			for key in keys:
				var cell := _parse_cell(str(key))
				if not _in_bounds(cell):
					continue
				if rules.has(terrain_id):
					cell_terrain[cell] = terrain_id
				else:
					_append_feature(cell, terrain_id)

	var road_data = data.get("roads", {})
	if typeof(road_data) == TYPE_DICTIONARY:
		var road_id := ROAD_TERRAIN_ID if rules.has(ROAD_TERRAIN_ID) else DEFAULT_TERRAIN_ID
		for kind in road_data:
			var keys = road_data[kind]
			if typeof(keys) != TYPE_ARRAY:
				continue
			for key in keys:
				var cell := _parse_cell(str(key))
				if _in_bounds(cell):
					cell_terrain[cell] = road_id


## 返回该格的地形规则副本；始终包含 name / move_multiplier / vehicle_allowed。
func terrain_for(cell: Vector2i) -> Dictionary:
	if not _in_bounds(cell):
		return {}
	var terrain_id := str(cell_terrain.get(cell, DEFAULT_TERRAIN_ID))
	var rule = rules.get(terrain_id, rules.get(DEFAULT_TERRAIN_ID, {}))
	if typeof(rule) == TYPE_DICTIONARY:
		return (rule as Dictionary).duplicate(true)
	return {"id": DEFAULT_TERRAIN_ID, "name": "开阔地面", "move_multiplier": 1.0, "vehicle_allowed": true}


func terrain_id_at(cell: Vector2i) -> String:
	var terrain := terrain_for(cell)
	return str(terrain.get("id", DEFAULT_TERRAIN_ID))


func feature_for(cell: Vector2i) -> String:
	return str(cell_features.get(cell, ""))


func move_multiplier(cell: Vector2i) -> float:
	if not _in_bounds(cell):
		return 1.0
	return maxf(float(terrain_for(cell).get("move_multiplier", 1.0)), 0.0)


func vehicle_allowed(cell: Vector2i) -> bool:
	if not _in_bounds(cell):
		return false
	return bool(terrain_for(cell).get("vehicle_allowed", true))


func is_passable(cell: Vector2i, is_vehicle: bool) -> bool:
	if not _in_bounds(cell):
		return false
	if is_vehicle and not vehicle_allowed(cell):
		return false
	return true


## 供 A* 估算启发式时的最粗略代价；道路 0.5 是最小值。
func minimum_move_multiplier() -> float:
	var result := 1.0
	var first := true
	for terrain_id in rules:
		var rule = rules[terrain_id]
		if typeof(rule) != TYPE_DICTIONARY:
			continue
		var value := maxf(float((rule as Dictionary).get("move_multiplier", 1.0)), 0.0)
		if first or value < result:
			result = value
			first = false
	return result if not first else 1.0


func _install_default_rules() -> void:
	rules.clear()
	for terrain_id in DEFAULT_RULES:
		var source: Dictionary = DEFAULT_RULES[terrain_id]
		rules[str(terrain_id)] = {
			"id": str(terrain_id),
			"name": str(source["name"]),
			"move_multiplier": float(source["move_multiplier"]),
			"vehicle_allowed": bool(source["vehicle_allowed"]),
		}


func _apply_rule_overrides(raw) -> void:
	if typeof(raw) != TYPE_DICTIONARY:
		return
	var rule_data: Dictionary = raw
	for kind in rule_data:
		var definition = rule_data[kind]
		if typeof(definition) != TYPE_DICTIONARY:
			continue
		var terrain_id := str(kind)
		var entry: Dictionary
		if rules.has(terrain_id):
			entry = (rules[terrain_id] as Dictionary).duplicate(true)
		else:
			entry = {
				"id": terrain_id,
				"name": terrain_id,
				"move_multiplier": 1.0,
				"vehicle_allowed": true,
			}
		var source: Dictionary = definition
		if source.has("name"):
			entry["name"] = str(source["name"])
		if source.has("move_multiplier"):
			entry["move_multiplier"] = maxf(float(source["move_multiplier"]), 0.0)
		if source.has("vehicle_allowed"):
			entry["vehicle_allowed"] = bool(source["vehicle_allowed"])
		rules[terrain_id] = entry


func _fill_open() -> void:
	cell_terrain.clear()
	cell_features.clear()
	var default_id := DEFAULT_TERRAIN_ID if rules.has(DEFAULT_TERRAIN_ID) else str(rules.keys()[0])
	for row in range(rows):
		for col in range(columns):
			cell_terrain[Vector2i(col, row)] = default_id


func _append_feature(cell: Vector2i, kind: String) -> void:
	var feature_name := str(FEATURE_NAMES.get(kind, kind))
	var existing := str(cell_features.get(cell, ""))
	if existing.is_empty():
		cell_features[cell] = feature_name
	elif existing != feature_name:
		cell_features[cell] = existing + " / " + feature_name


func _in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < columns and cell.y < rows


func _parse_cell(key: String) -> Vector2i:
	var text := key.strip_edges().to_upper()
	if text.length() < 2:
		return Vector2i(-1, -1)
	var col := text.unicode_at(0) - 65
	var row_text := text.substr(1)
	if col < 0 or col > 25 or not row_text.is_valid_int():
		return Vector2i(-1, -1)
	return Vector2i(col, int(row_text) - 1)
