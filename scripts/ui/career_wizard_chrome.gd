extends Control
class_name CareerWizardChrome
## Shared lightweight frame for each NEW GAME step: PPS wordmark, connected
## progress ribbon, page surface and a live dossier that yields on compact widths.

const GOLD := Color("#E0BA42")
const EMERALD := Color("#21B873")
const PAPER := Color("#F1F4EF")
const MUTED := Color("#9AAFA4")
const ThemeFactory := preload("res://scripts/ui/pps_ui_theme.gd")
const PROGRESS_SCRIPT := preload("res://scripts/ui/career_wizard_progress.gd")
const DOSSIER_SCRIPT := preload("res://scripts/ui/career_contract_dossier.gd")

var active_step := 1
var contract_data: Dictionary = {}
var show_page_surface := true
var dim_backdrop := 0.48
var dossier_width := 460.0

var page_content: VBoxContainer
var dossier: Control
var progress_ribbon: Control
var page_panel: PanelContainer
var footer_hint: Label
var _step_badge: Label
var _wordmark: Label
var _subtitle: Label
var _step_caption: Label
var _scrim: ColorRect
var _arc_backdrop: Control


func _ready() -> void:
	name = "CareerWizardChrome"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_scrim()
	_build_arc_backdrop()
	_build_brand_header()
	_build_progress()
	_build_page_panel()
	_build_dossier()
	_build_footer_hint()
	resized.connect(_layout)
	_layout()
	if not contract_data.is_empty():
		dossier.call("set_contract", contract_data)
	set_active_step(active_step)


func set_active_step(step_number: int) -> void:
	active_step = clampi(step_number, 1, 5)
	if is_instance_valid(progress_ribbon):
		progress_ribbon.call("set_active_step", active_step)
	if is_instance_valid(_step_badge):
		_step_badge.text = "STEP %02d  /  05" % active_step
	if is_instance_valid(_step_caption):
		_step_caption.text = _header_step_copy(active_step)


func set_contract(values: Dictionary) -> void:
	contract_data = values.duplicate(true)
	if is_instance_valid(dossier):
		dossier.call("set_contract", contract_data)


func page_rect() -> Rect2:
	if not is_instance_valid(page_panel):
		return Rect2()
	return Rect2(page_panel.position, page_panel.size)


func _build_scrim() -> void:
	_scrim = ColorRect.new()
	_scrim.name = "BackdropScrim"
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim.color = Color(0.006, 0.016, 0.012, clampf(dim_backdrop, 0.0, 0.85))
	_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_scrim)


func _build_arc_backdrop() -> void:
	_arc_backdrop = ThemeFactory.FFXVIArcBackdrop.new() as Control
	_arc_backdrop.name = "FFXVIArcBackdrop"
	_arc_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_arc_backdrop.overlay_color = Color(0.0, 0.0, 0.0, 0.0)
	_arc_backdrop.curve_color = Color(0.86, 0.91, 0.88, 0.07)
	_arc_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_arc_backdrop)


func _build_brand_header() -> void:
	_wordmark = _label("P   P   S", 18, Color("#F2EFE9"))
	_wordmark.name = "PPSWordmark"
	_wordmark.position = Vector2(48.0, 22.0)
	_wordmark.size = Vector2(140.0, 28.0)
	_wordmark.add_theme_font_size_override("font_size", 18)
	_wordmark.add_theme_constant_override("letter_spacing", 2)
	add_child(_wordmark)

	var practice := _label("THE PRACTICE", 9, GOLD)
	practice.name = "PPSBrandPractice"
	practice.position = Vector2(205.0, 28.0)
	practice.size = Vector2(150.0, 18.0)
	practice.add_theme_constant_override("letter_spacing", 2)
	add_child(practice)

	_subtitle = _label("GHANAIAN COMMUNITY PHARMACY SIMULATION", 8, MUTED)
	_subtitle.name = "BrandSubtitle"
	_subtitle.position = Vector2(49.0, 51.0)
	_subtitle.size = Vector2(410.0, 14.0)
	_subtitle.add_theme_constant_override("letter_spacing", 1)
	add_child(_subtitle)

	_step_caption = _label(_header_step_copy(active_step), 9, EMERALD)
	_step_caption.name = "WizardHeaderCaption"
	_step_caption.position = Vector2(48.0, 77.0)
	_step_caption.size = Vector2(520.0, 16.0)
	add_child(_step_caption)

	_step_badge = _label("STEP %02d  /  05" % active_step, 9, GOLD)
	_step_badge.name = "StepCounter"
	_step_badge.anchor_left = 1.0
	_step_badge.anchor_right = 1.0
	_step_badge.anchor_top = 0.0
	_step_badge.anchor_bottom = 0.0
	_step_badge.offset_left = -210.0
	_step_badge.offset_right = -48.0
	_step_badge.offset_top = 37.0
	_step_badge.offset_bottom = 56.0
	_step_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_step_badge.custom_minimum_size = Vector2(162.0, 19.0)
	add_child(_step_badge)


