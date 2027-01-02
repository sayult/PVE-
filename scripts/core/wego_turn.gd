class_name WegoTurn
extends RefCounted
## 大回合状态：计划阶段、执行阶段、执行结束等待确认、下一回合。
## 步兵时间轴不计算单位所在起始格；时间由进入路径格的动作和该格姿态切换组成。

enum Phase { PLAN, EXECUTE, AFTER_ACTION }

const TURN_SECONDS := 600.0
const TIME_EPSILON := 0.0001
const COMMAND_DEFS: Array = [
	{"id": "hold", "label": "待机", "moves": false},
	{"id": "defend", "label": "防御", "moves": false},
	{"id": "move", "label": "机动", "moves": true},
	{"id": "assault", "label": "突击", "moves": true},
	{"id": "withdraw", "label": "撤退", "moves": true},
]

var phase: int = Phase.PLAN
var turn_number: int = 1
var turn_seconds: float = TURN_SECONDS
var commands: Dictionary = {}
var waypoints: Dictionary = {}
var routes: Dictionary = {}
var unit_categories: Dictionary = {}
var stance_defs: Dictionary = {}
var default_stance_id := "tactical_move"
## unit_id -> {Vector2i: stance_id}，仅步兵使用；起始格不参与姿态计时。
var stance_commands: Dictionary = {}
## 锁定执行时按单位保存姿态时间轴。
var timelines: Dictionary = {}
## 每个单位当前生效的步兵姿态；跨回合继续计划时沿用上一回合结束时的姿态。
var active_stances: Dictionary = {}
## 地图地形/通过代价；为空时全部按开阔地面 1.0 处理。
var terrain_map: TerrainMap
## 发现概率系统；接触状态跨回合保留。
var detection: DetectionSystem
## 单位 ID -> UnitState，用于发现概率读取阵营/类型/状态。
var unit_states: Dictionary = {}
var _detection_grid: HexGrid
var _turn_start_cells: Dictionary = {}
var _detection_steps_processed: int = 0


func initialize(
	units: Array[UnitState],
	p_stance_definitions: Dictionary = {},
	p_default_stance_id: String = "",
	p_terrain_map: TerrainMap = null
) -> void:
	terrain_map = p_terrain_map
	commands.clear()
	waypoints.clear()
	routes.clear()
	unit_categories.clear()
	stance_commands.clear()
	timelines.clear()
	for unit in units:
		commands[unit.id] = "hold"
		waypoints[unit.id] = []
		unit_categories[unit.id] = unit.category
		stance_commands[unit.id] = {}
	stance_defs = p_stance_definitions.duplicate(true) if not p_stance_definitions.is_empty() else UnitRegistry.stance_definitions()
	default_stance_id = p_default_stance_id if not p_default_stance_id.is_empty() else UnitRegistry.default_stance_id()
	if not stance_defs.has(default_stance_id) and not stance_defs.is_empty():
		default_stance_id = str(stance_defs.keys()[0])
	active_stances.clear()
	unit_states.clear()
	for unit in units:
		active_stances[unit.id] = default_stance_id
		unit_states[unit.id] = unit
	detection = DetectionSystem.new()
	detection.initialize(units)
	_detection_grid = null
	_turn_start_cells.clear()
	_detection_steps_processed = 0
	phase = Phase.PLAN
	turn_number = 1


func is_plan_phase() -> bool:
	return phase == Phase.PLAN


func is_executing() -> bool:
	return phase == Phase.EXECUTE


func is_after_action() -> bool:
	return phase == Phase.AFTER_ACTION


static func has_command(command_id: String) -> bool:
	for definition in COMMAND_DEFS:
		if str(definition["id"]) == command_id:
			return true
	return false


static func is_movement_command(command_id: String) -> bool:
	for definition in COMMAND_DEFS:
		if str(definition["id"]) == command_id:
			return bool(definition["moves"])
	return false


static func label_for(command_id: String) -> String:
	for definition in COMMAND_DEFS:
		if str(definition["id"]) == command_id:
			return str(definition["label"])
	return command_id


func command_of(unit_id: String) -> String:
	return str(commands.get(unit_id, "hold"))


