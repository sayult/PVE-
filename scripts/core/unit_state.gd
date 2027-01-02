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
## 阵营："friendly" 或 "enemy"；用于发现概率中区分观察者与潜在目标。
var side: String = "friendly"
## 引擎权威位置。敌方单位此值属于真值，不得直接用于玩家侧渲染、选择或面板文案；
## 玩家/AI 显示与火控应使用各自阵营 contact 的 estimated_hex / state。
var true_hex: Vector2i = HexGrid.INVALID_CELL
## 观察者类型，例如 infantry_squad / recon_vehicle / mbt / ifv / towed_artillery。
## 留空时由 category 推导，决定基础发现率与默认观察距离。
var unit_type: String = ""
## 疲劳状态：normal / tired / spent。
var fatigue: String = "normal"
## 本时间步是否开火；当前没有战斗系统，字段先供发现概率使用。
var fired_this_step: bool = false
## 本时间步是否刚被击中；工作簿 target_state_mod 中为 1.3。
var just_hit_this_step: bool = false
## 撤销/撤离状态；观察者撤离时工作簿降级规则会触发。当前没有撤离 UI。
var withdrawn: bool = false
## 目标基础隐蔽（小于 0 时使用类型默认值）。
var base_concealment: float = -1.0
## 基础发现率覆盖值（小于等于 0 时使用类型默认值）。
var base_detect: float = -1.0
## 观察距离覆盖值（小于等于 0 时使用类型默认值）。
var observe_personnel_range: float = 0.0
var observe_vehicle_range: float = 0.0
## 传感器修正；首版全部为 1.0。
var sensor_mod: float = 1.0
## 编制规模，即当前可用兵力人数。
var personnel: int = 0
## 建制隶属，例如某个营、旅或"未指定"。
var affiliation: String = ""
## 直接上级单位的唯一 ID；空字符串表示没有上级（独立单位）。
var command_parent_id: String = ""
## 压制值，范围 0–100。
var suppression: float = 0.0
## 是否位于载具内部。
var in_vehicle: bool = false
## 关联载具的单位 ID；空字符串表示没有关联载具。
var vehicle_id: String = ""
## 本单位武器数组。每件武器的字段见 _weapon_from_dict()。
var weapons: Array[Dictionary] = []


## 类别到默认观察者类型的映射。
static func _default_unit_type(p_category: String) -> String:
	match p_category:
		"armor":
			return "mbt"
		"infantry":
			return "infantry_squad"
		"artillery":
			return "towed_artillery"
		"ifv":
			return "ifv"
		_:
			return p_category


## 从 JSON 数据字典建立单位状态；缺少唯一 ID 时返回 null。
static func from_dict(data: Dictionary) -> UnitState:
	var unit_id := str(data.get("id", "")).strip_edges()
	if unit_id.is_empty():
		return null

	var unit := UnitState.new()
	unit.id = unit_id
	unit.name = str(data.get("name", ""))
	unit.category = str(data.get("category", ""))
	var raw_side := str(data.get("side", "friendly")).strip_edges().to_lower()
	unit.side = "enemy" if (
		raw_side in ["enemy", "red", "hostile", "opponent"] or raw_side.contains("敌")
	) else "friendly"
	unit.unit_type = str(data.get("unit_type", "")).strip_edges()
	if unit.unit_type.is_empty():
		unit.unit_type = _default_unit_type(unit.category)
	var raw_fatigue := str(data.get("fatigue", "normal")).strip_edges().to_lower()
	if raw_fatigue in ["tired", "疲劳"]:
		unit.fatigue = "tired"
	elif raw_fatigue in ["spent", "力竭", "疲惫"]:
		unit.fatigue = "spent"
	else:
		unit.fatigue = "normal"
	unit.fired_this_step = bool(data.get("fired_this_step", false))
	unit.just_hit_this_step = bool(data.get("just_hit_this_step", false))
	unit.withdrawn = bool(data.get("withdrawn", false))
	unit.base_concealment = float(data.get("base_concealment", -1.0))
	unit.base_detect = float(data.get("base_detect", -1.0))
	unit.observe_personnel_range = float(data.get("observe_personnel_range", 0.0))
	unit.observe_vehicle_range = float(data.get("observe_vehicle_range", 0.0))
	unit.sensor_mod = maxf(float(data.get("sensor_mod", 1.0)), 0.0)
	unit.personnel = maxi(int(data.get("personnel", 0)), 0)
	unit.affiliation = str(data.get("affiliation", ""))
	unit.command_parent_id = str(data.get("command_parent_id", ""))
	unit.suppression = clampf(float(data.get("suppression", 0.0)), 0.0, 100.0)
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
		"side": side,
		"unit_type": unit_type,
		"fatigue": fatigue,
		"fired_this_step": fired_this_step,
		"just_hit_this_step": just_hit_this_step,
		"withdrawn": withdrawn,
		"base_concealment": base_concealment,
		"base_detect": base_detect,
		"observe_personnel_range": observe_personnel_range,
		"observe_vehicle_range": observe_vehicle_range,
		"sensor_mod": sensor_mod,
		"personnel": personnel,
		"affiliation": affiliation,
		"command_parent_id": command_parent_id,
		"suppression": suppression,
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
