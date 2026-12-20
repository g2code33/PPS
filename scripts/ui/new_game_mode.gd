extends Control
## NEW GAME — step 01: choose the progression model.

const BACK := "res://scenes/ui/play_menu.tscn"
const SAVE_SLOT := "res://scenes/ui/save_slot_create.tscn"
const UiSettings := preload("res://scripts/ui/ui_settings.gd")
const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")

@onready var _career: Button = $Column/Career
@onready var _locum: Button = $Column/Locum
@onready var _status: Label = $Column/Status

func _ready() -> void:
	UiSettings.apply_ui_scale(get_tree())
	MenuStyle.apply(self)
	# Match PLAY and the main menu: rows are selected by a travelling gold
	# keyline, not by unrelated solid cards that make this screen look different.
	for child in $Column.get_children():
		if child is Button:
			MenuStyle.style_reference_row(child as Button)
	# LOCUM cannot be entered before a career pharmacy exists, so it must not take
	# the selection either: a gold keyline on a dead row reads as "press Enter".
	_locum.disabled = true
	_locum.focus_mode = Control.FOCUS_NONE
	_locum.tooltip_text = "Locum becomes available after a Career Mode pharmacy is unlocked."
	_career.grab_focus()
	MenuStyle.fade_in(self)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_on_back_pressed()

func _on_career_pressed() -> void:
	await MenuStyle.transition_to(get_tree(), SAVE_SLOT)

func _on_locum_pressed() -> void:
	_status.text = "LOCUM IS AVAILABLE AFTER YOUR FIRST CAREER PHARMACY UNLOCK"

func _on_back_pressed() -> void:
	await MenuStyle.transition_to(get_tree(), BACK)
