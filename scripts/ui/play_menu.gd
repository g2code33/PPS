extends Control
## PLAY menu: the explicit gateway to current and future practice modes.
## Unavailable network features remain visible for discoverability but cannot be
## entered until their underlying systems exist.

const BACK := "res://scenes/ui/main_menu.tscn"
const NEW_GAME := "res://scenes/ui/new_game_mode.tscn"
const PLAY_SESSION := "res://scenes/gameplay/pharmacy_play.tscn"
const ENC_CFG := "user://pps_encounter.cfg"
const PROGRESS_JSON := "user://progress.json"

const UiSettings := preload("res://scripts/ui/ui_settings.gd")
const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")
const CareerProgressionScript := preload("res://scripts/progression/career_progression.gd")
var _career = null

@onready var _continue: Button = $Column/Continue
@onready var _new_game: Button = $Column/NewGame
@onready var _availability: Label = $Column/Availability


func _ready() -> void:
	_career = CareerProgressionScript.new()
	var profile: Dictionary = _career.call("snapshot")
	var rank_label: Label = get_node_or_null("Column/CareerStatus")
	if rank_label != null:
		rank_label.text = "%s  ·  %d CLINICAL XP" % [str(profile.get("rank_id", "pharmacy_student")).replace("_", " ").to_upper(), int(profile.get("clinical_xp", 0))]
	UiSettings.apply_ui_scale(get_tree())
	MenuStyle.apply(self)
	MenuStyle.style_button(_new_game, true, $AudioKit)
	_refresh_availability()
	_new_game.grab_focus()
	MenuStyle.fade_in(self)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_on_back_pressed()


func _refresh_availability() -> void:
	var has_save := FileAccess.file_exists(PROGRESS_JSON)
	var cfg := ConfigFile.new()
	if cfg.load(ENC_CFG) == OK:
		has_save = has_save or str(cfg.get_value("encounter", "scenario_id", "")) != ""
	_continue.disabled = not has_save
	_continue.tooltip_text = "Resume the most recent saved practice." if has_save \
		else "No saved practice is available yet."
	$Column/Multiplayer.disabled = true
	$Column/PpsArena.disabled = true
	$Column/Online.disabled = true
	$Column/Multiplayer.tooltip_text = "Multiplayer systems are not connected yet."
	$Column/PpsArena.tooltip_text = "PPS Arena systems are not connected yet."
	$Column/Online.tooltip_text = "Online systems are not connected yet."
	_availability.text = "NETWORK FEATURES COMING LATER  ·  NEW GAME IS AVAILABLE NOW" \
		if not has_save else "SELECT CONTINUE TO RETURN TO YOUR LAST PRACTICE"


func _go(path: String) -> void:
	await MenuStyle.transition_to(get_tree(), path)


func _on_continue_pressed() -> void:
	if _continue.disabled:
		return
	_go(PLAY_SESSION)


func _on_new_game_pressed() -> void:
	_go(NEW_GAME)


func _on_multiplayer_pressed() -> void:
	_availability.text = "MULTIPLAYER IS NOT AVAILABLE IN THIS BUILD"


func _on_arena_pressed() -> void:
	_availability.text = "PPS ARENA IS NOT AVAILABLE IN THIS BUILD"


func _on_online_pressed() -> void:
	_availability.text = "ONLINE IS NOT AVAILABLE IN THIS BUILD"


func _on_back_pressed() -> void:
	_go(BACK)
