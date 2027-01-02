class_name UnitOverlay
extends Control
## 单位标注与交互层：APP-6 图标、悬停详情、点选面板、回合 HUD、路点规划与锁定确认。
## 规划与执行由 WegoTurn 管理；本层负责显示、输入和移动插值动画。

const MARKER_SIZE := Vector2(50.0, 40.0)
const APP6_BLUE := Color("#1F4D6A")
const APP6_BLUE_HOVER := Color("#2E6C8E")
const MARKER_FILL := Color("#CFC597")
const MARKER_SYMBOL := Color("#20251D")
const HOVER_HALO := Color("#F3C84A")
const MARKER_BORDER := Color("#2C3228")
const ROUTE_ARMOR := Color("#7DC4F2")
const ROUTE_INFANTRY := Color("#A6D987")
const ENEMY_BAND := Color("#C15A46")
const ENEMY_BORDER := Color("#5A211A")
const ENEMY_MARKER_FILL := Color("#D8B8A8")

const TOOLTIP_WIDTH := 304.0
const TOOLTIP_PADDING := 14.0
const TOOLTIP_TOP_AREA := 45.0
const ROW_HEIGHT := 21.0
const VALUE_COLUMN_X := 150.0
const TOOLTIP_BG := Color(0.64, 0.655, 0.64, 0.98)
const TOOLTIP_BORDER := Color("#2F342B")
const TOOLTIP_TEXT := Color("#1B1F19")
const TOOLTIP_MUTED := Color("#373D34")
const TOOLTIP_DIM := Color("#4E544A")

const PANEL_WIDTH := 360.0
const PANEL_PADDING := 16.0
const PANEL_HEADER_HEIGHT := 36.0
const PANEL_GAP := 14.0
const PANEL_BOTTOM_MARGIN := 16.0
const PANEL_LEFT_WIDTH := 286.0
const PANEL_RIGHT_WIDTH := 300.0
const PANEL_MIN_CONTENT_HEIGHT := 188.0
const PANEL_BG := Color(0.60, 0.615, 0.60, 0.97)
const PANEL_BORDER := Color("#2F342B")
const PANEL_DIVIDER := Color(0.0, 0.0, 0.0, 0.16)
const PANEL_TEXT := Color("#1B1F19")
const PANEL_MUTED := Color("#373D34")
const PANEL_DIM := Color("#4E544A")
const PANEL_ACCENT := Color("#7B5A18")
const PANEL_ACCENT_BRIGHT := Color("#573D0E")
const PANEL_GREEN := Color("#2F5B38")
const PANEL_AMBER := Color("#6B4910")
const PANEL_RED := Color("#7A2E27")
const PERSONNEL_FILL := Color("#3F7F96")

const WEAPON_ROW_HEIGHT := 40.0
const WEAPON_ROW_GAP := 5.0
const MOUNT_TOP := 88.0
const MOUNT_HEIGHT := 28.0
const SUPPORT_LABEL_TOP := 128.0
const SUPPORT_BUTTONS_TOP := 150.0
const SUPPORT_BUTTONS_HEIGHT := 30.0
const PANEL_CONTENT_TOP := 74.0
const PANEL_SECTION_GAP := 12.0
const PANEL_STRENGTH_HEIGHT := 80.0
const PANEL_WEAPONS_HEADING := 20.0
const PANEL_VEHICLE_HEIGHT := 110.0
const PANEL_SUPPORT_HEIGHT := 46.0
const VEHICLE_CARD_HEIGHT := 56.0
const SECTION_BUTTON_TOP := 18.0
const SECTION_BUTTON_HEIGHT := 28.0

const MODAL_WIDTH := 760.0
const MODAL_HEADER_HEIGHT := 72.0
const MODAL_ROW_HEIGHT := 50.0
const MODAL_ROW_CARD_HEIGHT := 46.0
const MODAL_BOTTOM_HEIGHT := 58.0
const MODAL_BUTTON_HEIGHT := 32.0
const MODAL_BUTTON_WIDTH := 124.0
const MODAL_CANCEL_WIDTH := 112.0

## 顶部指挥条与时间控制。
const TOP_BAR_MARGIN := 14.0
const TOP_BAR_HEIGHT := 56.0
const TOP_BAR_ACTION_HEIGHT := 32.0
const TOP_BAR_LOCK_WIDTH := 124.0
const TOP_BAR_NEXT_WIDTH := 156.0
const TOP_BAR_TIME_HEIGHT := 28.0
const TOP_BAR_PAUSE_WIDTH := 74.0
const TOP_BAR_BACK_WIDTH := 92.0
const TOP_BAR_FORWARD_WIDTH := 92.0

## 步兵计划侧栏；路线/姿态是互斥标签页，路线页不显示姿态选项。
const SIDEBAR_WIDTH := 360.0
const SIDEBAR_MARGIN := 14.0
const SIDEBAR_GAP := 10.0
const SIDEBAR_TITLE_BASELINE := 24.0
const SIDEBAR_TABS_TOP := 34.0
const SIDEBAR_TABS_HEIGHT := 26.0
const SIDEBAR_CONTENT_TOP := 74.0
const STANCE_COLUMNS := 2
const STANCE_ROW_HEIGHT := 28.0
const STANCE_ROW_GAP := 6.0
const SIDEBAR_STANCE_CAPTION_OFFSET := 11.0
const SIDEBAR_STANCE_CURRENT_OFFSET := 27.0
const SIDEBAR_STANCE_PALETTE_OFFSET := 38.0

## 执行阶段：600 秒模拟时间按 60 倍速播放（真实约 10 秒）。
const EXECUTION_TIME_SCALE := 60.0
const PATH_LABEL_OFFSET := Vector2(0.0, 24.0)
const PATH_LABEL_HEIGHT := 14.0

## 点击六角格后的地形信息卡。
const TERRAIN_CARD_WIDTH := 336.0
const TERRAIN_CARD_MARGIN := 16.0
const TERRAIN_CARD_HEIGHT_NO_OBSERVER := 140.0
const TERRAIN_CARD_HEIGHT_VISIBLE := 156.0
const TERRAIN_CARD_HEIGHT_BLOCKED := 172.0

var _grid: HexGrid
var _units: Array[UnitState] = []
var _units_by_id: Dictionary = {}
var _placements: Dictionary = {}
var _origin := Vector2.ZERO
var _pixels_per_meter := 0.0
var _hovered_id := ""
var _selected_unit_id := ""
var _selected_cell: Vector2i = HexGrid.INVALID_CELL
var _hovered_button_id := ""
var _mouse_pos := Vector2(-1.0, -1.0)
var _support_requests: Dictionary = {}
var _personnel_scale: Dictionary = {}
var _terrain_map: TerrainMap
var _turn: WegoTurn
var _preview_routes: Dictionary = {}
var _preview_timelines: Dictionary = {}
var _selected_waypoint_unit_id := ""
var _selected_waypoint_index := -1
var _lock_dialog_open := false
var _execution_elapsed := 0.0
var _execution_paused := false
var _edit_mode := "route"
var _stance_brush := ""
var _hovered_path_cell: Vector2i = HexGrid.INVALID_CELL

var _font_ui: Font
var _font_bold: Font
var _tooltip_style: StyleBoxFlat
var _panel_style: StyleBoxFlat
var _subpanel_style: StyleBoxFlat
var _hud_style: StyleBoxFlat
var _modal_style: StyleBoxFlat
var _tile_style: StyleBoxFlat
var _weapon_row_style: StyleBoxFlat
var _button_normal_style: StyleBoxFlat
var _button_hover_style: StyleBoxFlat
var _button_active_style: StyleBoxFlat
var _button_disabled_style: StyleBoxFlat
var _button_primary_style: StyleBoxFlat
var _button_primary_hover_style: StyleBoxFlat
var _chip_neutral_style: StyleBoxFlat
var _chip_green_style: StyleBoxFlat
var _chip_amber_style: StyleBoxFlat
var _bar_bg_style: StyleBoxFlat
var _bar_fill_style: StyleBoxFlat
var _path_label_style: StyleBoxFlat
var _path_label_over_style: StyleBoxFlat


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	mouse_exited.connect(_on_mouse_exited)
	set_process(false)
	_font_ui = _make_font(400)
	_font_bold = _make_font(700)

	_tooltip_style = _make_style(TOOLTIP_BG, TOOLTIP_BORDER, 0, 1)
	_tooltip_style.shadow_color = Color(0.0, 0.0, 0.0, 0.5)
	_tooltip_style.shadow_size = 8
	_tooltip_style.shadow_offset = Vector2(0.0, 3.0)
	_panel_style = _make_style(PANEL_BG, PANEL_BORDER, 0, 1)
	_panel_style.shadow_color = Color(0.0, 0.0, 0.0, 0.46)
	_panel_style.shadow_size = 14
	_panel_style.shadow_offset = Vector2(0.0, 5.0)
	_subpanel_style = _make_style(Color(0.54, 0.555, 0.54, 0.97), Color(0.0, 0.0, 0.0, 0.18), 0, 1)
	_hud_style = _make_style(Color(0.63, 0.64, 0.625, 0.97), PANEL_BORDER, 0, 1)
	_hud_style.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	_hud_style.shadow_size = 12
	_hud_style.shadow_offset = Vector2(0.0, 4.0)
	_modal_style = _make_style(Color(0.64, 0.655, 0.64, 0.985), PANEL_BORDER, 0, 1)
	_modal_style.shadow_color = Color(0.0, 0.0, 0.0, 0.60)
	_modal_style.shadow_size = 22
	_modal_style.shadow_offset = Vector2(0.0, 8.0)
	_tile_style = _make_style(Color(0.0, 0.0, 0.0, 0.065), Color(0.0, 0.0, 0.0, 0.15), 0, 1)
	_weapon_row_style = _make_style(Color(0.0, 0.0, 0.0, 0.045), Color(0.0, 0.0, 0.0, 0.12), 0, 1)
	_button_normal_style = _make_style(Color(0.0, 0.0, 0.0, 0.07), Color(0.0, 0.0, 0.0, 0.18), 0, 1)
	_button_hover_style = _make_style(Color(0.0, 0.0, 0.0, 0.14), Color(0.0, 0.0, 0.0, 0.30), 0, 1)
	_button_active_style = _make_style(Color(0.80, 0.65, 0.30, 0.30), Color("#6E5218"), 0, 1)
	_button_disabled_style = _make_style(Color(0.0, 0.0, 0.0, 0.03), Color(0.0, 0.0, 0.0, 0.08), 0, 1)
	_button_primary_style = _make_style(Color("#343A30"), Color("#1D211B"), 0, 1)
	_button_primary_hover_style = _make_style(Color("#444B3B"), Color("#1D211B"), 0, 1)
	_chip_neutral_style = _make_style(Color(0.0, 0.0, 0.0, 0.06), Color(0.0, 0.0, 0.0, 0.14), 0, 1)
	_chip_green_style = _make_style(Color(0.20, 0.45, 0.25, 0.18), Color(0.20, 0.40, 0.23, 0.45), 0, 1)
	_chip_amber_style = _make_style(Color(0.65, 0.45, 0.15, 0.18), Color(0.55, 0.38, 0.12, 0.42), 0, 1)
	_bar_bg_style = _make_style(Color(0.0, 0.0, 0.0, 0.18), Color(0.0, 0.0, 0.0, 0.14), 0, 1)
	_bar_fill_style = _make_style(PERSONNEL_FILL, PERSONNEL_FILL, 0, 0)
	_path_label_style = _make_style(Color(0.73, 0.71, 0.61, 0.96), Color(0.15, 0.17, 0.13, 0.55), 0, 1)
	_path_label_over_style = _make_style(Color(0.55, 0.55, 0.50, 0.88), Color(0.15, 0.17, 0.13, 0.35), 0, 1)


