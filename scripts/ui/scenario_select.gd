extends Control
## Step 3 of the practice flow: scenario selection.
##
## Rows are built at runtime from res://data/learning/scenarios/lern_*.json.
## The clinical content stays in the data package; this screen shows title,
## objectives and the mode/level badge only.
##
## What "Begin practice" does today: persists mode/level/scenario_id to
## user://pps_encounter.cfg and opens the pharmacy. Nothing in the runtime
## consumes that file yet — encounter wiring is a later phase, and the file is
## the agreed handoff point. Documented in the production report.

const BACK := "res://scenes/ui/level_select.tscn"
const PLAY := "res://scenes/gameplay/pharmacy_play.tscn"
const SCENARIOS_DIR := "res://data/learning/scenarios/"
const ENC_CFG := "user://pps_encounter.cfg"

const UiSettings := preload("res://scripts/ui/ui_settings.gd")
const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")

var _mode := ""
var _level := ""

@onready var _kit: Node = $AudioKit
@onready var _rows: VBoxContainer = $SafeArea/Column/Scroll/Rows
@onready var _empty: Label = $SafeArea/Column/EmptyState
@onready var _summary: Label = $SafeArea/Column/Header/TitleBlock/ModeSummary

func _ready() -> void:
	UiSettings.apply_ui_scale(get_tree())
	MenuStyle.apply(self)
	var cfg := ConfigFile.new()
	if cfg.load(ENC_CFG) == OK:
		_mode = str(cfg.get_value("encounter", "mode", ""))
		_level = str(cfg.get_value("encounter", "level", ""))
	_summary.text = _summary_text()
	_build_rows()
	MenuStyle.fade_in(self)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_on_back_pressed()


func _summary_text() -> String:
	if _mode == "" or _level == "":
		return "Showing all encounters (selection not saved)."
	return "%s · %s" % [_mode.capitalize(), _level.capitalize()]


func _build_rows() -> void:
	for child in _rows.get_children():
		child.queue_free()
	var dir := DirAccess.open(SCENARIOS_DIR)
	if dir == null:
		push_warning("scenario_select: cannot open %s" % SCENARIOS_DIR)
		_empty.visible = true
		return
	var shown := 0
	for file_name in dir.get_files():
		if not file_name.begins_with("lern_") or not file_name.ends_with(".json"):
			continue
		var scenario := _load_scenario(SCENARIOS_DIR + file_name)
		if scenario.is_empty():
			continue
		if _mode != "" and str(scenario.get("mode", "")) != _mode:
			continue
		if _level != "" and str(scenario.get("student_level", "")) != _level:
			continue
		_add_row(scenario)
		shown += 1
	_empty.visible = shown == 0


func _load_scenario(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed


func _add_row(scenario: Dictionary) -> void:
	var card := PanelContainer.new()
	MenuStyle.style_panel(card)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	card.add_child(vbox)

	var title := Label.new()
	title.text = str(scenario.get("title", scenario.get("scenario_id", "Untitled encounter")))
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", MenuStyle.GOLD)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(title)

	var meta := Label.new()
	var level_text := str(scenario.get("student_level", "?")).capitalize()
	var mode_text := str(scenario.get("mode", "?")).capitalize()
	meta.text = "%s · %s" % [level_text, mode_text]
	meta.add_theme_font_size_override("font_size", 12)
	meta.add_theme_color_override("font_color", MenuStyle.MUTED)
	vbox.add_child(meta)

	var objectives := (scenario.get("learning_objectives", []) as Array).slice(0, 3)
	for objective in objectives:
		var line := Label.new()
		line.text = "•  %s" % str(objective)
		line.add_theme_font_size_override("font_size", 13)
		line.add_theme_color_override("font_color", MenuStyle.PAPER)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vbox.add_child(line)

	var begin := Button.new()
	begin.custom_minimum_size = Vector2(0, 44)
	begin.text = "Begin this encounter"
	MenuStyle.style_button(begin, true)
	begin.pressed.connect(_begin.bind(str(scenario.get("scenario_id", ""))))
	vbox.add_child(begin)
	_rows.add_child(card)


func _begin(scenario_id: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(ENC_CFG)
	cfg.set_value("encounter", "scenario_id", scenario_id)
	if cfg.save(ENC_CFG) != OK:
		push_warning("scenario_select: could not persist selection to %s" % ENC_CFG)
	if _kit != null:
		_kit.call("play", "ui_confirm")
	await MenuStyle.transition_to(get_tree(), PLAY)


func _on_back_pressed() -> void:
	if _kit != null:
		_kit.call("play", "ui_back")
	await MenuStyle.transition_to(get_tree(), BACK)
