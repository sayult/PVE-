class_name UnitOverlay
extends Control
## 单位标注与交互层：APP-6 图标、悬停详情、点选面板、回合 HUD、路点规划与锁定确认。
## 规划与执行由 WegoTurn 管理；本层负责显示、输入和移动插值动画。

const MARKER_SIZE := Vector2(46.0, 34.0)
const APP6_BLUE := Color("#6bb4f0")
const APP6_BLUE_HOVER := Color("#b7ddff")
const MARKER_FILL := Color(0.035, 0.075, 0.105, 0.94)
const MARKER_SYMBOL := Color("#eaf3fa")
const HOVER_HALO := Color("#f0bd6a")

const TOOLTIP_WIDTH := 304.0
const TOOLTIP_PADDING := 14.0
const TOOLTIP_TOP_AREA := 45.0
const ROW_HEIGHT := 21.0
const VALUE_COLUMN_X := 150.0
const TOOLTIP_BG := Color(0.047, 0.075, 0.095, 0.98)
const TOOLTIP_BORDER := Color("#3f5461")
const TOOLTIP_TEXT := Color("#ece7da")
const TOOLTIP_MUTED := Color("#95a3ab")
const TOOLTIP_DIM := Color("#64747d")

const PANEL_WIDTH := 1120.0
const PANEL_PADDING := 16.0
const PANEL_GAP := 14.0
const PANEL_BOTTOM_MARGIN := 16.0
const PANEL_LEFT_WIDTH := 286.0
const PANEL_RIGHT_WIDTH := 300.0
const PANEL_MIN_CONTENT_HEIGHT := 188.0
const PANEL_BG := Color(0.035, 0.058, 0.075, 0.90)
const PANEL_BORDER := Color("#3f5360")
const PANEL_DIVIDER := Color(1.0, 1.0, 1.0, 0.08)
const PANEL_TEXT := Color("#ebe5d8")
const PANEL_MUTED := Color("#94a2aa")
const PANEL_DIM := Color("#63727b")
const PANEL_ACCENT := Color("#e2ab50")
const PANEL_ACCENT_BRIGHT := Color("#f2c77a")
const PANEL_GREEN := Color("#8fbf87")
const PANEL_AMBER := Color("#e0a552")
const PANEL_RED := Color("#d96c5f")
const PERSONNEL_FILL := Color("#77b2ce")

const WEAPON_ROW_HEIGHT := 34.0
const WEAPON_ROW_GAP := 6.0
const ORDERS_TOP := 134.0
const ORDERS_HEIGHT := 28.0
const MOUNT_TOP := 88.0
const MOUNT_HEIGHT := 28.0
const SUPPORT_LABEL_TOP := 128.0
const SUPPORT_BUTTONS_TOP := 150.0
const SUPPORT_BUTTONS_HEIGHT := 30.0

const HUD_X := 18.0
const HUD_Y := 16.0
const HUD_WIDTH := 446.0
const HUD_HEIGHT := 52.0
const HUD_LOCK_WIDTH := 108.0
const HUD_LOCK_HEIGHT := 30.0
const MODAL_WIDTH := 760.0
const MODAL_HEADER_HEIGHT := 72.0
const MODAL_ROW_HEIGHT := 50.0
const MODAL_ROW_CARD_HEIGHT := 46.0
const MODAL_BOTTOM_HEIGHT := 58.0
const MODAL_BUTTON_HEIGHT := 32.0
const MODAL_BUTTON_WIDTH := 124.0
const MODAL_CANCEL_WIDTH := 112.0

## 一个回合 = 6 分钟；执行动画压缩为 6 秒（60 倍速演示）。
const EXECUTION_ANIMATION_SECONDS := 6.0

var _grid: HexGrid
var _units: Array[UnitState] = []
var _units_by_id: Dictionary = {}
var _placements: Dictionary = {}
var _origin := Vector2.ZERO
var _pixels_per_meter := 0.0
var _hovered_id := ""
var _selected_unit_id := ""
var _hovered_button_id := ""
var _mouse_pos := Vector2(-1.0, -1.0)
var _support_requests: Dictionary = {}
var _personnel_scale: Dictionary = {}
var _turn: WegoTurn
var _preview_routes: Dictionary = {}
var _selected_waypoint_unit_id := ""
var _selected_waypoint_index := -1
var _lock_dialog_open := false
var _execution_elapsed := 0.0

var _font_ui: Font
var _font_bold: Font
var _tooltip_style: StyleBoxFlat
var _panel_style: StyleBoxFlat
var _hud_style: StyleBoxFlat
var _modal_style: StyleBoxFlat
var _tile_style: StyleBoxFlat
var _weapon_row_style: StyleBoxFlat
var _button_normal_style: StyleBoxFlat
var _button_hover_style: StyleBoxFlat
var _button_active_style: StyleBoxFlat
var _button_disabled_style: StyleBoxFlat
var _chip_neutral_style: StyleBoxFlat
var _chip_green_style: StyleBoxFlat
var _chip_amber_style: StyleBoxFlat
var _bar_bg_style: StyleBoxFlat
var _bar_fill_style: StyleBoxFlat


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	mouse_exited.connect(_on_mouse_exited)
	set_process(false)
	_font_ui = _make_font(400)
	_font_bold = _make_font(700)

	_tooltip_style = _make_style(TOOLTIP_BG, TOOLTIP_BORDER, 7, 1)
	_tooltip_style.shadow_color = Color(0.0, 0.0, 0.0, 0.5)
	_tooltip_style.shadow_size = 8
	_tooltip_style.shadow_offset = Vector2(0.0, 3.0)
	_panel_style = _make_style(PANEL_BG, PANEL_BORDER, 10, 1)
	_panel_style.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	_panel_style.shadow_size = 10
	_panel_style.shadow_offset = Vector2(0.0, 4.0)
	_hud_style = _make_style(PANEL_BG, PANEL_BORDER, 9, 1)
	_hud_style.shadow_color = Color(0.0, 0.0, 0.0, 0.38)
	_hud_style.shadow_size = 8
	_hud_style.shadow_offset = Vector2(0.0, 3.0)
	_modal_style = _make_style(Color(0.03, 0.05, 0.065, 0.98), PANEL_BORDER, 12, 1)
	_modal_style.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	_modal_style.shadow_size = 16
	_modal_style.shadow_offset = Vector2(0.0, 6.0)
	_tile_style = _make_style(Color(1.0, 1.0, 1.0, 0.045), Color(1.0, 1.0, 1.0, 0.07), 5, 1)
	_weapon_row_style = _make_style(Color(1.0, 1.0, 1.0, 0.04), Color(1.0, 1.0, 1.0, 0.065), 5, 1)
	_button_normal_style = _make_style(Color(1.0, 1.0, 1.0, 0.045), Color(1.0, 1.0, 1.0, 0.10), 5, 1)
	_button_hover_style = _make_style(Color(1.0, 1.0, 1.0, 0.09), Color(1.0, 1.0, 1.0, 0.24), 5, 1)
	_button_active_style = _make_style(Color(0.886, 0.671, 0.314, 0.18), PANEL_ACCENT, 5, 1)
	_button_disabled_style = _make_style(Color(1.0, 1.0, 1.0, 0.025), Color(1.0, 1.0, 1.0, 0.05), 5, 1)
	_chip_neutral_style = _make_style(Color(1.0, 1.0, 1.0, 0.055), Color(1.0, 1.0, 1.0, 0.08), 4, 1)
	_chip_green_style = _make_style(Color(0.56, 0.75, 0.53, 0.13), Color(0.56, 0.75, 0.53, 0.28), 4, 1)
	_chip_amber_style = _make_style(Color(0.88, 0.67, 0.31, 0.13), Color(0.88, 0.67, 0.31, 0.36), 4, 1)
	_bar_bg_style = _make_style(Color(0.10, 0.15, 0.19, 0.95), Color(1.0, 1.0, 1.0, 0.06), 5, 1)
	_bar_fill_style = _make_style(PERSONNEL_FILL, PERSONNEL_FILL, 5, 0)