func _build_progress() -> void:
	progress_ribbon = PROGRESS_SCRIPT.new()
	progress_ribbon.name = "CareerProgressRibbon"
	progress_ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(progress_ribbon)


func _build_page_panel() -> void:
	page_panel = PanelContainer.new()
	page_panel.name = "WizardPagePanel"
	page_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page_panel.add_theme_stylebox_override("panel", _panel_style())
	add_child(page_panel)
	page_content = VBoxContainer.new()
	page_content.name = "WizardPageContent"
	page_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page_content.add_theme_constant_override("separation", 9)
	page_content.mouse_filter = Control.MOUSE_FILTER_PASS
	page_panel.add_child(page_content)


func _build_dossier() -> void:
	dossier = DOSSIER_SCRIPT.new()
	dossier.name = "CareerContractDossier"
	dossier.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dossier)


func _build_footer_hint() -> void:
	footer_hint = _label("[ENTER] CONTINUE     [ESC] BACK     [TAB] NAVIGATE", 8, MUTED)
	footer_hint.name = "WizardFooterHint"
	footer_hint.anchor_left = 0.0
	footer_hint.anchor_right = 1.0
	footer_hint.anchor_top = 1.0
	footer_hint.anchor_bottom = 1.0
	footer_hint.offset_left = 48.0
	footer_hint.offset_right = -48.0
	footer_hint.offset_top = -31.0
	footer_hint.offset_bottom = -12.0
	footer_hint.custom_minimum_size = Vector2(400.0, 19.0)
	add_child(footer_hint)


func _layout() -> void:
	if not is_instance_valid(progress_ribbon) or not is_instance_valid(page_panel) \
			or not is_instance_valid(dossier):
		return
	var width := size.x
	var height := size.y
	var compact := width < 960.0
	var side_margin := 24.0 if compact else 48.0
	var actual_dossier_width := 0.0 if compact else (
		dossier_width if width >= 1120.0 else minf(dossier_width, maxf(439.0, width * 0.40)))
	var panel_gap := 16.0
	var main_top := 190.0 if height >= 650.0 else 166.0
	var footer_reserve := 60.0
	var main_height := maxf(360.0, height - main_top - footer_reserve)
	var dossier_left := width - side_margin - actual_dossier_width
	var page_width := maxf(1.0, width - side_margin * 2.0) if compact else maxf(
		410.0, dossier_left - panel_gap - side_margin)
	page_panel.position = Vector2(side_margin, main_top)
	page_panel.size = Vector2(page_width, main_height)
	dossier.custom_minimum_size.x = actual_dossier_width
	dossier.position = Vector2(dossier_left, main_top)
	dossier.size = Vector2(actual_dossier_width, main_height)
	dossier.visible = not compact
	progress_ribbon.position = Vector2(side_margin, 107.0 if height >= 650.0 else 92.0)
	progress_ribbon.size = Vector2(maxf(320.0, width - side_margin * 2.0), 58.0)
	if is_instance_valid(_step_badge):
		_step_badge.offset_left = -210.0
		_step_badge.offset_right = -side_margin
		_step_badge.offset_top = 37.0
		_step_badge.offset_bottom = 56.0


func _header_step_copy(step_number: int) -> String:
	var copy := [
		"CAREER CONTRACT  ·  CHOOSE MODE & NAME YOUR SLOT",
		"CAREER CONTRACT  ·  SET PHARMACIST IDENTITY",
		"CAREER CONTRACT  ·  SELECT CLINICAL DIFFICULTY",
		"CAREER CONTRACT  ·  CHOOSE A DISPENSARY",
		"CAREER CONTRACT  ·  REVIEW AND START YOUR SHIFT",
	]
	return str(copy[clampi(step_number - 1, 0, copy.size() - 1)])


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#0B0D0C", 0.91)
	style.border_color = Color(EMERALD.r, EMERALD.g, EMERALD.b, 0.38)
	style.set_border_width_all(1)
	style.border_width_top = 1
	style.set_corner_radius_all(5)
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 16.0
	style.content_margin_bottom = 16.0
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.0)
	style.shadow_size = 0
	style.anti_aliasing = true
	return style


func _label(text_value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.custom_minimum_size.x = 1.0
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
