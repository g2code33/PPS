extends Control
class_name InventoryCommandCenter
## Full-page, ledger-backed dispensary workspace. Inventory and medicine services
## are owned by this scene; career progression is passed in from MainMenu (ADR-004).

signal monograph_requested(medicine_id: String, initial_query: String)

const InventoryServiceScript := preload("res://scripts/medicine/inventory_service.gd")
const MedicineDatabaseScript := preload("res://scripts/medicine/medicine_database.gd")
const FormularyDatabase := preload("res://scripts/data/formulary_database.gd")
const UiSettings := preload("res://scripts/ui/ui_settings.gd")

const COLOR_DARK := Color(0.02, 0.04, 0.03, 0.88)
const COLOR_PANEL := Color(0.035, 0.07, 0.055, 0.94)
const COLOR_PANEL_ALT := Color(0.05, 0.095, 0.073, 0.96)
const COLOR_EMERALD := Color(0.129412, 0.721569, 0.45098, 1.0)
const COLOR_GOLD := Color(0.878431, 0.729412, 0.258824, 1.0)
const COLOR_PRIMARY := Color(0.96, 0.97, 0.97, 1.0)
const COLOR_MUTED := Color(0.66, 0.72, 0.70, 1.0)
const COLOR_CORAL := Color(0.96, 0.43, 0.34, 1.0)
const REPLACEMENT_BATCH_NUMBER := "LOT-26N"
const REPLACEMENT_EXPIRY := "2029-06"
const REPLENISH_AMOUNT := 15

const BAY_DEFINITIONS := [
	{"id": "ALL", "title": "ALL BAYS", "map": "ALL"},
	{"id": "ANTIBIOTICS", "title": "A · ANTIBIOTICS", "map": "A"},
	{"id": "CARDIOVASCULAR", "title": "B · CARDIOVASCULAR", "map": "B"},
	{"id": "ANALGESICS_GI", "title": "C · ANALGESICS + GI", "map": "C"},
	{"id": "COLD_CHAIN", "title": "COLD CHAIN", "map": "FR"},
	{"id": "CONTROLLED_VAULT", "title": "CONTROLLED VAULT", "map": "VAULT"},
]
const FILTER_DEFINITIONS := [
	{"id": "ALL", "title": "ALL"},
	{"id": "LOW", "title": "LOW"},
	{"id": "ALERT", "title": "ALERT"},
	{"id": "STOCKED", "title": "STOCKED"},
]


class InventoryRadialGauge extends Control:
	var progress := 0.0
	var accent := Color.WHITE

	func configure(value: float, color: Color) -> void:
		progress = clampf(value, 0.0, 1.0)
		accent = color
		queue_redraw()

	func _draw() -> void:
		var line_width := 3.0
		var radius := maxf(2.0, minf(size.x, size.y) * 0.5 - line_width - 1.0)
		var center := size * 0.5
		draw_arc(center, radius, 0.0, TAU, 36, Color(0.88, 0.94, 0.90, 0.15), line_width, true)
		if progress > 0.001:
			draw_arc(center, radius, -PI * 0.5, -PI * 0.5 + TAU * progress,
				maxi(4, roundi(36.0 * progress)), accent, line_width, true)
		draw_circle(center, 1.5, Color(accent.r, accent.g, accent.b, 0.78))


class BayMap extends Control:
	const MAP_IDS := ["ALL", "ANTIBIOTICS", "CARDIOVASCULAR", "ANALGESICS_GI", "COLD_CHAIN", "CONTROLLED_VAULT"]
	const MAP_LABELS := ["ALL", "A", "B", "C", "FR", "V"]
	var active_bay := "ALL"
	var counts: Dictionary = {}

	func configure(next_bay: String, next_counts: Dictionary) -> void:
		active_bay = next_bay
		counts = next_counts.duplicate(true)
		queue_redraw()

	func _draw() -> void:
		if size.x <= 4.0 or size.y <= 4.0:
			return
		var gap := 3.0
		var segment_width := maxf(7.0, (size.x - gap * 5.0) / 6.0)
		var font := get_theme_default_font()
		for index in MAP_IDS.size():
			var x := float(index) * (segment_width + gap)
			var rect := Rect2(x, 2.0, segment_width, maxf(14.0, size.y - 4.0))
			var selected: bool = active_bay == str(MAP_IDS[index])
			var fill := Color(COLOR_EMERALD.r, COLOR_EMERALD.g, COLOR_EMERALD.b, 0.28) \
				if selected else Color(0.82, 0.90, 0.85, 0.055)
			var edge := Color(COLOR_GOLD.r, COLOR_GOLD.g, COLOR_GOLD.b, 0.86) \
				if selected else Color(COLOR_EMERALD.r, COLOR_EMERALD.g, COLOR_EMERALD.b, 0.35)
			draw_rect(rect, fill, true)
			draw_rect(rect, edge, false, 1.0, true)
			var node_center := Vector2(rect.position.x + rect.size.x * 0.5, rect.position.y + 7.0)
			draw_circle(node_center, 2.6, COLOR_GOLD if selected else COLOR_EMERALD)
			if font != null:
				draw_string(font, Vector2(rect.position.x, rect.position.y + rect.size.y - 3.0),
					MAP_LABELS[index], HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 7,
					COLOR_PRIMARY if selected else COLOR_MUTED)


class PackageIllustration extends Control:
	var dosage_form := "tablet"
	var accent := COLOR_EMERALD

	func configure(form: String, tint: Color = COLOR_EMERALD) -> void:
		dosage_form = form.to_lower()
		accent = tint
		queue_redraw()

	func _draw() -> void:
		if size.x <= 4.0 or size.y <= 4.0:
			return
		var plate := Rect2(1.0, 1.0, size.x - 2.0, size.y - 2.0)
		draw_rect(plate, Color(0.04, 0.11, 0.075, 0.95), true)
		draw_rect(plate, Color(accent.r, accent.g, accent.b, 0.72), false, 1.1, true)
		if dosage_form.contains("syrup") or dosage_form.contains("suspension") \
				or dosage_form.contains("liquid"):
			_draw_bottle()
		elif dosage_form.contains("sachet"):
			_draw_sachet()
		else:
			_draw_blister()

	func _draw_blister() -> void:
		var pack := Rect2(size.x * 0.18, size.y * 0.12, size.x * 0.64, size.y * 0.76)
		draw_rect(pack, Color(0.78, 0.86, 0.81, 0.10), true)
		draw_rect(pack, Color(0.78, 0.86, 0.81, 0.48), false, 1.0, true)
		for row in 3:
			for column in 2:
				var center := Vector2(size.x * 0.37 + float(column) * size.x * 0.25,
					size.y * 0.31 + float(row) * size.y * 0.21)
				draw_circle(center, maxf(3.0, minf(size.x, size.y) * 0.07),
					Color(accent.r, accent.g, accent.b, 0.54))
				draw_circle(center, maxf(1.6, minf(size.x, size.y) * 0.035), COLOR_GOLD)

	func _draw_bottle() -> void:
		var center_x := size.x * 0.5
		var body := Rect2(center_x - size.x * 0.22, size.y * 0.28, size.x * 0.44, size.y * 0.55)
		draw_rect(body, Color(accent.r, accent.g, accent.b, 0.27), true)
		draw_rect(body, Color(0.88, 0.93, 0.90, 0.78), false, 1.3, true)
		draw_rect(Rect2(center_x - size.x * 0.12, size.y * 0.16,
			size.x * 0.24, size.y * 0.14), COLOR_GOLD, true)
		draw_rect(Rect2(center_x - size.x * 0.16, size.y * 0.48,
			size.x * 0.32, size.y * 0.18), Color(0.93, 0.95, 0.92, 0.82), true)
		draw_line(Vector2(center_x - size.x * 0.11, size.y * 0.55),
			Vector2(center_x + size.x * 0.11, size.y * 0.55), accent, 1.2, true)

	func _draw_sachet() -> void:
		var points := PackedVector2Array([
			Vector2(size.x * 0.24, size.y * 0.12), Vector2(size.x * 0.76, size.y * 0.12),
			Vector2(size.x * 0.82, size.y * 0.86), Vector2(size.x * 0.18, size.y * 0.86),
		])
		draw_colored_polygon(points, Color(accent.r, accent.g, accent.b, 0.22))
		draw_polyline(PackedVector2Array([points[0], points[1], points[2], points[3], points[0]]),
			Color(0.88, 0.93, 0.90, 0.8), 1.2, true)
		draw_line(Vector2(size.x * 0.28, size.y * 0.24), Vector2(size.x * 0.72, size.y * 0.24),
			COLOR_GOLD, 1.2, true)


var _inventory: Node
var _medicine_database: Node
var _career_progression: RefCounted
var _catalog: Array[Dictionary] = []
var _catalog_by_id: Dictionary = {}
var _selected_medicine_id := ""
var _active_bay := "ALL"
var _active_filter := "ALL"
var _search_query := ""
var _low_batch_ids: Dictionary = {}
var _expiry_alerts_by_batch: Dictionary = {}
var _active_stock_tween: Tween
var _toast_tween: Tween