## 配置要显示的单位，以及临时演示用的格位放置表。
func configure(
	grid: HexGrid,
	units: Array[UnitState],
	placements: Dictionary,
	p_terrain_map: TerrainMap = null
) -> void:
	_grid = grid
	_terrain_map = p_terrain_map if p_terrain_map != null else TerrainMap.new(grid.columns, grid.rows)
	_units = units
	_units_by_id.clear()
	_personnel_scale.clear()
	for unit in _units:
		_units_by_id[unit.id] = unit
		_personnel_scale[unit.id] = maxf(float(unit.personnel), 1.0)
	_placements = placements.duplicate()
	for unit in _units:
		unit.true_hex = _placements.get(unit.id, HexGrid.INVALID_CELL)
	_turn = WegoTurn.new()
	_turn.initialize(_units, UnitRegistry.stance_definitions(), UnitRegistry.default_stance_id(), _terrain_map)
	_support_requests.clear()
	_preview_routes.clear()
	_preview_timelines.clear()
	_selected_unit_id = ""
	_selected_cell = HexGrid.INVALID_CELL
	_hovered_id = ""
	_hovered_button_id = ""
	_selected_waypoint_unit_id = ""
	_selected_waypoint_index = -1
	_lock_dialog_open = false
	_execution_elapsed = 0.0
	_execution_paused = false
	_edit_mode = "route"
	_stance_brush = UnitRegistry.default_stance_id()
	_hovered_path_cell = HexGrid.INVALID_CELL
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
	if _execution_paused:
		return
	_execution_elapsed = minf(_execution_elapsed + delta * EXECUTION_TIME_SCALE, _turn.turn_seconds)
	_turn.advance_execution(_execution_elapsed)
	if _execution_elapsed >= _turn.turn_seconds - WegoTurn.TIME_EPSILON:
		_complete_execution()
	else:
		queue_redraw()


