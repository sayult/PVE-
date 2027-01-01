class_name TerrainMap
extends RefCounted
## 地图地形、通过代价、高程与视线等效高程。
## 每个在 18×14 地图范围内的六角格都恰好有一种移动地形：
##   open   开阔地面（基础耗时 ×1.0，载具可进入，物理高程 0，视线高程 0）
##   forest 密林（基础耗时 ×1.8，载具禁止进入；物理高程 0，但视线等效高程 1）
##   sparse_forest 疏林（基础耗时 ×1.35，载具可进入；视线等效高程 0，用于发现概率的疏林衰减）
##   road   道路（基础耗时 ×0.5，载具可进入；覆盖在底层地形/地物之上）
## 现有 map.json 的 terrain 数组继续承担地图绘制：
##   - 与 terrain_rules 匹配的键（如 forest）成为移动地形；
##   - 其他键（如 highland、buildings）按 feature_rules 叠加为“地物”和物理高程。
## 道路最后覆盖移动地形，但保留底层地形/地物的物理高程与视线高程。
## 高程差只作用于移动代价和后续单位高程限制；树林的等效高程只参与视线判定。

const DEFAULT_TERRAIN_ID := "open"
const ROAD_TERRAIN_ID := "road"
const UPHILL_FACTOR_PER_LEVEL := 1.3
const DOWNHILL_FACTOR_PER_LEVEL := 0.4

const DEFAULT_RULES := {
	"open": {
		"name": "开阔地面", "move_multiplier": 1.0, "vehicle_allowed": true,
		"elevation": 0, "los_elevation": 0, "concealment": 0.0,
	},
	"forest": {
		"name": "密林", "move_multiplier": 1.8, "vehicle_allowed": false,
		"elevation": 0, "los_elevation": 1, "concealment": 0.30,
	},
	"sparse_forest": {
		"name": "疏林", "move_multiplier": 1.35, "vehicle_allowed": true,
		"elevation": 0, "los_elevation": 0, "concealment": 0.20,
	},
	"road": {
		"name": "道路", "move_multiplier": 0.5, "vehicle_allowed": true,
		"elevation": 0, "los_elevation": 0, "concealment": 0.0,
	},
}
const DEFAULT_FEATURE_RULES := {
	"highland": {"name": "高地", "elevation": 2, "los_elevation": 2, "concealment": 0.05},
	"buildings": {"name": "建筑群", "elevation": 1, "los_elevation": 1, "concealment": 0.25},
}
## 兼容旧接口：常用地物显示名；实际名称由 feature_rules 决定。
const FEATURE_NAMES := {
	"highland": "高地",
	"buildings": "建筑群",
}

var columns: int = 0
var rows: int = 0
## terrain_id -> {"id", "name", "move_multiplier", "vehicle_allowed", "elevation", "los_elevation", "concealment"}
var rules: Dictionary = {}
## feature_id -> {"name", "elevation", "los_elevation", "concealment"}
var feature_rules: Dictionary = {}
## Vector2i -> terrain_id，覆盖所有地图内格子。
var cell_terrain: Dictionary = {}
## Vector2i -> 地物显示名称（如“高地”“建筑群”）。
var cell_features: Dictionary = {}
## Vector2i -> 实际物理高程等级（用于移动高程差与后续单位高程限制）。
var cell_elevation: Dictionary = {}
## Vector2i -> 视线等效高程等级（树林按 1 级计，但不改变物理高程）。
var cell_los_elevation: Dictionary = {}
## Vector2i -> 地形/地物提供的隐蔽加值（底数，最终在检测系统中再钳制）。
var cell_concealment: Dictionary = {}


func _init(p_columns: int, p_rows: int) -> void:
	columns = maxi(p_columns, 1)
	rows = maxi(p_rows, 1)
	_install_default_rules()
	_install_default_feature_rules()
	_fill_open()