var _scrim: ColorRect
var _workspace_scroll: ScrollContainer
var _workspace: VBoxContainer
var _header_title: Label
var _header_subtitle: Label
var _bay_panel: PanelContainer
var _bay_map: BayMap
var _bay_buttons: Dictionary = {}
var _bay_counts: Dictionary = {}
var _telemetry_grid: GridContainer
var _metric_cards: Dictionary = {}
var _lower_zone: Control
var _catalog_panel: PanelContainer
var _catalog_body: VBoxContainer
var _catalog_count: Label
var _search_field: LineEdit
var _filter_buttons: Dictionary = {}
var _filter_group: ButtonGroup
var _catalog_header: HBoxContainer
var _catalog_rows: VBoxContainer
var _column_widths: Array[float] = []
var _inspector_panel: PanelContainer
var _inspector_name: Label
var _inspector_id: Label
var _inspector_state: Label
var _package_illustration: PackageIllustration
var _inspector_tiles: Dictionary = {}
var _safety_callout: Label
var _stock_summary: Label
var _stock_bar: ProgressBar
var _primary_action: Button
var _monograph_action: Button
var _toast: PanelContainer
var _toast_label: Label


func configure_career_progression(career_progression: RefCounted) -> void:
	_career_progression = career_progression


func configure_layout(screen_size: Vector2, workspace_top: float,
		workspace_bottom: float, horizontal_margin: float) -> void:
	if screen_size.x <= 0.0 or screen_size.y <= 0.0 or not is_instance_valid(_workspace_scroll):
		return
	var margin := clampf(horizontal_margin, 16.0, 42.0)
	var top := clampf(workspace_top, 56.0, screen_size.y)
	var bottom := clampf(workspace_bottom, top, screen_size.y)
	var viewport_height := maxf(0.0, bottom - top)
	var content_width := maxf(0.0, screen_size.x - margin * 2.0)
	_scrim.position = Vector2.ZERO
	_scrim.size = screen_size
	_workspace_scroll.position = Vector2(margin, top)
	_workspace_scroll.size = Vector2(content_width, viewport_height)
	_workspace.custom_minimum_size.x = content_width
	_workspace_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_workspace_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO

	var compact := screen_size.x < 1024.0
	_bay_map.visible = screen_size.x >= 1080.0
	_telemetry_grid.columns = 2 if compact else 4
	var metric_height := 72.0 if not compact else 64.0
	for card_value in _metric_cards.values():
		var card := card_value.get("panel") as Control
		if card != null:
			card.custom_minimum_size = Vector2(0.0, metric_height)

	var header_height := 40.0
	var bay_height := 48.0
	var telemetry_height := metric_height if not compact else metric_height * 2.0 + 8.0
	var inter_zone_gap := 8.0
	var lower_height := maxf(328.0,
		viewport_height - header_height - bay_height - telemetry_height - inter_zone_gap * 3.0 - 8.0)
	var split_width := screen_size.x >= 1024.0
	var lower_width := content_width
	var gap := 12.0
	var catalog_width := (lower_width - gap) * 0.62 if split_width else lower_width
	# Shrink the column minima before resizing the PanelContainer. Otherwise its
	# previous header minima clamp the size, causing the 62/38 split to drift wider
	# on each layout pass.
	_column_widths = _calculate_column_widths(catalog_width)
	_layout_catalog_columns()
	_lower_zone.custom_minimum_size = Vector2(lower_width,
		lower_height if split_width else 632.0)
	_lower_zone.size = _lower_zone.custom_minimum_size
	if split_width:
		var left_width := catalog_width
		var right_width := lower_width - gap - left_width
		_catalog_panel.position = Vector2.ZERO
		_catalog_panel.custom_minimum_size = Vector2(left_width, lower_height)
		_catalog_panel.size = Vector2(left_width, lower_height)
		_inspector_panel.position = Vector2(left_width + gap, 0.0)
		_inspector_panel.custom_minimum_size = Vector2(right_width, lower_height)
		_inspector_panel.size = Vector2(right_width, lower_height)
	else:
		var catalog_height := 276.0
		var inspector_height := 344.0
		_catalog_panel.position = Vector2.ZERO
		_catalog_panel.custom_minimum_size = Vector2(lower_width, catalog_height)
		_catalog_panel.size = Vector2(lower_width, catalog_height)
		_inspector_panel.position = Vector2(0.0, catalog_height + gap)
		_inspector_panel.custom_minimum_size = Vector2(lower_width, inspector_height)
		_inspector_panel.size = Vector2(lower_width, inspector_height)
	if is_instance_valid(_toast):
		var toast_width := minf(360.0, maxf(260.0, content_width * 0.42))
		_toast.position = Vector2(screen_size.x - margin - toast_width,
			screen_size.y - 100.0)
		_toast.size = Vector2(toast_width, 44.0)


func _ready() -> void:
	name = "TabInventoryView"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inventory = InventoryServiceScript.new()
	_inventory.name = "InventoryService"
	add_child(_inventory)
	_medicine_database = MedicineDatabaseScript.new()
	_medicine_database.name = "MedicineDatabase"
	add_child(_medicine_database)
	_build_workspace()
	if _inventory.has_signal("stock_changed"):
		_inventory.connect("stock_changed", Callable(self, "_on_stock_changed"))
	_refresh_data(false)


func _exit_tree() -> void:
	if _active_stock_tween != null and _active_stock_tween.is_running():
		_active_stock_tween.kill()
	if _toast_tween != null and _toast_tween.is_running():
		_toast_tween.kill()


func _build_workspace() -> void:
	_scrim = ColorRect.new()
	_scrim.name = "InventoryScrim"
	_scrim.color = COLOR_DARK
	_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_scrim.focus_mode = Control.FOCUS_NONE
	add_child(_scrim)

	_workspace_scroll = ScrollContainer.new()
	_workspace_scroll.name = "WorkspaceScroll"
	_workspace_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	_workspace_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_workspace_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_workspace_scroll.add_theme_stylebox_override("panel", _flat_style(Color(0.0, 0.0, 0.0, 0.0),
		Color(0.0, 0.0, 0.0, 0.0), 10, 0, 0.0, 0.0))
	add_child(_workspace_scroll)

	_workspace = VBoxContainer.new()
	_workspace.name = "InventoryWorkspace"
	_workspace.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_workspace.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_workspace.add_theme_constant_override("separation", 8)
	_workspace_scroll.add_child(_workspace)

	_build_header()
	_build_bay_ribbon()
	_build_telemetry()
	_build_catalog_panel()
	_build_inspector_panel()
	_lower_zone = Control.new()
	_lower_zone.name = "LowerZone"
	_lower_zone.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lower_zone.custom_minimum_size = Vector2(0.0, 328.0)
	_lower_zone.add_child(_catalog_panel)
	_lower_zone.add_child(_inspector_panel)
	_workspace.add_child(_lower_zone)
	_build_toast()


func _build_header() -> void:
	var header := HBoxContainer.new()
	header.name = "InventoryHeader"
	header.custom_minimum_size.y = 40.0
	header.add_theme_constant_override("separation", 12)
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	_workspace.add_child(header)
	var copy := VBoxContainer.new()
	copy.name = "HeaderCopy"
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.add_theme_constant_override("separation", 0)
	header.add_child(copy)
	_header_title = _make_label("InventoryTitle", "INVENTORY  /  DISPENSARY COMMAND CENTER", 16, COLOR_PRIMARY, true)
	_header_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_title.custom_minimum_size.x = 40.0
	copy.add_child(_header_title)
	_header_subtitle = _make_label("InventorySubtitle",
		"LIVE SHELF LEDGER  ·  BATCH CONTROL  ·  LOCAL FORMULARY LINKS", 7, COLOR_MUTED)
	_header_subtitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_subtitle.custom_minimum_size.x = 40.0
	copy.add_child(_header_subtitle)
	var status := PanelContainer.new()
	status.name = "LedgerStatusBadge"
	status.custom_minimum_size = Vector2(114.0, 28.0)
	status.add_theme_stylebox_override("panel", _flat_style(
		Color(COLOR_EMERALD.r, COLOR_EMERALD.g, COLOR_EMERALD.b, 0.12),
		Color(COLOR_EMERALD.r, COLOR_EMERALD.g, COLOR_EMERALD.b, 0.7), 10, 1, 8.0, 4.0))
	header.add_child(status)
	var status_label := _make_label("LedgerStatus", "LEDGER  ·  LIVE", 7, COLOR_EMERALD, true)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_label.custom_minimum_size.x = 82.0
	status.add_child(status_label)


func _build_bay_ribbon() -> void:
	_bay_panel = PanelContainer.new()
	_bay_panel.name = "BayRibbon"
	_bay_panel.custom_minimum_size.y = 48.0
	_bay_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bay_panel.add_theme_stylebox_override("panel", _flat_style(COLOR_PANEL,
		Color(COLOR_EMERALD.r, COLOR_EMERALD.g, COLOR_EMERALD.b, 0.38), 10, 1, 8.0, 6.0))
	_workspace.add_child(_bay_panel)
	var row := HBoxContainer.new()
	row.name = "BayRibbonRow"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 5)
	_bay_panel.add_child(row)
	_bay_map = BayMap.new()
	_bay_map.name = "BayMap"
	_bay_map.custom_minimum_size = Vector2(92.0, 29.0)
	_bay_map.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_bay_map)
	for value in BAY_DEFINITIONS:
		var definition: Dictionary = value as Dictionary
		var bay_id := str(definition.get("id", "ALL"))
		var button := Button.new()
		button.name = "Bay_" + bay_id
		button.text = ""
		button.custom_minimum_size = Vector2(84.0, 36.0)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.focus_mode = Control.FOCUS_ALL
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.add_theme_font_size_override("font_size", 8)
		button.pressed.connect(_on_bay_pressed.bind(bay_id))
		button.add_child(_bay_button_content(definition))
		row.add_child(button)
		_bay_buttons[bay_id] = button
	_style_bay_buttons()


