class_name UnitOverlay
extends Control
## 单位标注层：用 NATO APP-6 友军装甲符号绘制单位，并在悬停时显示状态生存层详情。
## 这一层只负责显示与鼠标命中，不修改单位数据。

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

var _grid: HexGrid
var _units: Array[UnitState] = []
var _units_by_id: Dictionary = {}
var _placements: Dictionary = {}
var _origin := Vector2.ZERO
var _pixels_per_meter := 0.0
var _hovered_id := ""
var _font_ui: Font
var _font_bold: Font
var _tooltip_style: StyleBoxFlat


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	mouse_exited.connect(_on_mouse_exited)
	_font_ui = _make_font(400)
	_font_bold = _make_font(700)
	_tooltip_style = StyleBoxFlat.new()
	_tooltip_style.bg_color = TOOLTIP_BG
	_tooltip_style.border_color = TOOLTIP_BORDER
	_tooltip_style.set_border_width_all(1)
	_tooltip_style.set_corner_radius_all(7)
	_tooltip_style.shadow_color = Color(0.0, 0.0, 0.0, 0.5)
	_tooltip_style.shadow_size = 8
	_tooltip_style.shadow_offset = Vector2(0.0, 3.0)


## 配置要显示的单位，以及临时演示用的格位放置表。
func configure(grid: HexGrid, units: Array[UnitState], placements: Dictionary) -> void:
	_grid = grid
	_units = units
	_units_by_id.clear()
	for unit in _units:
		_units_by_id[unit.id] = unit
	_placements = placements.duplicate()
	_hovered_id = ""
	queue_redraw()


## 由地图层在窗口尺寸变化时调用，把米制坐标换算成屏幕坐标。
func update_layout(origin: Vector2, pixels_per_meter: float) -> void:
	_origin = origin
	_pixels_per_meter = pixels_per_meter
	_set_hovered(_unit_at(get_local_mouse_position()))
	queue_redraw()


func _make_font(weight: int) -> Font:
	var font := SystemFont.new()
	font.font_names = PackedStringArray([
		"Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC",
		"Source Han Sans CN", "SimHei",
	])
	font.font_weight = weight
	return font


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		_set_hovered(_unit_at(motion.position))


func _on_mouse_exited() -> void:
	_set_hovered("")


func _set_hovered(unit_id: String) -> void:
	if unit_id == _hovered_id:
		return
	_hovered_id = unit_id
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not unit_id.is_empty() else Control.CURSOR_ARROW
	queue_redraw()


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


func _marker_rect(unit_id: String) -> Rect2:
	if not _placements.has(unit_id):
		return Rect2()
	var cell: Vector2i = _placements[unit_id]
	var center := _origin + _grid.cell_center_m(cell.x, cell.y) * _pixels_per_meter
	return Rect2(center - MARKER_SIZE * 0.5, MARKER_SIZE)


func _draw() -> void:
	if _grid == null or _pixels_per_meter <= 0.0:
		return
	for unit in _units:
		var rect := _marker_rect(unit.id)
		if rect.size.x <= 0.0:
			continue
		_draw_marker(unit, rect, unit.id == _hovered_id)
	if not _hovered_id.is_empty():
		var unit: UnitState = _units_by_id.get(_hovered_id, null)
		if unit != null:
			_draw_tooltip(unit, _marker_rect(unit.id))


func _draw_marker(unit: UnitState, rect: Rect2, hovered: bool) -> void:
	draw_rect(Rect2(rect.position + Vector2(2.5, 3.0), rect.size), Color(0.0, 0.0, 0.0, 0.45))
	draw_rect(rect, MARKER_FILL)
	draw_rect(rect, APP6_BLUE_HOVER if hovered else APP6_BLUE, false, 2.0)
	if hovered:
		draw_rect(rect.grow(3.0), Color(HOVER_HALO, 0.55), false, 1.4)
	if unit.category == "armor":
		_draw_ellipse(rect.get_center(), Vector2(rect.size.x * 0.30, rect.size.y * 0.22), MARKER_SYMBOL, 1.8)


func _draw_tooltip(unit: UnitState, marker: Rect2) -> void:
	var rows := _tooltip_rows(unit)
	var rect := _tooltip_rect(marker, rows.size())
	draw_style_box(_tooltip_style, rect)

	var left := rect.position.x + TOOLTIP_PADDING
	var top := rect.position.y + TOOLTIP_PADDING
	_draw_mini_app6(Rect2(Vector2(left, top + 3.0), Vector2(22.0, 16.0)))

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
	if position.y + height > size.y - 12.0:
		position.y = size.y - 12.0 - height
	position.x = clampf(position.x, 12.0, maxf(12.0, size.x - TOOLTIP_WIDTH - 12.0))
	position.y = clampf(position.y, 12.0, maxf(12.0, size.y - height - 12.0))
	return Rect2(position, Vector2(TOOLTIP_WIDTH, height))


func _category_label(category: String) -> String:
	match category:
		"armor":
			return "装甲（armor）"
		"":
			return "未指定"
		_:
			return category


func _draw_mini_app6(rect: Rect2) -> void:
	draw_rect(rect, MARKER_FILL)
	draw_rect(rect, APP6_BLUE, false, 1.5)
	_draw_ellipse(rect.get_center(), Vector2(rect.size.x * 0.30, rect.size.y * 0.22), MARKER_SYMBOL, 1.3)


func _draw_ellipse(center: Vector2, radii: Vector2, color: Color, width: float) -> void:
	var points := PackedVector2Array()
	var segments := 32
	for i in segments:
		var angle := TAU * float(i) / float(segments)
		points.append(center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	points.append(points[0])
	draw_polyline(points, color, width, true)


func _draw_text(font: Font, baseline: Vector2, text: String, font_size: int, color: Color) -> void:
	draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
