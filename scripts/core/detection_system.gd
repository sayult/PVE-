class_name DetectionSystem
extends RefCounted
## 发现概率系统（Detection Probability）。
## 每个执行时间步对每个跨阵营“观察者 → 目标”对检定一次，并把成功合并到观察者阵营的
## side-level contact（玩家侧 / AI 侧各一份列表）。contact 只持有估计格，不持有 true_hex。
## 不负责命中、伤害或移动限制；Fire 门控 API 只读取本方 contact。

const BASE_DETECT_BY_TYPE := {
	"infantry_squad": 0.60,
	"recon_vehicle": 0.80,
	"mbt": 0.75,
	"towed_artillery": 0.50,
}

const OBSERVE_RANGES_BY_TYPE := {
	"infantry_squad": {"personnel": 3.0, "vehicle": 4.0},
	"recon_vehicle": {"personnel": 5.0, "vehicle": 7.0},
	"mbt": {"personnel": 4.0, "vehicle": 5.0},
	"towed_artillery": {"personnel": 3.0, "vehicle": 4.0},
}

## 被观察单位类型对应的基础隐蔽值（C 的 base_concealment）。
## 注意：base_detect 的表按观察者类型；base_concealment 的表按被观察单位类型。
const BASE_CONCEALMENT_BY_TYPE := {
	"infantry_squad": 0.60,
	"recon_vehicle": 0.80,
	"mbt": 0.75,
	"towed_artillery": 0.50,
}

## 目标姿态的隐蔽加值（分项加法）。
const POSTURE_CONCEALMENT := {
	"stealth_search": 0.10,
	"tactical_move": 0.0,
	"advance": -0.05,
	"forced_march": -0.10,
	"assault": -0.10,
	"hold_guard": 0.10,
}

const SUPPRESSED_THRESHOLD := 25.0
const DENSE_FOREST_TERRAIN := "forest"
const SPARSE_FOREST_TERRAIN := "sparse_forest"
const SPARSE_FOREST_LOS_MULT := 0.75
const MAX_CONCEALMENT := 0.95
const MIN_P_SINGLE := 0.01

## 等距五档接触状态。position_confidence / uncertainty_radius 与表一致。
const CONTACT_BUCKETS := [
	{
		"state": "unknown", "min_p": 0.0, "max_p": 0.20,
		"confidence": 0.0, "radius": -1.0, "radius_min": -1.0, "radius_label": "—",
	},
	{
		"state": "suspected", "min_p": 0.20, "max_p": 0.40,
		"confidence": 0.25, "radius": 2.0, "radius_min": 2.0, "radius_label": "±2 格",
	},
	{
		"state": "detected", "min_p": 0.40, "max_p": 0.60,
		"confidence": 0.50, "radius": 1.0, "radius_min": 1.0, "radius_label": "±1 格",
	},
	{
		"state": "identified", "min_p": 0.60, "max_p": 0.80,
		"confidence": 0.75, "radius": 1.0, "radius_min": 0.0, "radius_label": "±0–1 格",
	},
	{
		"state": "located", "min_p": 0.80, "max_p": 1.01,
		"confidence": 1.0, "radius": 0.0, "radius_min": 0.0, "radius_label": "0 格",
	},
]

## 估计位置随机游走的误差半径。故意允许估计误差大于虚线框半径，
## 以落实“detected 时 true_hex 可能在框内，也可能在框外”的规则。
const ESTIMATE_ERROR_RADIUS := {
	"suspected": 3,
	"detected": 2,
	"identified": 1,
	"located": 0,
}

const DIRECT_FIRE_STATES := ["detected", "identified", "located"]
const SUPPRESSION_FIRE_STATES := ["suspected", "detected", "identified", "located"]
## 直射倍率：只有 located 才获得 1.0；detected / identified 暂为占位阶梯值。
## 实际的 Fire 战斗系统接入前，可用这些常量或在此调整。
const DIRECT_FIRE_MULTIPLIER := {
	"detected": 0.50,
	"identified": 0.75,
	"located": 1.0,
}

