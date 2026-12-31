extends Node
## 全局单位注册表（Autoload）。游戏任何位置都可以通过 UnitRegistry 调用单位和步兵姿态设置。
## 数据来自 data/units.json；单位、武器、步兵姿态与耗时都可以在该文件里手动修改。

const UNITS_PATH := "res://data/units.json"
const FALLBACK_DEFAULT_STANCE := "tactical_move"
## 文件缺少 infantry_stances 时使用的最小回退值，正常以 units.json 为准。
const FALLBACK_STANCE_ACTIONS: Array = [
	{"id": "stealth_search", "name": "隐蔽搜索", "minutes_per_cell": 5.76, "switch_minutes": 0.0, "allows_movement": true},
	{"id": "tactical_move", "name": "战术移动", "minutes_per_cell": 3.6, "switch_minutes": 0.0, "allows_movement": true},
	{"id": "advance", "name": "推进", "minutes_per_cell": 4.8, "switch_minutes": 0.0, "allows_movement": true},
	{"id": "forced_march", "name": "急行军", "minutes_per_cell": 2.5, "switch_minutes": 0.0, "allows_movement": true},
	{"id": "assault", "name": "突击", "minutes_per_cell": 2.88, "switch_minutes": 2.0, "allows_movement": true},
	{"id": "hold_guard", "name": "固守/警戒", "minutes_per_cell": 0.0, "switch_minutes": 1.0, "allows_movement": false},
]

var _units: Array[UnitState] = []
var _units_by_id: Dictionary = {}
var _stance_actions: Array[Dictionary] = []
var _stance_by_id: Dictionary = {}
var _default_stance_id := FALLBACK_DEFAULT_STANCE


func _ready() -> void:
	reload()


func reload() -> void:
	_units.clear()
	_units_by_id.clear()
	_load_fallback_stances()
	if not FileAccess.file_exists(UNITS_PATH):
		push_error("找不到单位数据文件：%s" % UNITS_PATH)
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(UNITS_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("单位数据格式错误：%s" % UNITS_PATH)
		return

	_load_stances(parsed.get("infantry_stances", {}))

	var entries = parsed.get("units", [])
	if typeof(entries) != TYPE_ARRAY:
		push_error("units.json 缺少 units 数组。")
		return

	for entry in entries:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var unit := UnitState.from_dict(entry)
		if unit == null:
			push_error("units.json 中有单位缺少唯一 id，已跳过。")
			continue
		if not add_unit(unit):
			push_error("单位 id 重复：%s" % unit.id)


func _load_fallback_stances() -> void:
	_stance_actions.clear()
	_stance_by_id.clear()
	for definition in FALLBACK_STANCE_ACTIONS:
		var stance_id := str(definition["id"])
		var copy: Dictionary = definition.duplicate(true)
		_stance_actions.append(copy)
		_stance_by_id[stance_id] = copy
	_default_stance_id = FALLBACK_DEFAULT_STANCE


func _load_stances(raw) -> void:
	if typeof(raw) != TYPE_DICTIONARY:
		push_warning("units.json 缺少 infantry_stances 对象，使用内置回退姿态。")
		return
	var entries = raw.get("actions", [])
	if typeof(entries) != TYPE_ARRAY:
		push_warning("infantry_stances 缺少 actions 数组，使用内置回退姿态。")
		return

	var parsed_actions: Array[Dictionary] = []
	var parsed_by_id: Dictionary = {}
	for entry in entries:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var stance_id := str(entry.get("id", "")).strip_edges()
		if stance_id.is_empty() or parsed_by_id.has(stance_id):
			continue
		var definition := {
			"id": stance_id,
			"name": str(entry.get("name", stance_id)),
			"minutes_per_cell": maxf(float(entry.get("minutes_per_cell", 0.0)), 0.0),
			"switch_minutes": maxf(float(entry.get("switch_minutes", 0.0)), 0.0),
			"allows_movement": bool(entry.get("allows_movement", true)),
		}
		parsed_actions.append(definition)
		parsed_by_id[stance_id] = definition

	if parsed_actions.is_empty():
		push_warning("infantry_stances 没有有效条目，使用内置回退姿态。")
		return
	_stance_actions = parsed_actions
	_stance_by_id = parsed_by_id

	var wanted_default := str(raw.get("default", "")).strip_edges()
	if parsed_by_id.has(wanted_default):
		_default_stance_id = wanted_default
	elif parsed_by_id.has(FALLBACK_DEFAULT_STANCE):
		_default_stance_id = FALLBACK_DEFAULT_STANCE
	else:
		_default_stance_id = str(parsed_actions[0]["id"])


func add_unit(unit: UnitState) -> bool:
	if unit == null or unit.id.is_empty() or _units_by_id.has(unit.id):
		return false
	_units_by_id[unit.id] = unit
	_units.append(unit)
	return true


func has_unit(unit_id: String) -> bool:
	return _units_by_id.has(unit_id)


func get_unit(unit_id: String) -> UnitState:
	return _units_by_id.get(unit_id, null)


func all_units() -> Array[UnitState]:
	var copy: Array[UnitState] = []
	copy.assign(_units)
	return copy


## 取得直接上级单位；没有上级或上级不存在时返回 null。
func command_parent_of(unit_id: String) -> UnitState:
	var unit := get_unit(unit_id)
	if unit == null or unit.command_parent_id.is_empty():
		return null
	return get_unit(unit.command_parent_id)


func stance_actions() -> Array[Dictionary]:
	var copy: Array[Dictionary] = []
	for definition in _stance_actions:
		copy.append(definition.duplicate(true))
	return copy


func stance_definitions() -> Dictionary:
	var copy: Dictionary = {}
	for stance_id in _stance_by_id:
		copy[stance_id] = _stance_by_id[stance_id].duplicate(true)
	return copy


func default_stance_id() -> String:
	return _default_stance_id


func stance_definition(stance_id: String) -> Dictionary:
	if not _stance_by_id.has(stance_id):
		return {}
	return _stance_by_id[stance_id]