func _bay_button_content(definition: Dictionary) -> VBoxContainer:
	var content := VBoxContainer.new()
	content.name = "BayButtonContent"
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 5.0
	content.offset_right = -5.0
	content.offset_top = 2.0
	content.offset_bottom = -2.0
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 1)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := _make_label("BayTitle", str(definition.get("title", "")), 7, COLOR_MUTED, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.custom_minimum_size.x = 32.0
	content.add_child(title)
	var count := _make_label("BayCount", "00 ITEMS", 6, COLOR_MUTED)
	count.name = "BayCount"
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	count.custom_minimum_size.x = 28.0
	content.add_child(count)
	return content


func _build_telemetry() -> void:
	_telemetry_grid = GridContainer.new()
	_telemetry_grid.name = "TelemetryGrid"
	_telemetry_grid.columns = 4
	_telemetry_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_telemetry_grid.add_theme_constant_override("h_separation", 8)
	_telemetry_grid.add_theme_constant_override("v_separation", 8)
	_workspace.add_child(_telemetry_grid)
	_add_metric_card("FORMULATIONS", "CATALOG / SHELF", COLOR_GOLD)
	_add_metric_card("READINESS", "SHELF READINESS", COLOR_EMERALD)
	_add_metric_card("ALERTS", "EXPIRY / LOT ALERTS", COLOR_CORAL)
	_add_metric_card("REFERENCES", "STG / NHIS SOURCE MENTIONS", COLOR_GOLD)


func _add_metric_card(metric_id: String, title: String, accent: Color) -> void:
	var panel := PanelContainer.new()
	panel.name = "MetricCard_" + metric_id
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(0.0, 72.0)
	panel.add_theme_stylebox_override("panel", _flat_style(COLOR_PANEL_ALT,
		Color(accent.r, accent.g, accent.b, 0.42), 10, 1, 9.0, 6.0))
	_telemetry_grid.add_child(panel)
	var row := HBoxContainer.new()
	row.name = "MetricContent"
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(row)
	var gauge := InventoryRadialGauge.new()
	gauge.name = "MetricGauge"
	gauge.custom_minimum_size = Vector2(29.0, 29.0)
	gauge.configure(0.0, accent)
	row.add_child(gauge)
	var labels := VBoxContainer.new()
	labels.name = "MetricLabels"
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	labels.add_theme_constant_override("separation", 0)
	row.add_child(labels)
	var heading := _make_label("MetricHeading", title, 7, COLOR_MUTED, true)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.custom_minimum_size.x = 28.0
	labels.add_child(heading)
	var value := _make_label("MetricValue", "—", 17, COLOR_PRIMARY, true)
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.custom_minimum_size.x = 28.0
	labels.add_child(value)
	var detail := _make_label("MetricDetail", "READING LEDGER", 6, COLOR_MUTED)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.custom_minimum_size.x = 28.0
	labels.add_child(detail)
	_metric_cards[metric_id] = {"panel": panel, "gauge": gauge, "value": value, "detail": detail}


func _build_catalog_panel() -> void:
	_catalog_panel = PanelContainer.new()
	_catalog_panel.name = "CatalogPanel"
	_catalog_panel.add_theme_stylebox_override("panel", _flat_style(COLOR_PANEL,
		Color(0.74, 0.82, 0.77, 0.28), 10, 1, 0.0, 0.0))
	var margin := _make_margin(10.0, 8.0, 10.0, 8.0)
	_catalog_panel.add_child(margin)
	_catalog_body = VBoxContainer.new()
	_catalog_body.name = "CatalogBody"
	_catalog_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_catalog_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_catalog_body.add_theme_constant_override("separation", 6)
	margin.add_child(_catalog_body)

	var header := HBoxContainer.new()
	header.name = "CatalogTitleRow"
	header.add_theme_constant_override("separation", 6)
	_catalog_body.add_child(header)
	var title := _make_label("CatalogTitle", "MEDICINE CATALOG", 9, COLOR_PRIMARY, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.custom_minimum_size.x = 32.0
	header.add_child(title)
	_catalog_count = _make_label("CatalogCount", "00 / 00", 7, COLOR_EMERALD, true)
	_catalog_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_catalog_count.custom_minimum_size.x = 54.0
	header.add_child(_catalog_count)

	var controls := HBoxContainer.new()
	controls.name = "CatalogSearchAndFilters"
	controls.add_theme_constant_override("separation", 4)
	_catalog_body.add_child(controls)
	_search_field = LineEdit.new()
	_search_field.name = "SearchField"
	_search_field.placeholder_text = "Search medicine, brand, class, strength or lot"
	_search_field.clear_button_enabled = true
	_search_field.custom_minimum_size = Vector2(100.0, 29.0)
	_search_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search_field.add_theme_font_size_override("font_size", 8)
	_search_field.add_theme_stylebox_override("normal", _flat_style(Color(0.02, 0.04, 0.03, 0.88),
		Color(0.73, 0.84, 0.78, 0.28), 8, 1, 8.0, 4.0))
	_search_field.add_theme_stylebox_override("focus", _flat_style(Color(0.02, 0.04, 0.03, 0.96),
		Color(COLOR_GOLD.r, COLOR_GOLD.g, COLOR_GOLD.b, 0.9), 8, 1, 8.0, 4.0))
	_search_field.text_changed.connect(_on_search_text_changed)
	controls.add_child(_search_field)
	_filter_group = ButtonGroup.new()
	_filter_group.allow_unpress = false
	for value in FILTER_DEFINITIONS:
		var definition: Dictionary = value as Dictionary
		var filter_id := str(definition.get("id", "ALL"))
		var button := Button.new()
		button.name = "CatalogFilter_" + filter_id
		button.text = str(definition.get("title", filter_id))
		button.toggle_mode = true
		button.button_group = _filter_group
		button.button_pressed = filter_id == _active_filter
		button.custom_minimum_size = Vector2(48.0, 29.0)
		button.focus_mode = Control.FOCUS_ALL
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.add_theme_font_size_override("font_size", 6)
		button.pressed.connect(_on_filter_pressed.bind(filter_id))
		controls.add_child(button)
		_filter_buttons[filter_id] = button
	_style_filter_buttons()

	_catalog_header = _build_table_header()
	_catalog_body.add_child(_catalog_header)
	var list_scroll := ScrollContainer.new()
	list_scroll.name = "CatalogScroll"
	list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	list_scroll.add_theme_stylebox_override("panel", _flat_style(Color(0.0, 0.0, 0.0, 0.0),
		Color(0.0, 0.0, 0.0, 0.0), 8, 0, 0.0, 0.0))
	_catalog_body.add_child(list_scroll)
	_catalog_rows = VBoxContainer.new()
	_catalog_rows.name = "CatalogRows"
	_catalog_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_catalog_rows.add_theme_constant_override("separation", 3)
	list_scroll.add_child(_catalog_rows)


func _build_table_header() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "CatalogHeaderRow"
	row.add_theme_constant_override("separation", 4)
	var columns := ["PRODUCT", "FORM / STRENGTH", "STOCK", "LOT / EXPIRY", "STATE"]
	for index in columns.size():
		var label := _make_label("Column_%s" % columns[index].to_pascal_case().replace(" ", ""),
			columns[index], 6, COLOR_MUTED, true)
		label.custom_minimum_size.x = 24.0
		label.size_flags_horizontal = Control.SIZE_FILL
		label.clip_text = true
		if index == 2:
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		elif index == 4:
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(label)
	return row


func _build_inspector_panel() -> void:
	_inspector_panel = PanelContainer.new()
	_inspector_panel.name = "InspectorPanel"
	_inspector_panel.add_theme_stylebox_override("panel", _flat_style(COLOR_PANEL,
		Color(COLOR_GOLD.r, COLOR_GOLD.g, COLOR_GOLD.b, 0.42), 10, 1, 0.0, 0.0))
	var margin := _make_margin(10.0, 8.0, 10.0, 8.0)
	_inspector_panel.add_child(margin)
	var body := VBoxContainer.new()
	body.name = "InspectorBody"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 5)
	margin.add_child(body)

	var header := HBoxContainer.new()
	header.name = "InspectorHeader"
	header.add_theme_constant_override("separation", 5)
	body.add_child(header)
	var inspector_title := _make_label("InspectorTitle", "LOT INSPECTOR", 8, COLOR_MUTED, true)
	inspector_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inspector_title.custom_minimum_size.x = 30.0
	header.add_child(inspector_title)
	_inspector_state = _make_label("InspectorState", "READY", 7, COLOR_EMERALD, true)
	_inspector_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_inspector_state.custom_minimum_size.x = 55.0
	header.add_child(_inspector_state)

	var hero := HBoxContainer.new()
	hero.name = "InspectorHero"
	hero.custom_minimum_size.y = 64.0
	hero.add_theme_constant_override("separation", 9)
	body.add_child(hero)
	_package_illustration = PackageIllustration.new()
	_package_illustration.name = "PackageIllustration"
	_package_illustration.custom_minimum_size = Vector2(64.0, 60.0)
	_package_illustration.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hero.add_child(_package_illustration)
	var identity := VBoxContainer.new()
	identity.name = "SelectedIdentity"
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity.alignment = BoxContainer.ALIGNMENT_CENTER
	identity.add_theme_constant_override("separation", 2)
	hero.add_child(identity)
	_inspector_name = _make_label("SelectedMedicineName", "Select a medicine", 13, COLOR_PRIMARY, true)
	_inspector_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inspector_name.custom_minimum_size.x = 36.0
	identity.add_child(_inspector_name)
	_inspector_id = _make_label("SelectedMedicineId", "NO SELECTION", 7, COLOR_MUTED)
	_inspector_id.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inspector_id.custom_minimum_size.x = 36.0
	identity.add_child(_inspector_id)

	var tile_grid := GridContainer.new()
	tile_grid.name = "StorageRegulatoryTiles"
	tile_grid.columns = 2
	tile_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile_grid.add_theme_constant_override("h_separation", 6)
	tile_grid.add_theme_constant_override("v_separation", 5)
	body.add_child(tile_grid)
	for tile_id in ["STORAGE", "CLASS", "BATCH", "LOCATION"]:
		var tile := _build_info_tile(tile_id)
		tile_grid.add_child(tile.get("panel") as Control)
		_inspector_tiles[tile_id] = tile

	var safety_panel := PanelContainer.new()
	safety_panel.name = "ClinicalSafetyCallout"
	safety_panel.custom_minimum_size.y = 42.0
	safety_panel.add_theme_stylebox_override("panel", _flat_style(
		Color(COLOR_GOLD.r, COLOR_GOLD.g, COLOR_GOLD.b, 0.08),
		Color(COLOR_GOLD.r, COLOR_GOLD.g, COLOR_GOLD.b, 0.46), 10, 1, 8.0, 5.0))
	body.add_child(safety_panel)
	var safety_copy := VBoxContainer.new()
	safety_copy.name = "ClinicalSafetyCopy"
	safety_copy.add_theme_constant_override("separation", 1)
	safety_panel.add_child(safety_copy)
	var safety_heading := _make_label("SafetyHeading", "CLINICAL / DISPENSING CHECK", 6, COLOR_GOLD, true)
	safety_copy.add_child(safety_heading)
	_safety_callout = _make_label("SafetyCalloutText", "Select a medicine to review its record status.",
		7, COLOR_PRIMARY)
	_safety_callout.autowrap_mode = TextServer.AUTOWRAP_WORD
	_safety_callout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_safety_callout.custom_minimum_size.x = 36.0
	_safety_callout.clip_text = true
	safety_copy.add_child(_safety_callout)

	var stock_row := HBoxContainer.new()
	stock_row.name = "StockReadinessRow"
	stock_row.add_theme_constant_override("separation", 5)
	body.add_child(stock_row)
	_stock_summary = _make_label("StockSummary", "ON HAND  ·  —", 7, COLOR_MUTED, true)
	_stock_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stock_summary.custom_minimum_size.x = 40.0
	stock_row.add_child(_stock_summary)
	var stock_flag := _make_label("StockBarCaption", "LOT", 6, COLOR_MUTED)
	stock_flag.custom_minimum_size.x = 20.0
	stock_row.add_child(stock_flag)

	_stock_bar = ProgressBar.new()
	_stock_bar.name = "StockReadinessBar"
	_stock_bar.custom_minimum_size = Vector2(0.0, 7.0)
	_stock_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stock_bar.min_value = 0.0
	_stock_bar.max_value = 100.0
	_stock_bar.value = 0.0
	_stock_bar.show_percentage = false
	_stock_bar.add_theme_stylebox_override("background", _flat_style(
		Color(0.88, 0.94, 0.90, 0.12), Color(0.0, 0.0, 0.0, 0.0), 8, 0, 0.0, 0.0))
	_stock_bar.add_theme_stylebox_override("fill", _flat_style(
		Color(COLOR_EMERALD.r, COLOR_EMERALD.g, COLOR_EMERALD.b, 0.92),
		Color(0.0, 0.0, 0.0, 0.0), 8, 0, 0.0, 0.0))
	body.add_child(_stock_bar)

	var actions := HBoxContainer.new()
	actions.name = "InspectorActions"
	actions.add_theme_constant_override("separation", 6)
	body.add_child(actions)
	_primary_action = _make_action_button("PrimaryInventoryAction", "REPLENISH +15", true)
	_primary_action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_primary_action.custom_minimum_size = Vector2(112.0, 38.0)
	_primary_action.pressed.connect(_on_primary_action_pressed)
	actions.add_child(_primary_action)
	_monograph_action = _make_action_button("OpenMonographButton", "OPEN MONOGRAPH", false)
	_monograph_action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_monograph_action.custom_minimum_size = Vector2(104.0, 38.0)
	_monograph_action.pressed.connect(_on_monograph_pressed)
	actions.add_child(_monograph_action)


func _build_info_tile(tile_id: String) -> Dictionary:
	var panel := PanelContainer.new()
	panel.name = "InfoTile_" + tile_id
	panel.custom_minimum_size = Vector2(72.0, 43.0)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _flat_style(Color(0.025, 0.055, 0.043, 0.92),
		Color(0.78, 0.88, 0.82, 0.22), 8, 1, 6.0, 3.0))
	var labels := VBoxContainer.new()
	labels.name = "TileLabels"
	labels.add_theme_constant_override("separation", 0)
	panel.add_child(labels)
	var heading := _make_label("TileHeading", tile_id, 6, COLOR_MUTED, true)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.custom_minimum_size.x = 28.0
	labels.add_child(heading)
	var detail := _make_label("TileDetail", "—", 7, COLOR_PRIMARY)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.custom_minimum_size.x = 28.0
	detail.clip_text = true
	labels.add_child(detail)
	return {"panel": panel, "detail": detail}