func _make_font(weight: int) -> Font:
	var font := SystemFont.new()
	font.font_names = PackedStringArray([
		"Bahnschrift", "Segoe UI", "Microsoft YaHei UI", "Microsoft YaHei",
		"Noto Sans CJK SC", "Source Han Sans CN", "SimHei",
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
		elif not _selected_unit_id.is_empty() or _selected_cell != HexGrid.INVALID_CELL:
			_selected_unit_id = ""
			_selected_cell = HexGrid.INVALID_CELL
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
		var bar_button := _button_at(position)
		if not bar_button.is_empty():
			_activate_button(bar_button)
		return

	var info_card := _terrain_card_rect()
	if info_card.size.x > 0.0 and info_card.has_point(position):
		if _terrain_card_close_rect().has_point(position):
			_selected_cell = HexGrid.INVALID_CELL
			_refresh_pointer_state()
			queue_redraw()
		return

	var detection_card := _detection_card_rect()
	if detection_card.size.x > 0.0 and detection_card.has_point(position):
		return

	var top_panel := _top_right_panel_rect()
	if top_panel.size.x > 0.0 and top_panel.has_point(position):
		var top_button := _button_at(position)
		if not top_button.is_empty():
			_activate_button(top_button)
		return

	var unit := _selected_unit()
	if unit != null and _panel_rect(unit).has_point(position):
		var panel_button := _button_at(position)
		if not panel_button.is_empty():
			_activate_button(panel_button)
		return

	var clicked_cell := _cell_at(position)
	var hit := _unit_at(position)
	if hit.is_empty():
		_selected_cell = clicked_cell if clicked_cell != HexGrid.INVALID_CELL else HexGrid.INVALID_CELL
		_hovered_path_cell = HexGrid.INVALID_CELL
		_hovered_id = ""
		_hovered_button_id = ""
		_refresh_pointer_state()
		queue_redraw()
		return

	_selected_unit_id = hit
	_selected_cell = clicked_cell
	_selected_waypoint_unit_id = ""
	_selected_waypoint_index = -1
	_edit_mode = "route"
	_hovered_path_cell = HexGrid.INVALID_CELL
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
	if unit == null or unit.side != "friendly":
		return
	if _hud_rect().has_point(position) or _panel_rect(unit).has_point(position) or _top_right_panel_rect().has_point(position) or _terrain_card_rect().has_point(position) or _detection_card_rect().has_point(position):
		return
	var cell := _cell_at(position)
	if cell == HexGrid.INVALID_CELL:
		return
	if _unit_is_vehicle(unit) and not _terrain_map.is_passable(cell, true):
		_selected_cell = cell
		_refresh_pointer_state()
		queue_redraw()
		return

	if _edit_mode == "stance" and _turn.supports_stances(unit.id):
		if _stance_brush.is_empty() or not UnitRegistry.stance_definitions().has(_stance_brush):
			return
		var route: Array = _preview_routes.get(unit.id, [])
		if route.size() < 2 or cell == route[0] or not route.has(cell):
			return
		var existing := _turn.stance_command_at(unit.id, cell)
		if existing == _stance_brush:
			_turn.remove_stance_command(unit.id, cell)
		else:
			_turn.set_stance_command(unit.id, cell, _stance_brush)
		_refresh_preview_routes()
		_refresh_pointer_state()
		queue_redraw()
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
	_hovered_path_cell = HexGrid.INVALID_CELL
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
	_preview_timelines.clear()
	_execution_elapsed = 0.0
	_execution_paused = false
	_edit_mode = "route"
	_hovered_id = ""
	_hovered_button_id = ""
	_hovered_path_cell = HexGrid.INVALID_CELL
	set_process(true)
	_refresh_pointer_state()
	queue_redraw()


func _final_cell_for(unit_id: String) -> Vector2i:
	if _turn != null and _turn.timelines.has(unit_id):
		var timeline: Dictionary = _turn.timelines[unit_id]
		if timeline.has("final_cell"):
			var timeline_cell: Vector2i = timeline["final_cell"]
			return timeline_cell
	var route: Array = _turn.routes.get(unit_id, []) if _turn != null else []
	if not route.is_empty():
		var route_cell: Vector2i = route[route.size() - 1]
		return route_cell
	if _placements.has(unit_id):
		var current_cell: Vector2i = _placements[unit_id]
		return current_cell
	return HexGrid.INVALID_CELL


## 时间轴走到本回合末尾：停在“执行结束”，等待玩家确认后再进入下一回合。
func _complete_execution() -> void:
	if _turn == null or not _turn.is_executing():
		return
	_execution_elapsed = _turn.turn_seconds
	for unit_id in _turn.routes:
		var id := str(unit_id)
		var final_cell := _final_cell_for(id)
		if final_cell != HexGrid.INVALID_CELL:
			_placements[id] = final_cell
			var unit := _units_by_id.get(id, null) as UnitState
			if unit != null:
				unit.true_hex = final_cell
	if not _turn.complete_execution():
		return
	_execution_paused = false
	_hovered_id = ""
	_hovered_button_id = ""
	_hovered_path_cell = HexGrid.INVALID_CELL
	set_process(false)
	_refresh_pointer_state()
	queue_redraw()


## 玩家点击“进入下一回合”。
func _begin_next_turn() -> void:
	if _turn == null or not _turn.is_after_action():
		return
	_turn.finish_turn()
	_execution_elapsed = 0.0
	_execution_paused = false
	_support_requests.clear()
	_selected_waypoint_unit_id = ""
	_selected_waypoint_index = -1
	_edit_mode = "route"
	_stance_brush = UnitRegistry.default_stance_id()
	_hovered_path_cell = HexGrid.INVALID_CELL
	_hovered_id = ""
	_hovered_button_id = ""
	_refresh_preview_routes()
	_refresh_pointer_state()
	queue_redraw()


func _refresh_preview_routes() -> void:
	_preview_routes = {}
	_preview_timelines = {}
	if _turn != null and _grid != null and _turn.is_plan_phase():
		_preview_routes = _turn.preview_routes(_grid, _placements)
		for unit in _units:
			if unit.side != "friendly" or not _turn.supports_stances(unit.id):
				continue
			var route: Array = _preview_routes.get(unit.id, [])
			_turn.prune_stance_commands(unit.id, route)
			if not route.is_empty():
				_preview_timelines[unit.id] = _turn.build_infantry_timeline(unit.id, route)


func _refresh_pointer_state() -> void:
	var new_hovered_unit := ""
	var new_hovered_button := ""
	var new_hovered_path_cell := HexGrid.INVALID_CELL
	if _lock_dialog_open:
		new_hovered_button = _button_at(_mouse_pos)
	else:
		var over_ui := _hud_rect().has_point(_mouse_pos)
		var unit := _selected_unit()
		if not over_ui and unit != null:
			over_ui = _panel_rect(unit).has_point(_mouse_pos)
		if not over_ui:
			var top_panel := _top_right_panel_rect()
			if top_panel.size.x > 0.0 and top_panel.has_point(_mouse_pos):
				over_ui = true
		if not over_ui:
			var info_card := _terrain_card_rect()
			if info_card.size.x > 0.0 and info_card.has_point(_mouse_pos):
				over_ui = true
		if over_ui:
			new_hovered_button = _button_at(_mouse_pos)
		else:
			new_hovered_unit = _unit_at(_mouse_pos)
			if new_hovered_unit.is_empty() and _turn != null and _turn.is_plan_phase():
				unit = _selected_unit()
				if unit != null and _turn.supports_stances(unit.id):
					var candidate_cell := _cell_at(_mouse_pos)
					if candidate_cell != HexGrid.INVALID_CELL:
						var timeline := _selected_timeline()
						if not _timeline_entry_for_cell(timeline, candidate_cell).is_empty():
							new_hovered_path_cell = candidate_cell

	var changed := false
	if new_hovered_unit != _hovered_id:
		_hovered_id = new_hovered_unit
		changed = true
	if new_hovered_button != _hovered_button_id:
		_hovered_button_id = new_hovered_button
		changed = true
	if new_hovered_path_cell != _hovered_path_cell:
		_hovered_path_cell = new_hovered_path_cell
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
	if button_id == "next_turn":
		_begin_next_turn()
		return
	if button_id.begins_with("mode:"):
		if _turn == null or not _turn.is_plan_phase():
			return
		var mode_unit := _selected_unit()
		if mode_unit == null or not _turn.supports_stances(mode_unit.id):
			return
		_edit_mode = button_id.substr(5)
		_hovered_path_cell = HexGrid.INVALID_CELL
		_refresh_pointer_state()
		queue_redraw()
		return
	if button_id.begins_with("stance:"):
		if _turn == null or not _turn.is_plan_phase():
			return
		var stance_unit := _selected_unit()
		if stance_unit == null or not _turn.supports_stances(stance_unit.id):
			return
		var stance_id := button_id.substr(7)
		if not UnitRegistry.stance_definitions().has(stance_id):
			return
		_stance_brush = stance_id
		_edit_mode = "stance"
		_refresh_pointer_state()
		queue_redraw()
		return
	if button_id == "time_pause":
		if _turn != null and _turn.is_executing():
			_execution_paused = not _execution_paused
			_refresh_pointer_state()
			queue_redraw()
		return
	if button_id == "time_back":
		_seek_execution(-30.0)
		return
	if button_id == "time_forward":
		_seek_execution(30.0)
		return

	var unit := _selected_unit()
	if unit == null:
		return
	if button_id == "panel_close":
		_selected_unit_id = ""
		_selected_waypoint_unit_id = ""
		_selected_waypoint_index = -1
		_edit_mode = "route"
		_hovered_path_cell = HexGrid.INVALID_CELL
		_hovered_id = ""
		_hovered_button_id = ""
		_refresh_pointer_state()
		queue_redraw()
		return
	if not _plan_editable():
		return

	if button_id == "mount":
		if _vehicle_for(unit) != null:
			unit.in_vehicle = not unit.in_vehicle
	elif button_id == "artillery":
		_set_support_request(unit.id, "artillery", not _support_requested(unit.id, "artillery"))
	elif button_id == "cas":
		_set_support_request(unit.id, "cas", not _support_requested(unit.id, "cas"))
	_refresh_pointer_state()
	queue_redraw()


func _seek_execution(delta_seconds: float) -> void:
	if _turn == null or not _turn.is_executing():
		return
	_execution_elapsed = clampf(_execution_elapsed + delta_seconds, 0.0, _turn.turn_seconds)
	_turn.advance_execution(_execution_elapsed)
	if _execution_elapsed >= _turn.turn_seconds - WegoTurn.TIME_EPSILON:
		_complete_execution()
		return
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
		if _turn == null:
			return ""
		if _turn.is_plan_phase():
			if _hud_lock_rect().has_point(position):
				return "lock"
		elif _turn.is_executing():
			var time_buttons := _hud_time_button_rects()
			for button_id in time_buttons:
				var time_rect: Rect2 = time_buttons[button_id]
				if time_rect.has_point(position):
					return str(button_id)
		elif _turn.is_after_action():
			if _hud_next_turn_rect().has_point(position):
				return "next_turn"
		return ""

	var top_panel := _top_right_panel_rect()
	if top_panel.size.x > 0.0 and top_panel.has_point(position):
		var top_buttons := _top_right_button_rects()
		for button_id in top_buttons:
			var top_rect: Rect2 = top_buttons[button_id]
			if top_rect.has_point(position):
				return str(button_id)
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


func _friendly_units() -> Array[UnitState]:
	var result: Array[UnitState] = []
	for unit in _units:
		if unit.side == "friendly":
			result.append(unit)
	return result


func _player_contact(unit_id: String) -> Dictionary:
	if _turn == null or _turn.detection == null:
		return {}
	return _turn.detection.player_contact(unit_id)


func _unit_at(position: Vector2) -> String:
	if _grid == null or _pixels_per_meter <= 0.0:
		return ""
	if not Rect2(Vector2.ZERO, size).has_point(position):
		return ""
	for unit in _units:
		if unit.side != "friendly":
			continue
		var rect := _marker_rect(unit.id)
		if rect.size.x > 0.0 and rect.grow(2.0).has_point(position):
			return unit.id
	return ""


# ---------------------------------------------------------------------------
# 单位当前位置与执行插值
# ---------------------------------------------------------------------------

func _execution_progress() -> float:
	if _turn == null:
		return 0.0
	return clampf(_execution_elapsed / maxf(_turn.turn_seconds, 0.001), 0.0, 1.0)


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


## 步兵在执行阶段的连续位置：按进入格的时间轴在格心之间插值，到达后在格内完成姿态切换。
func _infantry_world_center(unit_id: String, timeline: Dictionary) -> Vector2:
	var route: Array = _turn.routes.get(unit_id, [])
	if route.is_empty():
		return Vector2.ZERO
	var reachable_index := clampi(int(timeline.get("reachable_index", 0)), 0, route.size() - 1)
	var final_cell: Vector2i = route[reachable_index]
	var entries: Array = timeline.get("entries", [])
	for entry in entries:
		if not bool(entry.get("move_executable", false)):
			break
		var index := int(entry["index"])
		if index < 1 or index >= route.size():
			continue
		var arrival := float(entry["arrival_seconds"])
		var move_seconds := float(entry["move_seconds"])
		var departure := float(entry["departure_seconds"])
		var cell: Vector2i = entry["cell"]
		var previous_cell: Vector2i = route[index - 1]
		var previous_center := _grid.cell_center_m(previous_cell.x, previous_cell.y)
		var center := _grid.cell_center_m(cell.x, cell.y)
		if move_seconds <= 0.0:
			if _execution_elapsed < arrival:
				return previous_center
		else:
			var move_start := arrival - move_seconds
			if _execution_elapsed <= arrival:
				var t := clampf((_execution_elapsed - move_start) / move_seconds, 0.0, 1.0)
				return previous_center.lerp(center, t)
		if _execution_elapsed < departure:
			return center
	return _grid.cell_center_m(final_cell.x, final_cell.y)


func _unit_world_center(unit_id: String) -> Vector2:
	if _turn != null and _turn.is_executing() and _turn.routes.has(unit_id):
		if _turn.timelines.has(unit_id):
			return _infantry_world_center(unit_id, _turn.timelines[unit_id])
		return _animated_route_world_center(_turn.routes[unit_id], _execution_progress())
	if not _placements.has(unit_id):
		return Vector2.ZERO
	var cell: Vector2i = _placements[unit_id]
	return _grid.cell_center_m(cell.x, cell.y)


func _marker_rect(unit_id: String) -> Rect2:
	if _grid == null:
		return Rect2()
	var unit := _units_by_id.get(unit_id, null) as UnitState
	if unit == null:
		return Rect2()
	if unit.side == "enemy":
		# 玩家侧看到的敌方算子只能画在 contact.estimated_hex，且仅 detected+ 才画算子。
		var contact := _player_contact(unit_id)
		var state := str(contact.get("state", "unknown"))
		if state not in ["detected", "identified", "located"]:
			return Rect2()
		var cell: Vector2i = contact.get("estimated_hex", HexGrid.INVALID_CELL)
		if not _grid.in_bounds(cell):
			return Rect2()
		var marker_center := _origin + _grid.cell_center_m(cell.x, cell.y) * _pixels_per_meter
		return Rect2(marker_center - MARKER_SIZE * 0.5, MARKER_SIZE)
	if not _placements.has(unit_id):
		return Rect2()
	var center := _origin + _unit_world_center(unit_id) * _pixels_per_meter
	return Rect2(center - MARKER_SIZE * 0.5, MARKER_SIZE)


# ---------------------------------------------------------------------------
# 面板、HUD 与模态框几何
# ---------------------------------------------------------------------------

func _panel_rect(unit: UnitState) -> Rect2:
	var width := minf(PANEL_WIDTH, maxf(300.0, size.x - 32.0))
	var top := _hud_rect().end.y + 10.0
	var height := maxf(360.0, size.y - top - PANEL_BOTTOM_MARGIN)
	return Rect2(size.x - width - 16.0, top, width, height)


## 右侧单位侧栏的纵向分区；单位详情固定在上方，步兵行动规划卡片接在下方。
func _panel_layout(unit: UnitState) -> Dictionary:
	var panel := _panel_rect(unit)
	var content_x := panel.position.x + PANEL_PADDING
	var content_width := panel.size.x - PANEL_PADDING * 2.0
	var y := panel.position.y + PANEL_CONTENT_TOP

	var strength := Rect2(content_x, y, content_width, PANEL_STRENGTH_HEIGHT)
	y += PANEL_STRENGTH_HEIGHT + PANEL_SECTION_GAP

	var row_count := unit.weapons.size()
	var weapon_content_height := 24.0
	if row_count > 0:
		weapon_content_height = float(row_count) * WEAPON_ROW_HEIGHT + float(row_count - 1) * WEAPON_ROW_GAP
	var weapons_height := PANEL_WEAPONS_HEADING + weapon_content_height
	var weapons := Rect2(content_x, y, content_width, weapons_height)
	y += weapons_height + PANEL_SECTION_GAP

	var vehicle := Rect2(content_x, y, content_width, PANEL_VEHICLE_HEIGHT)
	y += PANEL_VEHICLE_HEIGHT + PANEL_SECTION_GAP
	var support := Rect2(content_x, y, content_width, PANEL_SUPPORT_HEIGHT)
	y += PANEL_SUPPORT_HEIGHT + PANEL_SECTION_GAP

	var content_height := panel.size.y - PANEL_CONTENT_TOP - 28.0
	return {
		"panel": panel,
		"content": Rect2(content_x, panel.position.y + PANEL_CONTENT_TOP, content_width, content_height),
		"strength": strength,
		"weapons": weapons,
		"vehicle": vehicle,
		"support": support,
		"planning_top": y,
	}


func _button_rects(unit: UnitState) -> Dictionary:
	var rects: Dictionary = {}
	var layout := _panel_layout(unit)
	var panel: Rect2 = layout["panel"]
	var vehicle: Rect2 = layout["vehicle"]
	var support: Rect2 = layout["support"]

	rects["mount"] = Rect2(
		vehicle.position.x, vehicle.position.y + SECTION_BUTTON_TOP + VEHICLE_CARD_HEIGHT + 6.0,
		vehicle.size.x, SECTION_BUTTON_HEIGHT
	)
	var support_gap := 6.0
	var support_width := (support.size.x - support_gap) * 0.5
	rects["artillery"] = Rect2(
		support.position.x, support.position.y + SECTION_BUTTON_TOP, support_width, SECTION_BUTTON_HEIGHT
	)
	rects["cas"] = Rect2(
		support.position.x + support_width + support_gap, support.position.y + SECTION_BUTTON_TOP,
		support_width, SECTION_BUTTON_HEIGHT
	)
	rects["panel_close"] = Rect2(panel.end.x - 34.0, panel.position.y + 14.0, 24.0, 24.0)
	return rects


func _hud_rect() -> Rect2:
	var width := minf(1120.0, maxf(900.0, size.x - TOP_BAR_MARGIN * 2.0))
	return Rect2((size.x - width) * 0.5, TOP_BAR_MARGIN, width, TOP_BAR_HEIGHT)


func _hud_lock_rect() -> Rect2:
	var bar := _hud_rect()
	return Rect2(bar.end.x - 16.0 - TOP_BAR_LOCK_WIDTH, bar.position.y + 12.0, TOP_BAR_LOCK_WIDTH, TOP_BAR_ACTION_HEIGHT)


func _hud_next_turn_rect() -> Rect2:
	var bar := _hud_rect()
	return Rect2(bar.end.x - 16.0 - TOP_BAR_NEXT_WIDTH, bar.position.y + 12.0, TOP_BAR_NEXT_WIDTH, TOP_BAR_ACTION_HEIGHT)


func _hud_time_button_rects() -> Dictionary:
	var bar := _hud_rect()
	var button_y := bar.position.y + 14.0
	var forward_x := bar.end.x - 16.0 - TOP_BAR_FORWARD_WIDTH
	var back_x := forward_x - 6.0 - TOP_BAR_BACK_WIDTH
	var pause_x := back_x - 6.0 - TOP_BAR_PAUSE_WIDTH
	return {
		"time_pause": Rect2(pause_x, button_y, TOP_BAR_PAUSE_WIDTH, TOP_BAR_TIME_HEIGHT),
		"time_back": Rect2(back_x, button_y, TOP_BAR_BACK_WIDTH, TOP_BAR_TIME_HEIGHT),
		"time_forward": Rect2(forward_x, button_y, TOP_BAR_FORWARD_WIDTH, TOP_BAR_TIME_HEIGHT),
	}


func _hud_time_track_rect() -> Rect2:
	var bar := _hud_rect()
	var controls := _hud_time_button_rects()
	var pause_rect: Rect2 = controls["time_pause"]
	var track_x := bar.position.x + 300.0
	var track_end := pause_rect.position.x - 24.0
	return Rect2(track_x, bar.position.y + 31.0, maxf(100.0, track_end - track_x), 7.0)


func _modal_rect() -> Rect2:
	var rows := maxi(_friendly_units().size(), 1)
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


func _stance_panel_height() -> float:
	if _edit_mode != "stance":
		return SIDEBAR_CONTENT_TOP + 80.0 + 12.0
	var count := UnitRegistry.stance_actions().size()
	var rows := maxi(int(ceil(float(maxi(count, 1)) / float(STANCE_COLUMNS))), 1)
	var palette_height := float(rows) * STANCE_ROW_HEIGHT + float(rows - 1) * STANCE_ROW_GAP
	return SIDEBAR_CONTENT_TOP + SIDEBAR_STANCE_PALETTE_OFFSET + palette_height + 18.0 + 14.0 + 12.0


func _stance_panel_rect() -> Rect2:
	var unit := _selected_unit()
	if unit == null:
		return Rect2()
	var layout := _panel_layout(unit)
	var content: Rect2 = layout["content"]
	var planning_y := float(layout["planning_top"])
	return Rect2(content.position.x, planning_y, content.size.x, _stance_panel_height())


func _stance_panel_button_rects() -> Dictionary:
	var rects: Dictionary = {}
	var panel := _stance_panel_rect()
	var tabs_y := panel.position.y + SIDEBAR_TABS_TOP
	var tab_width := (panel.size.x - 24.0 - 6.0) * 0.5
	rects["mode:route"] = Rect2(panel.position.x + 12.0, tabs_y, tab_width, SIDEBAR_TABS_HEIGHT)
	rects["mode:stance"] = Rect2(panel.position.x + 12.0 + tab_width + 6.0, tabs_y, tab_width, SIDEBAR_TABS_HEIGHT)
	if _edit_mode != "stance":
		return rects

	var actions := UnitRegistry.stance_actions()
	var column_gap := 8.0
	var grid_width := panel.size.x - 24.0
	var button_width := (grid_width - column_gap * float(STANCE_COLUMNS - 1)) / float(STANCE_COLUMNS)
	for i in range(actions.size()):
		var row := int(floor(float(i) / float(STANCE_COLUMNS)))
		var column := i % STANCE_COLUMNS
		var button_x := panel.position.x + 12.0 + float(column) * (button_width + column_gap)
		var button_y := panel.position.y + SIDEBAR_CONTENT_TOP + SIDEBAR_STANCE_PALETTE_OFFSET + float(row) * (STANCE_ROW_HEIGHT + STANCE_ROW_GAP)
		rects["stance:" + str(actions[i]["id"])] = Rect2(button_x, button_y, button_width, STANCE_ROW_HEIGHT)
	return rects


func _top_right_panel_rect() -> Rect2:
	if _turn == null or not _turn.is_plan_phase():
		return Rect2()
	var unit := _selected_unit()
	if unit != null and _turn.supports_stances(unit.id):
		return _stance_panel_rect()
	return Rect2()


func _top_right_button_rects() -> Dictionary:
	if _turn == null or not _turn.is_plan_phase():
		return {}
	var unit := _selected_unit()
	if unit != null and _turn.supports_stances(unit.id):
		return _stance_panel_button_rects()
	return {}


func _selected_timeline() -> Dictionary:
	if _turn == null or not _turn.is_plan_phase():
		return {}
	var unit := _selected_unit()
	if unit == null or not _turn.supports_stances(unit.id):
		return {}
	return _preview_timelines.get(unit.id, {})


func _timeline_entry_for_cell(timeline: Dictionary, cell: Vector2i) -> Dictionary:
	if timeline.is_empty():
		return {}
	var entries: Array = timeline.get("entries", [])
	for entry in entries:
		var entry_cell: Vector2i = entry["cell"]
		if entry_cell == cell:
			return entry
	return {}


# ---------------------------------------------------------------------------
# 绘制
# ---------------------------------------------------------------------------

func _unit_is_vehicle(unit: UnitState) -> bool:
	return unit != null and unit.category == "armor"


func _selected_los_info() -> Dictionary:
	if _grid == null or _terrain_map == null or _selected_cell == HexGrid.INVALID_CELL:
		return {"available": false}
	var unit := _selected_unit()
	if unit == null:
		return {"available": false}
	var observer_cell: Vector2i = _placements.get(unit.id, HexGrid.INVALID_CELL)
	if not _grid.in_bounds(observer_cell):
		return {"available": false}
	var info := _grid.line_of_sight(observer_cell, _selected_cell, _terrain_map)
	info["available"] = true
	info["observer_unit"] = unit
	info["observer_cell"] = observer_cell
	return info


func _terrain_display_name(cell: Vector2i) -> String:
	if _terrain_map == null:
		return "未知"
	var terrain := _terrain_map.terrain_for(cell)
	var result := str(terrain.get("name", "开阔地面"))
	var feature := _terrain_map.feature_for(cell)
	if not feature.is_empty():
		result += " · " + feature
	return result


func _terrain_card_rect() -> Rect2:
	if _terrain_map == null or _grid == null or _selected_cell == HexGrid.INVALID_CELL or not _grid.in_bounds(_selected_cell):
		return Rect2()
	var height := TERRAIN_CARD_HEIGHT_NO_OBSERVER
	var los := _selected_los_info()
	if bool(los.get("available", false)):
		height = TERRAIN_CARD_HEIGHT_VISIBLE if bool(los.get("visible", false)) else TERRAIN_CARD_HEIGHT_BLOCKED
	return Rect2(TERRAIN_CARD_MARGIN, size.y - height - TERRAIN_CARD_MARGIN, TERRAIN_CARD_WIDTH, height)


func _terrain_card_close_rect() -> Rect2:
	var card := _terrain_card_rect()
	if card.size.x <= 0.0:
		return Rect2()
	return Rect2(card.end.x - 26.0, card.position.y + 10.0, 16.0, 16.0)


func _draw_selected_hex_highlight() -> void:
	if _grid == null or _terrain_map == null or _selected_cell == HexGrid.INVALID_CELL or not _grid.in_bounds(_selected_cell):
		return
	var center := _cell_screen(_selected_cell)
	var radius := _grid.circumradius_m * _pixels_per_meter
	var corners := _grid.cell_corners(center, radius)
	var outline := PackedVector2Array(corners)
	outline.append(corners[0])
	draw_polyline(outline, Color(0.08, 0.10, 0.07, 0.55), 5.0, true)
	draw_polyline(outline, HOVER_HALO, 2.2, true)


func _detection_card_entries() -> Array:
	if _turn == null or _turn.detection == null or _turn.is_plan_phase():
		return []
	var selected := _selected_unit()
	if selected == null or selected.side != "friendly":
		return []
	var entries: Array = []
	var remaining := _turn.detection_remaining_steps()
	for contact in _turn.detection.player_contacts.values():
		if int(contact.get("state_index", 0)) <= 0:
			continue
		var target := _units_by_id.get(str(contact.get("target_id", "")), null) as UnitState
		if target == null:
			continue
		# 标定明细必须来自当前选中的观察者，而不是“最佳观察者”。
		var checks: Dictionary = contact.get("observer_checks", {})
		var check: Dictionary = checks.get(selected.id, {})
		var preview: Dictionary = {}
		if _turn.is_executing() and remaining > 0:
			preview = _turn.detection_preview_for(
				selected.id, target.id,
				float(_turn.detection_steps_processed() + 1) * DetectionSystem.TIME_STEP_SECONDS
			)
		var p_single := float(check.get("p_single", 0.0))
		if not preview.is_empty():
			p_single = float(preview.get("p_single", 0.0))
		var cumulative := 0.0
		if _turn.is_executing() and remaining > 0 and not preview.is_empty():
			cumulative = _turn.detection.cumulative_probability(p_single, remaining)
		entries.append({
			"target": target,
			"contact": contact,
			"observer": selected,
			"check": check,
			"remaining": remaining,
			"p_single": p_single,
			"p_cumulative": cumulative,
			"has_preview": not preview.is_empty(),
		})
	entries.sort_custom(_sort_detection_entries)
	if entries.size() > 2:
		entries.resize(2)
	return entries


func _sort_detection_entries(a: Dictionary, b: Dictionary) -> bool:
	var a_contact: Dictionary = a.get("contact", {})
	var b_contact: Dictionary = b.get("contact", {})
	var a_state := int(a_contact.get("state_index", 0))
	var b_state := int(b_contact.get("state_index", 0))
	if a_state != b_state:
		return a_state > b_state
	return float(a.get("p_single", 0.0)) > float(b.get("p_single", 0.0))


func _detection_card_rect() -> Rect2:
	var entries := _detection_card_entries()
	if entries.is_empty():
		return Rect2()
	var height := 74.0 + 124.0 * float(entries.size())
	return Rect2(14.0, _hud_rect().end.y + 10.0, 460.0, height)


func _draw_detection_card() -> void:
	var rect := _detection_card_rect()
	if rect.size.x <= 0.0:
		return
	var entries := _detection_card_entries()
	if entries.is_empty():
		return
	draw_style_box(_panel_style, rect)
	var left := rect.position.x + 12.0
	var top := rect.position.y
	_draw_text(_font_bold, Vector2(left, top + 22.0), "接触 / 发现标定", 11, PANEL_TEXT)
	var selected_observer := _selected_unit()
	var observer_label := selected_observer.name if selected_observer != null else "未选择"
	var status_text := "观察 %s · 剩余 %d 步" % [observer_label, _turn.detection_remaining_steps()]
	if _turn.is_after_action():
		status_text = "观察 %s · 执行结束" % observer_label
	_draw_text_right(_font_ui, rect.end.x - 12.0, top + 21.0, status_text, 9, PANEL_DIM)
	draw_line(Vector2(left, top + 30.0), Vector2(rect.end.x - 12.0, top + 30.0), PANEL_DIVIDER, 1.0)
	var content_top := top + 44.0
	for index in range(entries.size()):
		var entry: Dictionary = entries[index]
		var target := entry.get("target", null) as UnitState
		var contact: Dictionary = entry.get("contact", {})
		var observer := entry.get("observer", null) as UnitState
		var check: Dictionary = entry.get("check", {})
		if target == null:
			continue
		var entry_top := content_top + float(index) * 124.0
		var state := str(contact.get("state", "unknown"))
		var state_color := _contact_state_color(state).darkened(0.35)
		_draw_text(_font_bold, Vector2(left, entry_top + 13.0), target.name, 10, PANEL_TEXT)
		_draw_text_right(
			_font_bold, rect.end.x - 12.0, entry_top + 13.0,
			DetectionSystem.state_label(state), 9, state_color
		)

		var observer_name := observer.name if observer != null else "未知观察者"
		var estimated_cell: Vector2i = contact.get("estimated_hex", HexGrid.INVALID_CELL)
		var position_text := "疑似区域"
		if state != "suspected" and _grid != null and _grid.in_bounds(estimated_cell):
			position_text = ("标定格 %s" if state == "located" else "估计格 %s") % HexGrid.format_key(estimated_cell)
		var failure_text := ""
		if int(contact.get("consecutive_failures", 0)) > 0:
			failure_text = " · 连败 %d 步" % int(contact.get("consecutive_failures", 0))
		_draw_text(
			_font_ui, Vector2(left, entry_top + 29.0),
			"观察 %s · %s · 置信 %.2f · %s%s" % [
				observer_name, position_text,
				float(contact.get("position_confidence", 0.0)),
				str(contact.get("uncertainty_label", "—")), failure_text,
			], 9, PANEL_MUTED
		)

		if check.is_empty():
			_draw_text(_font_ui, Vector2(left, entry_top + 45.0), "该观察者尚无比对记录", 9, PANEL_DIM)
			continue
		_draw_text(
			_font_ui, Vector2(left, entry_top + 45.0),
			"C_raw %.2f = 目标基础隐蔽 %.2f + 地形 %.2f + 姿态 %.2f + 状态隐蔽 %.2f → C_clamped %.2f" % [
				float(check.get("c_raw", 0.0)),
				float(check.get("base_concealment", 0.0)),
				float(check.get("terrain_mod", 0.0)),
				float(check.get("posture_mod", 0.0)),
				float(check.get("state_concealment_mod", 0.0)),
				float(check.get("c_clamped", 0.0)),
			], 8, PANEL_MUTED
		)
		var checked := bool(check.get("checked", false))
		if checked:
			_draw_text(
				_font_ui, Vector2(left, entry_top + 61.0),
				"p = 观察基础 %.2f × 距离 %.2f × 视线 %.2f × (1−C %.2f) × 传感 %.2f" % [
					float(check.get("base_detect", 0.0)), float(check.get("distance_mod", 0.0)),
					float(check.get("los_mod", 0.0)), float(check.get("c_clamped", 0.0)),
					float(check.get("sensor_mod", 1.0)),
				], 8, PANEL_MUTED
			)
			_draw_text(
				_font_ui, Vector2(left, entry_top + 77.0),
				"    × 观察者 %.2f × 目标 %.2f = p_raw %.4f → p_single %.4f" % [
					float(check.get("observer_state_mod", 1.0)), float(check.get("target_state_mod", 1.0)),
					float(check.get("p_single_raw", 0.0)), float(check.get("p_single", 0.0)),
				], 8, PANEL_MUTED
			)
			var reachable := str(check.get("reachable_state", ""))
			var result_word := "成功" if bool(check.get("success", false)) else "失败"
			var comparator := "≤" if bool(check.get("success", false)) else ">"
			_draw_text(
				_font_ui, Vector2(left, entry_top + 93.0),
				"检定 roll %.4f %s %.4f → %s · 本次可达 %s" % [
					float(check.get("roll", -1.0)), comparator, float(check.get("p_single", 0.0)),
					result_word, DetectionSystem.state_label(reachable),
				], 8, PANEL_TEXT
			)
		else:
			_draw_text(
				_font_ui, Vector2(left, entry_top + 61.0),
				"未检定：%s" % _detection_skip_label(str(check.get("skip_reason", ""))),
				8, PANEL_RED
			)
			_draw_text(
				_font_ui, Vector2(left, entry_top + 77.0),
				"p = 0（超距或视线被阻挡不掷骰）", 8, PANEL_DIM
			)
			_draw_text_right(
				_font_ui, rect.end.x - 12.0, entry_top + 93.0,
				"当前接触 %s" % DetectionSystem.state_label(state), 8, PANEL_MUTED
			)
		if _turn.is_executing():
			if bool(entry.get("has_preview", false)) and int(entry.get("remaining", 0)) > 0:
				_draw_text(
					_font_ui, Vector2(left, entry_top + 109.0),
					"本回合累计发现概率约 %.0f%%（单次 %.0f%% · 剩余 %d 步）" % [
						float(entry.get("p_cumulative", 0.0)) * 100.0,
						float(entry.get("p_single", 0.0)) * 100.0,
						int(entry.get("remaining", 0)),
					], 8, PANEL_ACCENT_BRIGHT
				)
			else:
				_draw_text(_font_ui, Vector2(left, entry_top + 109.0), "本回合累计：暂不可预览", 8, PANEL_DIM)
		else:
			_draw_text(_font_ui, Vector2(left, entry_top + 109.0), "上一回合检定明细（执行结束）", 8, PANEL_DIM)
	_draw_text(
		_font_ui, Vector2(left, top + 46.0 + 124.0 * float(entries.size())),
		"置信度按接触档位固定；邻近只改善距离修正，升档需 p_single 达到下一档。", 8, PANEL_DIM
	)


func _detection_skip_label(reason: String) -> String:
	match reason:
		"distance":
			return "超出观察距离"
		"los_dense_forest":
			return "密林遮挡"
		"los_elevation":
			return "高地/山脊遮挡"
		"los_building":
			return "建筑遮挡"
		"invalid_cell", "invalid_map", "invalid_unit":
			return "坐标/地图无效"
		_:
			return reason if not reason.is_empty() else "未检定"


func _cells_within_radius(center: Vector2i, radius: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = [center]
	var seen: Dictionary = {center: true}
	var frontier: Array[Vector2i] = [center]
	for _depth in range(radius):
		var next_frontier: Array[Vector2i] = []
		for cell in frontier:
			for neighbor in _grid.neighbors(cell):
				if seen.has(neighbor):
					continue
				seen[neighbor] = true
				result.append(neighbor)
				next_frontier.append(neighbor)
		frontier = next_frontier
	return result


func _contact_area_rect(center: Vector2i, radius: int) -> Rect2:
	var min_x := INF
	var min_y := INF
	var max_x := -INF
	var max_y := -INF
	for cell in _cells_within_radius(center, radius):
		var center_m := _grid.cell_center_m(cell.x, cell.y)
		for corner in _grid.cell_corners(center_m, _grid.circumradius_m):
			var point := _origin + corner * _pixels_per_meter
			min_x = minf(min_x, point.x)
			min_y = minf(min_y, point.y)
			max_x = maxf(max_x, point.x)
			max_y = maxf(max_y, point.y)
	return Rect2(Vector2(min_x, min_y), Vector2(max_x - min_x, max_y - min_y))


func _draw_dashed_rect(rect: Rect2, color: Color, width: float = 1.6) -> void:
	var a := rect.position
	var b := Vector2(rect.end.x, rect.position.y)
	var c := rect.end
	var d := Vector2(rect.position.x, rect.end.y)
	draw_dashed_line(a, b, color, width, 6.0, true, true)
	draw_dashed_line(b, c, color, width, 6.0, true, true)
	draw_dashed_line(c, d, color, width, 6.0, true, true)
	draw_dashed_line(d, a, color, width, 6.0, true, true)


## 玩家侧敌方 contact 的估计区域：suspected 只画“?”，detected/identified 画虚线框。
func _draw_contact_overlays() -> void:
	if _turn == null or _turn.detection == null:
		return
	for contact in _turn.detection.player_contacts.values():
		var state := str(contact.get("state", "unknown"))
		if state not in ["suspected", "detected", "identified"]:
			continue
		var cell: Vector2i = contact.get("estimated_hex", HexGrid.INVALID_CELL)
		if not _grid.in_bounds(cell):
			continue
		var state_color := _contact_state_color(state)
		if state == "suspected":
			var area := _contact_area_rect(cell, 2)
			draw_rect(area, Color(state_color, 0.07), true)
			_draw_dashed_rect(area, Color(state_color, 0.86), 1.7)
			var center := _cell_screen(cell)
			_draw_text_centered(
				_font_bold, Rect2(center - Vector2(34.0, 34.0), Vector2(68.0, 68.0)),
				"?", 30, Color(state_color, 0.95)
			)
		elif state == "detected":
			var area := _contact_area_rect(cell, 1)
			draw_rect(area, Color(state_color, 0.06), true)
			_draw_dashed_rect(area, Color(state_color, 0.90), 1.7)
		else:
			# identified 的 ±0–1 用估计格本身的虚线框表示，比 detected 更收紧。
			var area := _contact_area_rect(cell, 0)
			_draw_dashed_rect(area.grow(2.0), Color(state_color, 0.95), 1.5)


func _draw_terrain_info_card() -> void:
	var rect := _terrain_card_rect()
	if rect.size.x <= 0.0:
		return
	draw_style_box(_panel_style, rect)
	var terrain := _terrain_map.terrain_for(_selected_cell)
	var left := rect.position.x + 14.0
	var top := rect.position.y
	var value_x := left + 72.0

	_draw_text(_font_bold, Vector2(left, top + 24.0), HexGrid.format_key(_selected_cell), 14, PANEL_TEXT)
	var close_rect := _terrain_card_close_rect()
	_draw_text_right(_font_ui, close_rect.position.x - 6.0, top + 23.0, "地形 / 视线", 8, PANEL_DIM)
	_draw_text_centered(_font_ui, close_rect, "×", 13, PANEL_DIM)
	draw_line(Vector2(left, top + 33.0), Vector2(rect.end.x - 14.0, top + 33.0), PANEL_DIVIDER, 1.0)

	_draw_text(_font_ui, Vector2(left, top + 50.0), "地形", 9, PANEL_MUTED)
	_draw_text(_font_bold, Vector2(value_x, top + 50.0), _terrain_display_name(_selected_cell), 11, PANEL_TEXT)

	var physical := _terrain_map.physical_elevation(_selected_cell)
	var los_elevation := _terrain_map.los_elevation(_selected_cell)
	var elevation_text := "%d 级" % physical
	if los_elevation != physical:
		elevation_text += "（视线等效 %d 级）" % los_elevation
	_draw_text(_font_ui, Vector2(left, top + 68.0), "高程", 9, PANEL_MUTED)
	_draw_text(_font_bold, Vector2(value_x, top + 68.0), elevation_text, 10, PANEL_TEXT)

	var vehicle_allowed := bool(terrain.get("vehicle_allowed", true))
	_draw_text(_font_ui, Vector2(left, top + 86.0), "通过代价", 9, PANEL_MUTED)
	_draw_text(_font_bold, Vector2(value_x, top + 86.0), "基础 ×%.1f（高差另计）" % float(terrain.get("move_multiplier", 1.0)), 10, PANEL_ACCENT_BRIGHT)
	_draw_text(_font_ui, Vector2(left, top + 104.0), "载具", 9, PANEL_MUTED)
	_draw_text(_font_bold, Vector2(value_x, top + 104.0), "可进入" if vehicle_allowed else "禁止进入", 11, PANEL_GREEN if vehicle_allowed else PANEL_RED)
	draw_line(Vector2(left, top + 112.0), Vector2(rect.end.x - 14.0, top + 112.0), PANEL_DIVIDER, 1.0)

	var los := _selected_los_info()
	if bool(los.get("available", false)):
		var visible := bool(los.get("visible", false))
		_draw_text(_font_ui, Vector2(left, top + 128.0), "视线", 9, PANEL_MUTED)
		_draw_text(_font_bold, Vector2(value_x, top + 128.0), "可见" if visible else "不可见", 12, PANEL_GREEN if visible else PANEL_RED)
		var observer: UnitState = los.get("observer_unit", null)
		var observer_cell: Vector2i = los.get("observer_cell", HexGrid.INVALID_CELL)
		var observer_name := ""
		if observer != null:
			observer_name = observer.name if not observer.name.is_empty() else observer.id
		var observer_text := "%s（%s）· 视线能力 %d · 距离 %d/%d" % [
			observer_name, HexGrid.format_key(observer_cell), int(los.get("observer_sight", 0)),
			int(los.get("distance", 0)), int(los.get("sight_range", 0)),
		]
		_draw_text(_font_ui, Vector2(left, top + 144.0), "观察者", 9, PANEL_MUTED)
		_draw_text(_font_ui, Vector2(value_x, top + 144.0), observer_text, 9, PANEL_TEXT)
		if not visible:
			if str(los.get("reason", "")) == "range":
				_draw_text(_font_ui, Vector2(left, top + 160.0), "超距", 9, PANEL_MUTED)
				_draw_text(_font_ui, Vector2(value_x, top + 160.0), "距离 %d 格 · 视野 %d 格" % [
					int(los.get("distance", 0)), int(los.get("sight_range", 0)),
				], 9, PANEL_RED)
			else:
				var blocker: Vector2i = los.get("blocker", HexGrid.INVALID_CELL)
				var blocker_text := "%s %s（视线高程 %d）" % [
					HexGrid.format_key(blocker), _terrain_display_name(blocker), int(los.get("blocker_elevation", 0)),
				]
				_draw_text(_font_ui, Vector2(left, top + 160.0), "遮挡", 9, PANEL_MUTED)
				_draw_text(_font_ui, Vector2(value_x, top + 160.0), blocker_text, 9, PANEL_RED)
	else:
		_draw_text(_font_ui, Vector2(left, top + 128.0), "视线", 9, PANEL_MUTED)
		_draw_text(_font_ui, Vector2(value_x, top + 128.0), "选中单位后点击目标格查看", 9, PANEL_DIM)


func _draw() -> void:
	if _grid == null or _pixels_per_meter <= 0.0:
		return
	_draw_waypoint_layer()
	_draw_path_time_labels()
	_draw_selected_hex_highlight()
	_draw_contact_overlays()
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
	_draw_top_right_panel()
	_draw_terrain_info_card()
	_draw_detection_card()
	if _hovered_path_cell != HexGrid.INVALID_CELL and not _lock_dialog_open:
		_draw_path_cell_tooltip()
	if _lock_dialog_open:
		_draw_lock_modal()


func _cell_screen(cell: Vector2i) -> Vector2:
	return _origin + _grid.cell_center_m(cell.x, cell.y) * _pixels_per_meter


func _unit_route_color(unit: UnitState) -> Color:
	match unit.category:
		"armor":
			return ROUTE_ARMOR
		"infantry":
			return ROUTE_INFANTRY
		_:
			return HOVER_HALO


func _draw_waypoint_layer() -> void:
	if _turn == null:
		return
	var locked_view := _turn.is_executing() or _turn.is_after_action()
	var route_map: Dictionary = _turn.routes if locked_view else _preview_routes
	var timeline_map: Dictionary = _turn.timelines if locked_view else _preview_timelines
	var ordered_units: Array[UnitState] = []
	var selected := _selected_unit()
	for unit in _units:
		if unit.side != "friendly":
			continue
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
		var cutoff := route.size() - 1
		if _turn.supports_stances(unit.id) and timeline_map.has(unit.id):
			var timeline: Dictionary = timeline_map[unit.id]
			cutoff = clampi(int(timeline.get("reachable_index", 0)), 0, route.size() - 1)
		_draw_route_lines(route, cutoff, _unit_route_color(unit), unit.id == _selected_unit_id)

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
			draw_circle(center, radius + 2.5, Color(0.0, 0.0, 0.0, 0.36))
			draw_circle(center, radius, Color(0.77, 0.74, 0.62, 0.98))
			if is_selected_waypoint:
				draw_arc(center, radius + 4.0, 0.0, TAU, 28, HOVER_HALO, 2.4, true)
			var border_color := Color(color.r, color.g, color.b, 1.0 if highlighted else 0.75)
			draw_arc(center, radius, 0.0, TAU, 28, border_color, 2.0 if highlighted else 1.6, true)
			_draw_text_centered(
				_font_ui,
				Rect2(center - Vector2(radius, radius), Vector2(radius * 2.0, radius * 2.0)),
				str(index + 1), 9 if highlighted else 8,
				Color("#1B1F19")
			)


## 当前回合可达部分用实线，超出本回合的后续路径用虚线。
func _draw_route_lines(route: Array, cutoff: int, color: Color, highlighted: bool) -> void:
	if route.size() < 2:
		return
	var solid_end := clampi(cutoff, 0, route.size() - 1)
	if solid_end >= 1:
		var points := PackedVector2Array()
		for i in range(0, solid_end + 1):
			var cell: Vector2i = route[i]
			points.append(_cell_screen(cell))
		if points.size() >= 2:
			draw_polyline(points, Color(0.01, 0.02, 0.03, 0.55), 4.2 if highlighted else 3.0, true)
			draw_polyline(points, Color(color.r, color.g, color.b, 0.96 if highlighted else 0.55), 2.2 if highlighted else 1.6, true)
	for i in range(solid_end, route.size() - 1):
		var from_cell: Vector2i = route[i]
		var to_cell: Vector2i = route[i + 1]
		var from_point := _cell_screen(from_cell)
		var to_point := _cell_screen(to_cell)
		var alpha := 0.62 if highlighted else 0.34
		draw_dashed_line(from_point, to_point, Color(0.01, 0.02, 0.03, 0.45), 3.6 if highlighted else 2.6, 7.0, true, true)
		draw_dashed_line(from_point, to_point, Color(color.r, color.g, color.b, alpha), 2.0 if highlighted else 1.4, 7.0, true, true)


func _format_minutes(minutes: float) -> String:
	var text := "%.2f" % minutes
	if text.ends_with("0"):
		text = text.left(text.length() - 1)
		if text.ends_with("0"):
			text = text.left(text.length() - 1)
	if text.ends_with("."):
		text = text.left(text.length() - 1)
	return text


func _time_label_text(entry: Dictionary) -> String:
	return "%sm" % _format_minutes(float(entry.get("cell_seconds", 0.0)) / 60.0)


func _draw_path_time_labels() -> void:
	if _turn == null or not _turn.is_plan_phase():
		return
	var timeline := _selected_timeline()
	if timeline.is_empty():
		return
	var selected := _selected_unit()
	if selected == null:
		return
	var reachable_index := int(timeline.get("reachable_index", 0))
	var entries: Array = timeline.get("entries", [])
	for entry in entries:
		var cell: Vector2i = entry["cell"]
		var center := _cell_screen(cell) + PATH_LABEL_OFFSET
		var text := _time_label_text(entry)
		var text_width := _text_width(text, _font_ui, 8)
		var label_rect := Rect2(
			center - Vector2(text_width * 0.5 + 5.0, PATH_LABEL_HEIGHT * 0.5),
			Vector2(text_width + 10.0, PATH_LABEL_HEIGHT)
		)
		var reachable := int(entry.get("index", 0)) <= reachable_index
		draw_style_box(_path_label_style if reachable else _path_label_over_style, label_rect)
		_draw_text_centered(_font_ui, label_rect, text, 8, PANEL_TEXT if reachable else PANEL_DIM)
		if cell == _hovered_path_cell:
			draw_rect(label_rect.grow(1.5), Color(MARKER_BORDER, 0.65), false, 1.0)


func _stance_entry_rate_text(entry: Dictionary) -> String:
	if not bool(entry.get("allows_movement", true)):
		return "不移动"
	return "%s min/格" % _format_minutes(float(entry.get("minutes_per_cell", 0.0)))


func _draw_path_cell_tooltip() -> void:
	if _hovered_path_cell == HexGrid.INVALID_CELL or _lock_dialog_open:
		return
	var timeline := _selected_timeline()
	if timeline.is_empty():
		return
	var entry := _timeline_entry_for_cell(timeline, _hovered_path_cell)
	if entry.is_empty():
		return
	if _selected_unit() == null:
		return

	var width := 306.0
	var arrival_min := float(entry.get("arrival_seconds", 0.0)) / 60.0
	var switch_min := float(entry.get("switch_seconds", 0.0)) / 60.0
	var move_min := float(entry.get("move_seconds", 0.0)) / 60.0
	var departure_min := float(entry.get("departure_seconds", 0.0)) / 60.0
	var header := "第 %d 格 · %s（%s）" % [
		int(entry.get("index", 0)),
		str(entry.get("stance_name", "")),
		_stance_entry_rate_text(entry),
	]
	var delta_elevation := int(entry.get("elevation_delta", 0))
	var slope_name := "上坡" if delta_elevation > 0 else ("下坡" if delta_elevation < 0 else "平地")
	var rows: Array = [
		["地形", "%s · 基础×%.1f" % [str(entry.get("terrain_name", "开阔地面")), float(entry.get("terrain_multiplier", 1.0))]],
		["高差", "%s %+d 级 · ×%.2f" % [slope_name, delta_elevation, float(entry.get("elevation_factor", 1.0))]],
		["进入移动", "%s min · %s" % [_format_minutes(move_min), str(entry.get("incoming_stance_name", ""))]],
		["到达累计", "%.2f min" % arrival_min],
		["本格姿态切换", "+%.2f min" % switch_min],
		["离开累计", "%.2f min" % departure_min],
	]

	var reachable_index := int(timeline.get("reachable_index", 0))
	var entry_index := int(entry.get("index", 0))
	var extra := ""
	if entry_index > reachable_index:
		extra = "本回合虚线之后，不执行"
	elif not bool(entry.get("switch_executable", true)):
		extra = "本回合可到达，姿态切换留待后续"
	elif not bool(entry.get("allows_movement", true)):
		extra = "固守/警戒：在此停止"
	elif bool(entry.get("is_final", false)):
		extra = "路径末端：到达后默认停止"

	var height := 36.0 + 15.0 * float(rows.size()) + (15.0 if not extra.is_empty() else 0.0)
	var anchor := _cell_screen(_hovered_path_cell)
	var position := Vector2(anchor.x + 26.0, anchor.y - height - 12.0)
	var right_limit := size.x - 12.0
	var selected_unit := _selected_unit()
	if selected_unit != null:
		right_limit = minf(right_limit, _panel_rect(selected_unit).position.x - 10.0)
	if position.x + width > right_limit:
		position.x = anchor.x - width - 26.0
	var tooltip_rect := Rect2(position, Vector2(width, height))
	if tooltip_rect.intersects(_hud_rect().grow(4.0)):
		position.y = _hud_rect().end.y + 8.0
	position.x = clampf(position.x, 12.0, maxf(12.0, right_limit - width))
	position.y = clampf(position.y, 12.0, maxf(12.0, size.y - height - 12.0))
	tooltip_rect = Rect2(position, Vector2(width, height))

	draw_style_box(_tooltip_style, tooltip_rect)
	var left := tooltip_rect.position.x + 12.0
	_draw_text(_font_bold, Vector2(left, tooltip_rect.position.y + 21.0), header, 11, PANEL_TEXT)
	draw_line(Vector2(left, tooltip_rect.position.y + 28.0), Vector2(tooltip_rect.end.x - 12.0, tooltip_rect.position.y + 28.0), PANEL_BORDER, 1.0)
	var row_y := tooltip_rect.position.y + 43.0
	for row in rows:
		_draw_text(_font_ui, Vector2(left, row_y), str(row[0]), 10, PANEL_MUTED)
		_draw_text_right(_font_ui, tooltip_rect.end.x - 12.0, row_y, str(row[1]), 10, PANEL_TEXT)
		row_y += 15.0
	if not extra.is_empty():
		_draw_text(_font_ui, Vector2(left, row_y), extra, 9, PANEL_MUTED)


func _stance_describe(definition: Dictionary) -> String:
	if definition.is_empty():
		return "未设置"
	var stance_name := str(definition.get("name", definition.get("id", "")))
	var minutes_per_cell := float(definition.get("minutes_per_cell", 0.0))
	var switch_minutes := float(definition.get("switch_minutes", 0.0))
	if not bool(definition.get("allows_movement", true)):
		return "%s · 变换姿态 %s min" % [stance_name, _format_minutes(switch_minutes)]
	if switch_minutes > 0.0:
		return "%s · %s min 整备 + %s min/格" % [
			stance_name, _format_minutes(switch_minutes), _format_minutes(minutes_per_cell)
		]
	return "%s · %s min/格" % [stance_name, _format_minutes(minutes_per_cell)]


func _stance_plan_time_text(unit: UnitState) -> String:
	var timeline: Dictionary = _preview_timelines.get(unit.id, {})
	if timeline.is_empty():
		return "尚无路径"
	return "计划 %s min / 本回合 %s min" % [
		_format_minutes(float(timeline.get("planned_seconds", 0.0)) / 60.0),
		_format_minutes(float(timeline.get("limit_seconds", WegoTurn.TURN_SECONDS)) / 60.0),
	]


func _stance_reach_text(unit: UnitState) -> String:
	var timeline: Dictionary = _preview_timelines.get(unit.id, {})
	if timeline.is_empty():
		return "切到「路线」右键添加导航点"
	var reachable_cell: Vector2i = timeline.get("reachable_cell", Vector2i.ZERO)
	var text := "本回合可达至 %s" % HexGrid.format_key(reachable_cell)
	if bool(timeline.get("exceeds_turn", false)):
		text += "，后续以虚线显示"
	elif str(timeline.get("stop_reason", "path_end")) == "hold":
		text += "，固守停止"
	else:
		text += "，路径末端停止"
	return text


func _draw_stance_panel() -> void:
	if _turn == null or not _turn.is_plan_phase():
		return
	var unit := _selected_unit()
	if unit == null or not _turn.supports_stances(unit.id):
		return
	var panel := _stance_panel_rect()
	draw_style_box(_subpanel_style, panel)
	var x := panel.position.x
	var y := panel.position.y

	_draw_text(_font_bold, Vector2(x + 14.0, y + SIDEBAR_TITLE_BASELINE), "行动规划", 12, PANEL_TEXT)
	_draw_text_right(_font_ui, panel.end.x - 14.0, y + SIDEBAR_TITLE_BASELINE - 1.0, "INFANTRY", 8, PANEL_DIM)

	var rects := _stance_panel_button_rects()
	var route_tab: Rect2 = rects["mode:route"]
	var stance_tab: Rect2 = rects["mode:stance"]
	_draw_button(route_tab, "路线", _edit_mode == "route", _hovered_button_id == "mode:route", false, 10)
	_draw_button(stance_tab, "姿态", _edit_mode == "stance", _hovered_button_id == "mode:stance", false, 10)

	var content_top := y + SIDEBAR_CONTENT_TOP
	var timeline: Dictionary = _preview_timelines.get(unit.id, {})
	if _edit_mode == "route":
		_draw_text(_font_ui, Vector2(x + 14.0, content_top + 14.0), "右键地格：添加 / 选择路点", 10, PANEL_TEXT)
		_draw_text(_font_ui, Vector2(x + 14.0, content_top + 30.0), "再次右键已选路点：撤销", 9, PANEL_MUTED)
		var waypoint_count := _turn.waypoints_for(unit.id).size()
		var route_steps := maxi(_preview_routes.get(unit.id, []).size() - 1, 0)
		_draw_text(_font_ui, Vector2(x + 14.0, content_top + 52.0), "路点 %d 个 · 路径 %d 格" % [waypoint_count, route_steps], 10, PANEL_MUTED)
		_draw_text(_font_ui, Vector2(x + 14.0, content_top + 68.0), _stance_plan_time_text(unit), 10, PANEL_TEXT if not timeline.is_empty() else PANEL_MUTED)
		if not timeline.is_empty():
			_draw_text(_font_ui, Vector2(x + 14.0, content_top + 84.0), _stance_reach_text(unit), 9, PANEL_MUTED)
		return

	_draw_text(_font_ui, Vector2(x + 14.0, content_top + SIDEBAR_STANCE_CAPTION_OFFSET), "当前姿态", 9, PANEL_MUTED)
	var brush_definition := UnitRegistry.stance_definition(_stance_brush)
	var current_line := _stance_describe(brush_definition)
	_draw_text(_font_bold, Vector2(x + 14.0, content_top + SIDEBAR_STANCE_CURRENT_OFFSET), current_line, 11, PANEL_TEXT)

	var actions := UnitRegistry.stance_actions()
	for action in actions:
		var action_id := str(action["id"])
		var button_id := "stance:" + action_id
		var button_rect: Rect2 = rects[button_id]
		_draw_button(button_rect, str(action["name"]), _stance_brush == action_id, _hovered_button_id == button_id, false, 10)

	var rows := maxi(int(ceil(float(maxi(actions.size(), 1)) / float(STANCE_COLUMNS))), 1)
	var palette_block := float(rows) * STANCE_ROW_HEIGHT + float(rows - 1) * STANCE_ROW_GAP
	var footer_y := content_top + SIDEBAR_STANCE_PALETTE_OFFSET + palette_block + 18.0
	_draw_text(_font_ui, Vector2(x + 14.0, footer_y), _stance_plan_time_text(unit), 10, PANEL_TEXT if not timeline.is_empty() else PANEL_MUTED)
	_draw_text(_font_ui, Vector2(x + 14.0, footer_y + 14.0), _stance_reach_text(unit), 9, PANEL_MUTED)


func _draw_top_right_panel() -> void:
	if _turn == null or not _turn.is_plan_phase():
		return
	var unit := _selected_unit()
	if unit != null and _turn.supports_stances(unit.id):
		_draw_stance_panel()


func _draw_marker(unit: UnitState, rect: Rect2, hovered: bool, selected: bool) -> void:
	var is_enemy := unit.side == "enemy"
	draw_rect(Rect2(rect.position + Vector2(2.5, 3.0), rect.size), Color(0.0, 0.0, 0.0, 0.42))
	draw_rect(rect, ENEMY_MARKER_FILL if is_enemy else MARKER_FILL)
	var band_color := ENEMY_BAND if is_enemy else (
		ROUTE_ARMOR if unit.category == "armor" else (
			ROUTE_INFANTRY if unit.category == "infantry" else HOVER_HALO
		)
	)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x, 5.0)), band_color)
	draw_rect(Rect2(rect.position + Vector2(1.5, 6.5), Vector2(rect.size.x - 3.0, rect.size.y - 8.0)), Color(1.0, 1.0, 1.0, 0.10), false, 1.0)
	draw_rect(rect, ENEMY_BORDER if is_enemy else MARKER_BORDER, false, 2.0)
	if selected:
		draw_rect(rect.grow(3.0), HOVER_HALO, false, 2.6)
	elif hovered:
		draw_rect(rect.grow(2.2), Color(1.0, 0.94, 0.78, 0.90), false, 1.6)
	_draw_app6_symbol(unit.category, rect.get_center() + Vector2(0.0, -3.0), rect.size.x * 0.27, rect.size.y * 0.18, MARKER_SYMBOL, 1.8)
	_draw_text_right(_font_bold, rect.end.x - 6.0, rect.end.y - 5.0, str(unit.personnel), 9, MARKER_SYMBOL)
	if is_enemy:
		_draw_enemy_contact_badge(unit, rect)