## 配置要显示的单位，以及临时演示用的格位放置表。
func configure(grid: HexGrid, units: Array[UnitState], placements: Dictionary) -> void:
	_grid = grid
	_units = units
	_units_by_id.clear()
	_personnel_scale.clear()
	for unit in _units:
		_units_by_id[unit.id] = unit
		_personnel_scale[unit.id] = maxf(float(unit.personnel), 1.0)
	_placements = placements.duplicate()
	_turn = WegoTurn.new()
	_turn.initialize(_units)
	_support_requests.clear()
	_preview_routes.clear()
	_selected_unit_id = ""
	_hovered_id = ""
	_hovered_button_id = ""
	_selected_waypoint_unit_id = ""
	_selected_waypoint_index = -1
	_lock_dialog_open = false
	_execution_elapsed = 0.0
	_mouse_pos = Vector2(-1.0, -1.0)
	set_process(false)
	_refresh_preview_routes()
	queue_redraw()


## 由地图层在窗口尺寸变化时调用，把米制坐标换算成屏幕坐标。
func update_layout(origin: Vector2, pixels_per_meter: float) -> void:
	_origin = origin
	_pixels_per_meter = pixels_per_meter
	_mouse_pos = get_local_mouse_position()
	_refresh_pointer_state()
	queue_redraw()


func _process(delta: float) -> void:
	if _turn == null or not _turn.is_executing():
		set_process(false)
		return
	_execution_elapsed += delta
	if _execution_elapsed >= EXECUTION_ANIMATION_SECONDS:
		_finish_execution()
	else:
		queue_redraw()


func _make_font(weight: int) -> Font:
	var font := SystemFont.new()
	font.font_names = PackedStringArray([
		"Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC",
		"Source Han Sans CN", "SimHei",
	])
	font.font_weight = weight
	return font