var rng := RandomNumberGenerator.new()
## 估计位置使用独立随机流，避免改变检定 roll 的随机序列。
var estimate_rng := RandomNumberGenerator.new()
## side -> {target_id: contact}。"friendly" 是玩家侧认知，"enemy" 是 AI 侧认知。
var contact_lists: Dictionary = {}
var player_contacts: Dictionary = {}
var ai_contacts: Dictionary = {}
## 兼容旧代码：等价于玩家侧 contact 列表（敌军目标的玩家侧认知）。
var contacts: Dictionary = {}
## 每个跨阵营 pair 的 key 列表，仅用于逐 pair 检定。
var _pair_keys: Array[String] = []
var _units_by_id: Dictionary = {}
## 所有日志（字典化），同时按 verbose_logging 输出到控制台。
var logs: Array = []
var verbose_logging := true
var initialized := false


func initialize(units: Array) -> void:
	_units_by_id.clear()
	_pair_keys.clear()
	logs.clear()
	player_contacts.clear()
	ai_contacts.clear()
	contact_lists.clear()
	for raw in units:
		if raw is UnitState:
			var unit: UnitState = raw
			_units_by_id[unit.id] = unit
	for raw_observer in units:
		if not (raw_observer is UnitState):
			continue
		var observer: UnitState = raw_observer
		for raw_target in units:
			if not (raw_target is UnitState):
				continue
			var target: UnitState = raw_target
			if observer.id == target.id or observer.side == target.side:
				continue
			var key := pair_key(observer.id, target.id)
			if not _pair_keys.has(key):
				_pair_keys.append(key)
	for raw_target in units:
		if not (raw_target is UnitState):
			continue
		var target: UnitState = raw_target
		if target.side == "enemy":
			player_contacts[target.id] = _new_contact("friendly", target.id)
		elif target.side == "friendly":
			ai_contacts[target.id] = _new_contact("enemy", target.id)
	contact_lists = {"friendly": player_contacts, "enemy": ai_contacts}
	contacts = player_contacts
	rng.randomize()
	estimate_rng.randomize()
	initialized = true


func pair_key(observer_id: String, target_id: String) -> String:
	return observer_id + "->" + target_id


func contacts_for_side(side: String) -> Dictionary:
	return contact_lists.get(side, {})


## 指定阵营对指定目标的 contact。玩家侧传 "friendly"，AI 侧传 "enemy"。
func contact_for(side: String, target_id: String) -> Dictionary:
	return contacts_for_side(side).get(target_id, {})


func player_contact(target_id: String) -> Dictionary:
	return contact_for("friendly", target_id)


func ai_contact(target_id: String) -> Dictionary:
	return contact_for("enemy", target_id)


func all_contacts() -> Array:
	var result: Array = []
	for side in ["friendly", "enemy"]:
		var side_contacts: Dictionary = contact_lists.get(side, {})
		for contact in side_contacts.values():
			result.append(contact)
	return result


## 兼容旧接口：由观察者所属阵营解析到该阵营对目标的 contact。
func get_contact(observer_id: String, target_id: String) -> Dictionary:
	var observer := _units_by_id.get(observer_id, null) as UnitState
	if observer == null:
		return {}
	return contact_for(observer.side, target_id)


func contact_state_for(observer_id: String, target_id: String) -> String:
	var contact := get_contact(observer_id, target_id)
	return str(contact.get("state", "unknown"))


func contacts_for_target(target_id: String, observer_side: String = "friendly") -> Array:
	var contact := contact_for(observer_side, target_id)
	return [contact] if not contact.is_empty() else []


func best_contact_for_target(target_id: String, observer_side: String = "friendly") -> Dictionary:
	return contact_for(observer_side, target_id)