func _draw_enemy_contact_badge(unit: UnitState, marker_rect: Rect2) -> void:
	var state := "unknown"
	if _turn != null and _turn.detection != null:
		var contact := _player_contact(unit.id)
		if not contact.is_empty():
			state = str(contact.get("state", "unknown"))
	var state_color := _contact_state_color(state)
	var badge_rect := Rect2(
		marker_rect.position.x - 10.0, marker_rect.end.y + 2.0,
		marker_rect.size.x + 20.0, 15.0
	)
	draw_rect(badge_rect, Color(0.10, 0.10, 0.09, 0.88))
	draw_rect(badge_rect, state_color, false, 1.0)
	_draw_text_centered(
		_font_bold, badge_rect, DetectionSystem.state_label(state),
		8, state_color.lightened(0.20)
	)


func _contact_state_color(state: String) -> Color:
	match state:
		"unknown":
			return Color("#B7B2A4")
		"suspected":
			return Color("#D9A64B")
		"detected":
			return Color("#DE8440")
		"identified":
			return Color("#A7C16F")
		"located":
			return Color("#76BD78")
		_:
			return Color("#B7B2A4")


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

	var rows: Array = [
		["兵种类别", _category_label(unit.category)],
		["阵营", "敌军" if unit.side == "enemy" else "友军"],
		["编制规模（可用兵力）", "%d 人" % unit.personnel],
		["隶属", unit.affiliation if not unit.affiliation.is_empty() else "未指定"],
		["指挥关系", parent_text],
		["压制值", "%.1f" % unit.suppression],
		["位于载具内部", "是" if unit.in_vehicle else "否"],
	]
	if unit.side == "enemy" and _turn != null and _turn.detection != null:
		var contact := _turn.detection.best_contact_for_target(unit.id, "friendly")
		if not contact.is_empty():
			rows.append(["接触状态", DetectionSystem.state_label(str(contact.get("state", "unknown")))])
			rows.append(["位置置信度", "%.2f" % float(contact.get("position_confidence", 0.0))])
			rows.append(["不确定半径", str(contact.get("uncertainty_label", "—"))])
	return rows