## 用 map.json 的 terrain_rules / feature_rules / terrain / roads 覆盖默认数据。
func load_map_data(data: Dictionary) -> void:
	_install_default_rules()
	_install_default_feature_rules()
	_apply_rule_overrides(data.get("terrain_rules", data.get("terrain_types", {})))
	_apply_feature_rule_overrides(data.get("feature_rules", {}))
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
					var rule: Dictionary = rules[terrain_id]
					_raise_elevations(cell, int(rule.get("elevation", 0)), int(rule.get("los_elevation", 0)))
					cell_concealment[cell] = maxf(
						float(cell_concealment.get(cell, 0.0)),
						float(rule.get("concealment", 0.0))
					)
				else:
					_append_feature(cell, terrain_id)
					var feature := _feature_rule(terrain_id)
					_raise_elevations(cell, int(feature.get("elevation", 0)), int(feature.get("los_elevation", 0)))
					cell_concealment[cell] = clampf(
						float(cell_concealment.get(cell, 0.0)) + float(feature.get("concealment", 0.0)),
						0.0, 0.95
					)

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
					# 道路覆盖移动地形，但底层地形/地物的高程保留。
					cell_terrain[cell] = road_id


## 返回该格的地形规则副本；始终包含 name / move_multiplier / vehicle_allowed / 高程字段。
func terrain_for(cell: Vector2i) -> Dictionary:
	if not _in_bounds(cell):
		return {}
	var terrain_id := str(cell_terrain.get(cell, DEFAULT_TERRAIN_ID))
	var rule = rules.get(terrain_id, rules.get(DEFAULT_TERRAIN_ID, {}))
	if typeof(rule) == TYPE_DICTIONARY:
		var result: Dictionary = (rule as Dictionary).duplicate(true)
		# 地物会叠加高程；terrain_for 返回该格实际的物理/视线高程，而不只是移动地形规则的值。
		result["elevation"] = physical_elevation(cell)
		result["los_elevation"] = los_elevation(cell)
		result["concealment"] = concealment(cell)
		return result
	return {
		"id": DEFAULT_TERRAIN_ID, "name": "开阔地面", "move_multiplier": 1.0,
		"vehicle_allowed": true, "elevation": 0, "los_elevation": 0, "concealment": 0.0,
	}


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


func physical_elevation(cell: Vector2i) -> int:
	if not _in_bounds(cell):
		return 0
	return int(cell_elevation.get(cell, 0))


func elevation_at(cell: Vector2i) -> int:
	return physical_elevation(cell)


func elevation(cell: Vector2i) -> int:
	return physical_elevation(cell)


func los_elevation(cell: Vector2i) -> int:
	if not _in_bounds(cell):
		return 0
	return int(cell_los_elevation.get(cell, 0))


func los_elevation_at(cell: Vector2i) -> int:
	return los_elevation(cell)


## 当前观察者的普通光学观察能力等于所处格的视线等效高程。
func sight_ability(cell: Vector2i) -> int:
	return los_elevation(cell)


## 目标格地形/地物提供的隐蔽加值（不含基础、姿态与状态）。
func concealment(cell: Vector2i) -> float:
	if not _in_bounds(cell):
		return 0.0
	return clampf(float(cell_concealment.get(cell, 0.0)), 0.0, 0.95)


## 从 from_cell 进入 to_cell 的方向性高差系数。
## 上坡每级 ×1.3，下坡每级 ×0.4，平地 ×1.0。
func elevation_step_factor(from_cell: Vector2i, to_cell: Vector2i) -> float:
	if not _in_bounds(from_cell) or not _in_bounds(to_cell):
		return 1.0
	var delta := physical_elevation(to_cell) - physical_elevation(from_cell)
	if delta > 0:
		return pow(UPHILL_FACTOR_PER_LEVEL, float(delta))
	if delta < 0:
		return pow(DOWNHILL_FACTOR_PER_LEVEL, float(-delta))
	return 1.0


## 进入 to_cell 的完整移动代价：基础地形代价 × 从 from_cell 到 to_cell 的高差系数。
func step_cost(from_cell: Vector2i, to_cell: Vector2i) -> float:
	if not _in_bounds(to_cell):
		return 1e20
	return move_multiplier(to_cell) * elevation_step_factor(from_cell, to_cell)


## 供旧的无地形路径使用的最粗略地形代价。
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
			"elevation": int(source.get("elevation", 0)),
			"los_elevation": int(source.get("los_elevation", source.get("elevation", 0))),
			"concealment": float(source.get("concealment", 0.0)),
		}


