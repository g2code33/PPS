extends CanvasLayer
## Compact subtitle/status presentation for the opening prescription encounter.
## Ordinary play keeps the pharmacy view primary; only explicitly requested
## inspection gives the physical document a larger, focused treatment.

const INK := Color(0.012, 0.025, 0.023, 0.82)
const PAPER := Color(0.94, 0.95, 0.91, 1.0)
const MUTED := Color(0.78, 0.83, 0.81, 1.0)
const GOLD := Color(0.94, 0.76, 0.30, 1.0)

var _panel: PanelContainer
var _eyebrow: Label
var _line: Label
var _hint: Label
var _time_left := 0.0


func _ready() -> void:
	layer = 7
	_build()
	visible = false


func _build() -> void:
	_panel = PanelContainer.new()
	_panel.name = "PrescriptionReceptionSubtitle"
	_panel.anchor_left = 0.0
	_panel.anchor_right = 0.0
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = 28.0
	_panel.offset_right = 510.0
	_panel.offset_top = -132.0
	_panel.offset_bottom = -32.0
	_panel.custom_minimum_size = Vector2(482.0, 100.0)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = INK
	style.border_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.78)
	style.border_width_left = 2
	style.border_width_top = 0
	style.border_width_right = 0
	style.border_width_bottom = 0
	style.set_corner_radius_all(3)
	style.content_margin_left = 15.0
	style.content_margin_right = 14.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 9.0
	_panel.add_theme_stylebox_override("panel", style)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 3)
	_panel.add_child(stack)
	_eyebrow = Label.new()
	_eyebrow.add_theme_font_size_override("font_size", 11)
	_eyebrow.add_theme_color_override("font_color", GOLD)
	_eyebrow.text = "PATIENT"
	stack.add_child(_eyebrow)
	_line = Label.new()
	_line.add_theme_font_size_override("font_size", 16)
	_line.add_theme_color_override("font_color", PAPER)
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.text = ""
	stack.add_child(_line)
	_hint = Label.new()
	_hint.add_theme_font_size_override("font_size", 12)
	_hint.add_theme_color_override("font_color", MUTED)
	_hint.text = ""
	stack.add_child(_hint)
	add_child(_panel)


func show_line(speaker: String, text: String, hint: String = "",
		duration: float = 5.0) -> void:
	if _line == null:
		return
	_eyebrow.text = speaker.strip_edges().to_upper()
	_line.text = text.strip_edges()
	_hint.text = hint.strip_edges()
	_time_left = maxf(0.0, duration)
	visible = true


func show_status(text: String, hint: String = "", duration: float = 4.0) -> void:
	show_line("PRESCRIPTION", text, hint, duration)


func show_inspection() -> void:
	show_line("DOCUMENT INSPECTION", "Prescription received — ready for assessment.",
		"Drag to turn  ·  +/- zoom  ·  E or Esc to close", 0.0)


func _process(delta: float) -> void:
	if _time_left <= 0.0:
		return
	_time_left -= delta
	if _time_left <= 0.0:
		visible = false
