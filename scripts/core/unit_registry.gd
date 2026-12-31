extends Node
## 全局单位注册表（Autoload）。游戏任何位置都可以通过 UnitRegistry 调用单位。
## 数据来自 data/units.json；新增单位只需在该文件的 units 数组里追加条目。

const UNITS_PATH := "res://data/units.json"

var _units: Array[UnitState] = []
var _units_by_id: Dictionary = {}


func _ready() -> void:
	reload()


func reload() -> void:
	_units.clear()
	_units_by_id.clear()
	if not FileAccess.file_exists(UNITS_PATH):
		push_error("找不到单位数据文件：%s" % UNITS_PATH)
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(UNITS_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("单位数据格式错误：%s" % UNITS_PATH)
		return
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
