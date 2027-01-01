class_name DetectionSystem
extends RefCounted
## 发现概率系统（Detection Probability）。
## 每个执行时间步对每个“观察者 → 敌方潜在目标”对计算一次发现概率和接触状态。
## 不负责命中、伤害或移动限制；只产出接触状态、位置置信度、不确定半径与日志。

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

const BASE_CONCEALMENT_BY_TYPE := {
	"infantry_squad": 0.20,
	"recon_vehicle": 0.10,
	"mbt": 0.15,
	"towed_artillery": 0.20,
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

var rng := RandomNumberGenerator.new()
## observer_id -> target_id 的接触字典，也提供 contacts_for_target / best_contact_for_target。
var contacts: Dictionary = {}
## 每个 pair 的 key 列表。
var _pair_keys: Array[String] = []
var _units_by_id: Dictionary = {}
## 所有日志（字典化），同时按 verbose_logging 输出到控制台。
var logs: Array = []
var verbose_logging := true
var initialized := false


func initialize(units: Array) -> void:
	_units_by_id.clear()
	_pair_keys.clear()
	contacts.clear()
	logs.clear()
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
			if contacts.has(key):
				continue
			contacts[key] = _new_contact(observer.id, target.id)
			_pair_keys.append(key)
	rng.randomize()
	initialized = true


func pair_key(observer_id: String, target_id: String) -> String:
	return observer_id + "->" + target_id


func get_contact(observer_id: String, target_id: String) -> Dictionary:
	return contacts.get(pair_key(observer_id, target_id), {})


func contact_state_for(observer_id: String, target_id: String) -> String:
	var contact := get_contact(observer_id, target_id)
	return str(contact.get("state", "unknown"))


func contacts_for_target(target_id: String, observer_side: String = "friendly") -> Array:
	var result: Array = []
	for key in _pair_keys:
		var contact: Dictionary = contacts.get(key, {})
		if str(contact.get("target_id", "")) != target_id:
			continue
		var observer := _units_by_id.get(str(contact.get("observer_id", "")), null) as UnitState
		if observer == null or observer.side != observer_side:
			continue
		result.append(contact)
	return result


func best_contact_for_target(target_id: String, observer_side: String = "friendly") -> Dictionary:
	var best: Dictionary = {}
	var best_state := -1
	var best_confidence := -1.0
	var best_p := -1.0
	for contact in contacts_for_target(target_id, observer_side):
		var state_index := int(contact.get("state_index", 0))
		var confidence := float(contact.get("position_confidence", 0.0))
		var p_single := float(contact.get("last_p_single", 0.0))
		if state_index > best_state \
			or (state_index == best_state and confidence > best_confidence) \
			or (state_index == best_state and confidence == best_confidence and p_single > best_p):
			best = contact
			best_state = state_index
			best_confidence = confidence
			best_p = p_single
	return best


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
	return float(BASE_CONCEALMENT_BY_TYPE.get(target.unit_type, 0.20))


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


## 执行一个时间步：对每个跨阵营 pair 检定一次。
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
	for key in _pair_keys:
		var contact: Dictionary = contacts.get(key, {})
		if contact.is_empty():
			continue
		var observer := _units_by_id.get(str(contact.get("observer_id", "")), null) as UnitState
		var target := _units_by_id.get(str(contact.get("target_id", "")), null) as UnitState
		if observer == null or target == null:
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
		if bool(evaluated.get("checked", false)):
			roll = rng.randf()
			success = roll <= p_single
			var reachable_index := state_index_for_p(p_single)
			reachable_state = str(CONTACT_BUCKETS[reachable_index].get("state", "unknown"))
			if success and reachable_index > int(contact.get("state_index", 0)):
				_apply_contact_bucket(contact, reachable_index)
				state_upgraded = true

		contact["last_p_single"] = p_single
		contact["last_c_raw"] = float(evaluated.get("c_raw", 0.0))
		contact["last_c_clamped"] = float(evaluated.get("c_clamped", 0.0))
		contact["last_base_detect"] = float(evaluated.get("base_detect", 0.0))
		contact["last_distance_mod"] = float(evaluated.get("distance_mod", 0.0))
		contact["last_los_mod"] = float(evaluated.get("los_mod", 0.0))
		contact["last_sensor_mod"] = float(evaluated.get("sensor_mod", 1.0))
		contact["last_observer_state_mod"] = float(evaluated.get("observer_state_mod", 1.0))
		contact["last_target_state_mod"] = float(evaluated.get("target_state_mod", 1.0))
		contact["last_skip_reason"] = str(evaluated.get("skip_reason", ""))
		contact["last_distance"] = int(evaluated.get("distance", 0))
		contact["last_observe_range"] = float(evaluated.get("observe_range", 0.0))
		contact["last_roll"] = roll
		contact["last_success"] = success
		contact["last_reachable_state"] = reachable_state
		contact["last_step"] = step_index
		contact["last_turn"] = turn_number
		contact["last_time_seconds"] = time_seconds
		contact["last_state_upgraded"] = state_upgraded

		var record := evaluated.duplicate(true)
		record["observer_id"] = observer.id
		record["target_id"] = target.id
		record["turn"] = turn_number
		record["step"] = step_index
		record["time_seconds"] = time_seconds
		record["roll"] = roll
		record["success"] = success
		record["reachable_state"] = reachable_state
		record["contact_state"] = str(contact.get("state", "unknown"))
		record["state_index"] = int(contact.get("state_index", 0))
		record["position_confidence"] = float(contact.get("position_confidence", 0.0))
		record["uncertainty_radius"] = float(contact.get("uncertainty_radius", -1.0))
		record["uncertainty_label"] = str(contact.get("uncertainty_label", "—"))
		record["state_upgraded"] = state_upgraded
		results.append(record)
		logs.append(record)
		if write_log:
			_log_record(record)
	return results


func _new_contact(observer_id: String, target_id: String) -> Dictionary:
	return {
		"observer_id": observer_id,
		"target_id": target_id,
		"state": "unknown",
		"state_index": 0,
		"position_confidence": 0.0,
		"uncertainty_radius": -1.0,
		"uncertainty_radius_min": -1.0,
		"uncertainty_label": "—",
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


func _apply_contact_bucket(contact: Dictionary, bucket_index: int) -> void:
	var bucket: Dictionary = CONTACT_BUCKETS[clampi(bucket_index, 0, CONTACT_BUCKETS.size() - 1)]
	contact["state"] = str(bucket.get("state", "unknown"))
	contact["state_index"] = clampi(bucket_index, 0, CONTACT_BUCKETS.size() - 1)
	contact["position_confidence"] = float(bucket.get("confidence", 0.0))
	contact["uncertainty_radius"] = float(bucket.get("radius", -1.0))
	contact["uncertainty_radius_min"] = float(bucket.get("radius_min", -1.0))
	contact["uncertainty_label"] = str(bucket.get("radius_label", "—"))


func _log_record(record: Dictionary) -> void:
	var observer_id := str(record.get("observer_id", ""))
	var target_id := str(record.get("target_id", ""))
	var checked := bool(record.get("checked", false))
	var p_single := float(record.get("p_single", 0.0))
	var contact_state := str(record.get("contact_state", "unknown"))
	var c_raw := float(record.get("c_raw", 0.0))
	var c_clamped := float(record.get("c_clamped", 0.0))
	var line := "[DETECT] turn=%d step=%d t=%ds %s -> %s C_raw=%.4f C_clamped=%.4f base_detect=%.2f dist_mod=%.2f los_mod=%.2f sensor=%.2f obs_state=%.2f tgt_state=%.2f p=%.4f" % [
		int(record.get("turn", 0)), int(record.get("step", 0)), int(record.get("time_seconds", 0.0)),
		observer_id, target_id, c_raw, c_clamped,
		float(record.get("base_detect", 0.0)), float(record.get("distance_mod", 0.0)),
		float(record.get("los_mod", 0.0)), float(record.get("sensor_mod", 1.0)),
		float(record.get("observer_state_mod", 1.0)), float(record.get("target_state_mod", 1.0)),
		p_single,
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