func _tooltip_rect(marker: Rect2, row_count: int) -> Rect2:
	var height := TOOLTIP_PADDING * 2.0 + TOOLTIP_TOP_AREA + ROW_HEIGHT * float(row_count)
	var position := Vector2(marker.end.x + 12.0, marker.position.y - 4.0)
	var right_limit := size.x - 12.0
	var selected := _selected_unit()
	if selected != null:
		right_limit = minf(right_limit, _panel_rect(selected).position.x - 10.0)
	if position.x + TOOLTIP_WIDTH > right_limit:
		position.x = marker.position.x - TOOLTIP_WIDTH - 12.0
	if position.y + height > size.y - 12.0:
		position.y = size.y - 12.0 - height
	position.x = clampf(position.x, 12.0, maxf(12.0, right_limit - TOOLTIP_WIDTH))
	position.y = clampf(position.y, 12.0, maxf(12.0, size.y - 12.0 - height))
	return Rect2(position, Vector2(TOOLTIP_WIDTH, height))


func _draw_panel(unit: UnitState) -> void:
	var layout := _panel_layout(unit)
	var panel: Rect2 = layout["panel"]
	draw_style_box(_panel_style, panel)
	var rects := _button_rects(unit)

	var icon_rect := Rect2(panel.position.x + PANEL_PADDING, panel.position.y + 18.0, 48.0, 38.0)
	_draw_mini_app6(icon_rect, unit.category)
	var title := unit.name if not unit.name.is_empty() else "未命名单位"
	var title_x := panel.position.x + PANEL_PADDING + 60.0
	_draw_text(_font_bold, Vector2(title_x, panel.position.y + 32.0), title, 15, PANEL_TEXT)
	var is_enemy := unit.side == "enemy"
	var tag_color := PANEL_RED if is_enemy else (APP6_BLUE if unit.category == "armor" else PANEL_GREEN)
	var tag_text := "ARMOR" if unit.category == "armor" else ("INFANTRY" if unit.category == "infantry" else unit.category.to_upper())
	if is_enemy:
		tag_text = "ENEMY " + tag_text
	_draw_text(_font_bold, Vector2(title_x + _text_width(title, _font_bold, 15) + 10.0, panel.position.y + 31.0), tag_text, 8, tag_color)
	_draw_text(_font_ui, Vector2(title_x, panel.position.y + 47.0), unit.id, 8, PANEL_DIM)
	draw_line(Vector2(panel.position.x + PANEL_PADDING, panel.position.y + 64.0), Vector2(panel.end.x - PANEL_PADDING, panel.position.y + 64.0), PANEL_DIVIDER, 1.0)
	_draw_button(rects["panel_close"], "×", false, _hovered_button_id == "panel_close", false, 15)

	_draw_strength_section(unit, layout["strength"])
	_draw_weapons_section(unit, layout["weapons"])
	_draw_vehicle_section(unit, layout["vehicle"])
	_draw_support_section(unit, layout["support"])

	draw_line(Vector2(panel.position.x + PANEL_PADDING, panel.end.y - 34.0), Vector2(panel.end.x - PANEL_PADDING, panel.end.y - 34.0), PANEL_DIVIDER, 1.0)
	_draw_text_centered(
		_font_ui, Rect2(panel.position.x + PANEL_PADDING, panel.end.y - 34.0, panel.size.x - PANEL_PADDING * 2.0, 26.0),
		"左键选择 / 查看地形·视线 · 右键设置路线 / 姿态", 8, PANEL_DIM
	)


