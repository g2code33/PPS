extends Control
## Step 3 of the practice flow: scenario selection.
##
## Case files are built from res://data/learning/scenarios/lern_*.json.
## Selecting a case saves the handoff and opens the pharmacy.

const BACK := "res://scenes/ui/level_select.tscn"
const PLAY := "res://scenes/gameplay/pharmacy_play.tscn"
const SCENARIOS_DIR := "res://data/learning/scenarios/"
const ENC_CFG := "user://pps_encounter.cfg"

const UiSettings := preload("res://scripts/ui/ui_settings.gd")
const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")
const CareerProgressionScript := preload("res://scripts/progression/career_progression.gd")

var _career = null
var _sandbox_override := false
var _mode := ""
var _level := ""

@onready var _kit: Node = $AudioKit
@onready var _rows: GridContainer = $SafeArea/Column/Scroll/CardCenter/Rows
@onready var _empty: Label = $SafeArea/Column/EmptyState
@onready var _summary: Label = $SafeArea/Column/Header/TitleBlock/ModeSummary


func _ready() -> void:
	_career = CareerProgressionScript.new()
	UiSettings.apply_ui_scale(get_tree())
	MenuStyle.apply(self)
	var cfg := ConfigFile.new()
	if cfg.load(ENC_CFG) == OK:
		_mode = str(cfg.get_value("encounter", "mode", ""))
		_level = str(cfg.get_value("encounter", "level", ""))
	_summary.text = _summary_text()
	var sandbox: CheckButton = get_node_or_null("SafeArea/Column/SandboxOverride")
	if sandbox != null:
		sandbox.toggled.connect(_on_sandbox_toggled)
	_build_rows()
	MenuStyle.fade_in(self)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		if _kit != null:
			_kit.call("play", "ui_back")
		_on_back_pressed()


func _on_sandbox_toggled(enabled: bool) -> void:
	_sandbox_override = enabled
	_build_rows()

func _summary_text() -> String:
	if _mode == "" or _level == "":
		return "ALL PRACTICE CASES"
	return "%s PRACTICE  ·  %s LEVEL" % [_mode.to_upper(), _level.to_upper()]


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
	if shown == 0:
		$SafeArea/Column/Header/Back.grab_focus()


func _load_scenario(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed


func _add_row(scenario: Dictionary) -> void:
	var first_case := _rows.get_child_count() == 0
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(280, 246)
	MenuStyle.style_panel(card)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 7)
	card.add_child(vbox)

	var kicker := Label.new()
	kicker.text = "CASE FILE"
	kicker.add_theme_font_size_override("font_size", 11)
	kicker.add_theme_color_override("font_color", MenuStyle.MUTED)
	vbox.add_child(kicker)

	var title := Label.new()
	title.text = str(scenario.get("title", scenario.get("scenario_id", "Untitled encounter")))
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", MenuStyle.GOLD)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size = Vector2(0, 48)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var level_text := str(scenario.get("student_level", "?")).capitalize()
	var mode_text := str(scenario.get("mode", "?")).capitalize()
	var meta := Label.new()
	meta.text = "%s  ·  %s" % [level_text.to_upper(), mode_text.to_upper()]
	meta.add_theme_font_size_override("font_size", 11)
	meta.add_theme_color_override("font_color", MenuStyle.MUTED)
	vbox.add_child(meta)

	var start: Dictionary = scenario.get("starting_conditions", {})
	var brief := str(start.get("arrival", ""))
	if brief == "":
		var objectives: Array = scenario.get("learning_objectives", [])
		brief = str(objectives[0]) if not objectives.is_empty() else "Step into the pharmacy and assess the encounter."
	var brief_label := Label.new()
	brief_label.text = brief
	brief_label.add_theme_font_size_override("font_size", 13)
	brief_label.add_theme_color_override("font_color", MenuStyle.PAPER)
	brief_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	brief_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(brief_label)

	var scenario_id := str(scenario.get("scenario_id", ""))
	var unlocked := bool(_career.call("can_access", scenario_id, false))
	if not unlocked:
		var locked := Label.new()
		locked.name = "LockRequirement"
		locked.text = "SANDBOX ONLY" if _sandbox_override else str(_career.call("access_requirement", scenario_id))
		locked.add_theme_font_size_override("font_size", 11)
		locked.add_theme_color_override("font_color", MenuStyle.GOLD if _sandbox_override else MenuStyle.MUTED)
		locked.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vbox.add_child(locked)

	var begin := Button.new()
	begin.name = "BeginCase"
	begin.custom_minimum_size = Vector2(0, 46)
	begin.text = "BEGIN CASE" if unlocked else "PRACTISE · NO CAREER CREDIT"
	begin.disabled = not unlocked and not _sandbox_override
	MenuStyle.style_button(begin, true, _kit)
	begin.pressed.connect(_begin.bind(scenario_id))
	vbox.add_child(begin)
	_rows.add_child(card)
	if first_case:
		begin.grab_focus()


func _begin(scenario_id: String) -> void:
	if not bool(_career.call("can_access", scenario_id, _sandbox_override)):
		_status_locked(scenario_id)
		return
	var cfg := ConfigFile.new()
	cfg.load(ENC_CFG)
	cfg.set_value("encounter", "scenario_id", scenario_id)
	cfg.set_value("encounter", "sandbox_override", _sandbox_override)
	if cfg.save(ENC_CFG) != OK:
		push_warning("scenario_select: could not persist selection to %s" % ENC_CFG)
	await MenuStyle.transition_to(get_tree(), PLAY)


func _status_locked(scenario_id: String) -> void:
	push_warning("scenario_select: access denied: %s" % str(_career.call("access_requirement", scenario_id)))
	_build_rows()

func _on_back_pressed() -> void:
	await MenuStyle.transition_to(get_tree(), BACK)