## Fire 门控：直接使用指定阵营 contact，不读取目标 true_hex。
## detected+ 允许直射；suspected 只允许压制；located 的直射倍率为 1.0。
func fire_gate(side: String, target_id: String) -> Dictionary:
	var contact := contact_for(side, target_id)
	var state := str(contact.get("state", "unknown"))
	var can_direct := state in DIRECT_FIRE_STATES
	var can_suppress := state in SUPPRESSION_FIRE_STATES
	var mode := "none"
	if can_direct:
		mode = "direct"
	elif can_suppress:
		mode = "suppression"
	var multiplier := float(DIRECT_FIRE_MULTIPLIER.get(state, 0.0)) if can_direct else 0.0
	return {
		"side": side,
		"target_id": target_id,
		"contact_state": state,
		"state": state,
		"allowed": can_direct or can_suppress,
		"can_direct_fire": can_direct,
		"can_suppress": can_suppress,
		"mode": mode,
		"fire_multiplier": multiplier,
		"multiplier": multiplier,
		"aim_hex": contact.get("estimated_hex", HexGrid.INVALID_CELL),
		"contact": contact,
	}


## AI 的 Fire 门控入口：必须用敌方（AI 侧）对玩家目标的 contact。
func ai_fire_gate(attacker_id: String, target_id: String) -> Dictionary:
	var attacker := _units_by_id.get(attacker_id, null) as UnitState
	if attacker == null or attacker.side != "enemy":
		return {}
	return fire_gate("enemy", target_id)


## 单个 pair 的概率计算（不掷骰、不改接触状态），供正式检定和 UI 预览共用。
func evaluate_pair(
	observer: UnitState,
	target: UnitState,
	observer_cell: Vector2i,
	target_cell: Vector2i,
	terrain_map: TerrainMap,
	grid: HexGrid,
	observer_moving: bool,
	target_moving: bool,
	observer_stance: String,
	target_stance: String,
	target_firing: bool
) -> Dictionary:
	var result := {
		"checked": false, "skip_reason": "",
		"c_raw": 0.0, "c_clamped": 0.0,
		"base_concealment": 0.0, "terrain_mod": 0.0, "posture_mod": 0.0, "state_mod": 0.0,
		"base_detect": 0.0, "distance_mod": 0.0, "los_mod": 0.0,
		"sensor_mod": 1.0, "observer_state_mod": 1.0, "target_state_mod": 1.0,
		"p_single_raw": 0.0, "p_single": 0.0,
		"distance": 0, "observe_range": 0.0, "sparse_forests": 0,
		"observer_cell": observer_cell, "target_cell": target_cell,
		"observer_elevation": 0, "target_elevation": 0,
		"los_reason": "",
	}
	if observer == null or target == null:
		result["skip_reason"] = "invalid_unit"
		return result

	# 目标隐蔽值 C：分项加法，先钳到 0.95。
	result["base_concealment"] = base_concealment_for(target)
	result["terrain_mod"] = terrain_map.concealment(target_cell) if terrain_map != null else 0.0
	result["posture_mod"] = float(POSTURE_CONCEALMENT.get(target_stance, 0.0))
	result["state_mod"] = _target_concealment_state_mod(target, target_moving, target_firing)
	var c_raw := float(result["base_concealment"]) + float(result["terrain_mod"]) \
		+ float(result["posture_mod"]) + float(result["state_mod"])
	result["c_raw"] = c_raw
	result["c_clamped"] = clampf(c_raw, 0.0, MAX_CONCEALMENT)
	if terrain_map == null or grid == null:
		result["skip_reason"] = "invalid_map"
		return result
	if not grid.in_bounds(observer_cell) or not grid.in_bounds(target_cell):
		result["skip_reason"] = "invalid_cell"
		return result

	result["base_detect"] = base_detect_for(observer)
	var distance := grid.distance(observer_cell, target_cell)
	result["distance"] = distance
	var observe_range := observe_range_for(observer, target)
	result["observe_range"] = observe_range
	result["observer_elevation"] = terrain_map.los_elevation(observer_cell)
	result["target_elevation"] = terrain_map.los_elevation(target_cell)

	if observe_range <= 0.0 or float(distance) > observe_range + 0.0001:
		result["skip_reason"] = "distance"
		result["distance_mod"] = 0.0
		return result
	result["distance_mod"] = 1.0 if float(distance) <= observe_range * 0.5 + 0.0001 else 0.5

	var los := detection_los_modifier(observer_cell, target_cell, terrain_map, grid)
	result["los_mod"] = float(los.get("mod", 0.0))
	result["sparse_forests"] = int(los.get("sparse_forests", 0))
	result["los_reason"] = str(los.get("reason", ""))
	if float(los.get("mod", 0.0)) <= 0.0001:
		result["skip_reason"] = "los_" + str(los.get("reason", "blocked"))
		return result

	result["sensor_mod"] = maxf(float(observer.sensor_mod), 0.0)
	result["observer_state_mod"] = observer_state_mod_for(observer, observer_moving)
	result["target_state_mod"] = target_state_mod_for(target, target_moving, target_firing)
	var p_raw := float(result["base_detect"]) \
		* float(result["distance_mod"]) \
		* float(result["los_mod"]) \
		* (1.0 - float(result["c_clamped"])) \
		* float(result["sensor_mod"]) \
		* float(result["observer_state_mod"]) \
		* float(result["target_state_mod"])
	result["p_single_raw"] = p_raw
	result["p_single"] = clampf(p_raw, MIN_P_SINGLE, 1.0)
	result["checked"] = true
	return result