func _draw_strength_section(unit: UnitState, rect: Rect2) -> void:
	var x := rect.position.x
	var top := rect.position.y
	var min_crews := _min_crew_values(unit)
	var critical_crew := 0
	for value in min_crews:
		critical_crew = maxi(critical_crew, int(value))
	_draw_text(_font_ui, Vector2(x, top + 12.0), "可用兵力  %d 人" % unit.personnel, 10, PANEL_MUTED)
	if critical_crew > 0:
		_draw_text_right(_font_ui, rect.end.x, top + 12.0, "最低操作  %d 人" % critical_crew, 10, PANEL_ACCENT)
	else:
		_draw_text_right(_font_ui, rect.end.x, top + 12.0, "未装备武器", 10, PANEL_DIM)

	var bar_rect := Rect2(x, top + 18.0, rect.size.x, 10.0)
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

	var tile_y := top + 36.0
	_draw_state_tile(Rect2(x, tile_y, rect.size.x, 44.0), "压制值", "%.1f" % unit.suppression, PANEL_TEXT)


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


func _draw_weapons_section(unit: UnitState, rect: Rect2) -> void:
	var x := rect.position.x
	var top := rect.position.y
	_draw_text(_font_bold, Vector2(x, top + 13.0), "武器", 11, PANEL_TEXT)
	_draw_text_right(_font_ui, rect.end.x, top + 12.0, "%d 件 · 关键状态" % unit.weapons.size(), 9, PANEL_DIM)
	var y := top + PANEL_WEAPONS_HEADING
	if unit.weapons.is_empty():
		_draw_text(_font_ui, Vector2(x, y + 18.0), "未装备武器", 11, PANEL_DIM)
		return
	for weapon in unit.weapons:
		_draw_weapon_row(weapon, Rect2(x, y, rect.size.x, WEAPON_ROW_HEIGHT))
		y += WEAPON_ROW_HEIGHT + WEAPON_ROW_GAP


