extends Control
## Step 1 of the practice flow: learning mode.
##
## The two destinations are equally weighted on purpose. Independent Practice
## is not the "hard mode" and Guided is not the "easy mode"; they train the
## same competencies and are scored by the same rubric.

const BACK := "res://scenes/ui/main_menu.tscn"
const LEVEL_SELECT := "res://scenes/ui/level_select.tscn"
const ENC_CFG := "user://pps_encounter.cfg"

const UiSettings := preload("res://scripts/ui/ui_settings.gd")
const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")

@onready var _kit: Node = $AudioKit


func _ready() -> void:
	UiSettings.apply_ui_scale(get_tree())
	MenuStyle.apply(self)
	$SafeArea/Column/Cards/GuidedCard/VBox/Select.grab_focus()
	MenuStyle.fade_in(self)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_on_back_pressed()


func _select(mode: String) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("encounter", "mode", mode)
	if cfg.save(ENC_CFG) != OK:
		push_warning("learning_mode: could not persist selection to %s" % ENC_CFG)
	if _kit != null:
		_kit.call("play", "ui_confirm")
	await MenuStyle.transition_to(get_tree(), LEVEL_SELECT)


func _on_guided_pressed() -> void:
	_select("guided")


func _on_independent_pressed() -> void:
	_select("independent")


func _on_back_pressed() -> void:
	if _kit != null:
		_kit.call("play", "ui_back")
	await MenuStyle.transition_to(get_tree(), BACK)
