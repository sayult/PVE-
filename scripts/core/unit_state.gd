class_name UnitState
extends RefCounted
## 单位状态生存层：所有单位共用的基础状态结构。
## 武器不是独立子单位，只是本单位 weapons 数组中的数据条目。

## 唯一 ID。
var id: String = ""
## 单位名称。
var name: String = ""
## 兵种类别，例如 "armor"、"infantry"、"artillery"。
var category: String = ""
## 编制规模，即当前可用兵力人数。
var personnel: int = 0
## 建制隶属，例如某个营、旅或"未指定"。
var affiliation: String = ""
## 直接上级单位的唯一 ID；空字符串表示没有上级（独立单位）。
var command_parent_id: String = ""
## 压制值，范围 0–100。
var suppression: float = 0.0
## 战场识别特征值；UI 用它换算暴露等级（0–24 低，25–49 中，50–74 高，75+ 极高）。
var battlefield_signature: float = 0.0
## 是否位于载具内部。
var in_vehicle: bool = false
## 关联载具的单位 ID；空字符串表示没有关联载具。
var vehicle_id: String = ""
## 本单位武器数组。每件武器的字段见 _weapon_from_dict()。
var weapons: Array[Dictionary] = []


## 从 JSON 数据字典建立单位状态；缺少唯一 ID 时返回 null。
static func from_dict(data: Dictionary) -> UnitState:
	var unit_id := str(data.get("id", "")).strip_edges()
	if unit_id.is_empty():
		return null

	var unit := UnitState.new()
	unit.id = unit_id
	unit.name = str(data.get("name", ""))
	unit.category = str(data.get("category", ""))
	unit.personnel = maxi(int(data.get("personnel", 0)), 0)
	unit.affiliation = str(data.get("affiliation", ""))
	unit.command_parent_id = str(data.get("command_parent_id", ""))
	unit.suppression = clampf(float(data.get("suppression", 0.0)), 0.0, 100.0)
	unit.battlefield_signature = float(data.get("battlefield_signature", 0.0))
	unit.in_vehicle = bool(data.get("in_vehicle", false))
	unit.vehicle_id = str(data.get("vehicle_id", ""))

	var raw_weapons = data.get("weapons", [])
	if typeof(raw_weapons) == TYPE_ARRAY:
		for raw_weapon in raw_weapons:
			var weapon := _weapon_from_dict(raw_weapon)
			if not weapon.is_empty():
				unit.weapons.append(weapon)
	return unit


## 转回可序列化的字典，便于存档或调试。
func to_dict() -> Dictionary:
	return {
		"id": id,
		"name": name,
		"category": category,
		"personnel": personnel,
		"affiliation": affiliation,
		"command_parent_id": command_parent_id,
		"suppression": suppression,
		"battlefield_signature": battlefield_signature,
		"in_vehicle": in_vehicle,
		"vehicle_id": vehicle_id,
		"weapons": weapons.duplicate(true),
	}


## 规范化单件武器。缺少 id 的条目返回空字典并被跳过。
static func _weapon_from_dict(raw) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var weapon_id := str(raw.get("id", "")).strip_edges()
	if weapon_id.is_empty():
		return {}

	var raw_range = raw.get("range_power", {})
	var range_power := {}
	for band in ["close", "mid", "far"]:
		var pair: Array[float] = [0.0, 0.0]
		if typeof(raw_range) == TYPE_DICTIONARY:
			var raw_pair = raw_range.get(band, [])
			if typeof(raw_pair) == TYPE_ARRAY and raw_pair.size() >= 2:
				pair = [maxf(float(raw_pair[0]), 0.0), maxf(float(raw_pair[1]), 0.0)]
		range_power[band] = pair

	var scaling := str(raw.get("scaling", "linear"))
	if scaling != "crew_threshold":
		scaling = "linear"

	var module_bias: Array[String] = []
	var raw_bias = raw.get("module_bias", [])
	if typeof(raw_bias) == TYPE_ARRAY:
		for entry in raw_bias:
			module_bias.append(str(entry))

	var ammo = raw.get("ammo", "Normal")
	var ammo_value: Variant
	if typeof(ammo) == TYPE_INT or typeof(ammo) == TYPE_FLOAT:
		ammo_value = int(ammo)
	elif typeof(ammo) == TYPE_STRING:
		ammo_value = ammo
	else:
		ammo_value = "Normal"

	return {
		"id": weapon_id,
		"name": str(raw.get("name", "")),
		"range_power": range_power,
		"exposure_mult": maxf(float(raw.get("exposure_mult", 1.0)), 0.0),
		"firing_signature": maxf(float(raw.get("firing_signature", 0.0)), 0.0),
		"requires_deploy": bool(raw.get("requires_deploy", false)),
		"ammo": ammo_value,
		"scaling": scaling,
		"min_crew": maxi(int(raw.get("min_crew", 1)), 1),
		"module_bias": module_bias,
	}