func _draw_weapon_row(weapon: Dictionary, row: Rect2) -> void:
	draw_style_box(_weapon_row_style, row)
	var weapon_name := str(weapon.get("name", weapon.get("id", "")))
	_draw_text(_font_bold, Vector2(row.position.x + 10.0, row.position.y + 16.0), weapon_name, 11, PANEL_TEXT)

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

	var cursor_x := row.end.x - 8.0
	for i in range(chips.size() - 1, -1, -1):
		var chip_text := str(chips[i][0])
		var chip_style: StyleBoxFlat = chips[i][1]
		var chip_color: Color = chips[i][2]
		var chip_width := _text_width(chip_text, _font_ui, 8) + 10.0
		var chip_rect := Rect2(cursor_x - chip_width, row.position.y + 21.0, chip_width, 16.0)
		draw_style_box(chip_style, chip_rect)
		_draw_text_centered(_font_ui, chip_rect, chip_text, 8, chip_color)
		cursor_x -= chip_width + 4.0


func _draw_vehicle_section(unit: UnitState, rect: Rect2) -> void:
	var x := rect.position.x
	var top := rect.position.y
	var vehicle := _vehicle_for(unit)
	_draw_text(_font_bold, Vector2(x, top + 12.0), "关联载具", 10, PANEL_TEXT)

	var card_rect := Rect2(x, top + SECTION_BUTTON_TOP, rect.size.x, VEHICLE_CARD_HEIGHT)
	draw_style_box(_tile_style, card_rect)
	if vehicle != null:
		var vehicle_name := vehicle.name if not vehicle.name.is_empty() else vehicle.id
		_draw_text(_font_bold, Vector2(x + 10.0, card_rect.position.y + 19.0), vehicle_name, 11, PANEL_TEXT)
		_draw_text(_font_ui, Vector2(x + 10.0, card_rect.position.y + 35.0), "压制 %.1f · 兵力 %d 人" % [vehicle.suppression, vehicle.personnel], 9, PANEL_MUTED)
		var mount_state := "本单位在车内" if unit.in_vehicle else "本单位在车外"
		_draw_text(_font_ui, Vector2(x + 10.0, card_rect.position.y + 49.0), mount_state, 8, PANEL_MUTED)
	else:
		_draw_text(_font_ui, Vector2(x + 10.0, card_rect.position.y + 24.0), "无关联载具", 11, PANEL_DIM)
		_draw_text(_font_ui, Vector2(x + 10.0, card_rect.position.y + 42.0), "该单位当前未配属载具", 9, PANEL_DIM)

	var rects := _button_rects(unit)
	var mount_rect: Rect2 = rects["mount"]
	var mount_enabled := vehicle != null and _plan_editable()
	var mount_label := "下车" if unit.in_vehicle else "上车"
	if vehicle == null:
		mount_label = "无关联载具"
	_draw_button(mount_rect, mount_label, unit.in_vehicle and vehicle != null, "mount" == _hovered_button_id, not mount_enabled, 10)