func _build_toast() -> void:
	_toast = PanelContainer.new()
	_toast.name = "InventoryToast"
	_toast.visible = false
	_toast.modulate.a = 1.0
	_toast.z_index = 30
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.add_theme_stylebox_override("panel", _flat_style(
		Color(0.04, 0.12, 0.08, 0.98),
		Color(COLOR_GOLD.r, COLOR_GOLD.g, COLOR_GOLD.b, 0.82), 10, 1, 12.0, 7.0))
	add_child(_toast)
	_toast_label = _make_label("ToastMessage", "", 8, COLOR_PRIMARY, true)
	_toast_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_toast_label.custom_minimum_size.x = 32.0
	_toast_label.clip_text = true
	_toast.add_child(_toast_label)


func _refresh_data(animate_stock_bar: bool) -> void:
	if not is_instance_valid(_inventory) or not is_instance_valid(_medicine_database):
		return
	_rebuild_catalog()
	_update_metrics()
	_update_bay_counts()
	var visible_items := _filtered_items()
	if not _contains_id(visible_items, _selected_medicine_id):
		_selected_medicine_id = str(visible_items[0].get("medicine_id", "")) if not visible_items.is_empty() else ""
	_render_catalog(visible_items)
	_render_inspector(animate_stock_bar)


func _rebuild_catalog() -> void:
	_catalog.clear()
	_catalog_by_id.clear()
	_low_batch_ids.clear()
	_expiry_alerts_by_batch.clear()
	var today := str(_inventory.get("today"))
	var report: Dictionary = _inventory.call("expiry_report", today, 90)
	for kind in ["expired", "expiring"]:
		for alert_value in report.get(kind, []) as Array:
			var alert: Dictionary = alert_value as Dictionary
			var batch_id := str(alert.get("batch_id", ""))
			var entry := alert.duplicate(true)
			entry["kind"] = "EXPIRED" if kind == "expired" else "EXPIRING"
			_expiry_alerts_by_batch[batch_id] = entry
	for flag_value in _inventory.call("reorder_flags", today) as Array:
		var flag: Dictionary = flag_value as Dictionary
		if int(flag.get("quantity", 0)) > 0:
			_low_batch_ids[str(flag.get("batch_id", ""))] = flag

	var ids: Array[String] = []
	for drug_value in FormularyDatabase.get_all_drugs():
		var drug: Dictionary = drug_value as Dictionary
		var drug_id := str(drug.get("id", ""))
		if not drug_id.is_empty() and not ids.has(drug_id):
			ids.append(drug_id)
	var records: Dictionary = _medicine_database.get("records") as Dictionary
	for record_id_value in records.keys():
		var record_id := str(record_id_value)
		if not ids.has(record_id):
			ids.append(record_id)
	for batch_id_value in (_inventory.get("batches") as Dictionary).keys():
		var batch: Dictionary = (_inventory.get("batches") as Dictionary)[batch_id_value]
		var medicine_id := str(batch.get("medicine_id", ""))
		if not medicine_id.is_empty() and not ids.has(medicine_id):
			ids.append(medicine_id)

	for medicine_id in ids:
		var record := _medicine_database.call("get_record", medicine_id) as Resource
		var formulary := FormularyDatabase.get_drug_by_id(medicine_id)
		var generic_name := str(record.get("generic_name")) if record != null \
			else str(formulary.get("generic_name", medicine_id.replace("_", " ").capitalize()))
		var dosage_form := str(record.get("dosage_form")) if record != null \
			else _formulary_form(formulary)
		var strength := str(record.get("strength_text")) if record != null else ""
		if strength.is_empty() and formulary.has("dosage_forms"):
			var forms: Array = formulary.get("dosage_forms", []) as Array
			strength = str(forms[0]) if not forms.is_empty() else ""
		var form_text := strength if record == null else _join_nonempty([strength, dosage_form], " · ")
		if form_text.is_empty():
			form_text = "FORM NOT LISTED"
		var batches: Array = _inventory.call("batches_of", medicine_id) as Array
		var total := int(_inventory.call("total_for", medicine_id))
		var alert_batches: Array[Dictionary] = []
		var low_count := 0
		for batch_value in batches:
			var batch: Dictionary = batch_value as Dictionary
			var batch_id := str(batch.get("batch_id", ""))
			if _expiry_alerts_by_batch.has(batch_id):
				alert_batches.append((_expiry_alerts_by_batch[batch_id] as Dictionary).duplicate(true))
			if _low_batch_ids.has(batch_id):
				low_count += 1
		var row := {
			"medicine_id": medicine_id,
			"generic_name": generic_name,
			"dosage_form": dosage_form,
			"strength": strength,
			"form_text": form_text,
			"formulary": formulary,
			"record": record,
			"batches": batches,
			"total": total,
			"low_count": low_count,
			"alert_batches": alert_batches,
			"bay_id": _bay_for_medicine(medicine_id, record, formulary),
			"ghana_stg_link": _has_reference_link(medicine_id, "stg"),
			"ghana_nhis_link": _has_reference_link(medicine_id, "nhis"),
		}
		_catalog.append(row)
		_catalog_by_id[medicine_id] = row
	_catalog.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("generic_name", "")).to_lower() < str(b.get("generic_name", "")).to_lower())
	if _selected_medicine_id.is_empty() and not _catalog.is_empty():
		_selected_medicine_id = "paracetamol_500_tablet" if _catalog_by_id.has("paracetamol_500_tablet") \
			else str(_catalog[0].get("medicine_id", ""))


