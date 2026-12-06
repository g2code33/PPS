extends Control
## Main menu — the front door of the practice.
##
## Navigation is plain: every button is focusable, Escape does nothing here
## (there is nowhere "back" from the menu), and every transition plays one
## quiet click. Settings, help and progress are separate scenes.

const LEARNING_MODE := "res://scenes/ui/learning_mode.tscn"
const PLAY := "res://scenes/gameplay/pharmacy_play.tscn"
const PROGRESS := "res://scenes/ui/progress_screen.tscn"
const SETTINGS := "res://scenes/ui/settings_menu.tscn"
const HELP := "res://scenes/ui/help.tscn"

const ENC_CFG := "user://pps_encounter.cfg"
const PROGRESS_JSON := "user://progress.json"

const UiSettings := preload("res://scripts/ui/ui_settings.gd")

@onready var _kit: Node = $AudioKit
@onready var _continue_button: Button = $MenuColumn/ContinuePractice


func _ready() -> void:
	UiSettings.apply_ui_scale(get_tree())
	_refresh_continue()
	$MenuColumn/NewPractice.grab_focus()


## Continue is only meaningful once the student has something to continue: a
## chosen encounter (pps_encounter.cfg) or at least one recorded attempt
## (progress.json). There is no mid-encounter save yet — continuing means
## "re-enter the practice room with your last selection", not resuming a
## half-finished consultation. When there is nothing, say so instead of
## offering a button that does the same as New practice.
func _refresh_continue() -> void:
	var has_selection := false
	var cfg := ConfigFile.new()
	if cfg.load(ENC_CFG) == OK:
		has_selection = str(cfg.get_value("encounter", "scenario_id", "")) != ""
	var has_progress := FileAccess.file_exists(PROGRESS_JSON)
	_continue_button.disabled = not (has_selection or has_progress)
	if _continue_button.disabled:
		_continue_button.tooltip_text = "Nothing to continue yet — choose New practice first."
	else:
		_continue_button.tooltip_text = "Re-enter the practice room with your last selection."


func _go(path: String) -> void:
	if _kit != null:
		_kit.call("play", "ui_confirm")
	get_tree().change_scene_to_file(path)


func _on_new_practice_pressed() -> void:
	_go(LEARNING_MODE)


func _on_continue_pressed() -> void:
	_go(PLAY)


func _on_progress_pressed() -> void:
	_go(PROGRESS)


func _on_settings_pressed() -> void:
	_go(SETTINGS)


func _on_help_pressed() -> void:
	_go(HELP)


func _on_quit_pressed() -> void:
	if _kit != null:
		_kit.call("play", "ui_back")
	get_tree().quit()
