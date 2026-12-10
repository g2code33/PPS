extends Control
## Settings — audio, display & motion, controls.
##
## Everything persists to user://pps_ui_settings.cfg (see audio_kit.gd and
## ui_settings.gd for the section ownership split). Changes apply live;
## there is no "apply" button to forget.

const BACK := "res://scenes/ui/main_menu.tscn"

const UiSettings := preload("res://scripts/ui/ui_settings.gd")
const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")

const AUDIO_CARD := "SafeArea/Column/Scroll/Body/AudioCard/VBox"
const DISPLAY_CARD := "SafeArea/Column/Scroll/Body/DisplayCard/VBox"

var _loading := true

@onready var _kit: Node = $AudioKit
@onready var _master: HSlider = $SafeArea/Column/Scroll/Body/AudioCard/VBox/MasterRow/MasterSlider
@onready var _ambience: HSlider = get_node(AUDIO_CARD + "/AmbienceRow/AmbienceSlider")
@onready var _sfx: HSlider = $SafeArea/Column/Scroll/Body/AudioCard/VBox/SfxRow/SfxSlider
@onready var _master_value: Label = get_node(AUDIO_CARD + "/MasterRow/MasterValue")
@onready var _ambience_value: Label = get_node(AUDIO_CARD + "/AmbienceRow/AmbienceValue")
@onready var _sfx_value: Label = $SafeArea/Column/Scroll/Body/AudioCard/VBox/SfxRow/SfxValue
@onready var _mute: CheckButton = $SafeArea/Column/Scroll/Body/AudioCard/VBox/MuteRow/Mute
@onready var _scale: OptionButton = get_node(DISPLAY_CARD + "/ScaleRow/ScaleOption")
@onready var _reduced_motion: CheckButton = get_node(DISPLAY_CARD + "/MotionRow/ReducedMotion")
@onready var _section_cards: Array[Control] = [
	$SafeArea/Column/Scroll/Body/AudioCard,
	$SafeArea/Column/Scroll/Body/DisplayCard,
	$SafeArea/Column/Scroll/Body/ControlsCard,
]
@onready var _section_tabs: Array[Button] = [
	$SafeArea/Column/Tabs/SoundTab,
	$SafeArea/Column/Tabs/DisplayTab,
	$SafeArea/Column/Tabs/ControlsTab,
]


func _ready() -> void:
	UiSettings.apply_ui_scale(get_tree())
	MenuStyle.apply(self)
	MenuStyle.style_button($SafeArea/Column/Header/Back)
	_show_section(0)
	var saved: Dictionary = _kit.call("saved_volumes")
	_master.value = float(saved.get("master_percent", 100.0))
	_ambience.value = float(saved.get("ambience_percent", 70.0))
	_sfx.value = float(saved.get("sfx_percent", 80.0))
	_mute.button_pressed = bool(saved.get("muted", false))
	_refresh_labels()
	for option in ["100%", "125%", "150%"]:
		_scale.add_item(option)
	var current := UiSettings.ui_scale()
	_scale.select(0 if is_equal_approx(current, 1.0) else (1 if is_equal_approx(current, 1.25) else 2))
	_reduced_motion.button_pressed = UiSettings.reduced_motion()
	_loading = false
	$SafeArea/Column/Header/Back.grab_focus()
	MenuStyle.fade_in(self)


func _show_section(selected: int) -> void:
	for index in _section_cards.size():
		_section_cards[index].visible = index == selected
		_section_tabs[index].button_pressed = index == selected


func _on_sound_tab_pressed() -> void:
	_show_section(0)


func _on_display_tab_pressed() -> void:
	_show_section(1)


func _on_controls_tab_pressed() -> void:
	_show_section(2)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_on_back_pressed()


func _refresh_labels() -> void:
	_master_value.text = str(int(_master.value))
	_ambience_value.text = str(int(_ambience.value))
	_sfx_value.text = str(int(_sfx.value))


func _apply_audio() -> void:
	if _loading:
		return
	_refresh_labels()
	_kit.call("set_volumes", _master.value, _ambience.value, _sfx.value, _mute.button_pressed)


func _on_master_changed(_v: float) -> void:
	_apply_audio()


func _on_ambience_changed(_v: float) -> void:
	_apply_audio()


func _on_sfx_changed(_v: float) -> void:
	_apply_audio()
	if not _loading:
		_kit.call("play", "ui_click")


func _on_mute_toggled(_pressed: bool) -> void:
	_apply_audio()


func _on_scale_selected(index: int) -> void:
	if _loading:
		return
	var scale: float = UiSettings.UI_SCALE_OPTIONS[index]
	UiSettings.set_ui_scale(scale)
	get_tree().root.content_scale_factor = scale


func _on_reduced_motion_toggled(pressed: bool) -> void:
	if _loading:
		return
	UiSettings.set_reduced_motion(pressed)


func _on_back_pressed() -> void:
	if _kit != null:
		_kit.call("play", "ui_back")
	await MenuStyle.transition_to(get_tree(), BACK)