## 是否被高地/山脊/建筑阻挡；密林无论如何阻挡；疏林按 0.75 的格数衰减。
func detection_los_modifier(
	observer_cell: Vector2i, target_cell: Vector2i,
	terrain_map: TerrainMap, grid: HexGrid
) -> Dictionary:
	if terrain_map == null or grid == null:
		return {"mod": 0.0, "reason": "invalid_map", "sparse_forests": 0}
	var line := grid.hex_line(observer_cell, target_cell)
	var observer_elevation := terrain_map.los_elevation(observer_cell)
	var sparse_forests := 0
	for i in range(1, line.size() - 1):
		var cell := line[i]
		var terrain_id := terrain_map.terrain_id_at(cell)
		if terrain_id == DENSE_FOREST_TERRAIN:
			return {
				"mod": 0.0, "reason": "dense_forest", "sparse_forests": sparse_forests,
				"blocker": cell,
			}
		if terrain_id == SPARSE_FOREST_TERRAIN:
			sparse_forests += 1
		if terrain_map.los_elevation(cell) > observer_elevation:
			return {
				"mod": 0.0, "reason": "elevation", "sparse_forests": sparse_forests,
				"blocker": cell,
			}
	return {
		"mod": pow(SPARSE_FOREST_LOS_MULT, float(sparse_forests)),
		"reason": "clear", "sparse_forests": sparse_forests,
	}


func base_detect_for(observer: UnitState) -> float:
	if observer == null:
		return 0.0
	if observer.base_detect > 0.0:
		return clampf(observer.base_detect, 0.0, 1.0)
	return float(BASE_DETECT_BY_TYPE.get(observer.unit_type, 0.60))


func base_concealment_for(target: UnitState) -> float:
	if target == null:
		return 0.0
	if target.base_concealment >= 0.0:
		return target.base_concealment
	return float(BASE_CONCEALMENT_BY_TYPE.get(target.unit_type, 0.60))


