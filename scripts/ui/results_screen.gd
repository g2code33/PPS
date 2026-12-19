extends CanvasLayer
## Assessment results — the post-encounter debrief.
##
## Input: set_assessment() with the dict the assessment engine produces
## (schema_version 1, rubric_id pp_wf_rubric_v1). This screen renders only —
## it recomputes nothing and decides nothing.
##
## Reduced motion is honoured by simply not animating; there are no animations
## today, and none should be added here.

signal closed()

const SCENARIO_SELECT := "res://scenes/ui/scenario_select.tscn"
const MAIN_MENU := "res://scenes/ui/main_menu.tscn"
var _assessment: Dictionary = {}

@onready var _panel: PanelContainer = $Panel
@onready var _scrim: ColorRect = $Scrim
@onready var _kit: Node = $AudioKit
@onready var _score: Label = $Panel/Margin/Column/Header/ScoreBlock/Score
@onready var _caption: Label = $Panel/Margin/Column/Header/TitleBlock/ScenarioCaption
@onready var _safety_banner: PanelContainer = $Panel/Margin/Column/SafetyBanner
@onready var _well_list: VBoxContainer = $Panel/Margin/Column/Scroll/Body/WellList
@onready var _missed_list: VBoxContainer = $Panel/Margin/Column/Scroll/Body/MissedList
@onready var _areas_list: VBoxContainer = $Panel/Margin/Column/Scroll/Body/AreasList

func _ready() -> void:
	_panel.visible = false
	_scrim.visible = false


func set_context(scenario_id: String, mode: String, level: String) -> void:
	_caption.text = "%s · %s · %s" % [scenario_id, mode.capitalize(), level.capitalize()]


func set_assessment(assessment: Dictionary) -> void:
	_assessment = assessment
	_fill_from(assessment)


func open() -> void:
	if _assessment.is_empty():
		push_warning("results_screen: opened without an assessment; nothing to show")
	_panel.visible = true
	_scrim.visible = true
	$Panel/Margin/Column/Footer/Again.grab_focus()
	if _kit != null:
		var capped := bool((_assessment.get("score", {}) as Dictionary).get("safety_capped", false))
		_kit.call("play", "ui_safety" if capped else "ui_notice")


func close() -> void:
	_panel.visible = false
	_scrim.visible = false
	closed.emit()


func _fill_from(assessment: Dictionary) -> void:
	var score: Dictionary = assessment.get("score", {})
	var value = score.get("score", null)
	_score.text = str(int(round(float(value)))) if value != null else "—"

	var capped := bool(score.get("safety_capped", false))
	_safety_banner.visible = capped
	_score.add_theme_color_override("font_color",
		Color(0.71, 0.2, 0.2, 1) if capped else Color(0.059, 0.42, 0.31, 1))

	var feedback: Dictionary = assessment.get("feedback", {})
	var muted := Color(0.31, 0.357, 0.384, 1)

	_clear(_well_list)
	for item in feedback.get("did_well", []):
		var tick_green := Color(0.059, 0.42, 0.31, 1)
		_well_list.add_child(_line("✓  %s" % str(item.get("text", "")), tick_green, 13))
	if _well_list.get_child_count() == 0:
		_well_list.add_child(_line("Nothing recordable this time — start small.", muted, 13))

	_clear(_missed_list)
	for item in feedback.get("missed", []):
		_missed_list.add_child(_missed_block(item))
	if _missed_list.get_child_count() == 0:
		var green := Color(0.059, 0.42, 0.31, 1)
		_missed_list.add_child(_line("Nothing missed. Enjoy this page — you earned it.",
			green, 13))

	_clear(_areas_list)
	for area in feedback.get("improvement_areas", []):
		var ink := Color(0.122, 0.149, 0.165, 1)
		_areas_list.add_child(_line("•  %s" % str(area).replace("_", " "), ink, 13))
	if _areas_list.get_child_count() == 0:
		_areas_list.add_child(_line("No weak area below 70 — keep practising broadly.",
			muted, 13))


func _clear(container: Container) -> void:
	for child in container.get_children():
		child.queue_free()


func _line(text: String, color: Color, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _missed_block(item: Dictionary) -> VBoxContainer:
	var block := VBoxContainer.new()
	block.add_theme_constant_override("separation", 2)

	var what := _line("✗  %s" % str(item.get("what", "")), Color(0.788, 0.471, 0.055, 1), 13)
	block.add_child(what)

	var why := str(item.get("why_it_matters", ""))
	if why != "":
		block.add_child(_line("   Why it matters: %s" % why, Color(0.31, 0.357, 0.384, 1), 12))

	var correct := str(item.get("correct_approach", ""))
	if correct != "":
		block.add_child(_line("   What good looks like: %s" % correct, Color(0.122, 0.149, 0.165, 1), 12))

	var refs: Array = item.get("references", [])
	if not refs.is_empty():
		block.add_child(_line("   References: %s" % ", ".join(refs), Color(0.31, 0.357, 0.384, 1), 11))
	return block


func _on_again_pressed() -> void:
	get_tree().change_scene_to_file(SCENARIO_SELECT)


func _on_return_pressed() -> void:
	get_tree().change_scene_to_file(MAIN_MENU)