func _install_default_feature_rules() -> void:
	feature_rules.clear()
	for feature_id in DEFAULT_FEATURE_RULES:
		var source: Dictionary = DEFAULT_FEATURE_RULES[feature_id]
		feature_rules[str(feature_id)] = {
			"id": str(feature_id),
			"name": str(source["name"]),
			"elevation": int(source.get("elevation", 0)),
			"los_elevation": int(source.get("los_elevation", source.get("elevation", 0))),
			"concealment": float(source.get("concealment", 0.0)),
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
				"elevation": 0,
				"los_elevation": 0,
				"concealment": 0.0,
			}
		var source: Dictionary = definition
		if source.has("name"):
			entry["name"] = str(source["name"])
		if source.has("move_multiplier"):
			entry["move_multiplier"] = maxf(float(source["move_multiplier"]), 0.0)
		if source.has("vehicle_allowed"):
			entry["vehicle_allowed"] = bool(source["vehicle_allowed"])
		if source.has("concealment"):
			entry["concealment"] = clampf(float(source["concealment"]), 0.0, 0.95)
		var has_elevation := source.has("elevation")
		var has_los_elevation := source.has("los_elevation")
		if has_elevation:
			entry["elevation"] = int(source["elevation"])
		if has_los_elevation:
			entry["los_elevation"] = int(source["los_elevation"])
		elif has_elevation:
			entry["los_elevation"] = entry["elevation"]
		rules[terrain_id] = entry


func _apply_feature_rule_overrides(raw) -> void:
	if typeof(raw) != TYPE_DICTIONARY:
		return
	var rule_data: Dictionary = raw
	for kind in rule_data:
		var definition = rule_data[kind]
		if typeof(definition) != TYPE_DICTIONARY:
			continue
		var feature_id := str(kind)
		var entry: Dictionary
		if feature_rules.has(feature_id):
			entry = (feature_rules[feature_id] as Dictionary).duplicate(true)
		else:
			entry = {"id": feature_id, "name": feature_id, "elevation": 0, "los_elevation": 0, "concealment": 0.0}
		var source: Dictionary = definition
		if source.has("name"):
			entry["name"] = str(source["name"])
		if source.has("concealment"):
			entry["concealment"] = clampf(float(source["concealment"]), 0.0, 0.95)
		var has_elevation := source.has("elevation")
		var has_los_elevation := source.has("los_elevation")
		if has_elevation:
			entry["elevation"] = int(source["elevation"])
		if has_los_elevation:
			entry["los_elevation"] = int(source["los_elevation"])
		elif has_elevation:
			entry["los_elevation"] = entry["elevation"]
		feature_rules[feature_id] = entry


func _fill_open() -> void:
	cell_terrain.clear()
	cell_features.clear()
	cell_elevation.clear()
	cell_los_elevation.clear()
	cell_concealment.clear()
	var default_id := DEFAULT_TERRAIN_ID if rules.has(DEFAULT_TERRAIN_ID) else str(rules.keys()[0])
	var default_rule: Dictionary = rules.get(default_id, {})
	var default_elevation := int(default_rule.get("elevation", 0))
	var default_los := int(default_rule.get("los_elevation", default_elevation))
	var default_concealment := float(default_rule.get("concealment", 0.0))
	for row in range(rows):
		for col in range(columns):
			var cell := Vector2i(col, row)
			cell_terrain[cell] = default_id
			cell_elevation[cell] = default_elevation
			cell_los_elevation[cell] = default_los
			cell_concealment[cell] = default_concealment


func _feature_rule(feature_id: String) -> Dictionary:
	if feature_rules.has(feature_id):
		return feature_rules[feature_id]
	return {"id": feature_id, "name": feature_id, "elevation": 0, "los_elevation": 0, "concealment": 0.0}


func _append_feature(cell: Vector2i, kind: String) -> void:
	var feature := _feature_rule(kind)
	var feature_name := str(feature.get("name", kind))
	var existing := str(cell_features.get(cell, ""))
	if existing.is_empty():
		cell_features[cell] = feature_name
	elif existing != feature_name:
		cell_features[cell] = existing + " / " + feature_name


func _raise_elevations(cell: Vector2i, elevation: int, los_elevation: int) -> void:
	cell_elevation[cell] = maxi(int(cell_elevation.get(cell, 0)), elevation)
	cell_los_elevation[cell] = maxi(int(cell_los_elevation.get(cell, 0)), los_elevation)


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
