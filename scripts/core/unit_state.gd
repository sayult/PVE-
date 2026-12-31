class_name UnitState
extends RefCounted
## 单位状态生存层：所有单位共用的基础状态结构。
## 该层只保存单位自身的生存状态；地图位置、装备属性、战斗规则放在其他层。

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
## 战场识别特征值。
var battlefield_signature: float = 0.0
## 是否位于载具内部。
var in_vehicle: bool = false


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
	}