func set_command(unit_id: String, command_id: String) -> bool:
	if phase != Phase.PLAN or not commands.has(unit_id) or not has_command(command_id):
		return false
	commands[unit_id] = command_id
	if not is_movement_command(command_id):
		waypoints[unit_id] = []
		routes.erase(unit_id)
		stance_commands[unit_id] = {}
	return true


func waypoints_for(unit_id: String) -> Array:
	if not waypoints.has(unit_id):
		return []
	return waypoints[unit_id]


func add_waypoint(unit_id: String, cell: Vector2i) -> bool:
	if phase != Phase.PLAN or not commands.has(unit_id):
		return false
	if not is_movement_command(command_of(unit_id)):
		commands[unit_id] = "move"
	if not waypoints.has(unit_id):
		waypoints[unit_id] = []
	var list: Array = waypoints[unit_id]
	if not list.has(cell):
		list.append(cell)
	return true


func remove_waypoint(unit_id: String, index: int) -> bool:
	if phase != Phase.PLAN or not waypoints.has(unit_id):
		return false
	var list: Array = waypoints[unit_id]
	if index < 0 or index >= list.size():
		return false
	list.remove_at(index)
	return true


func supports_stances(unit_id: String) -> bool:
	return str(unit_categories.get(unit_id, "")) == "infantry"


func stance_commands_for(unit_id: String) -> Dictionary:
	if not stance_commands.has(unit_id):
		return {}
	return stance_commands[unit_id]


func stance_command_at(unit_id: String, cell: Vector2i) -> String:
	var commands_for_unit: Dictionary = stance_commands.get(unit_id, {})
	return str(commands_for_unit.get(cell, ""))


func set_stance_command(unit_id: String, cell: Vector2i, stance_id: String) -> bool:
	if phase != Phase.PLAN or not commands.has(unit_id):
		return false
	if not supports_stances(unit_id) or not stance_defs.has(stance_id):
		return false
	if not stance_commands.has(unit_id):
		stance_commands[unit_id] = {}
	stance_commands[unit_id][cell] = stance_id
	return true


func remove_stance_command(unit_id: String, cell: Vector2i) -> bool:
	if phase != Phase.PLAN or not stance_commands.has(unit_id):
		return false
	var commands_for_unit: Dictionary = stance_commands[unit_id]
	if not commands_for_unit.has(cell):
		return false
	commands_for_unit.erase(cell)
	return true


## 路点或命令变化后，清除已经不在路线上的姿态命令；起始格不计时，也不保留姿态命令。
func prune_stance_commands(unit_id: String, route: Array) -> void:
	if phase != Phase.PLAN or not stance_commands.has(unit_id):
		return
	var valid_cells: Dictionary = {}
	for i in range(1, route.size()):
		valid_cells[route[i]] = true
	var commands_for_unit: Dictionary = stance_commands[unit_id]
	for cell in commands_for_unit.keys():
		if not valid_cells.has(cell):
			commands_for_unit.erase(cell)