func observe_range_for(observer: UnitState, target: UnitState) -> float:
	if observer == null or target == null:
		return 0.0
	var target_vehicle := is_vehicle_target(target)
	var override_range := observer.observe_vehicle_range if target_vehicle else observer.observe_personnel_range
	if override_range > 0.0:
		return override_range
	var profile = OBSERVE_RANGES_BY_TYPE.get(observer.unit_type, {})
	if typeof(profile) == TYPE_DICTIONARY:
		return float((profile as Dictionary).get("vehicle" if target_vehicle else "personnel", 3.0))
	return 4.0 if target_vehicle else 3.0


func is_vehicle_target(target: UnitState) -> bool:
	if target == null:
		return false
	return target.category == "armor" or target.unit_type in ["mbt", "recon_vehicle"]


## 观察者状态修正；同一时刻取表中优先级最高的一项（压制/疲劳/移动/正常）。
func observer_state_mod_for(observer: UnitState, moving: bool) -> float:
	if observer == null:
		return 1.0
	if observer.suppression >= SUPPRESSED_THRESHOLD:
		return 0.50
	if observer.fatigue == "spent":
		return 0.50
	if observer.fatigue == "tired":
		return 0.75
	if moving:
		return 0.75
	return 1.0


## 目标状态修正；开火 > 移动 > 被压制 > 静止未开火。
func target_state_mod_for(target: UnitState, moving: bool, firing: bool) -> float:
	if target == null:
		return 1.0
	if firing:
		return 1.50
	if moving:
		return 1.20
	if target.suppression >= SUPPRESSED_THRESHOLD:
		return 1.10
	return 0.80


## C 中的 state_mod：目标状态对隐蔽值的加值。
func _target_concealment_state_mod(target: UnitState, moving: bool, firing: bool) -> float:
	var mod := 0.0
	if firing:
		mod -= 0.10
	elif moving:
		mod -= 0.05
	if target.suppression >= SUPPRESSED_THRESHOLD:
		mod -= 0.05
	if target.in_vehicle:
		mod += 0.05
	return mod


func state_index_for_p(p_single: float) -> int:
	var p := clampf(p_single, 0.0, 1.0)
	for i in range(CONTACT_BUCKETS.size()):
		var max_p := float(CONTACT_BUCKETS[i].get("max_p", 1.0))
		if p < max_p or i == CONTACT_BUCKETS.size() - 1:
			return i
	return 0


func state_name_for_p(p_single: float) -> String:
	return str(CONTACT_BUCKETS[state_index_for_p(p_single)].get("state", "unknown"))


static func state_label(state_name: String) -> String:
	match state_name:
		"unknown":
			return "UNKNOWN"
		"suspected":
			return "SUSPECTED"
		"detected":
			return "DETECTED"
		"identified":
			return "IDENTIFIED"
		"located":
			return "LOCATED"
		_:
			return state_name.to_upper()


func cumulative_probability(p_single: float, remaining_steps: int) -> float:
	if remaining_steps <= 0:
		return 0.0
	var p := clampf(p_single, 0.0, 1.0)
	return 1.0 - pow(1.0 - p, float(remaining_steps))