func _formulary_form(formulary: Dictionary) -> String:
	var forms: Array = formulary.get("dosage_forms", []) as Array
	if forms.is_empty():
		return ""
	var first_form := str(forms[0])
	var last_space := first_form.rfind(" ")
	return first_form.substr(last_space + 1) if last_space >= 0 else first_form


func _bay_for_medicine(medicine_id: String, record: Resource, formulary: Dictionary) -> String:
	if record != null and bool(record.get("cold_chain")):
		return "COLD_CHAIN"
	var source_records: Dictionary = _medicine_database.get("source_records") as Dictionary
	var source_record: Dictionary = source_records.get(medicine_id, {}) as Dictionary
	var schedule: Variant = source_record.get("controlled_schedule", null)
	if schedule != null and not str(schedule).strip_edges().is_empty():
		return "CONTROLLED_VAULT"
	var category := str(formulary.get("category", "")).to_upper()
	var drug_class := str(formulary.get("drug_class", "")).to_lower()
	if category == "ANTIBIOTICS":
		return "ANTIBIOTICS"
	if category == "CARDIOVASCULAR":
		return "CARDIOVASCULAR"
	if category in ["ANALGESICS", "REHYDRATION"] or "proton pump" in drug_class \
			or "gastro" in drug_class:
		return "ANALGESICS_GI"
	return "ALL"


func _has_reference_link(medicine_id: String, kind: String) -> bool:
	var needle := "nhis" if kind == "nhis" else "stg"
	var in_sources := false
	var record: Resource = _medicine_database.call("get_record", medicine_id) as Resource
	if record != null:
		for source_value in record.get("sources") as Array:
			if source_value is Dictionary:
				var source: Dictionary = source_value as Dictionary
				var detail := "%s %s %s" % [source.get("citation", ""),
					source.get("type", ""), source.get("locator", "")]
				if needle in detail.to_lower():
					in_sources = true
	if in_sources:
		return true
	var counselling_path := "res://data/clinical/counselling/%s.json" % medicine_id
	if not FileAccess.file_exists(counselling_path):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(counselling_path))
	if not parsed is Dictionary:
		return false
	var counselling: Dictionary = parsed as Dictionary
	var verification: Dictionary = counselling.get("verification", {}) as Dictionary
	var source_values: Array = verification.get("sources", []) as Array
	for source_value in source_values:
		if needle in str(source_value).to_lower():
			return true
	var sections: Dictionary = counselling.get("sections", {}) as Dictionary
	for section_value in sections.values():
		if section_value is Dictionary:
			var source_text := str((section_value as Dictionary).get("source", "")).to_lower()
			if needle in source_text:
				return true
	return false


func _update_metrics() -> void:
	var stocked_ids: PackedStringArray = _inventory.call("stocked_medicine_ids")
	var today := str(_inventory.get("today"))
	var expiry_report: Dictionary = _inventory.call("expiry_report", today, 90)
	var expired: Array = expiry_report.get("expired", []) as Array
	var expiring: Array = expiry_report.get("expiring", []) as Array
	var low_count := _low_batch_ids.size()
	var active_lots := 0
	var readiness_total := 0.0
	var batches: Dictionary = _inventory.get("batches") as Dictionary
	for batch_id_value in batches.keys():
		var batch: Dictionary = batches[batch_id_value] as Dictionary
		var batch_id := str(batch.get("batch_id", batch_id_value))
		var quantity := int(_inventory.call("quantity_of", batch_id))
		if quantity <= 0 or bool(_inventory.call("expiry_passed", str(batch.get("expiry", "")), today)):
			continue
		active_lots += 1
		var threshold := int(batch.get("reorder_threshold", 0))
		readiness_total += 1.0 if threshold <= 0 else clampf(float(quantity) / float(threshold), 0.0, 1.0)
	var readiness := roundi(100.0 * readiness_total / float(active_lots)) if active_lots > 0 else 0
	var stg_count := 0
	var nhis_count := 0
	for row in _catalog:
		var medicine_id := str(row.get("medicine_id", ""))
		if stocked_ids.has(medicine_id):
			if bool(row.get("ghana_stg_link", false)):
				stg_count += 1
			if bool(row.get("ghana_nhis_link", false)):
				nhis_count += 1
	var stock_denominator := stocked_ids.size()

	_set_metric("FORMULATIONS", "%02d" % _catalog.size(),
		"%d INDEXED  ·  %d WITH STOCK" % [_catalog.size(), stock_denominator],
		1.0 if not _catalog.is_empty() else 0.0, COLOR_GOLD)
	_set_metric("READINESS", "%d%%" % readiness,
		"%d LOW-STOCK LOTS" % low_count, float(readiness) / 100.0, COLOR_EMERALD)
	_set_metric("ALERTS", "%02d" % (expired.size() + expiring.size()),
		"%d EXPIRED  ·  %d WITHIN 90D" % [expired.size(), expiring.size()],
		1.0 if not expired.is_empty() or not expiring.is_empty() else 0.0, COLOR_CORAL)
	var reference_progress := 0.0
	if stock_denominator > 0:
		reference_progress = clampf(float(stg_count + nhis_count) / float(stock_denominator * 2), 0.0, 1.0)
	_set_metric("REFERENCES", "STG %d/%d" % [stg_count, stock_denominator],
		"NHIS %d/%d  ·  SOURCE MENTIONS ONLY" % [nhis_count, stock_denominator],
		reference_progress, COLOR_GOLD)


func _set_metric(metric_id: String, value: String, detail: String,
		progress: float, accent: Color) -> void:
	var card: Dictionary = _metric_cards.get(metric_id, {}) as Dictionary
	if card.is_empty():
		return
	(card.get("value") as Label).text = value
	(card.get("detail") as Label).text = detail
	(card.get("gauge") as InventoryRadialGauge).configure(progress, accent)


func _update_bay_counts() -> void:
	_bay_counts.clear()
	for definition_value in BAY_DEFINITIONS:
		var definition: Dictionary = definition_value as Dictionary
		var bay_id := str(definition.get("id", "ALL"))
		var count := 0
		for item in _catalog:
			if bay_id == "ALL" or str(item.get("bay_id", "ALL")) == bay_id:
				count += 1
		_bay_counts[bay_id] = count
	for bay_id_value in _bay_buttons.keys():
		var bay_id := str(bay_id_value)
		var button := _bay_buttons[bay_id] as Button
		var title := button.find_child("BayTitle", true, false) as Label
		var count_label := button.find_child("BayCount", true, false) as Label
		if count_label != null:
			count_label.text = "%02d ITEMS" % int(_bay_counts.get(bay_id, 0))
		if title != null:
			title.add_theme_color_override("font_color", COLOR_PRIMARY if bay_id == _active_bay else COLOR_MUTED)
	_bay_map.configure(_active_bay, _bay_counts)
	_style_bay_buttons()


func _style_bay_buttons() -> void:
	for bay_id_value in _bay_buttons.keys():
		var bay_id := str(bay_id_value)
		var button := _bay_buttons[bay_id] as Button
		var selected := bay_id == _active_bay
		button.add_theme_stylebox_override("normal", _flat_style(
			Color(COLOR_EMERALD.r, COLOR_EMERALD.g, COLOR_EMERALD.b, 0.18) if selected
				else Color(0.02, 0.045, 0.035, 0.3),
			Color(COLOR_GOLD.r, COLOR_GOLD.g, COLOR_GOLD.b, 0.72) if selected
				else Color(COLOR_EMERALD.r, COLOR_EMERALD.g, COLOR_EMERALD.b, 0.28), 8, 1, 4.0, 2.0))
		button.add_theme_stylebox_override("disabled", button.get_theme_stylebox("normal"))
		button.add_theme_stylebox_override("hover", _flat_style(
			Color(0.08, 0.17, 0.12, 0.95), Color(COLOR_GOLD.r, COLOR_GOLD.g, COLOR_GOLD.b, 0.86), 8, 1, 4.0, 2.0))
		button.add_theme_stylebox_override("focus", _flat_style(
			Color(0.08, 0.17, 0.12, 0.95), Color(COLOR_GOLD.r, COLOR_GOLD.g, COLOR_GOLD.b, 0.86), 8, 1, 4.0, 2.0))
		button.add_theme_stylebox_override("pressed", _flat_style(
			Color(0.08, 0.17, 0.12, 0.95), Color(COLOR_GOLD.r, COLOR_GOLD.g, COLOR_GOLD.b, 0.86), 8, 1, 4.0, 2.0))


