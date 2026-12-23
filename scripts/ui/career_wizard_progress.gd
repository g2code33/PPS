extends Control
class_name CareerWizardProgress
## Compact six-step career contract ribbon. The conduit is drawn once in _draw();
## marker controls stay light and readable on Compatibility / Intel HD hardware.

const GOLD := Color("#E0BA42")
const EMERALD := Color("#21B873")
const PAPER := Color("#F2F5EF")
const MUTED := Color("#90A49A")
const INK := Color("#082319")
const STEP_NAMES := ["MODE", "SLOT", "PROFILE", "DIFFICULTY", "FACILITY", "LAUNCH"]

var active_step := 1
var _step_nodes: Array[PanelContainer] = []
var _step_numbers: Array[Label] = []
var _step_labels: Array[Label] = []
var _ribbon: HBoxContainer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(690.0, 56.0)
	_ribbon = HBoxContainer.new()
	_ribbon.name = "StepNodes"
	_ribbon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ribbon.add_theme_constant_override("separation", 0)
	_ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ribbon)
	_build_nodes()
	resized.connect(queue_redraw)
	_refresh_nodes()
	queue_redraw()


func _build_nodes() -> void:
	_step_nodes.clear()
	_step_numbers.clear()
	_step_labels.clear()
	for index in range(STEP_NAMES.size()):
		var item := VBoxContainer.new()
		item.name = "Step_%02d" % (index + 1)
		item.custom_minimum_size.x = 96.0
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item.alignment = BoxContainer.ALIGNMENT_BEGIN
		item.add_theme_constant_override("separation", 2)
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ribbon.add_child(item)

		var marker := PanelContainer.new()
		marker.name = "Node"
		marker.custom_minimum_size = Vector2(28.0, 28.0)
		marker.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		marker.add_theme_stylebox_override("panel", _marker_style(index + 1))
		marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.add_child(marker)
		var number := Label.new()
		number.name = "Number"
		number.text = "%02d" % (index + 1)
		number.custom_minimum_size = Vector2(28.0, 24.0)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		number.autowrap_mode = TextServer.AUTOWRAP_OFF
		number.add_theme_font_size_override("font_size", 8)
		number.add_theme_color_override("font_color", PAPER)
		number.mouse_filter = Control.MOUSE_FILTER_IGNORE
		marker.add_child(number)
		_step_nodes.append(marker)
		_step_numbers.append(number)

		var caption := Label.new()
		caption.name = "Caption"
		caption.text = STEP_NAMES[index]
		caption.custom_minimum_size = Vector2(72.0, 14.0)
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.autowrap_mode = TextServer.AUTOWRAP_OFF
		caption.clip_text = true
		caption.add_theme_font_size_override("font_size", 7)
		caption.add_theme_constant_override("font_spacing", 1)
		caption.add_theme_color_override("font_color", MUTED)
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.add_child(caption)
		_step_labels.append(caption)


func set_active_step(step_number: int) -> void:
	active_step = clampi(step_number, 1, STEP_NAMES.size())
	if not is_instance_valid(_ribbon):
		return
	_refresh_nodes()
	queue_redraw()


func _refresh_nodes() -> void:
	for index in range(_step_nodes.size()):
		var step_number := index + 1
		var completed := step_number < active_step
		var active := step_number == active_step
		_step_nodes[index].add_theme_stylebox_override("panel", _marker_style(step_number))
		_step_numbers[index].text = "✓" if completed else "%02d" % step_number
		_step_numbers[index].add_theme_color_override("font_color",
			INK if active else (PAPER if completed else MUTED))
		_step_labels[index].add_theme_color_override("font_color",
			GOLD if active else (EMERALD if completed else MUTED))


func _marker_style(step_number: int) -> StyleBoxFlat:
	var completed := step_number < active_step
	var active := step_number == active_step
	var style := StyleBoxFlat.new()
	style.bg_color = GOLD if active else (
		Color(EMERALD.r, EMERALD.g, EMERALD.b, 0.20) if completed else Color(0.02, 0.055, 0.042, 0.94))
	style.border_color = GOLD if active else (
		Color(EMERALD.r, EMERALD.g, EMERALD.b, 0.84) if completed else Color(0.46, 0.59, 0.51, 0.48))
	style.set_border_width_all(1 if not active else 2)
	style.set_corner_radius_all(14)
	style.content_margin_left = 0.0
	style.content_margin_right = 0.0
	style.content_margin_top = 0.0
	style.content_margin_bottom = 0.0
	style.anti_aliasing = true
	if active:
		style.shadow_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.22)
		style.shadow_size = 5
	return style


func _draw() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var left := size.x / float(STEP_NAMES.size()) * 0.5
	var right := size.x - left
	var conduit_y := 14.0
	draw_line(Vector2(left, conduit_y), Vector2(right, conduit_y),
		Color(0.52, 0.64, 0.56, 0.32), 2.0, true)
	if active_step <= 1:
		return
	var progress_end := left + (right - left) * float(active_step - 1) \
		/ float(STEP_NAMES.size() - 1)
	var span := progress_end - left
	# Completed conduit is emerald only; the active step is identified by its
	# gold node and 4×34 selection pill, never by a horizontal yellow rule.
	draw_line(Vector2(left, conduit_y), Vector2(left + span, conduit_y),
		Color(EMERALD.r, EMERALD.g, EMERALD.b, 0.88), 2.4, true)
