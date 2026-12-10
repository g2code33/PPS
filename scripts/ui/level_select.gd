extends Control
## Step 2 of the practice flow: competency level.
##
## Card summaries reflect the configurable profiles in data/learning/levels.json.

const BACK := "res://scenes/ui/learning_mode.tscn"
const SCENARIO_SELECT := "res://scenes/ui/scenario_select.tscn"
const ENC_CFG := "user://pps_encounter.cfg"

const UiSettings := preload("res://scripts/ui/ui_settings.gd")
const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")

@onready var _kit: Node = $AudioKit


func _ready() -> void:
	UiSettings.apply_ui_scale(get_tree())
	MenuStyle.apply(self)
	$SafeArea/Column/Cards/FoundationCard/VBox/Select.pressed.connect(_select.bind("foundation"))
	$SafeArea/Column/Cards/IntermediateCard/VBox/Select.pressed.connect(_select.bind("intermediate"))
	$SafeArea/Column/Cards/AdvancedCard/VBox/Select.pressed.connect(_select.bind("advanced"))
	$SafeArea/Column/Cards/FoundationCard/VBox/Select.grab_focus()
	MenuStyle.fade_in(self)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_on_back_pressed()


func _select(level: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(ENC_CFG)
	cfg.set_value("encounter", "level", level)
	if cfg.save(ENC_CFG) != OK:
		push_warning("level_select: could not persist selection to %s" % ENC_CFG)
	if _kit != null:
		_kit.call("play", "ui_confirm")
	await MenuStyle.transition_to(get_tree(), SCENARIO_SELECT)


func _on_back_pressed() -> void:
	if _kit != null:
		_kit.call("play", "ui_back")
	await MenuStyle.transition_to(get_tree(), BACK)