func _style_filter_buttons() -> void:
	for filter_id_value in _filter_buttons.keys():
		var filter_id := str(filter_id_value)
		var button := _filter_buttons[filter_id] as Button
		var selected := filter_id == _active_filter
		button.add_theme_stylebox_override("normal", _flat_style(
			Color(COLOR_EMERALD.r, COLOR_EMERALD.g, COLOR_EMERALD.b, 0.18) if selected
				else Color(0.02, 0.04, 0.03, 0.45),
			Color(COLOR_GOLD.r, COLOR_GOLD.g, COLOR_GOLD.b, 0.7) if selected
				else Color(0.75, 0.84, 0.79, 0.22), 8, 1, 4.0, 2.0))
		button.add_theme_stylebox_override("hover", _flat_style(Color(0.08, 0.17, 0.12, 0.95),
			Color(COLOR_GOLD.r, COLOR_GOLD.g, COLOR_GOLD.b, 0.86), 8, 1, 4.0, 2.0))
		button.add_theme_stylebox_override("focus", _flat_style(Color(0.08, 0.17, 0.12, 0.95),
			Color(COLOR_GOLD.r, COLOR_GOLD.g, COLOR_GOLD.b, 0.86), 8, 1, 4.0, 2.0))
		button.add_theme_stylebox_override("pressed", _flat_style(Color(0.08, 0.17, 0.12, 0.95),
			Color(COLOR_GOLD.r, COLOR_GOLD.g, COLOR_GOLD.b, 0.86), 8, 1, 4.0, 2.0))


func _filtered_items() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item in _catalog:
		if _active_bay != "ALL" and str(item.get("bay_id", "ALL")) != _active_bay:
			continue
		if not _matches_search(item, _search_query):
			continue
		var total := int(item.get("total", 0))
		var low_count := int(item.get("low_count", 0))
		var has_alert := not (item.get("alert_batches", []) as Array).is_empty()
		match _active_filter:
			"LOW":
				if low_count <= 0:
					continue
			"ALERT":
				if not has_alert:
					continue
			"STOCKED":
				if total <= 0:
					continue
		result.append(item)
	return result


func _matches_search(item: Dictionary, query: String) -> bool:
	var needle := query.strip_edges().to_lower()
	if needle.is_empty():
		return true
	var formulary: Dictionary = item.get("formulary", {}) as Dictionary
	var values := [
		str(item.get("medicine_id", "")), str(item.get("generic_name", "")),
		str(item.get("dosage_form", "")), str(item.get("strength", "")),
		str(item.get("form_text", "")), str(formulary.get("drug_class", "")),
		str(formulary.get("category", "")),
	]
	for brand_value in formulary.get("brand_names", []) as Array:
		values.append(str(brand_value))
	for batch_value in item.get("batches", []) as Array:
		var batch: Dictionary = batch_value as Dictionary
		values.append(str(batch.get("batch_number", "")))
		values.append(str(batch.get("expiry", "")))
	for value in values:
		if str(value).to_lower().contains(needle):
			return true
	return false


func _render_catalog(items: Array[Dictionary]) -> void:
	_clear_children(_catalog_rows)
	_catalog_count.text = "%02d / %02d" % [items.size(), _catalog.size()]
	_layout_catalog_columns()
	if items.is_empty():
		var empty := _make_label("CatalogEmptyState",
			"NO MATCHING PRODUCTS  ·  CHANGE BAY, FILTER OR SEARCH", 8, COLOR_MUTED, true)
		empty.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		empty.custom_minimum_size = Vector2(80.0, 48.0)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_catalog_rows.add_child(empty)
		return
	for item in items:
		_catalog_rows.add_child(_build_catalog_row(item))


