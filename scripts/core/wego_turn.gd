class_name WegoTurn
extends RefCounted
## 大回合状态：计划阶段与执行阶段、单位命令、导航点、步兵姿态、执行路径与姿态时间轴。
## 一个回合代表 6 分钟（360 秒）；实际执行动画的加速比由显示层决定。

enum Phase { PLAN, EXECUTE }

const TURN_SECONDS := 360.0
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
## unit_id -> {Vector2i: stance_id}，仅步兵使用。
var stance_commands: Dictionary = {}
## 锁定执行时按单位保存姿态时间轴。
var timelines: Dictionary = {}


func initialize(
	units: Array[UnitState],
	p_stance_definitions: Dictionary = {},
	p_default_stance_id: String = ""
) -> void:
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
	phase = Phase.PLAN
	turn_number = 1


func is_plan_phase() -> bool:
	return phase == Phase.PLAN


func is_executing() -> bool:
	return phase == Phase.EXECUTE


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


## 路点或命令变化后，清除已经不在路线上的姿态命令。
func prune_stance_commands(unit_id: String, route: Array) -> void:
	if phase != Phase.PLAN or not stance_commands.has(unit_id):
		return
	var valid_cells: Dictionary = {}
	for cell in route:
		valid_cells[cell] = true
	var commands_for_unit: Dictionary = stance_commands[unit_id]
	for cell in commands_for_unit.keys():
		if not valid_cells.has(cell):
			commands_for_unit.erase(cell)


## 计算一个步兵单位的完整姿态时间轴；时间单位为秒。
## 每格条目的 cell_seconds = 本格姿态切换成本 + 从本格出发的移动耗时。
## 时间超过 turn_seconds 的移动事件不会执行，单位停留在最后可达的格子上。
func build_infantry_timeline(unit_id: String, route: Array, seconds_limit: float = TURN_SECONDS) -> Dictionary:
	if route.is_empty() or not supports_stances(unit_id):
		return {}

	var entries: Array[Dictionary] = []
	var exec_entries: Array[Dictionary] = []
	var active_stance := default_stance_id
	if not stance_defs.has(active_stance) and not stance_defs.is_empty():
		active_stance = str(stance_defs.keys()[0])
	var current_time := 0.0
	var turn_open := true
	var stop_reason := "path_end"

	for i in range(route.size()):
		var cell: Vector2i = route[i]
		var commanded := stance_command_at(unit_id, cell)
		var switch_seconds := 0.0
		var stance_changed := false
		if not commanded.is_empty() and stance_defs.has(commanded) and commanded != active_stance:
			var next_def: Dictionary = stance_defs[commanded]
			switch_seconds = maxf(float(next_def.get("switch_minutes", 0.0)), 0.0) * 60.0
			active_stance = commanded
			stance_changed = true

		var active_def: Dictionary = stance_defs.get(active_stance, {})
		var allows_movement := bool(active_def.get("allows_movement", true))
		var minutes_per_cell := maxf(float(active_def.get("minutes_per_cell", 0.0)), 0.0)
		var is_final := i == route.size() - 1
		var move_seconds := 0.0
		var stops_here := false
		if not allows_movement:
			stops_here = true
			stop_reason = "hold"
		elif not is_final:
			move_seconds = minutes_per_cell * 60.0
		else:
			stops_here = true

		var arrival_seconds := current_time
		var departure_seconds := arrival_seconds + switch_seconds + move_seconds
		var entry := {
			"index": i,
			"cell": cell,
			"stance_id": active_stance,
			"stance_name": str(active_def.get("name", active_stance)),
			"minutes_per_cell": minutes_per_cell,
			"switch_minutes": switch_seconds / 60.0,
			"allows_movement": allows_movement,
			"stance_changed": stance_changed,
			"switch_seconds": switch_seconds,
			"move_seconds": move_seconds,
			"cell_seconds": switch_seconds + move_seconds,
			"arrival_seconds": arrival_seconds,
			"departure_seconds": departure_seconds,
			"executable": false,
			"stops_here": stops_here,
			"is_final": is_final,
		}
		if turn_open and departure_seconds <= seconds_limit + TIME_EPSILON:
			entry["executable"] = true
			exec_entries.append(entry)
		else:
			turn_open = false
		entries.append(entry)
		current_time = departure_seconds
		if not allows_movement:
			break

	var final_cell: Vector2i = route[0]
	var executed_seconds := 0.0
	for entry in exec_entries:
		var index := int(entry["index"])
		if float(entry["move_seconds"]) > 0.0 and index + 1 < route.size():
			var next_cell: Vector2i = route[index + 1]
			final_cell = next_cell
		else:
			var entry_cell: Vector2i = entry["cell"]
			final_cell = entry_cell
		executed_seconds = maxf(executed_seconds, float(entry["departure_seconds"]))

	return {
		"unit_id": unit_id,
		"entries": entries,
		"exec_entries": exec_entries,
		"planned_seconds": current_time,
		"executed_seconds": executed_seconds,
		"limit_seconds": seconds_limit,
		"final_cell": final_cell,
		"exceeds_turn": current_time > seconds_limit + TIME_EPSILON,
		"stop_reason": stop_reason,
	}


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
		for waypoint in plans:
			var goal: Vector2i = waypoint
			if goal == current:
				continue
			var leg := grid.shortest_path(current, goal)
			if leg.is_empty():
				continue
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
	phase = Phase.EXECUTE
	return true


func finish_turn() -> void:
	turn_number += 1
	phase = Phase.PLAN
	routes.clear()
	timelines.clear()
	for unit_id in commands.keys():
		commands[unit_id] = "hold"
	for unit_id in waypoints.keys():
		waypoints[unit_id] = []
	for unit_id in stance_commands.keys():
		stance_commands[unit_id] = {}