func _draw_support_section(unit: UnitState, rect: Rect2) -> void:
	var x := rect.position.x
	var top := rect.position.y
	_draw_text(_font_bold, Vector2(x, top + 12.0), "支援请求", 10, PANEL_TEXT)
	_draw_text_right(_font_ui, rect.end.x, top + 12.0, "计划标记", 9, PANEL_DIM)
	var rects := _button_rects(unit)
	var artillery_rect: Rect2 = rects["artillery"]
	var cas_rect: Rect2 = rects["cas"]
	var support_editable := _plan_editable()
	var artillery_on := _support_requested(unit.id, "artillery")
	var cas_on := _support_requested(unit.id, "cas")
	_draw_button(artillery_rect, "已请求火炮" if artillery_on else "火炮压制请求", artillery_on, "artillery" == _hovered_button_id, not support_editable, 9)
	_draw_button(cas_rect, "已请求 CAS" if cas_on else "CAS 请求", cas_on, "cas" == _hovered_button_id, not support_editable, 9)


# ---------------------------------------------------------------------------
# 回合 HUD 与锁定确认
# ---------------------------------------------------------------------------

func _format_seconds(seconds: float) -> String:
	var total := maxi(int(floor(seconds)), 0)
	return "%02d:%02d" % [total / 60, total % 60]


func _draw_turn_hud() -> void:
	if _turn == null:
		return
	var bar := _hud_rect()
	draw_style_box(_hud_style, bar)
	var x := bar.position.x
	var y := bar.position.y

	var phase_color := PANEL_ACCENT_BRIGHT
	var phase_text := "计划阶段"
	if _turn.is_executing():
		phase_color = PANEL_AMBER
		phase_text = "执行阶段"
	elif _turn.is_after_action():
		phase_color = PANEL_GREEN
		phase_text = "执行结束"

	var badge_center := Vector2(x + 34.0, y + 28.0)
	draw_circle(badge_center, 18.0, Color(1.0, 1.0, 1.0, 0.035))
	draw_arc(badge_center, 18.0, 0.0, TAU, 40, Color(phase_color.r, phase_color.g, phase_color.b, 0.88), 1.6, true)
	_draw_text_centered(_font_bold, Rect2(badge_center - Vector2(18.0, 18.0), Vector2(36.0, 36.0)), str(_turn.turn_number), 14, PANEL_TEXT)
	_draw_text(_font_ui, Vector2(x + 62.0, y + 21.0), "WEGO  ·  %d 分钟 / 回合" % int(round(_turn.turn_seconds / 60.0)), 8, PANEL_DIM)
	_draw_text(_font_bold, Vector2(x + 62.0, y + 40.0), phase_text, 15, phase_color)

	if _turn.is_plan_phase():
		var lock_rect := _hud_lock_rect()
		var hint_x := x + 230.0
		var hint_width := maxf(lock_rect.position.x - 24.0 - hint_x, 10.0)
		_draw_text_centered(
			_font_ui, Rect2(hint_x, y + 12.0, hint_width, 32.0),
			"左键选择单位 / 查看地形与视线  ·  右键规划路线 / 姿态  ·  完成后锁定计划", 10, PANEL_MUTED
		)
		_draw_primary_button(lock_rect, "锁定计划", _hovered_button_id == "lock", _lock_dialog_open, 12)
	elif _turn.is_executing():
		_draw_execute_top_bar(bar)
	else:
		var next_rect := _hud_next_turn_rect()
		var hint_x := x + 230.0
		var hint_width := maxf(next_rect.position.x - 24.0 - hint_x, 10.0)
		_draw_text_centered(
			_font_ui, Rect2(hint_x, y + 12.0, hint_width, 32.0),
			"执行结束  ·  查看单位位置后，确认进入下一回合", 10, PANEL_MUTED
		)
		_draw_primary_button(next_rect, "进入下一回合", _hovered_button_id == "next_turn", false, 11)


func _draw_execute_top_bar(bar: Rect2) -> void:
	var track := _hud_time_track_rect()
	var time_text := "%s / %s" % [_format_seconds(_execution_elapsed), _format_seconds(_turn.turn_seconds)]
	_draw_text(_font_bold, Vector2(track.position.x, bar.position.y + 23.0), time_text, 11, PANEL_AMBER)
	if _execution_paused:
		var time_width := _text_width(time_text, _font_bold, 11)
		_draw_text(_font_ui, Vector2(track.position.x + time_width + 10.0, bar.position.y + 22.0), "已暂停", 9, PANEL_ACCENT_BRIGHT)

	draw_style_box(_bar_bg_style, track)
	var ratio := clampf(_execution_elapsed / maxf(_turn.turn_seconds, 0.001), 0.0, 1.0)
	if ratio > 0.0:
		draw_style_box(_bar_fill_style, Rect2(track.position, Vector2(maxf(track.size.x * ratio, 4.0), track.size.y)))
	var tick_count := maxi(int(round(_turn.turn_seconds / 30.0)), 1)
	for i in range(1, tick_count):
		var tick_x := track.position.x + track.size.x * (float(i) / float(tick_count))
		draw_line(Vector2(tick_x, track.position.y + track.size.y), Vector2(tick_x, track.position.y + track.size.y + 3.0), Color(1.0, 1.0, 1.0, 0.16), 1.0)

	var buttons := _hud_time_button_rects()
	var pause_rect: Rect2 = buttons["time_pause"]
	var back_rect: Rect2 = buttons["time_back"]
	var forward_rect: Rect2 = buttons["time_forward"]
	_draw_button(pause_rect, "继续" if _execution_paused else "暂停", _execution_paused, _hovered_button_id == "time_pause", false, 10)
	_draw_button(back_rect, "回退 30s", false, _hovered_button_id == "time_back", false, 10)
	_draw_button(forward_rect, "快进 30s", false, _hovered_button_id == "time_forward", false, 10)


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
		"第 %d 回合 · 1 回合 = %d 分钟 · 锁定后进入执行阶段，计划不可再改" % [_turn.turn_number, int(round(_turn.turn_seconds / 60.0))],
		10, PANEL_MUTED
	)
	draw_line(Vector2(x + 20.0, y + 63.0), Vector2(rect.end.x - 20.0, y + 63.0), PANEL_BORDER, 1.0)

	var rows_top := y + MODAL_HEADER_HEIGHT
	var friendly_units := _friendly_units()
	for i in range(friendly_units.size()):
		var unit := friendly_units[i]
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

	if friendly_units.is_empty():
		_draw_text(_font_ui, Vector2(x + 24.0, rows_top + 24.0), "没有可确认的单位", 11, PANEL_MUTED)

	var rects := _modal_button_rects()
	var cancel_rect: Rect2 = rects["cancel_lock"]
	var confirm_rect: Rect2 = rects["confirm_lock"]
	_draw_button(cancel_rect, "返回修改", false, _hovered_button_id == "cancel_lock", false, 11)
	_draw_primary_button(confirm_rect, "确认锁定", _hovered_button_id == "confirm_lock", false, 11)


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
	var summary := "%d 个：%s（约 %d 格）" % [waypoints.size(), joined, steps]
	var timeline: Dictionary = _preview_timelines.get(unit_id, {})
	if not timeline.is_empty():
		summary += " · 计划 %s min" % _format_minutes(float(timeline.get("planned_seconds", 0.0)) / 60.0)
		if bool(timeline.get("exceeds_turn", false)):
			var final_cell: Vector2i = timeline.get("reachable_cell", Vector2i.ZERO)
			summary += " · 可达至 %s" % HexGrid.format_key(final_cell)
	return summary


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


func _draw_primary_button(rect: Rect2, text: String, hovered: bool, disabled: bool, font_size: int) -> void:
	var style := _button_primary_style
	var text_color := Color("#F2E8CB")
	if disabled:
		style = _button_disabled_style
		text_color = PANEL_DIM
	elif hovered:
		style = _button_primary_hover_style
	draw_style_box(style, rect)
	_draw_text_centered(_font_bold, rect, text, font_size, text_color)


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
	var band_color := ROUTE_ARMOR if category == "armor" else (ROUTE_INFANTRY if category == "infantry" else HOVER_HALO)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x, 3.0)), band_color)
	draw_rect(rect, MARKER_BORDER, false, 1.5)
	_draw_app6_symbol(category, rect.get_center() + Vector2(0.0, 1.0), rect.size.x * 0.28, rect.size.y * 0.22, MARKER_SYMBOL, 1.3)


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