## 执行一个时间步：对每个跨阵营 pair 检定一次，并把结果合并到观察者阵营的 side-level contact。
func process_step(
	turn_number: int,
	step_index: int,
	time_seconds: float,
	grid: HexGrid,
	terrain_map: TerrainMap,
	snapshots: Dictionary,
	write_log: bool = true
) -> Array:
	var results: Array = []
	var best_checks: Dictionary = {}
	for key in _pair_keys:
		var arrow := key.find("->")
		if arrow < 0:
			continue
		var observer_id := key.substr(0, arrow)
		var target_id := key.substr(arrow + 2)
		var observer := _units_by_id.get(observer_id, null) as UnitState
		var target := _units_by_id.get(target_id, null) as UnitState
		if observer == null or target == null:
			continue
		var observer_contact := contact_for(observer.side, target.id)
		if observer_contact.is_empty():
			continue
		var observer_snap: Dictionary = snapshots.get(observer.id, {})
		var target_snap: Dictionary = snapshots.get(target.id, {})
		var observer_cell: Vector2i = observer_snap.get("cell", HexGrid.INVALID_CELL)
		var target_cell: Vector2i = target_snap.get("cell", HexGrid.INVALID_CELL)
		var observer_moving := bool(observer_snap.get("moving", false))
		var target_moving := bool(target_snap.get("moving", false))
		var observer_stance := str(observer_snap.get("stance", "tactical_move"))
		var target_stance := str(target_snap.get("stance", "tactical_move"))
		var target_firing := bool(target_snap.get("firing", false)) or target.fired_this_step
		var evaluated := evaluate_pair(
			observer, target, observer_cell, target_cell, terrain_map, grid,
			observer_moving, target_moving, observer_stance, target_stance, target_firing
		)
		var p_single := float(evaluated.get("p_single", 0.0))
		var roll := -1.0
		var success := false
		var reachable_state := ""
		var state_upgraded := false
		var reachable_index := -1
		if bool(evaluated.get("checked", false)):
			roll = rng.randf()
			success = roll <= p_single
			reachable_index = state_index_for_p(p_single)
			reachable_state = str(CONTACT_BUCKETS[reachable_index].get("state", "unknown"))
			if success and reachable_index > int(observer_contact.get("state_index", 0)):
				_apply_contact_bucket(observer_contact, reachable_index, target_cell, grid)
				state_upgraded = true
				observer_contact["success_count"] = int(observer_contact.get("success_count", 0)) + 1
				observer_contact["last_upgrade_observer_id"] = observer.id

		var record := evaluated.duplicate(true)
		record["observer_id"] = observer.id
		record["observer_side"] = observer.side
		record["target_id"] = target.id
		record["turn"] = turn_number
		record["step"] = step_index
		record["time_seconds"] = time_seconds
		record["roll"] = roll
		record["success"] = success
		record["reachable_state"] = reachable_state
		record["contact_state"] = str(observer_contact.get("state", "unknown"))
		record["state_index"] = int(observer_contact.get("state_index", 0))
		record["position_confidence"] = float(observer_contact.get("position_confidence", 0.0))
		record["uncertainty_radius"] = float(observer_contact.get("uncertainty_radius", -1.0))
		record["uncertainty_label"] = str(observer_contact.get("uncertainty_label", "—"))
		record["estimated_hex"] = observer_contact.get("estimated_hex", HexGrid.INVALID_CELL)
		record["state_upgraded"] = state_upgraded
		observer_contact["observer_checks"][observer.id] = record.duplicate(true)
		results.append(record)
		logs.append(record)
		if state_upgraded:
			observer_contact["last_upgrade_check"] = record.duplicate(true)
		if write_log:
			_log_record(record)

		var side_key := observer.side + "|" + target.id
		if not best_checks.has(side_key) or _is_better_check(record, best_checks[side_key]):
			best_checks[side_key] = record

	# located 必须始终等于真实格；即使本时间步没有新的成功检定，也要同步。
	for side in ["friendly", "enemy"]:
		var side_contacts: Dictionary = contacts_for_side(side)
		for contact in side_contacts.values():
			if str(contact.get("state", "")) != "located":
				continue
			var target_id := str(contact.get("target_id", ""))
			var target_snap: Dictionary = snapshots.get(target_id, {})
			var target_cell: Vector2i = target_snap.get("cell", HexGrid.INVALID_CELL)
			if target_cell != HexGrid.INVALID_CELL:
				contact["estimated_hex"] = target_cell

	# 每个 side → target 取本时间步概率最高的一次检定作为 UI 标定明细。
	for side_key in best_checks:
		var record: Dictionary = best_checks[side_key]
		var side := str(record.get("observer_side", "friendly"))
		var target_id := str(record.get("target_id", ""))
		var contact := contact_for(side, target_id)
		if contact.is_empty():
			continue
		record["contact_state"] = str(contact.get("state", "unknown"))
		record["state_index"] = int(contact.get("state_index", 0))
		record["position_confidence"] = float(contact.get("position_confidence", 0.0))
		record["uncertainty_radius"] = float(contact.get("uncertainty_radius", -1.0))
		record["uncertainty_label"] = str(contact.get("uncertainty_label", "—"))
		record["estimated_hex"] = contact.get("estimated_hex", HexGrid.INVALID_CELL)
		contact["last_check"] = record.duplicate(true)
		contact["last_observer_id"] = str(record.get("observer_id", ""))
		contact["last_step"] = int(record.get("step", step_index))
		contact["last_turn"] = int(record.get("turn", turn_number))
		contact["last_time_seconds"] = float(record.get("time_seconds", time_seconds))
		contact["last_p_single"] = float(record.get("p_single", 0.0))
		contact["last_c_raw"] = float(record.get("c_raw", 0.0))
		contact["last_c_clamped"] = float(record.get("c_clamped", 0.0))
		contact["last_base_detect"] = float(record.get("base_detect", 0.0))
		contact["last_distance_mod"] = float(record.get("distance_mod", 0.0))
		contact["last_los_mod"] = float(record.get("los_mod", 0.0))
		contact["last_sensor_mod"] = float(record.get("sensor_mod", 1.0))
		contact["last_observer_state_mod"] = float(record.get("observer_state_mod", 1.0))
		contact["last_target_state_mod"] = float(record.get("target_state_mod", 1.0))
		contact["last_skip_reason"] = str(record.get("skip_reason", ""))
		contact["last_distance"] = int(record.get("distance", 0))
		contact["last_observe_range"] = float(record.get("observe_range", 0.0))
		contact["last_roll"] = float(record.get("roll", -1.0))
		contact["last_success"] = bool(record.get("success", false))
		contact["last_reachable_state"] = str(record.get("reachable_state", ""))
		contact["last_state_upgraded"] = bool(record.get("state_upgraded", false))
	return results