func _make_style(background: Color, border: Color, radius: int, border_width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	return style


# ---------------------------------------------------------------------------
# 鼠标输入、单位选择与计划编辑
# ---------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		_mouse_pos = motion.position
		_refresh_pointer_state()
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT and button.pressed:
			_mouse_pos = button.position
			_handle_left_click(button.position)
			accept_event()
		elif button.button_index == MOUSE_BUTTON_RIGHT and button.pressed:
			_mouse_pos = button.position
			_handle_right_click(button.position)
			accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key := event as InputEventKey
		if not key.pressed or key.keycode != KEY_ESCAPE:
			return
		if _lock_dialog_open:
			_close_lock_dialog()
			get_viewport().set_input_as_handled()
		elif not _selected_unit_id.is_empty():
			_selected_unit_id = ""
			_selected_waypoint_unit_id = ""
			_selected_waypoint_index = -1
			_hovered_id = ""
			_hovered_button_id = ""
			_refresh_pointer_state()
			queue_redraw()
			get_viewport().set_input_as_handled()


func _on_mouse_exited() -> void:
	_mouse_pos = Vector2(-1.0, -1.0)
	_refresh_pointer_state()


func _plan_editable() -> bool:
	return _turn != null and _turn.is_plan_phase() and not _lock_dialog_open


func _handle_left_click(position: Vector2) -> void:
	if _lock_dialog_open:
		var modal_button := _button_at(position)
		if modal_button == "confirm_lock":
			_confirm_lock()
		elif modal_button == "cancel_lock":
			_close_lock_dialog()
		return

	if _hud_rect().has_point(position):
		if _turn != null and _turn.is_plan_phase() and _hud_lock_rect().has_point(position):
			_open_lock_dialog()
		return

	var unit := _selected_unit()
	if unit != null and _panel_rect(unit).has_point(position):
		var panel_button := _button_at(position)
		if not panel_button.is_empty():
			_activate_button(panel_button)
		return

	var hit := _unit_at(position)
	if hit.is_empty():
		_selected_unit_id = ""
		_selected_waypoint_unit_id = ""
		_selected_waypoint_index = -1
		_hovered_id = ""
		_hovered_button_id = ""
		_refresh_pointer_state()
		queue_redraw()
		return

	_selected_unit_id = hit
	_selected_waypoint_unit_id = ""
	_selected_waypoint_index = -1
	_hovered_id = ""
	_hovered_button_id = ""
	_refresh_pointer_state()
	queue_redraw()


## 右键操作：计划阶段内，对选中的单位添加导航点。
## 右键已有路点会先“选中”它；对已选中的路点再右键一次则撤销。
func _handle_right_click(position: Vector2) -> void:
	if not _plan_editable():
		return
	var unit := _selected_unit()
	if unit == null:
		return
	if _hud_rect().has_point(position) or _panel_rect(unit).has_point(position):
		return
	var cell := _cell_at(position)
	if cell == HexGrid.INVALID_CELL:
		return

	var waypoints: Array = _turn.waypoints_for(unit.id)
	var existing_index := waypoints.find(cell)
	if existing_index >= 0:
		if _selected_waypoint_unit_id == unit.id and _selected_waypoint_index == existing_index:
			_turn.remove_waypoint(unit.id, existing_index)
			_selected_waypoint_unit_id = ""
			_selected_waypoint_index = -1
		else:
			_selected_waypoint_unit_id = unit.id
			_selected_waypoint_index = existing_index
	else:
		if _turn.add_waypoint(unit.id, cell):
			_selected_waypoint_unit_id = unit.id
			_selected_waypoint_index = _turn.waypoints_for(unit.id).size() - 1

	_refresh_preview_routes()
	_refresh_pointer_state()
	queue_redraw()


func _cell_at(position: Vector2) -> Vector2i:
	if _grid == null or _pixels_per_meter <= 0.0:
		return HexGrid.INVALID_CELL
	var world := (position - _origin) / _pixels_per_meter
	var cell := _grid.world_to_cell(world)
	if not _grid.in_bounds(cell):
		return HexGrid.INVALID_CELL
	return cell


func _open_lock_dialog() -> void:
	if _turn == null or not _turn.is_plan_phase():
		return
	_refresh_preview_routes()
	_lock_dialog_open = true
	_hovered_id = ""
	_hovered_button_id = ""
	_refresh_pointer_state()
	queue_redraw()


func _close_lock_dialog() -> void:
	if not _lock_dialog_open:
		return
	_lock_dialog_open = false
	_hovered_id = ""
	_hovered_button_id = ""
	_refresh_pointer_state()
	queue_redraw()


func _confirm_lock() -> void:
	if _turn == null or not _turn.is_plan_phase():
		return
	if not _turn.lock_plan(_grid, _placements):
		return
	_lock_dialog_open = false
	_selected_waypoint_unit_id = ""
	_selected_waypoint_index = -1
	_preview_routes.clear()
	_execution_elapsed = 0.0
	_hovered_id = ""
	_hovered_button_id = ""
	set_process(true)
	_refresh_pointer_state()
	queue_redraw()


func _finish_execution() -> void:
	if _turn == null or not _turn.is_executing():
		return
	for unit_id in _turn.routes:
		var route: Array = _turn.routes[unit_id]
		if not route.is_empty():
			_placements[str(unit_id)] = route[route.size() - 1]
	_turn.finish_turn()
	_execution_elapsed = 0.0
	_support_requests.clear()
	_selected_waypoint_unit_id = ""
	_selected_waypoint_index = -1
	set_process(false)
	_refresh_preview_routes()
	_refresh_pointer_state()
	queue_redraw()


func _refresh_preview_routes() -> void:
	_preview_routes = {}
	if _turn != null and _grid != null and _turn.is_plan_phase():
		_preview_routes = _turn.preview_routes(_grid, _placements)


func _refresh_pointer_state() -> void:
	var new_hovered_unit := ""
	var new_hovered_button := ""
	if _lock_dialog_open:
		new_hovered_button = _button_at(_mouse_pos)
	else:
		var over_ui := _hud_rect().has_point(_mouse_pos)
		var unit := _selected_unit()
		if not over_ui and unit != null:
			over_ui = _panel_rect(unit).has_point(_mouse_pos)
		if over_ui:
			new_hovered_button = _button_at(_mouse_pos)
		else:
			new_hovered_unit = _unit_at(_mouse_pos)

	var changed := false
	if new_hovered_unit != _hovered_id:
		_hovered_id = new_hovered_unit
		changed = true
	if new_hovered_button != _hovered_button_id:
		_hovered_button_id = new_hovered_button
		changed = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if (not _hovered_id.is_empty() or not _hovered_button_id.is_empty()) else Control.CURSOR_ARROW
	if changed:
		queue_redraw()


func _activate_button(button_id: String) -> void:
	if button_id == "lock":
		_open_lock_dialog()
		return
	if button_id == "confirm_lock":
		_confirm_lock()
		return
	if button_id == "cancel_lock":
		_close_lock_dialog()
		return

	var unit := _selected_unit()
	if unit == null:
		return
	if button_id == "panel_close":
		_selected_unit_id = ""
		_selected_waypoint_unit_id = ""
		_selected_waypoint_index = -1
		_hovered_id = ""
		_hovered_button_id = ""
		_refresh_pointer_state()
		queue_redraw()
		return
	if not _plan_editable():
		return

	if button_id.begins_with("order:"):
		var order_id := button_id.substr(6)
		if _turn.set_command(unit.id, order_id):
			if not WegoTurn.is_movement_command(order_id):
				_selected_waypoint_unit_id = ""
				_selected_waypoint_index = -1
			_refresh_preview_routes()
	elif button_id == "mount":
		if _vehicle_for(unit) != null:
			unit.in_vehicle = not unit.in_vehicle
	elif button_id == "artillery":
		_set_support_request(unit.id, "artillery", not _support_requested(unit.id, "artillery"))
	elif button_id == "cas":
		_set_support_request(unit.id, "cas", not _support_requested(unit.id, "cas"))
	_refresh_pointer_state()
	queue_redraw()


func _button_at(position: Vector2) -> String:
	if _lock_dialog_open:
		var modal_rects := _modal_button_rects()
		for button_id in modal_rects:
			var modal_rect: Rect2 = modal_rects[button_id]
			if modal_rect.has_point(position):
				return str(button_id)
		return ""

	if _hud_rect().has_point(position):
		if _turn != null and _turn.is_plan_phase() and _hud_lock_rect().has_point(position):
			return "lock"
		return ""

	var unit := _selected_unit()
	if unit == null:
		return ""
	var rects := _button_rects(unit)
	for button_id in rects:
		var key := str(button_id)
		var button_rect: Rect2 = rects[button_id]
		if _button_enabled(key, unit) and button_rect.has_point(position):
			return key
	return ""


func _button_enabled(button_id: String, unit: UnitState) -> bool:
	if button_id == "panel_close":
		return true
	if not _plan_editable():
		return false
	if button_id == "mount":
		return _vehicle_for(unit) != null
	return true


func _order_for(unit: UnitState) -> String:
	if _turn == null:
		return "hold"
	return _turn.command_of(unit.id)


func _support_requested(unit_id: String, kind: String) -> bool:
	if not _support_requests.has(unit_id):
		return false
	var requests: Dictionary = _support_requests[unit_id]
	return bool(requests.get(kind, false))


func _set_support_request(unit_id: String, kind: String, value: bool) -> void:
	if not _support_requests.has(unit_id):
		_support_requests[unit_id] = {"artillery": false, "cas": false}
	_support_requests[unit_id][kind] = value


func _selected_unit() -> UnitState:
	if _selected_unit_id.is_empty():
		return null
	return _units_by_id.get(_selected_unit_id, null)


func _hovered_unit() -> UnitState:
	if _hovered_id.is_empty():
		return null
	return _units_by_id.get(_hovered_id, null)


func _vehicle_for(unit: UnitState) -> UnitState:
	if unit == null or unit.vehicle_id.is_empty():
		return null
	return UnitRegistry.get_unit(unit.vehicle_id)


func _unit_at(position: Vector2) -> String:
	if _grid == null or _pixels_per_meter <= 0.0:
		return ""
	if not Rect2(Vector2.ZERO, size).has_point(position):
		return ""
	for unit in _units:
		var rect := _marker_rect(unit.id)
		if rect.size.x > 0.0 and rect.grow(2.0).has_point(position):
			return unit.id
	return ""


# ---------------------------------------------------------------------------
# 单位当前位置与执行插值
# ---------------------------------------------------------------------------

func _execution_progress() -> float:
	return clampf(_execution_elapsed / maxf(EXECUTION_ANIMATION_SECONDS, 0.001), 0.0, 1.0)


func _animated_route_world_center(route: Array, progress: float) -> Vector2:
	if route.is_empty():
		return Vector2.ZERO
	var total_steps := route.size() - 1
	if total_steps <= 0:
		var only: Vector2i = route[0]
		return _grid.cell_center_m(only.x, only.y)
	var scaled := clampf(progress, 0.0, 1.0) * float(total_steps)
	var index := mini(floori(scaled), total_steps - 1)
	var t := clampf(scaled - float(index), 0.0, 1.0)
	var from_cell: Vector2i = route[index]
	var to_cell: Vector2i = route[index + 1]
	return _grid.cell_center_m(from_cell.x, from_cell.y).lerp(_grid.cell_center_m(to_cell.x, to_cell.y), t)


func _unit_world_center(unit_id: String) -> Vector2:
	if _turn != null and _turn.is_executing() and _turn.routes.has(unit_id):
		return _animated_route_world_center(_turn.routes[unit_id], _execution_progress())
	if not _placements.has(unit_id):
		return Vector2.ZERO
	var cell: Vector2i = _placements[unit_id]
	return _grid.cell_center_m(cell.x, cell.y)


func _marker_rect(unit_id: String) -> Rect2:
	if _grid == null or not _placements.has(unit_id):
		return Rect2()
	var center := _origin + _unit_world_center(unit_id) * _pixels_per_meter
	return Rect2(center - MARKER_SIZE * 0.5, MARKER_SIZE)


# ---------------------------------------------------------------------------
# 面板、HUD 与模态框几何
# ---------------------------------------------------------------------------

func _panel_height(unit: UnitState) -> float:
	var count := unit.weapons.size()
	var center_need := 24.0 + float(count) * WEAPON_ROW_HEIGHT + maxf(0.0, float(count - 1)) * WEAPON_ROW_GAP
	var content_height := maxf(PANEL_MIN_CONTENT_HEIGHT, center_need)
	return PANEL_PADDING * 2.0 + content_height


func _panel_rect(unit: UnitState) -> Rect2:
	var width := minf(PANEL_WIDTH, size.x - 36.0)
	var height := _panel_height(unit)
	return Rect2((size.x - width) * 0.5, size.y - height - PANEL_BOTTOM_MARGIN, width, height)


func _panel_columns(panel: Rect2) -> Dictionary:
	var content := Rect2(
		panel.position + Vector2(PANEL_PADDING, PANEL_PADDING),
		panel.size - Vector2(PANEL_PADDING * 2.0, PANEL_PADDING * 2.0)
	)
	var left := Rect2(content.position, Vector2(PANEL_LEFT_WIDTH, content.size.y))
	var right := Rect2(
		Vector2(content.end.x - PANEL_RIGHT_WIDTH, content.position.y),
		Vector2(PANEL_RIGHT_WIDTH, content.size.y)
	)
	var center_x := left.end.x + PANEL_GAP
	var center_width := right.position.x - PANEL_GAP - center_x
	var center := Rect2(Vector2(center_x, content.position.y), Vector2(center_width, content.size.y))
	return {"left": left, "center": center, "right": right}


func _button_rects(unit: UnitState) -> Dictionary:
	var rects: Dictionary = {}
	var panel := _panel_rect(unit)
	var columns := _panel_columns(panel)
	var left: Rect2 = columns["left"]
	var right: Rect2 = columns["right"]

	var order_gap := 5.0
	var order_count := WegoTurn.COMMAND_DEFS.size()
	var order_width := (left.size.x - order_gap * float(order_count - 1)) / float(order_count)
	for i in range(order_count):
		var order_id := str(WegoTurn.COMMAND_DEFS[i]["id"])
		rects["order:" + order_id] = Rect2(
			left.position.x + float(i) * (order_width + order_gap),
			left.position.y + ORDERS_TOP, order_width, ORDERS_HEIGHT
		)
	rects["mount"] = Rect2(right.position.x, right.position.y + MOUNT_TOP, right.size.x, MOUNT_HEIGHT)
	var support_gap := 6.0
	var support_width := (right.size.x - support_gap) * 0.5
	rects["artillery"] = Rect2(right.position.x, right.position.y + SUPPORT_BUTTONS_TOP, support_width, SUPPORT_BUTTONS_HEIGHT)
	rects["cas"] = Rect2(
		right.position.x + support_width + support_gap, right.position.y + SUPPORT_BUTTONS_TOP,
		support_width, SUPPORT_BUTTONS_HEIGHT
	)
	rects["panel_close"] = Rect2(panel.end.x - 30.0, panel.position.y + 6.0, 24.0, 24.0)
	return rects


func _hud_rect() -> Rect2:
	var width := minf(HUD_WIDTH, maxf(300.0, size.x - HUD_X - 18.0))
	return Rect2(HUD_X, HUD_Y, width, HUD_HEIGHT)


func _hud_lock_rect() -> Rect2:
	var hud := _hud_rect()
	return Rect2(hud.end.x - HUD_LOCK_WIDTH - 12.0, hud.position.y + 11.0, HUD_LOCK_WIDTH, HUD_LOCK_HEIGHT)


func _modal_rect() -> Rect2:
	var rows := maxi(_units.size(), 1)
	var height := MODAL_HEADER_HEIGHT + float(rows) * MODAL_ROW_HEIGHT + MODAL_BOTTOM_HEIGHT
	var width := minf(MODAL_WIDTH, maxf(560.0, size.x - 60.0))
	return Rect2((size.x - width) * 0.5, (size.y - height) * 0.5, width, height)


func _modal_button_rects() -> Dictionary:
	var rect := _modal_rect()
	var button_y := rect.end.y - 16.0 - MODAL_BUTTON_HEIGHT
	var confirm_x := rect.end.x - 20.0 - MODAL_BUTTON_WIDTH
	var cancel_x := confirm_x - 10.0 - MODAL_CANCEL_WIDTH
	return {
		"cancel_lock": Rect2(cancel_x, button_y, MODAL_CANCEL_WIDTH, MODAL_BUTTON_HEIGHT),
		"confirm_lock": Rect2(confirm_x, button_y, MODAL_BUTTON_WIDTH, MODAL_BUTTON_HEIGHT),
	}


# ---------------------------------------------------------------------------
# 绘制
# ---------------------------------------------------------------------------

func _draw() -> void:
	if _grid == null or _pixels_per_meter <= 0.0:
		return
	_draw_waypoint_layer()
	for unit in _units:
		var rect := _marker_rect(unit.id)
		if rect.size.x <= 0.0:
			continue
		_draw_marker(unit, rect, unit.id == _hovered_id, unit.id == _selected_unit_id)

	var hovered := _hovered_unit()
	if hovered != null and hovered.id != _selected_unit_id:
		_draw_tooltip(hovered, _marker_rect(hovered.id))
	var selected := _selected_unit()
	if selected != null:
		_draw_panel(selected)
	_draw_turn_hud()
	if _lock_dialog_open:
		_draw_lock_modal()


func _cell_screen(cell: Vector2i) -> Vector2:
	return _origin + _grid.cell_center_m(cell.x, cell.y) * _pixels_per_meter


func _unit_route_color(unit: UnitState) -> Color:
	match unit.category:
		"armor":
			return APP6_BLUE
		"infantry":
			return PANEL_GREEN
		_:
			return PANEL_ACCENT


func _draw_waypoint_layer() -> void:
	if _turn == null:
		return
	var route_map: Dictionary = _turn.routes if _turn.is_executing() else _preview_routes
	var ordered_units: Array[UnitState] = []
	var selected := _selected_unit()
	for unit in _units:
		if selected != null and unit.id == selected.id:
			continue
		ordered_units.append(unit)
	if selected != null:
		ordered_units.append(selected)

	for unit in ordered_units:
		if not route_map.has(unit.id):
			continue
		var route: Array = route_map[unit.id]
		if route.size() < 2:
			continue
		var points := PackedVector2Array()
		for cell in route:
			var route_cell: Vector2i = cell
			points.append(_cell_screen(route_cell))
		var highlighted := unit.id == _selected_unit_id
		var color := _unit_route_color(unit)
		draw_polyline(points, Color(0.01, 0.02, 0.03, 0.55), 4.2 if highlighted else 3.0, true)
		draw_polyline(points, Color(color.r, color.g, color.b, 0.95 if highlighted else 0.55), 2.2 if highlighted else 1.6, true)

	if not _turn.is_plan_phase():
		return
	for unit in ordered_units:
		if not _turn.waypoints.has(unit.id):
			continue
		var waypoints: Array = _turn.waypoints_for(unit.id)
		if waypoints.is_empty():
			continue
		var highlighted := unit.id == _selected_unit_id
		var color := _unit_route_color(unit)
		for index in range(waypoints.size()):
			var cell: Vector2i = waypoints[index]
			var center := _cell_screen(cell)
			var is_selected_waypoint := highlighted and unit.id == _selected_waypoint_unit_id and index == _selected_waypoint_index
			var radius := 11.0 if is_selected_waypoint else (9.0 if highlighted else 7.5)
			draw_circle(center, radius + 2.5, Color(0.0, 0.0, 0.0, 0.45))
			draw_circle(center, radius, Color(0.04, 0.07, 0.09, 0.96))
			if is_selected_waypoint:
				draw_arc(center, radius + 4.0, 0.0, TAU, 28, Color(HOVER_HALO, 0.8), 2.0, true)
			var border_color := Color(color.r, color.g, color.b, 1.0 if highlighted else 0.55)
			draw_arc(center, radius, 0.0, TAU, 28, border_color, 2.0 if highlighted else 1.4, true)
			_draw_text_centered(
				_font_ui,
				Rect2(center - Vector2(radius, radius), Vector2(radius * 2.0, radius * 2.0)),
				str(index + 1), 9 if highlighted else 8,
				PANEL_TEXT if highlighted else PANEL_MUTED
			)


func _draw_marker(unit: UnitState, rect: Rect2, hovered: bool, selected: bool) -> void:
	draw_rect(Rect2(rect.position + Vector2(2.5, 3.0), rect.size), Color(0.0, 0.0, 0.0, 0.45))
	draw_rect(rect, MARKER_FILL)
	draw_rect(rect, APP6_BLUE_HOVER if (hovered or selected) else APP6_BLUE, false, 2.0)
	if selected or hovered:
		var halo_alpha := 0.95 if selected else 0.55
		draw_rect(rect.grow(3.0), Color(HOVER_HALO, halo_alpha), false, 2.0 if selected else 1.4)
	_draw_app6_symbol(unit.category, rect.get_center(), rect.size.x * 0.30, rect.size.y * 0.22, MARKER_SYMBOL, 1.8)


## APP-6 友军框内的基本兵种符号：装甲 = 椭圆，步兵 = 交叉线。
func _draw_app6_symbol(
	category: String,
	center: Vector2,
	half_width: float,
	half_height: float,
	color: Color,
	width: float
) -> void:
	match category:
		"armor":
			_draw_ellipse(center, Vector2(half_width, half_height), color, width)
		"infantry":
			draw_line(center + Vector2(-half_width, -half_height), center + Vector2(half_width, half_height), color, width, true)
			draw_line(center + Vector2(-half_width, half_height), center + Vector2(half_width, -half_height), color, width, true)


func _draw_tooltip(unit: UnitState, marker: Rect2) -> void:
	var rows := _tooltip_rows(unit)
	var rect := _tooltip_rect(marker, rows.size())
	draw_style_box(_tooltip_style, rect)

	var left := rect.position.x + TOOLTIP_PADDING
	var top := rect.position.y + TOOLTIP_PADDING
	_draw_mini_app6(Rect2(Vector2(left, top + 3.0), Vector2(22.0, 16.0)), unit.category)

	var name_text := unit.name if not unit.name.is_empty() else "未命名单位"
	_draw_text(_font_bold, Vector2(left + 32.0, top + 13.0), name_text, 14, TOOLTIP_TEXT)
	_draw_text(_font_ui, Vector2(left + 32.0, top + 28.0), "唯一 ID  " + unit.id, 9, TOOLTIP_DIM)

	var divider_y := top + 37.0
	draw_line(Vector2(left, divider_y), Vector2(rect.end.x - TOOLTIP_PADDING, divider_y), TOOLTIP_BORDER, 1.0)

	var value_x := rect.position.x + VALUE_COLUMN_X
	var row_top := divider_y + 8.0
	for row in rows:
		_draw_text(_font_ui, Vector2(left, row_top + 14.0), str(row[0]), 11, TOOLTIP_MUTED)
		_draw_text(_font_ui, Vector2(value_x, row_top + 14.0), str(row[1]), 11, TOOLTIP_TEXT)
		row_top += ROW_HEIGHT


func _tooltip_rows(unit: UnitState) -> Array:
	var parent_text := "无上级"
	if not unit.command_parent_id.is_empty():
		var parent := UnitRegistry.get_unit(unit.command_parent_id)
		if parent != null:
			parent_text = "%s（%s）" % [parent.name, parent.id]
		else:
			parent_text = unit.command_parent_id

	return [
		["兵种类别", _category_label(unit.category)],
		["编制规模（可用兵力）", "%d 人" % unit.personnel],
		["隶属", unit.affiliation if not unit.affiliation.is_empty() else "未指定"],
		["指挥关系", parent_text],
		["压制值", "%.1f" % unit.suppression],
		["战场识别特征值", "%.1f" % unit.battlefield_signature],
		["位于载具内部", "是" if unit.in_vehicle else "否"],
	]


func _tooltip_rect(marker: Rect2, row_count: int) -> Rect2:
	var height := TOOLTIP_PADDING * 2.0 + TOOLTIP_TOP_AREA + ROW_HEIGHT * float(row_count)
	var position := Vector2(marker.end.x + 12.0, marker.position.y - 4.0)
	if position.x + TOOLTIP_WIDTH > size.x - 12.0:
		position.x = marker.position.x - TOOLTIP_WIDTH - 12.0
	var bottom_limit := size.y - 12.0
	var selected := _selected_unit()
	if selected != null:
		bottom_limit = minf(bottom_limit, _panel_rect(selected).position.y - 10.0)
	if position.y + height > bottom_limit:
		position.y = bottom_limit - height
	position.x = clampf(position.x, 12.0, maxf(12.0, size.x - TOOLTIP_WIDTH - 12.0))
	position.y = clampf(position.y, 12.0, maxf(12.0, bottom_limit - height))
	return Rect2(position, Vector2(TOOLTIP_WIDTH, height))


func _draw_panel(unit: UnitState) -> void:
	var panel := _panel_rect(unit)
	draw_style_box(_panel_style, panel)
	var columns := _panel_columns(panel)
	var content := Rect2(
		panel.position + Vector2(PANEL_PADDING, PANEL_PADDING),
		panel.size - Vector2(PANEL_PADDING * 2.0, PANEL_PADDING * 2.0)
	)
	var left: Rect2 = columns["left"]
	var center: Rect2 = columns["center"]
	var right: Rect2 = columns["right"]

	draw_line(Vector2(left.end.x + PANEL_GAP * 0.5, content.position.y + 2.0), Vector2(left.end.x + PANEL_GAP * 0.5, content.end.y - 2.0), PANEL_DIVIDER, 1.0)
	draw_line(Vector2(right.position.x - PANEL_GAP * 0.5, content.position.y + 2.0), Vector2(right.position.x - PANEL_GAP * 0.5, content.end.y - 2.0), PANEL_DIVIDER, 1.0)

	_draw_left_column(unit, left)
	_draw_weapons_column(unit, center)
	_draw_right_column(unit, right)

	var close_rect: Rect2 = _button_rects(unit)["panel_close"]
	_draw_button(close_rect, "×", false, _hovered_button_id == "panel_close", false, 15)


func _draw_left_column(unit: UnitState, rect: Rect2) -> void:
	var x := rect.position.x
	var top := rect.position.y
	var title := unit.name if not unit.name.is_empty() else "未命名单位"
	_draw_text(_font_bold, Vector2(x, top + 16.0), title, 16, PANEL_TEXT)
	_draw_text_right(_font_ui, rect.end.x, top + 15.0, unit.id, 9, PANEL_DIM)

	var min_crews := _min_crew_values(unit)
	var critical_crew := 0
	for value in min_crews:
		critical_crew = maxi(critical_crew, int(value))
	_draw_text(_font_ui, Vector2(x, top + 24.0 + 12.0), "可用兵力  %d 人" % unit.personnel, 10, PANEL_MUTED)
	if critical_crew > 0:
		_draw_text_right(_font_ui, rect.end.x, top + 24.0 + 12.0, "最低操作  %d 人" % critical_crew, 10, PANEL_ACCENT)
	else:
		_draw_text_right(_font_ui, rect.end.x, top + 24.0 + 12.0, "未装备武器", 10, PANEL_DIM)

	var bar_rect := Rect2(x, top + 42.0, rect.size.x, 10.0)
	draw_style_box(_bar_bg_style, bar_rect)
	var baseline_personnel := maxf(float(_personnel_scale.get(unit.id, unit.personnel)), 1.0)
	var span := maxf(baseline_personnel, float(unit.personnel))
	var ratio := clampf(float(unit.personnel) / span, 0.0, 1.0)
	if ratio > 0.0:
		var fill_width := maxf(bar_rect.size.x * ratio, 4.0)
		draw_style_box(_bar_fill_style, Rect2(bar_rect.position, Vector2(fill_width, bar_rect.size.y)))
	for value in min_crews:
		var tick_x := bar_rect.position.x + bar_rect.size.x * clampf(float(value) / span, 0.0, 1.0)
		draw_line(Vector2(tick_x, bar_rect.position.y - 3.0), Vector2(tick_x, bar_rect.end.y + 3.0), PANEL_ACCENT, 1.6, true)

	var tile_width := (rect.size.x - 8.0) * 0.5
	var tile_y := top + 60.0
	_draw_state_tile(Rect2(x, tile_y, tile_width, 44.0), "压制值", "%.1f" % unit.suppression, PANEL_TEXT)
	var exposure := _exposure_level(unit.battlefield_signature)
	var exposure_color: Color = exposure.get("color", PANEL_GREEN)
	_draw_state_tile(Rect2(x + tile_width + 8.0, tile_y, tile_width, 44.0), "暴露等级", str(exposure.get("label", "低")), exposure_color)

	_draw_text(_font_ui, Vector2(x, top + 118.0 + 12.0), "WEGO 指令", 10, PANEL_MUTED)
	var plan_hint := "计划阶段 · 右键路点" if _turn.is_plan_phase() else "已锁定"
	_draw_text_right(_font_ui, rect.end.x, top + 118.0 + 12.0, plan_hint, 9, PANEL_DIM)

	var rects := _button_rects(unit)
	var current_order := _order_for(unit)
	var locked := not _plan_editable()
	for command in WegoTurn.COMMAND_DEFS:
		var order_id := str(command["id"])
		var button_id := "order:" + order_id
		var button_rect: Rect2 = rects.get(button_id, Rect2())
		if button_rect.size.x > 0.0:
			_draw_button(button_rect, str(command["label"]), order_id == current_order, button_id == _hovered_button_id, locked, 10)


func _min_crew_values(unit: UnitState) -> Array[int]:
	var values: Array[int] = []
	for weapon in unit.weapons:
		var value := int(weapon.get("min_crew", 1))
		if not values.has(value):
			values.append(value)
	values.sort()
	return values


func _draw_state_tile(rect: Rect2, caption: String, value: String, value_color: Color) -> void:
	draw_style_box(_tile_style, rect)
	_draw_text(_font_ui, Vector2(rect.position.x + 9.0, rect.position.y + 15.0), caption, 9, PANEL_DIM)
	_draw_text(_font_ui, Vector2(rect.position.x + 9.0, rect.position.y + 35.0), value, 14, value_color)


func _exposure_level(signature: float) -> Dictionary:
	if signature < 25.0:
		return {"label": "低", "color": PANEL_GREEN}
	if signature < 50.0:
		return {"label": "中", "color": PANEL_AMBER}
	if signature < 75.0:
		return {"label": "高", "color": Color("#e08a52")}
	return {"label": "极高", "color": PANEL_RED}


func _draw_weapons_column(unit: UnitState, rect: Rect2) -> void:
	var x := rect.position.x
	var top := rect.position.y
	_draw_text(_font_ui, Vector2(x, top + 13.0), "武器", 12, PANEL_TEXT)
	_draw_text_right(_font_ui, rect.end.x, top + 12.0, "%d 件 · 关键状态" % unit.weapons.size(), 9, PANEL_DIM)
	var y := top + 24.0
	if unit.weapons.is_empty():
		_draw_text(_font_ui, Vector2(x, y + 20.0), "未装备武器", 11, PANEL_DIM)
		return
	for weapon in unit.weapons:
		_draw_weapon_row(weapon, Rect2(x, y, rect.size.x, WEAPON_ROW_HEIGHT))
		y += WEAPON_ROW_HEIGHT + WEAPON_ROW_GAP


func _draw_weapon_row(weapon: Dictionary, row: Rect2) -> void:
	draw_style_box(_weapon_row_style, row)
	var weapon_name := str(weapon.get("name", weapon.get("id", "")))
	_draw_text(_font_ui, Vector2(row.position.x + 12.0, row.position.y + 22.0), weapon_name, 12, PANEL_TEXT)

	var chips: Array = []
	var ammo = weapon.get("ammo", "Normal")
	var ammo_text := ""
	if typeof(ammo) == TYPE_STRING:
		ammo_text = "弹药 %s" % str(ammo)
	else:
		ammo_text = "弹药 %d 发" % int(ammo)
	chips.append([ammo_text, _chip_neutral_style, PANEL_MUTED])
	if bool(weapon.get("requires_deploy", false)):
		chips.append(["需展开", _chip_amber_style, PANEL_AMBER])
	else:
		chips.append(["即用", _chip_green_style, PANEL_GREEN])
	chips.append(["暴露 %d" % int(round(float(weapon.get("firing_signature", 0.0)))), _chip_neutral_style, PANEL_MUTED])

	var cursor_x := row.end.x - 10.0
	for i in range(chips.size() - 1, -1, -1):
		var chip_text := str(chips[i][0])
		var chip_style: StyleBoxFlat = chips[i][1]
		var chip_color: Color = chips[i][2]
		var chip_width := _text_width(chip_text, _font_ui, 9) + 12.0
		var chip_rect := Rect2(cursor_x - chip_width, row.position.y + 8.0, chip_width, 18.0)
		draw_style_box(chip_style, chip_rect)
		_draw_text_centered(_font_ui, chip_rect, chip_text, 9, chip_color)
		cursor_x -= chip_width + 5.0


func _draw_right_column(unit: UnitState, rect: Rect2) -> void:
	var x := rect.position.x
	var top := rect.position.y
	var vehicle := _vehicle_for(unit)
	_draw_text(_font_ui, Vector2(x, top + 12.0), "关联载具", 10, PANEL_MUTED)

	var card_rect := Rect2(x, top + 18.0, rect.size.x, 64.0)
	draw_style_box(_tile_style, card_rect)
	if vehicle != null:
		var vehicle_name := vehicle.name if not vehicle.name.is_empty() else vehicle.id
		_draw_text(_font_bold, Vector2(x + 10.0, card_rect.position.y + 20.0), vehicle_name, 12, PANEL_TEXT)
		_draw_text(_font_ui, Vector2(x + 10.0, card_rect.position.y + 36.0), "压制 %.1f · 兵力 %d 人" % [vehicle.suppression, vehicle.personnel], 9, PANEL_MUTED)
		var vehicle_exposure := _exposure_level(vehicle.battlefield_signature)
		var mount_state := "本单位在车内" if unit.in_vehicle else "本单位在车外"
		_draw_text(_font_ui, Vector2(x + 10.0, card_rect.position.y + 52.0), "暴露 %s · %s" % [str(vehicle_exposure.get("label", "低")), mount_state], 9, PANEL_MUTED)
	else:
		_draw_text(_font_ui, Vector2(x + 10.0, card_rect.position.y + 27.0), "无关联载具", 12, PANEL_DIM)
		_draw_text(_font_ui, Vector2(x + 10.0, card_rect.position.y + 46.0), "该单位当前未配属载具", 9, PANEL_DIM)

	var rects := _button_rects(unit)
	var mount_rect: Rect2 = rects["mount"]
	var mount_enabled := vehicle != null and _plan_editable()
	var mount_label := "下车" if unit.in_vehicle else "上车"
	if vehicle == null:
		mount_label = "无关联载具"
	_draw_button(mount_rect, mount_label, unit.in_vehicle and vehicle != null, "mount" == _hovered_button_id, not mount_enabled, 11)

	_draw_text(_font_ui, Vector2(x, top + SUPPORT_LABEL_TOP + 12.0), "支援请求", 10, PANEL_MUTED)
	_draw_text_right(_font_ui, rect.end.x, top + SUPPORT_LABEL_TOP + 12.0, "UI 占位", 9, PANEL_DIM)
	var artillery_rect: Rect2 = rects["artillery"]
	var cas_rect: Rect2 = rects["cas"]
	var support_editable := _plan_editable()
	var artillery_on := _support_requested(unit.id, "artillery")
	var cas_on := _support_requested(unit.id, "cas")
	_draw_button(artillery_rect, "已请求火炮" if artillery_on else "火炮压制请求", artillery_on, "artillery" == _hovered_button_id, not support_editable, 10)
	_draw_button(cas_rect, "已请求 CAS" if cas_on else "CAS 请求", cas_on, "cas" == _hovered_button_id, not support_editable, 10)


# ---------------------------------------------------------------------------
# 回合 HUD 与锁定确认
# ---------------------------------------------------------------------------

func _format_seconds(seconds: float) -> String:
	var total := maxi(int(floor(seconds)), 0)
	return "%02d:%02d" % [total / 60, total % 60]


func _draw_turn_hud() -> void:
	if _turn == null:
		return
	var hud := _hud_rect()
	draw_style_box(_hud_style, hud)
	var x := hud.position.x
	var y := hud.position.y

	_draw_text(_font_ui, Vector2(x + 14.0, y + 16.0), "WEGO TURN  ·  1 回合 = 6 分钟", 9, PANEL_DIM)
	var phase_text := "计划阶段" if _turn.is_plan_phase() else "执行阶段"
	var title := "第 %d 回合 · %s" % [_turn.turn_number, phase_text]
	_draw_text(_font_bold, Vector2(x + 14.0, y + 37.0), title, 13, PANEL_TEXT)

	if _turn.is_executing():
		var title_width := _text_width(title, _font_bold, 13)
		var elapsed := _execution_progress() * _turn.turn_seconds
		_draw_text(
			_font_ui,
			Vector2(x + 14.0 + title_width + 14.0, y + 36.0),
			"%s / %s" % [_format_seconds(elapsed), _format_seconds(_turn.turn_seconds)],
			10, PANEL_AMBER
		)

	var lock_rect := _hud_lock_rect()
	var lock_active := _turn.is_plan_phase() and not _lock_dialog_open
	var lock_enabled := _turn.is_plan_phase() and not _lock_dialog_open
	var lock_label := "锁定计划" if _turn.is_plan_phase() else "执行中…"
	_draw_button(lock_rect, lock_label, lock_active, _hovered_button_id == "lock", not lock_enabled, 11)


func _draw_lock_modal() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.0, 0.0, 0.52))
	if _turn == null:
		return
	var rect := _modal_rect()
	draw_style_box(_modal_style, rect)
	var x := rect.position.x
	var y := rect.position.y

	_draw_text(_font_bold, Vector2(x + 24.0, y + 32.0), "锁定行动计划", 18, PANEL_TEXT)
	_draw_text(
		_font_ui,
		Vector2(x + 24.0, y + 53.0),
		"第 %d 回合 · 1 回合 = 6 分钟 · 锁定后进入执行阶段，计划不可再改" % _turn.turn_number,
		10, PANEL_MUTED
	)
	draw_line(Vector2(x + 20.0, y + 63.0), Vector2(rect.end.x - 20.0, y + 63.0), PANEL_BORDER, 1.0)

	var rows_top := y + MODAL_HEADER_HEIGHT
	for i in range(_units.size()):
		var unit := _units[i]
		var row_rect := Rect2(x + 20.0, rows_top + float(i) * MODAL_ROW_HEIGHT, rect.size.x - 40.0, MODAL_ROW_CARD_HEIGHT)
		draw_style_box(_tile_style, row_rect)
		var name_text := unit.name if not unit.name.is_empty() else "未命名单位"
		_draw_text(_font_bold, Vector2(row_rect.position.x + 12.0, row_rect.position.y + 18.0), name_text, 12, PANEL_TEXT)
		_draw_text(_font_ui, Vector2(row_rect.position.x + 12.0, row_rect.position.y + 34.0), unit.id, 9, PANEL_DIM)

		var command_id := _turn.command_of(unit.id)
		var command_x := row_rect.position.x + 192.0
		_draw_text(_font_ui, Vector2(command_x, row_rect.position.y + 15.0), "命令", 9, PANEL_DIM)
		_draw_text(
			_font_bold, Vector2(command_x, row_rect.position.y + 34.0),
			WegoTurn.label_for(command_id), 12,
			PANEL_ACCENT_BRIGHT if WegoTurn.is_movement_command(command_id) else PANEL_TEXT
		)

		var waypoint_x := row_rect.position.x + 272.0
		_draw_text(_font_ui, Vector2(waypoint_x, row_rect.position.y + 15.0), "关键路点", 9, PANEL_DIM)
		_draw_text(_font_ui, Vector2(waypoint_x, row_rect.position.y + 34.0), _waypoint_summary(unit.id), 10, PANEL_TEXT)

	if _units.is_empty():
		_draw_text(_font_ui, Vector2(x + 24.0, rows_top + 24.0), "没有可确认的单位", 11, PANEL_MUTED)

	var rects := _modal_button_rects()
	var cancel_rect: Rect2 = rects["cancel_lock"]
	var confirm_rect: Rect2 = rects["confirm_lock"]
	_draw_button(cancel_rect, "返回修改", false, _hovered_button_id == "cancel_lock", false, 11)
	_draw_button(confirm_rect, "确认锁定", true, _hovered_button_id == "confirm_lock", false, 11)