## 计算步兵完整姿态时间轴；单位所在起始格不计入时间。
## entries 只包含路线进入的格（c1…cn）。每格：
##   move_seconds   = 从上一格移动到本格，按进入前姿态计时，再乘“目标格地形倍率 × 高程差系数”；
##   switch_seconds = 到达本格后切换姿态/整备的耗时（不受地形倍率影响）；
##   arrival_seconds = 到达本格累计；departure_seconds = 切换后的离开累计。
## move_executable 标记本格可在本回合内到达；switch_executable 标记本格切换也能完成。
func build_infantry_timeline(unit_id: String, route: Array, seconds_limit: float = TURN_SECONDS) -> Dictionary:
	if route.size() < 2 or not supports_stances(unit_id):
		return {}

	var entries: Array[Dictionary] = []
	var start_stance_id := str(active_stances.get(unit_id, default_stance_id))
	if not stance_defs.has(start_stance_id):
		start_stance_id = default_stance_id
	if not stance_defs.has(start_stance_id) and not stance_defs.is_empty():
		start_stance_id = str(stance_defs.keys()[0])
	var active_stance := start_stance_id
	var active_def: Dictionary = stance_defs.get(active_stance, {})
	var ready_time := 0.0
	var turn_open := true
	var stop_reason := "path_end"
	var reachable_index := 0
	var executed_seconds := 0.0

	for i in range(1, route.size()):
		if not bool(active_def.get("allows_movement", true)):
			stop_reason = "hold"
			break

		var incoming_stance := active_stance
		var incoming_def := active_def
		var incoming_name := str(incoming_def.get("name", incoming_stance))
		var incoming_rate := maxf(float(incoming_def.get("minutes_per_cell", 0.0)), 0.0)
		var cell: Vector2i = route[i]
		var previous_cell: Vector2i = route[i - 1]
		var terrain := terrain_at(cell)
		var terrain_multiplier := maxf(float(terrain.get("move_multiplier", 1.0)), 0.0)
		var elevation_from := 0
		var elevation_to := 0
		var elevation_factor := 1.0
		if terrain_map != null:
			elevation_from = terrain_map.physical_elevation(previous_cell)
			elevation_to = terrain_map.physical_elevation(cell)
			elevation_factor = terrain_map.elevation_step_factor(previous_cell, cell)
		var step_multiplier := terrain_multiplier * elevation_factor
		var move_seconds := incoming_rate * 60.0 * step_multiplier
		var arrival_seconds := ready_time + move_seconds

		var commanded := stance_command_at(unit_id, cell)
		var switch_seconds := 0.0
		var stance_changed := false
		if not commanded.is_empty() and stance_defs.has(commanded) and commanded != active_stance:
			var next_def: Dictionary = stance_defs[commanded]
			switch_seconds = maxf(float(next_def.get("switch_minutes", 0.0)), 0.0) * 60.0
			active_stance = commanded
			active_def = next_def
			stance_changed = true

		var departure_seconds := arrival_seconds + switch_seconds
		var allows_after := bool(active_def.get("allows_movement", true))
		var is_final := i == route.size() - 1
		var stops_here := is_final or not allows_after
		var entry := {
			"index": i,
			"cell": cell,
			"incoming_stance_id": incoming_stance,
			"incoming_stance_name": incoming_name,
			"incoming_minutes_per_cell": incoming_rate,
			"stance_id": active_stance,
			"stance_name": str(active_def.get("name", active_stance)),
			"minutes_per_cell": maxf(float(active_def.get("minutes_per_cell", 0.0)), 0.0),
			"allows_movement": allows_after,
			"stance_changed": stance_changed,
			"switch_minutes": switch_seconds / 60.0,
			"terrain_id": str(terrain.get("id", "open")),
			"terrain_name": str(terrain.get("name", "开阔地面")),
			"terrain_multiplier": terrain_multiplier,
			"elevation_from": elevation_from,
			"elevation_to": elevation_to,
			"elevation_delta": elevation_to - elevation_from,
			"elevation_factor": elevation_factor,
			"step_multiplier": step_multiplier,
			"move_seconds": move_seconds,
			"switch_seconds": switch_seconds,
			"cell_seconds": move_seconds + switch_seconds,
			"arrival_seconds": arrival_seconds,
			"departure_seconds": departure_seconds,
			"move_executable": false,
			"switch_executable": false,
			"stops_here": stops_here,
			"is_final": is_final,
		}

		var move_executable := turn_open and arrival_seconds <= seconds_limit + TIME_EPSILON
		entry["move_executable"] = move_executable
		if move_executable:
			reachable_index = i
			executed_seconds = maxf(executed_seconds, arrival_seconds)
			var switch_executable := departure_seconds <= seconds_limit + TIME_EPSILON
			entry["switch_executable"] = switch_executable
			if switch_executable:
				executed_seconds = maxf(executed_seconds, departure_seconds)
			else:
				turn_open = false
		else:
			turn_open = false

		entries.append(entry)
		ready_time = departure_seconds
		if not allows_after:
			stop_reason = "hold"
			break

	var executed_end_stance := start_stance_id
	if reachable_index > 0 and reachable_index <= entries.size():
		var reached_entry: Dictionary = entries[reachable_index - 1]
		if bool(reached_entry.get("switch_executable", false)):
			executed_end_stance = str(reached_entry.get("stance_id", executed_end_stance))
		else:
			executed_end_stance = str(reached_entry.get("incoming_stance_id", executed_end_stance))
	var reachable_cell: Vector2i = route[reachable_index]
	return {
		"unit_id": unit_id,
		"entries": entries,
		"planned_seconds": ready_time,
		"executed_seconds": executed_seconds,
		"limit_seconds": seconds_limit,
		"reachable_index": reachable_index,
		"reachable_cell": reachable_cell,
		"final_cell": reachable_cell,
		"exceeds_turn": ready_time > seconds_limit + TIME_EPSILON,
		"stop_reason": stop_reason,
		"start_stance_id": start_stance_id,
		"end_stance_id": executed_end_stance,
	}


