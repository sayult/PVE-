class_name WegoTurn
extends RefCounted
## 大回合状态：计划阶段与执行阶段、单位命令、导航点与锁定后的执行路径。
## 一个回合代表 6 分钟（360 秒）；实际执行动画的加速比由显示层决定。

enum Phase { PLAN, EXECUTE }

const TURN_SECONDS := 360.0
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


func initialize(units: Array[UnitState]) -> void:
	commands.clear()
	waypoints.clear()
	routes.clear()
	for unit in units:
		commands[unit.id] = "hold"
		waypoints[unit.id] = []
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
	phase = Phase.EXECUTE
	return true


func finish_turn() -> void:
	turn_number += 1
	phase = Phase.PLAN
	routes.clear()
	for unit_id in commands.keys():
		commands[unit_id] = "hold"
	for unit_id in waypoints.keys():
		waypoints[unit_id] = []