func _waypoint_summary(unit_id: String) -> String:
	var waypoints: Array = _turn.waypoints_for(unit_id)
	if waypoints.is_empty():
		if WegoTurn.is_movement_command(_turn.command_of(unit_id)):
			return "无路点 · 原地待命"
		return "无路点"

	var keys: Array[String] = []
	for cell in waypoints:
		var waypoint_cell: Vector2i = cell
		keys.append(HexGrid.format_key(waypoint_cell))
	var joined := ""
	if keys.size() <= 4:
		joined = " → ".join(PackedStringArray(keys))
	else:
		joined = "%s → %s → … → %s" % [keys[0], keys[1], keys[keys.size() - 1]]
	var route: Array = _preview_routes.get(unit_id, [])
	var steps := maxi(route.size() - 1, 0)
	return "%d 个：%s（约 %d 格）" % [waypoints.size(), joined, steps]


# ---------------------------------------------------------------------------
# 通用绘制辅助
# ---------------------------------------------------------------------------

func _draw_button(rect: Rect2, text: String, active: bool, hovered: bool, disabled: bool, font_size: int) -> void:
	var style := _button_normal_style
	var text_color := PANEL_TEXT
	if active:
		style = _button_active_style
		text_color = PANEL_ACCENT_BRIGHT
	elif disabled:
		style = _button_disabled_style
		text_color = PANEL_DIM
	elif hovered:
		style = _button_hover_style
		text_color = PANEL_TEXT.lightened(0.1)
	draw_style_box(style, rect)
	_draw_text_centered(_font_ui, rect, text, font_size, text_color)