func _is_better_check(candidate: Dictionary, current: Dictionary) -> bool:
	var candidate_checked := bool(candidate.get("checked", false))
	var current_checked := bool(current.get("checked", false))
	if candidate_checked != current_checked:
		return candidate_checked
	var candidate_p := float(candidate.get("p_single", 0.0))
	var current_p := float(current.get("p_single", 0.0))
	if not is_equal_approx(candidate_p, current_p):
		return candidate_p > current_p
	if bool(candidate.get("success", false)) != bool(current.get("success", false)):
		return bool(candidate.get("success", false))
	return false


func _new_contact(side: String, target_id: String) -> Dictionary:
	return {
		"side": side,
		"target_id": target_id,
		"state": "unknown",
		"state_index": 0,
		"position_confidence": 0.0,
		"uncertainty_radius": -1.0,
		"uncertainty_radius_min": -1.0,
		"uncertainty_label": "—",
		## 玩家/AI 地图与火控使用的估计格；不是 true_hex。
		"estimated_hex": HexGrid.INVALID_CELL,
		## 本时间步中该侧概率最高的一次检定（兼容/汇总用）。
		"last_check": {},
		"last_observer_id": "",
		## observer_id -> 该观察者最近一次检定记录，供“选中观察者”标定卡读取。
		"observer_checks": {},
		## 最后一次使接触状态升级的检定。
		"last_upgrade_check": {},
		"last_upgrade_observer_id": "",
		"success_count": 0,
		"last_p_single": 0.0,
		"last_c_raw": 0.0,
		"last_c_clamped": 0.0,
		"last_base_detect": 0.0,
		"last_distance_mod": 0.0,
		"last_los_mod": 0.0,
		"last_sensor_mod": 1.0,
		"last_observer_state_mod": 1.0,
		"last_target_state_mod": 1.0,
		"last_skip_reason": "",
		"last_distance": 0,
		"last_observe_range": 0.0,
		"last_roll": -1.0,
		"last_success": false,
		"last_reachable_state": "",
		"last_step": 0,
		"last_turn": 0,
		"last_time_seconds": 0.0,
		"last_state_upgraded": false,
	}


