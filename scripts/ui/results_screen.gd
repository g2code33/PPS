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

const SETUP := "res://scenes/ui/character_select.tscn"
const MAIN_MENU := "res://scenes/ui/main_menu.tscn"
const ConfirmActionModalScript := preload("res://scripts/ui/confirm_action_modal.gd")
const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")
const ThemeFactory := preload("res://scripts/ui/pps_ui_theme.gd")
var _assessment: Dictionary = {}
var _confirmation: Control

@onready var _panel: PanelContainer = $Panel
@onready var _scrim: ColorRect = $Scrim
@onready var _kit: Node = $AudioKit
@onready var _score: Label = $Panel/Margin/Column/Header/ScoreBlock/Score
@onready var _caption: Label = $Panel/Margin/Column/Header/TitleBlock/ScenarioCaption
@onready var _safety_banner: PanelContainer = $Panel/Margin/Column/SafetyBanner
@onready var _well_list: VBoxContainer = $Panel/Margin/Column/Scroll/Body/WellList
@onready var _missed_list: VBoxContainer = $Panel/Margin/Column/Scroll/Body/MissedList
@onready var _areas_list: VBoxContainer = $Panel/Margin/Column/Scroll/Body/AreasList
@onready var _career_line: Label = $Panel/Margin/Column/CareerSummary/CareerLine
@onready var _rank_progress: ProgressBar = $Panel/Margin/Column/CareerSummary/RankProgress
@onready var _career_events: Label = $Panel/Margin/Column/CareerSummary/CareerEvents

func _ready() -> void:
	MenuStyle.apply(self)
	MenuStyle.style_scrim(_scrim, 0.84)
	MenuStyle.style_panel(_safety_banner, "coral")
	_caption.add_theme_color_override("font_color", MenuStyle.MUTED)
	$Panel/Margin/Column/Header/ScoreBlock/ScoreOf.add_theme_color_override(
		"font_color", MenuStyle.MUTED)
	_career_line.add_theme_color_override("font_color", ThemeFactory.COL_GOLD)
	_career_events.add_theme_color_override("font_color", ThemeFactory.COL_EMERALD)
	$Panel/Margin/Column/Disclaimer.add_theme_color_override("font_color", MenuStyle.MUTED)
	_panel.visible = false
	_scrim.visible = false


func set_context(scenario_id: String, mode: String, level: String) -> void:
	_caption.text = "%s · %s · %s" % [scenario_id, mode.capitalize(), level.capitalize()]


func set_assessment(assessment: Dictionary) -> void:
	_assessment = assessment
	_fill_from(assessment)


## Presentation-only hook. `result` and `snapshot` come from CareerProgression.record_encounter.
func set_progression_result(result: Dictionary, snapshot: Dictionary) -> void:
	if _career_line == null or _rank_progress == null or _career_events == null: return
	if result.is_empty() or snapshot.is_empty():
		_career_line.text = "Career progress unavailable for this session."
		_rank_progress.value = 0
		_career_events.text = ""
		return
	if bool(result.get("sandbox", false)):
		_career_line.text = "SANDBOX · No career credit earned."
		_rank_progress.value = 0
		_career_events.text = ""
		return
	var rank_id := str(snapshot.get("rank_id", "pharmacy_student"))
	var xp := int(snapshot.get("clinical_xp", 0))
	var rank_data := _rank_definitions()
	var next_xp := xp
	var next_label := "Top rank"
	for i in range(rank_data.size()):
		if str(rank_data[i].get("rank_id", "")) == rank_id and i + 1 < rank_data.size():
			next_xp = int(rank_data[i + 1].get("minimum_xp", xp))
			next_label = str(rank_data[i + 1].get("label", "next rank"))
			break
	var gained := int(result.get("xp_gained", 0))
	var rating := float(snapshot.get("safety_rating", 0.0))
	var streak := int(snapshot.get("zero_harm_streak", 0))
	_career_line.text = "%s · +%d Clinical XP · Safety & Accuracy %.0f%% · Zero-harm streak %d" % [rank_id.replace("_", " ").capitalize(), gained, rating, streak]
	_rank_progress.value = 100.0 if next_xp <= 0 else clampf(float(xp) / float(next_xp) * 100.0, 0.0, 100.0)
	_rank_progress.tooltip_text = "%d / %d XP toward %s (safety and competencies also gate promotion)" % [xp, next_xp, next_label]
	var events: Array[String] = []
	if not str(result.get("rank_promoted", "")).is_empty(): events.append("Promoted: " + str(result.rank_promoted).replace("_", " ").capitalize())
	for unlock_id in result.get("new_unlocks", []): events.append("Unlocked: " + str(unlock_id).replace("_", " "))
	for event in result.get("competency_levels_gained", []): events.append("Competency: " + str(event))
	_career_events.text = "  ·  ".join(events)

func _rank_definitions() -> Array:
	var f := FileAccess.open("res://data/progression/career_ranks.json", FileAccess.READ)
	if f == null: return []
	var parsed = JSON.parse_string(f.get_as_text())
	return parsed.get("ranks", []) if typeof(parsed) == TYPE_DICTIONARY else []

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
		ThemeFactory.COL_CORAL if capped else ThemeFactory.COL_EMERALD)

	var feedback: Dictionary = assessment.get("feedback", {})
	var muted := MenuStyle.MUTED

	_clear(_well_list)
	for item in feedback.get("did_well", []):
		_well_list.add_child(_line("✓  %s" % str(item.get("text", "")),
			ThemeFactory.COL_EMERALD, 13))
	if _well_list.get_child_count() == 0:
		_well_list.add_child(_line("Nothing recordable this time — start small.", muted, 13))

	_clear(_missed_list)
	for item in feedback.get("missed", []):
		_missed_list.add_child(_missed_block(item))
	if _missed_list.get_child_count() == 0:
		_missed_list.add_child(_line("Nothing missed. Enjoy this page — you earned it.",
			ThemeFactory.COL_EMERALD, 13))

	_clear(_areas_list)
	for area in feedback.get("improvement_areas", []):
		_areas_list.add_child(_line("•  %s" % str(area).replace("_", " "),
			MenuStyle.PAPER, 13))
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

	var what := _line("✗  %s" % str(item.get("what", "")), ThemeFactory.COL_GOLD, 13)
	block.add_child(what)

	var why := str(item.get("why_it_matters", ""))
	if why != "":
		block.add_child(_line("   Why it matters: %s" % why, MenuStyle.MUTED, 12))

	var correct := str(item.get("correct_approach", ""))
	if correct != "":
		block.add_child(_line("   What good looks like: %s" % correct, MenuStyle.PAPER, 12))

	var refs: Array = item.get("references", [])
	if not refs.is_empty():
		block.add_child(_line("   References: %s" % ", ".join(refs), MenuStyle.MUTED, 11))
	return block


func _on_again_pressed() -> void:
	get_tree().change_scene_to_file(SETUP)


func _on_return_pressed() -> void:
	if is_instance_valid(_confirmation) and _confirmation.has_method("is_open") \
			and bool(_confirmation.call("is_open")):
		return
	_confirmation = ConfirmActionModalScript.present(self,
		"RETURN TO MAIN MENU?", "Leave this encounter and return to the duty desk?",
		"WARNING · THIS RESULTS SCREEN WILL CLOSE", "gold", "RETURN TO MENU", "gold",
		Callable(self, "_confirm_return_to_main_menu"))


func _confirm_return_to_main_menu() -> void:
	get_tree().change_scene_to_file(MAIN_MENU)