func _category_label(category: String) -> String:
	match category:
		"armor":
			return "装甲（armor）"
		"infantry":
			return "步兵（infantry）"
		"":
			return "未指定"
		_:
			return category


func _draw_mini_app6(rect: Rect2, category: String) -> void:
	draw_rect(rect, MARKER_FILL)
	draw_rect(rect, APP6_BLUE, false, 1.5)
	_draw_app6_symbol(category, rect.get_center(), rect.size.x * 0.30, rect.size.y * 0.22, MARKER_SYMBOL, 1.3)


func _draw_ellipse(center: Vector2, radii: Vector2, color: Color, width: float) -> void:
	var points := PackedVector2Array()
	var segments := 32
	for i in segments:
		var angle := TAU * float(i) / float(segments)
		points.append(center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	points.append(points[0])
	draw_polyline(points, color, width, true)


func _text_width(text: String, font: Font, font_size: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


func _draw_text(font: Font, baseline: Vector2, text: String, font_size: int, color: Color) -> void:
	draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _draw_text_right(font: Font, right_x: float, baseline_y: float, text: String, font_size: int, color: Color) -> void:
	draw_string(font, Vector2(right_x - _text_width(text, font, font_size), baseline_y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _draw_text_centered(font: Font, rect: Rect2, text: String, font_size: int, color: Color) -> void:
	var width := _text_width(text, font, font_size)
	var baseline := Vector2(
		rect.position.x + (rect.size.x - width) * 0.5,
		rect.position.y + (rect.size.y + font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
	)
	draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