func _build_catalog_row(item: Dictionary) -> Button:
	var medicine_id := str(item.get("medicine_id", ""))
	var selected := medicine_id == _selected_medicine_id
	var button := Button.new()
	button.name = "MedicineRow_" + medicine_id
	button.text = ""
	button.custom_minimum_size = Vector2(0.0, 43.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(_on_catalog_row_pressed.bind(medicine_id))
	_style_catalog_row(button, selected)
	var row := HBoxContainer.new()
	row.name = "CatalogRowContent"
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 7.0
	row.offset_right = -7.0
	row.offset_top = 2.0
	row.offset_bottom = -2.0
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(row)

	var generic := _make_label("ProductCell", str(item.get("generic_name", "")), 8,
		COLOR_PRIMARY if selected else COLOR_PRIMARY, selected)
	generic.custom_minimum_size.x = 28.0
	generic.size_flags_horizontal = Control.SIZE_FILL
	generic.clip_text = true
	generic.tooltip_text = str(item.get("generic_name", ""))
	row.add_child(generic)
	var form := _make_label("FormCell", str(item.get("form_text", "")), 7, COLOR_MUTED)
	form.custom_minimum_size.x = 24.0
	form.size_flags_horizontal = Control.SIZE_FILL
	form.clip_text = true
	form.tooltip_text = str(item.get("form_text", ""))
	row.add_child(form)
	var stock := _make_label("StockCell", str(item.get("total", 0)), 8,
		COLOR_EMERALD if int(item.get("total", 0)) > 0 else COLOR_MUTED, true)
	stock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stock.custom_minimum_size.x = 20.0
	stock.size_flags_horizontal = Control.SIZE_FILL
	row.add_child(stock)
	var lot_cell := VBoxContainer.new()
	lot_cell.name = "LotExpiryCell"
	lot_cell.custom_minimum_size.x = 32.0
	lot_cell.size_flags_horizontal = Control.SIZE_FILL
	lot_cell.alignment = BoxContainer.ALIGNMENT_CENTER
	lot_cell.add_theme_constant_override("separation", 0)
	lot_cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var batch := _display_batch(item)
	var lot := _make_label("LotNumber", str(batch.get("batch_number", "NO LOT")), 7, COLOR_PRIMARY)
	lot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lot.custom_minimum_size.x = 24.0
	lot_cell.add_child(lot)
	var expiry := _make_label("ExpiryDate", str(batch.get("expiry", "—")), 6, COLOR_MUTED)
	expiry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	expiry.custom_minimum_size.x = 24.0
	lot_cell.add_child(expiry)
	row.add_child(lot_cell)
	var status := _make_label("StateCell", _status_for_item(item), 6,
		_status_color(item), true)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status.custom_minimum_size.x = 24.0
	status.size_flags_horizontal = Control.SIZE_FILL
	row.add_child(status)
	return button


func _style_catalog_row(button: Button, selected: bool) -> void:
	var fill := Color(COLOR_EMERALD.r, COLOR_EMERALD.g, COLOR_EMERALD.b, 0.15) if selected \
		else Color(0.025, 0.055, 0.043, 0.72)
	var edge := Color(COLOR_GOLD.r, COLOR_GOLD.g, COLOR_GOLD.b, 0.82) if selected \
		else Color(0.78, 0.87, 0.81, 0.12)
	button.add_theme_stylebox_override("normal", _flat_style(fill, edge, 8, 1, 6.0, 3.0))
	button.add_theme_stylebox_override("disabled", _flat_style(fill, edge, 8, 1, 6.0, 3.0))
	button.add_theme_stylebox_override("hover", _flat_style(
		Color(0.08, 0.17, 0.12, 0.96), Color(COLOR_GOLD.r, COLOR_GOLD.g, COLOR_GOLD.b, 0.72), 8, 1, 6.0, 3.0))
	button.add_theme_stylebox_override("focus", _flat_style(
		Color(0.08, 0.17, 0.12, 0.96), Color(COLOR_GOLD.r, COLOR_GOLD.g, COLOR_GOLD.b, 0.9), 8, 1, 6.0, 3.0))
	button.add_theme_stylebox_override("pressed", _flat_style(
		Color(0.08, 0.17, 0.12, 0.96), Color(COLOR_GOLD.r, COLOR_GOLD.g, COLOR_GOLD.b, 0.9), 8, 1, 6.0, 3.0))


func _render_inspector(animate_stock_bar: bool) -> void:
	var item: Dictionary = _catalog_by_id.get(_selected_medicine_id, {}) as Dictionary
	if item.is_empty():
		_inspector_name.text = "Select a medicine"
		_inspector_id.text = "NO SELECTION"
		_inspector_state.text = "—"
		_safety_callout.text = "Choose a catalog row to review its storage, lot and record status."
		_stock_summary.text = "ON HAND  ·  —"
		_stock_bar.value = 0.0
		_primary_action.disabled = true
		_monograph_action.disabled = true
		return
	var medicine_id := str(item.get("medicine_id", ""))
	var record := item.get("record") as Resource
	var formulary: Dictionary = item.get("formulary", {}) as Dictionary
	var batch := _display_batch(item)
	var alert := _primary_alert(item)
	var status := _status_for_item(item)
	_inspector_name.text = str(item.get("generic_name", medicine_id))
	_inspector_name.tooltip_text = _inspector_name.text
	_inspector_id.text = "%s  ·  %s" % [medicine_id.to_upper(), str(item.get("form_text", "" )).to_upper()]
	_inspector_id.tooltip_text = _inspector_id.text
	_inspector_state.text = status
	_inspector_state.add_theme_color_override("font_color", _status_color(item))
	var form_name := str(item.get("dosage_form", "tablet"))
	_package_illustration.configure(form_name, _status_color(item))
	_set_tile("STORAGE", _storage_detail(record))
	_set_tile("CLASS", _classification_detail(record, formulary))
	_set_tile("BATCH", _batch_detail(batch, alert))
	_set_tile("LOCATION", _location_detail(batch))
	_safety_callout.text = _safety_text(record, formulary)
	var total := int(item.get("total", 0))
	var unit := str(record.get("pack_unit")) if record != null else "units"
	_stock_summary.text = "ON HAND  ·  %d %s" % [total, unit.to_upper()]
	var target := _stock_target(item)
	var progress := 100.0 * clampf(float(total) / float(target), 0.0, 1.0) if target > 0 else 0.0
	if _active_stock_tween != null and _active_stock_tween.is_running():
		_active_stock_tween.kill()
	if animate_stock_bar and is_inside_tree() and not UiSettings.reduced_motion():
		_active_stock_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_active_stock_tween.tween_property(_stock_bar, "value", progress, 0.24)
	else:
		_stock_bar.value = progress
	if not alert.is_empty():
		_primary_action.text = "QUARANTINE + REPLACE"
		_primary_action.disabled = int(alert.get("quantity", 0)) <= 0
		_primary_action.tooltip_text = "Quarantine this flagged lot and receive replacement lot LOT-26N."
	else:
		_primary_action.text = "REPLENISH +15"
		_primary_action.disabled = _first_active_batch(item).is_empty()
		_primary_action.tooltip_text = "Receive 15 units into the earliest-expiring active lot."
	_monograph_action.disabled = false
	_monograph_action.tooltip_text = "Open the existing formulary overlay on %s." % str(item.get("generic_name", medicine_id))


func _storage_detail(record: Resource) -> String:
	if record == null or str(record.get("storage_description")).is_empty():
		return "CHECK PRODUCT LABEL"
	return str(record.get("storage_description"))


func _classification_detail(record: Resource, formulary: Dictionary) -> String:
	if record != null:
		var classification := str(record.get("prescription_classification"))
		return (classification if not classification.is_empty() else "NOT RECORDED").to_upper().replace("_", " ")
	if not formulary.is_empty():
		return str(formulary.get("category", "REFERENCE ONLY")).to_upper()
	return "NOT RECORDED"


func _batch_detail(batch: Dictionary, alert: Dictionary) -> String:
	if batch.is_empty():
		return "NO LOT REGISTERED"
	var text := "%s · %s" % [str(batch.get("batch_number", "—")), str(batch.get("expiry", "—"))]
	if not alert.is_empty():
		text += " · " + str(alert.get("kind", "ALERT"))
	return text


func _location_detail(batch: Dictionary) -> String:
	if batch.is_empty():
		return "NOT STOCKED"
	var location_id := str(batch.get("location_id", ""))
	var locations: Dictionary = _inventory.get("locations") as Dictionary
	var location: Dictionary = locations.get(location_id, {}) as Dictionary
	return str(location.get("label", location_id.replace("LOC_", "").replace("_", " ")))


func _safety_text(record: Resource, formulary: Dictionary) -> String:
	var review_status := _medicine_review_status(record)
	if record != null and str(record.get("record_type")) == "demonstration":
		return "%s. Fictional demonstration record; it carries no clinical claims or dispensing guidance." % review_status
	if record != null and bool(record.call("is_teachable")):
		return "%s. Verify the product label and patient-specific context before supply." % review_status
	if record != null:
		return "%s. Check current product information and Ghana guidance before dispensing." % review_status
	if not formulary.is_empty():
		return "%s. Reference summary only; no signed local medicine record. Verify NHIS and Ghana STG requirements." % review_status
	return "No linked medicine record is available. Confirm product and local requirements before supply."


func _medicine_review_status(record: Resource) -> String:
	if record == null:
		return "DRAFT • PENDING REVIEW"
	var status := str(record.get("verification_status"))
	if bool(record.get("needs_review")):
		if status == "source_checked":
			return "SOURCE CHECKED • DRAFT"
		return "DRAFT • PENDING REVIEW"

	var reviewer := str(record.get("reviewed_by")).strip_edges()
	if reviewer.is_empty():
		return "REVIEW STATUS NOT RECORDED"
	var date_checked := str(record.get("date_checked")).strip_edges()
	if status == "clinically_reviewed":
		if date_checked.is_empty():
			return "CLINICALLY REVIEWED BY %s" % reviewer
		return "CLINICALLY REVIEWED BY %s • %s" % [reviewer, date_checked]
	if date_checked.is_empty():
		return "REVIEWER: %s" % reviewer
	return "REVIEWER: %s • %s" % [reviewer, date_checked]


func _set_tile(tile_id: String, value: String) -> void:
	var tile: Dictionary = _inspector_tiles.get(tile_id, {}) as Dictionary
	var detail := tile.get("detail") as Label
	if detail != null:
		detail.text = value
		detail.tooltip_text = value


func _display_batch(item: Dictionary) -> Dictionary:
	var alert := _primary_alert(item)
	var batches: Array = item.get("batches", []) as Array
	if not alert.is_empty():
		var alert_id := str(alert.get("batch_id", ""))
		for batch_value in batches:
			var batch: Dictionary = batch_value as Dictionary
			if str(batch.get("batch_id", "")) == alert_id:
				return batch
	for batch_value in batches:
		var batch: Dictionary = batch_value as Dictionary
		var quantity := int(_inventory.call("quantity_of", str(batch.get("batch_id", ""))))
		if quantity > 0:
			return batch
	return batches[0] as Dictionary if not batches.is_empty() else {}


func _primary_alert(item: Dictionary) -> Dictionary:
	var alerts: Array = item.get("alert_batches", []) as Array
	if alerts.is_empty():
		return {}
	for alert_value in alerts:
		var alert: Dictionary = alert_value as Dictionary
		if str(alert.get("kind", "")) == "EXPIRED":
			return alert
	return alerts[0] as Dictionary


func _first_active_batch(item: Dictionary) -> Dictionary:
	var batches: Array = item.get("batches", []) as Array
	var today := str(_inventory.get("today"))
	for batch_value in batches:
		var batch: Dictionary = batch_value as Dictionary
		var batch_id := str(batch.get("batch_id", ""))
		if int(_inventory.call("quantity_of", batch_id)) <= 0:
			continue
		if bool(_inventory.call("expiry_passed", str(batch.get("expiry", "")), today)):
			continue
		return batch
	return {}


func _stock_target(item: Dictionary) -> int:
	var target := 0
	for batch_value in item.get("batches", []) as Array:
		var batch: Dictionary = batch_value as Dictionary
		target += maxi(int(batch.get("reorder_threshold", 0)), int(batch.get("reorder_quantity", 0)))
	return maxi(1, target)


func _status_for_item(item: Dictionary) -> String:
	var alert := _primary_alert(item)
	if not alert.is_empty():
		return str(alert.get("kind", "ALERT"))
	if int(item.get("low_count", 0)) > 0:
		return "LOW STOCK"
	if int(item.get("total", 0)) <= 0:
		return "NO STOCK"
	return "READY"


func _status_color(item: Dictionary) -> Color:
	var status := _status_for_item(item)
	if status == "EXPIRED":
		return COLOR_CORAL
	if status in ["EXPIRING", "LOW STOCK"]:
		return COLOR_GOLD
	if status == "NO STOCK":
		return COLOR_MUTED
	return COLOR_EMERALD


func _calculate_column_widths(panel_width: float) -> Array[float]:
	var left_width := panel_width
	if left_width <= 0.0:
		left_width = float(_catalog_panel.size.x)
	if left_width <= 0.0:
		left_width = float(_catalog_panel.custom_minimum_size.x)
	# Reserve a few extra pixels for the PanelContainer theme and content margins,
	# so the header minima never force the 62/38 split wider than its target.
	var content_width := maxf(240.0, left_width - 34.0)
	var gaps := 4.0 * 4.0
	var usable := maxf(200.0, content_width - gaps)
	return [usable * 0.28, usable * 0.16, usable * 0.10, usable * 0.26, usable * 0.20]


func _layout_catalog_columns() -> void:
	if _column_widths.is_empty() or not is_instance_valid(_catalog_header):
		return
	var header_children := _catalog_header.get_children()
	for index in mini(header_children.size(), _column_widths.size()):
		var header_cell := header_children[index] as Control
		header_cell.custom_minimum_size.x = _column_widths[index]
		header_cell.size = Vector2(_column_widths[index], header_cell.size.y)
	for row_value in _catalog_rows.get_children():
		var row_button := row_value as Button
		if row_button == null:
			continue
		var row_content := row_button.get_node_or_null("CatalogRowContent") as HBoxContainer
		if row_content == null:
			continue
		var row_children := row_content.get_children()
		for index in mini(row_children.size(), _column_widths.size()):
			var cell := row_children[index] as Control
			cell.custom_minimum_size.x = _column_widths[index]
			cell.size = Vector2(_column_widths[index], cell.size.y)


func _on_bay_pressed(bay_id: String) -> void:
	_active_bay = bay_id
	_play_ui_sound("ui_click")
	var visible_items := _filtered_items()
	if not _contains_id(visible_items, _selected_medicine_id):
		_selected_medicine_id = str(visible_items[0].get("medicine_id", "")) if not visible_items.is_empty() else ""
	_refresh_data(false)


func _on_filter_pressed(filter_id: String) -> void:
	_active_filter = filter_id
	_style_filter_buttons()
	var visible_items := _filtered_items()
	if not _contains_id(visible_items, _selected_medicine_id):
		_selected_medicine_id = str(visible_items[0].get("medicine_id", "")) if not visible_items.is_empty() else ""
	_render_catalog(visible_items)
	_render_inspector(false)


func _on_search_text_changed(value: String) -> void:
	_search_query = value.strip_edges()
	var visible_items := _filtered_items()
	if not _contains_id(visible_items, _selected_medicine_id):
		_selected_medicine_id = str(visible_items[0].get("medicine_id", "")) if not visible_items.is_empty() else ""
	_render_catalog(visible_items)
	_render_inspector(false)


func _on_catalog_row_pressed(medicine_id: String) -> void:
	_selected_medicine_id = medicine_id
	var item: Dictionary = _catalog_by_id.get(medicine_id, {}) as Dictionary
	_active_bay = str(item.get("bay_id", "ALL"))
	_play_ui_sound("ui_click")
	_update_bay_counts()
	var visible_items := _filtered_items()
	_render_catalog(visible_items)
	_render_inspector(false)


func _on_primary_action_pressed() -> void:
	var item: Dictionary = _catalog_by_id.get(_selected_medicine_id, {}) as Dictionary
	if item.is_empty():
		return
	if not _primary_alert(item).is_empty():
		_quarantine_and_replace(item)
	else:
		_replenish_selected(item)


func _replenish_selected(item: Dictionary) -> void:
	var batch := _first_active_batch(item)
	if batch.is_empty():
		_show_toast("REGISTER AN ACTIVE LOT BEFORE RECEIVING STOCK")
		return
	var batch_id := str(batch.get("batch_id", ""))
	var movement: Dictionary = _inventory.call("receive", batch_id, REPLENISH_AMOUNT,
		"Dispensary replenishment", str(_inventory.get("today"))) as Dictionary
	if movement.is_empty():
		_show_toast("REPLENISHMENT WAS NOT ACCEPTED")
		return
	_play_ui_sound("ui_confirm")
	_refresh_data(true)
	_show_toast("+15 UNITS RECEIVED  ·  SHELF READINESS UPDATED")


func _quarantine_and_replace(item: Dictionary) -> void:
	var alert := _primary_alert(item)
	if alert.is_empty():
		return
	var old_batch_id := str(alert.get("batch_id", ""))
	var old_batch: Dictionary = (_inventory.get("batches") as Dictionary).get(old_batch_id, {}) as Dictionary
	var old_quantity := int(_inventory.call("quantity_of", old_batch_id))
	if old_batch.is_empty() or old_quantity <= 0:
		_show_toast("ALERTED LOT HAS NO STOCK TO QUARANTINE")
		return
	var medicine_id := str(item.get("medicine_id", ""))
	var replacement_id := _next_batch_id(medicine_id)
	var registered_id: String = str(_inventory.call("register_batch", {
		"batch_id": replacement_id,
		"medicine_id": medicine_id,
		"batch_number": REPLACEMENT_BATCH_NUMBER,
		"expiry": REPLACEMENT_EXPIRY,
		"received": str(_inventory.get("today")),
		"location_id": str(old_batch.get("location_id", "LOC_BACKSTOCK")),
		"reorder_threshold": int(old_batch.get("reorder_threshold", 20)),
		"reorder_quantity": int(old_batch.get("reorder_quantity", 100)),
	}))
	if registered_id.is_empty():
		_show_toast("REPLACEMENT LOT COULD NOT BE REGISTERED")
		return
	var received: Dictionary = _inventory.call("receive", registered_id, REPLENISH_AMOUNT,
		"Replacement for quarantined batch %s" % str(old_batch.get("batch_number", old_batch_id)),
		str(_inventory.get("today"))) as Dictionary
	if received.is_empty():
		_show_toast("REPLACEMENT RECEIPT WAS NOT ACCEPTED")
		return
	var quarantined: Dictionary = _inventory.call("deduct", old_batch_id, old_quantity,
		"quarantined", "Expiry alert; replaced with %s" % REPLACEMENT_BATCH_NUMBER,
		str(_inventory.get("today"))) as Dictionary
	if quarantined.is_empty():
		_inventory.call("deduct", registered_id, REPLENISH_AMOUNT, "correction",
			"Rollback: quarantine action was not completed", str(_inventory.get("today")))
		_show_toast("QUARANTINE ACTION WAS NOT COMPLETED")
		return
	var xp_awarded := 0
	if _career_progression != null and _career_progression.has_method("award_bonus_xp"):
		var award: Dictionary = _career_progression.call("award_bonus_xp", 25,
			"inventory_quarantine_replace", "inventory_quarantine_%s" % old_batch_id) as Dictionary
		if bool(award.get("ok", false)):
			xp_awarded = int(award.get("xp_gained", 0))
	_play_ui_sound("ui_confirm")
	_refresh_data(true)
	_show_toast("%s QUARANTINED  ·  %s RECEIVED  ·  +%d XP" % [
		str(old_batch.get("batch_number", old_batch_id)), REPLACEMENT_BATCH_NUMBER, xp_awarded])


func _next_batch_id(medicine_id: String) -> String:
	var batches: Dictionary = _inventory.get("batches") as Dictionary
	var sequence := 1
	var candidate := "BAT_%s_%03d" % [medicine_id, sequence]
	while batches.has(candidate):
		sequence += 1
		candidate = "BAT_%s_%03d" % [medicine_id, sequence]
	return candidate


func _on_monograph_pressed() -> void:
	var item: Dictionary = _catalog_by_id.get(_selected_medicine_id, {}) as Dictionary
	if item.is_empty():
		return
	var formulary: Dictionary = item.get("formulary", {}) as Dictionary
	var query := str(formulary.get("generic_name", item.get("generic_name", _selected_medicine_id)))
	monograph_requested.emit(_selected_medicine_id, query)


func _on_stock_changed(medicine_id: String) -> void:
	if _catalog_by_id.has(medicine_id):
		_refresh_data(true)
	else:
		_refresh_data(false)


func _show_toast(message: String) -> void:
	_toast_label.text = message
	_toast.visible = true
	_toast.modulate.a = 0.0 if not UiSettings.reduced_motion() else 1.0
	if _toast_tween != null and _toast_tween.is_running():
		_toast_tween.kill()
	if UiSettings.reduced_motion():
		return
	_toast_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.12)
	_toast_tween.tween_interval(1.45)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.2)
	_toast_tween.tween_callback(func() -> void:
		if is_instance_valid(_toast):
			_toast.visible = false
			_toast.modulate.a = 1.0)