func _apply_contact_bucket(
	contact: Dictionary,
	bucket_index: int,
	true_cell: Vector2i,
	grid: HexGrid
) -> void:
	var index := clampi(bucket_index, 0, CONTACT_BUCKETS.size() - 1)
	var bucket: Dictionary = CONTACT_BUCKETS[index]
	var new_state := str(bucket.get("state", "unknown"))
	contact["state"] = new_state
	contact["state_index"] = index
	contact["position_confidence"] = float(bucket.get("confidence", 0.0))
	contact["uncertainty_radius"] = float(bucket.get("radius", -1.0))
	contact["uncertainty_radius_min"] = float(bucket.get("radius_min", -1.0))
	contact["uncertainty_label"] = str(bucket.get("radius_label", "—"))
	contact["estimated_hex"] = _estimate_hex(grid, true_cell, new_state)


## 以 true_hex 为中心做随机游走，生成由该 contact 持有的估计位置。
## 误差半径故意大于 UI 虚线框；所以 true_hex 可能落在框内任意格，也可能在框外。
func _estimate_hex(grid: HexGrid, true_cell: Vector2i, state: String) -> Vector2i:
	var radius := int(ESTIMATE_ERROR_RADIUS.get(state, 0))
	if grid == null or radius <= 0 or not grid.in_bounds(true_cell):
		return true_cell
	var cell := true_cell
	for _step in range(radius):
		var choices := grid.neighbors(cell)
		if choices.is_empty():
			break
		cell = choices[estimate_rng.randi_range(0, choices.size() - 1)]
	return cell


func _log_record(record: Dictionary) -> void:
	var observer_id := str(record.get("observer_id", ""))
	var target_id := str(record.get("target_id", ""))
	var checked := bool(record.get("checked", false))
	var p_single := float(record.get("p_single", 0.0))
	var contact_state := str(record.get("contact_state", "unknown"))
	var c_raw := float(record.get("c_raw", 0.0))
	var c_clamped := float(record.get("c_clamped", 0.0))
	var line := "[DETECT] turn=%d step=%d t=%ds side=%s %s -> %s C_raw=%.4f C_clamped=%.4f [base=%.2f terrain=%.2f posture=%.2f state=%.2f] base_detect=%.2f dist_mod=%.2f los_mod=%.2f sensor=%.2f obs_state=%.2f tgt_state=%.2f p_raw=%.4f p=%.4f" % [
		int(record.get("turn", 0)), int(record.get("step", 0)), int(record.get("time_seconds", 0.0)),
		str(record.get("observer_side", "")), observer_id, target_id,
		c_raw, c_clamped,
		float(record.get("base_concealment", 0.0)), float(record.get("terrain_mod", 0.0)),
		float(record.get("posture_mod", 0.0)), float(record.get("state_mod", 0.0)),
		float(record.get("base_detect", 0.0)), float(record.get("distance_mod", 0.0)),
		float(record.get("los_mod", 0.0)), float(record.get("sensor_mod", 1.0)),
		float(record.get("observer_state_mod", 1.0)), float(record.get("target_state_mod", 1.0)),
		float(record.get("p_single_raw", 0.0)), p_single,
	]
	if checked:
		line += " roll=%.4f success=%s reachable=%s contact=%s conf=%.2f radius=%s" % [
			float(record.get("roll", -1.0)), str(record.get("success", false)),
			str(record.get("reachable_state", "")), contact_state,
			float(record.get("position_confidence", 0.0)), str(record.get("uncertainty_label", "—")),
		]
	else:
		line += " SKIP=%s contact=%s" % [
			str(record.get("skip_reason", "unknown")), contact_state,
		]
	print(line)