func terrain_at(cell: Vector2i) -> Dictionary:
	if terrain_map != null:
		return terrain_map.terrain_for(cell)
	return {"id": "open", "name": "开阔地面", "move_multiplier": 1.0, "vehicle_allowed": true}


## 当前地图模型中，装甲兵种视为载具单位；密林禁止载具进入。
func is_vehicle_unit(unit_id: String) -> bool:
	return str(unit_categories.get(unit_id, "")) == "armor"


## 按单位与导航点计算完整最短路径。返回的路径包含起点与终点。
func build_routes(grid: HexGrid, start_cells: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for unit_id in commands.keys():
		var id := str(unit_id)
		if not start_cells.has(id) or not is_movement_command(command_of(id)):
			continue
		var plans: Array = waypoints.get(id, [])
		if plans.is_empty():
			continue
		var route: Array = [start_cells[id]]
		var current: Vector2i = start_cells[id]
		var is_vehicle := is_vehicle_unit(id)
		for waypoint in plans:
			var goal: Vector2i = waypoint
			if goal == current:
				continue
			var leg := grid.shortest_path(current, goal, terrain_map, is_vehicle)
			if leg.is_empty():
				break
			for i in range(1, leg.size()):
				route.append(leg[i])
			current = goal
		if route.size() > 1:
			result[id] = route
	return result


func preview_routes(grid: HexGrid, start_cells: Dictionary) -> Dictionary:
	return build_routes(grid, start_cells)


func lock_plan(grid: HexGrid, start_cells: Dictionary) -> bool:
	if phase != Phase.PLAN:
		return false
	routes = build_routes(grid, start_cells)
	timelines.clear()
	for unit_id in routes.keys():
		var id := str(unit_id)
		if supports_stances(id):
			timelines[id] = build_infantry_timeline(id, routes[id])
	_detection_grid = grid
	_turn_start_cells = start_cells.duplicate()
	for unit_id in start_cells:
		var unit := unit_states.get(str(unit_id), null) as UnitState
		var cell: Vector2i = start_cells[unit_id]
		if unit != null:
			unit.true_hex = cell
	_detection_steps_processed = 0
	phase = Phase.EXECUTE
	return true


## 执行时间轴走到回合末尾：进入“执行结束、等待确认”状态，不直接跳下一回合。
func complete_execution() -> bool:
	if phase != Phase.EXECUTE:
		return false
	# 无论上层是否逐步推进过时间，结束执行前都补完本回合剩余时间步的发现检定。
	advance_execution(TURN_SECONDS)
	phase = Phase.AFTER_ACTION
	return true


## 把执行时间推进到 seconds；每跨过 120 秒时间步就做一次发现检定。
func advance_execution(seconds: float) -> void:
	if phase != Phase.EXECUTE or detection == null or _detection_grid == null:
		return
	var step_limit := clampi(
		int(floor((seconds + TIME_EPSILON) / DetectionSystem.TIME_STEP_SECONDS)),
		0, DetectionSystem.TURN_STEPS
	)
	while _detection_steps_processed < step_limit:
		_detection_steps_processed += 1
		var step_seconds := float(_detection_steps_processed) * DetectionSystem.TIME_STEP_SECONDS
		var snapshots := execution_snapshots_at(step_seconds)
		for unit_id in snapshots:
			var unit := unit_states.get(str(unit_id), null) as UnitState
			var cell: Vector2i = (snapshots[unit_id] as Dictionary).get("cell", HexGrid.INVALID_CELL)
			if unit != null and cell != HexGrid.INVALID_CELL:
				unit.true_hex = cell
		detection.process_step(
			turn_number, _detection_steps_processed, step_seconds,
			_detection_grid, terrain_map, snapshots, true
		)


func detection_steps_processed() -> int:
	return _detection_steps_processed


func detection_remaining_steps() -> int:
	return maxi(DetectionSystem.TURN_STEPS - _detection_steps_processed, 0)


## 通用 Fire 门控：使用攻击方所属阵营的 contact，而不是任何 true_hex。
func fire_gate_for(attacker_id: String, target_id: String) -> Dictionary:
	if detection == null:
		return {}
	var attacker := unit_states.get(attacker_id, null) as UnitState
	if attacker == null:
		return {}
	return detection.fire_gate(attacker.side, target_id)


## AI 的 Fire 门控入口；只读取 AI 侧 contact。
func ai_fire_gate(attacker_id: String, target_id: String) -> Dictionary:
	if detection == null:
		return {}
	return detection.ai_fire_gate(attacker_id, target_id)


func ai_contact_for(target_id: String) -> Dictionary:
	if detection == null:
		return {}
	return detection.ai_contact(target_id)


## AI Fire 命令意图：门控与瞄准格都来自 AI side contact，绝不使用目标的 true_hex。
## 当前没有实际伤害/Fire 执行器；本方法返回门控结果与 aim_hex 供后续战斗系统消费。
func ai_fire_command(attacker_id: String, target_id: String) -> Dictionary:
	var gate := ai_fire_gate(attacker_id, target_id)
	if gate.is_empty():
		return {}
	var contact := ai_contact_for(target_id)
	gate["attacker_id"] = attacker_id
	gate["target_id"] = target_id
	gate["aim_hex"] = contact.get("estimated_hex", HexGrid.INVALID_CELL)
	return gate


## 当前预览：在 seconds 时刻的观察者/目标状态，不掷骰。
func detection_preview_for(observer_id: String, target_id: String, seconds: float) -> Dictionary:
	if detection == null or _detection_grid == null or terrain_map == null:
		return {}
	if not unit_states.has(observer_id) or not unit_states.has(target_id):
		return {}
	var observer: UnitState = unit_states[observer_id]
	var target: UnitState = unit_states[target_id]
	if observer.side == target.side:
		return {}
	var snapshots := execution_snapshots_at(seconds)
	var observer_snap: Dictionary = snapshots.get(observer_id, {})
	var target_snap: Dictionary = snapshots.get(target_id, {})
	return detection.evaluate_pair(
		observer, target,
		observer_snap.get("cell", HexGrid.INVALID_CELL),
		target_snap.get("cell", HexGrid.INVALID_CELL),
		terrain_map, _detection_grid,
		bool(observer_snap.get("moving", false)),
		bool(target_snap.get("moving", false)),
		str(observer_snap.get("stance", "tactical_move")),
		str(target_snap.get("stance", "tactical_move")),
		bool(target_snap.get("firing", false)) or target.fired_this_step
	)


## 下一时间步的发现概率预览（仅执行阶段）。
func next_detection_preview(observer_id: String, target_id: String) -> Dictionary:
	if phase != Phase.EXECUTE:
		return {}
	var next_step := mini(_detection_steps_processed + 1, DetectionSystem.TURN_STEPS)
	return detection_preview_for(
		observer_id, target_id,
		float(next_step) * DetectionSystem.TIME_STEP_SECONDS
	)


## 执行时间 seconds 时所有单位的位置/移动/姿态/开火快照。
func execution_snapshots_at(seconds: float) -> Dictionary:
	var snapshots: Dictionary = {}
	for unit_id in unit_states:
		var id := str(unit_id)
		var unit: UnitState = unit_states[id]
		var runtime := _unit_runtime_at(id, seconds)
		snapshots[id] = {
			"cell": runtime.get("cell", HexGrid.INVALID_CELL),
			"moving": bool(runtime.get("moving", false)),
			"stance": str(runtime.get("stance", active_stances.get(id, default_stance_id))),
			"firing": bool(unit.fired_this_step),
		}
	return snapshots


func _unit_runtime_at(unit_id: String, seconds: float) -> Dictionary:
	var start_cell: Vector2i = _turn_start_cells.get(unit_id, HexGrid.INVALID_CELL)
	var result := {
		"cell": start_cell,
		"moving": false,
		"stance": str(active_stances.get(unit_id, default_stance_id)),
	}
	var route: Array = routes.get(unit_id, [])
	if route.size() < 2 or seconds <= 0.0:
		return result
	if timelines.has(unit_id):
		var timeline: Dictionary = timelines[unit_id]
		var entries: Array = timeline.get("entries", [])
		var reachable_index := int(timeline.get("reachable_index", 0))
		var gettin_there := false
		var current_cell: Vector2i = route[0]
		var current_stance := str(timeline.get("start_stance_id", result["stance"]))
		for raw_entry in entries:
			var entry: Dictionary = raw_entry
			var entry_index := int(entry.get("index", 0))
			if entry_index <= 0 or entry_index >= route.size() or entry_index > reachable_index:
				break
			var arrival := float(entry.get("arrival_seconds", 0.0))
			var move_seconds := float(entry.get("move_seconds", 0.0))
			var move_start := arrival - move_seconds
			if seconds >= arrival - TIME_EPSILON:
				current_cell = route[entry_index]
				current_stance = str(entry.get("stance_id", current_stance))
			elif move_seconds > 0.001 and seconds > move_start + TIME_EPSILON:
				var progress := clampf((seconds - move_start) / move_seconds, 0.0, 1.0)
				current_cell = route[entry_index] if progress >= 0.5 else route[entry_index - 1]
				gettin_there = true
				break
			else:
				break
		result["cell"] = current_cell
		result["moving"] = gettin_there
		result["stance"] = current_stance
		return result
	# 装甲等非步兵单位沿用执行阶段的整回合匀速路径。
	var progress_armor := clampf(seconds / TURN_SECONDS, 0.0, 1.0)
	var route_index := clampi(int(round(progress_armor * float(route.size() - 1))), 0, route.size() - 1)
	result["cell"] = route[route_index]
	result["moving"] = seconds > TIME_EPSILON and seconds < TURN_SECONDS - TIME_EPSILON
	return result


## 玩家确认后开启下一回合计划阶段。
## 已在本回合完成的计划清空；因时间限制尚未走完的路线、路点、姿态命令和
## 结束姿态保留到下一回合，单位从本回合结束格继续执行。
func finish_turn() -> void:
	turn_number += 1
	phase = Phase.PLAN
	for unit_id in commands.keys():
		var id := str(unit_id)
		var keep_plan := false
		var remaining_waypoints: Array = []
		var remaining_stances: Dictionary = {}
		var next_active_stance := default_stance_id
		if routes.has(id) and timelines.has(id):
			var route: Array = routes[id]
			var timeline: Dictionary = timelines[id]
			var reachable_index := clampi(int(timeline.get("reachable_index", 0)), 0, route.size() - 1)
			var stop_reason := str(timeline.get("stop_reason", "path_end"))
			if stop_reason != "hold" and reachable_index < route.size() - 1:
				var executed_cells: Dictionary = {}
				for i in range(reachable_index + 1):
					executed_cells[route[i]] = true
				var planned_waypoints: Array = waypoints.get(id, [])
				for waypoint in planned_waypoints:
					var goal: Vector2i = waypoint
					if not executed_cells.has(goal):
						remaining_waypoints.append(goal)
				if not remaining_waypoints.is_empty():
					keep_plan = true
				if keep_plan:
					var planned_stances: Dictionary = stance_commands.get(id, {})
					for cell in planned_stances:
						if not executed_cells.has(cell):
							remaining_stances[cell] = planned_stances[cell]
					next_active_stance = str(timeline.get("end_stance_id", active_stances.get(id, default_stance_id)))
		if keep_plan:
			waypoints[id] = remaining_waypoints
			stance_commands[id] = remaining_stances
			active_stances[id] = next_active_stance
		else:
			commands[id] = "hold"
			waypoints[id] = []
			stance_commands[id] = {}
			active_stances[id] = default_stance_id
	routes.clear()
	timelines.clear()