func _play_ui_sound(cue_id: String) -> void:
	var audio_manager := get_node_or_null("/root/PharmacyAudio")
	if audio_manager != null and audio_manager.has_method("play_ui"):
		audio_manager.call("play_ui", cue_id)


func _contains_id(items: Array[Dictionary], medicine_id: String) -> bool:
	if medicine_id.is_empty():
		return false
	for item in items:
		if str(item.get("medicine_id", "")) == medicine_id:
			return true
	return false


func _clear_children(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func _join_nonempty(values: Array, separator: String) -> String:
	var entries: Array[String] = []
	for value in values:
		var text := str(value).strip_edges()
		if not text.is_empty():
			entries.append(text)
	return separator.join(entries)


func _make_margin(left: float, top: float, right: float, bottom: float) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", roundi(left))
	margin.add_theme_constant_override("margin_top", roundi(top))
	margin.add_theme_constant_override("margin_right", roundi(right))
	margin.add_theme_constant_override("margin_bottom", roundi(bottom))
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return margin


func _make_action_button(button_name: String, title: String, primary: bool) -> Button:
	var button := Button.new()
	button.name = button_name
	button.text = title
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 7)
	var fill := Color(COLOR_EMERALD.r, COLOR_EMERALD.g, COLOR_EMERALD.b, 0.28) if primary \
		else Color(0.025, 0.055, 0.043, 0.8)
	var edge := Color(COLOR_GOLD.r, COLOR_GOLD.g, COLOR_GOLD.b, 0.76) if primary \
		else Color(0.75, 0.84, 0.79, 0.38)
	button.add_theme_stylebox_override("normal", _flat_style(fill, edge, 9, 1, 6.0, 4.0))
	button.add_theme_stylebox_override("disabled", _flat_style(
		Color(0.08, 0.12, 0.10, 0.6), Color(0.58, 0.66, 0.61, 0.22), 9, 1, 6.0, 4.0))
	button.add_theme_stylebox_override("hover", _flat_style(
		Color(0.09, 0.20, 0.14, 0.96), Color(COLOR_GOLD.r, COLOR_GOLD.g, COLOR_GOLD.b, 0.9), 9, 1, 6.0, 4.0))
	button.add_theme_stylebox_override("focus", _flat_style(
		Color(0.09, 0.20, 0.14, 0.96), Color(COLOR_GOLD.r, COLOR_GOLD.g, COLOR_GOLD.b, 0.95), 9, 1, 6.0, 4.0))
	button.add_theme_stylebox_override("pressed", _flat_style(
		Color(0.09, 0.20, 0.14, 0.96), Color(COLOR_GOLD.r, COLOR_GOLD.g, COLOR_GOLD.b, 0.95), 9, 1, 6.0, 4.0))
	return button


func _make_label(label_name: String, value: String, font_size: int,
		color: Color, bold: bool = false) -> Label:
	var label := Label.new()
	label.name = label_name
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if bold:
		label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.2))
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.clip_text = true
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _flat_style(fill: Color, edge: Color, radius: int = 10,
		border_width: int = 1, margin_x: float = 7.0, margin_y: float = 4.0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = margin_x
	style.content_margin_right = margin_x
	style.content_margin_top = margin_y
	style.content_margin_bottom = margin_y
	style.shadow_size = 0
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.0)
	style.anti_aliasing = true
	return style
