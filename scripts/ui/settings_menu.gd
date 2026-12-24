extends Control
## Settings — audio, display & motion, controls.
## Career-save settings are persisted by SaveManager; the legacy ConfigFile
## remains for resolution, ambience, mute, UI scale and motion preferences.
## Changes apply live; there is no "apply" button to forget.

const BACK := "res://scenes/ui/main_menu.tscn"

const UiSettings := preload("res://scripts/ui/ui_settings.gd")
const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")
const ThemeFactory := preload("res://scripts/ui/pps_ui_theme.gd")

const AUDIO_CARD := "SafeArea/Column/Scroll/Body/AudioCard/VBox"
const DISPLAY_CARD := "SafeArea/Column/Scroll/Body/DisplayCard/VBox"
const DISPLAY_CONFIG := "user://pps_ui_settings.cfg"

var _loading := true
var _reset_confirmation_armed := false
var _reset_confirmation_timer: Timer
## Carried through untouched: nothing plays on the Ambience bus in this build.
var _ambience_percent: float = 45.0

@onready var _kit: Node = $AudioKit
@onready var _master: HSlider = $SafeArea/Column/Scroll/Body/AudioCard/VBox/MasterRow/MasterSlider
@onready var _sfx: HSlider = $SafeArea/Column/Scroll/Body/AudioCard/VBox/SfxRow/SfxSlider
@onready var _music: HSlider = $SafeArea/Column/Scroll/Body/AudioCard/VBox/MusicRow/MusicSlider
@onready var _ambience: HSlider = $SafeArea/Column/Scroll/Body/AudioCard/VBox/AmbienceRow/AmbienceSlider
@onready var _voice_mode: OptionButton = $SafeArea/Column/Scroll/Body/AudioCard/VBox/VoiceModeRow/VoiceModeOption
@onready var _master_value: Label = get_node(AUDIO_CARD + "/MasterRow/MasterValue")
@onready var _sfx_value: Label = $SafeArea/Column/Scroll/Body/AudioCard/VBox/SfxRow/SfxValue
@onready var _mute: CheckButton = $SafeArea/Column/Scroll/Body/AudioCard/VBox/MuteRow/Mute
@onready var _scale: OptionButton = get_node(DISPLAY_CARD + "/ScaleRow/ScaleOption")
@onready var _reduced_motion: CheckButton = get_node(DISPLAY_CARD + "/MotionRow/ReducedMotion")
@onready var _quality: OptionButton = get_node(DISPLAY_CARD + "/QualityRow/QualityOption")
@onready var _window_mode: OptionButton = get_node(DISPLAY_CARD + "/WindowRow/WindowOption")
@onready var _resolution: OptionButton = get_node(DISPLAY_CARD + "/ResolutionRow/ResolutionOption")
@onready var _resolution_note: Label = get_node(DISPLAY_CARD + "/ResolutionNote")
@onready var _reset_save_button: Button = get_node(DISPLAY_CARD + "/ResetSave")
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


func _save_manager() -> Node:
	return get_node_or_null("/root/SaveManager")


func _ready() -> void:
	UiSettings.apply_ui_scale(get_tree())
	MenuStyle.apply(self)
	_show_section(0)
	_reset_confirmation_timer = Timer.new()
	_reset_confirmation_timer.name = "ResetSaveConfirmationTimer"
	_reset_confirmation_timer.one_shot = true
	_reset_confirmation_timer.wait_time = 4.0
	_reset_confirmation_timer.timeout.connect(_on_reset_confirmation_timeout)
	add_child(_reset_confirmation_timer)
	var legacy_audio: Dictionary = _kit.call("saved_volumes")
	var save_manager := _save_manager()
	var saved_settings: Dictionary = save_manager.call("get_settings") if save_manager != null else {}
	_master.value = clampf(float(saved_settings.get("master_volume", 1.0)) * 100.0, 0.0, 100.0)
	# No scene plays room tone any more (the beds were reported as a bad background
	# sound), so there is no slider for it. The value is still carried through so a
	# saved mix is not silently rewritten.
	_ambience_percent = float(legacy_audio.get("ambience_percent", 45.0))
	_ambience.value = _ambience_percent
	_music.value = float(legacy_audio.get("music_percent", 70.0))
	var persisted_sfx := float(saved_settings.get("sfx_volume",
		float(legacy_audio.get("sfx_percent", 80.0)) / 100.0))
	_sfx.value = clampf(persisted_sfx * 100.0, 0.0, 100.0)
	_mute.button_pressed = bool(legacy_audio.get("muted", false))
	_voice_mode.add_item("Warm voice cadence")
	_voice_mode.add_item("System TTS")
	_voice_mode.add_item("Off (text only)")
	var speech := get_node_or_null("/root/Speech")
	var selected_mode := str(speech.call("voice_mode")) if speech != null else "cadence"
	_voice_mode.select(["cadence", "tts", "off"].find(selected_mode))
	_refresh_labels()
	_kit.call("set_volumes", _master.value, _ambience_percent, _sfx.value,
		_mute.button_pressed, _music.value)
	for option in ["100%", "125%", "150%"]:
		_scale.add_item(option)
	var current := UiSettings.ui_scale()
	_scale.select(0 if is_equal_approx(current, 1.0) else (1 if is_equal_approx(current, 1.25) else 2))
	_reduced_motion.button_pressed = UiSettings.reduced_motion()
	for tier_name in GraphicsQuality.TIER_NAMES:
		_quality.add_item(tier_name)
	_quality.select(clampi(GraphicsQuality.tier, 0, GraphicsQuality.TIER_NAMES.size() - 1))
	_window_mode.add_item("Windowed")
	_window_mode.add_item("Fullscreen")
	for size in [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]:
		if size.x <= max(DisplayServer.screen_get_size().x, 1280) and size.y <= max(DisplayServer.screen_get_size().y, 720):
			_resolution.add_item("%d × %d" % [size.x, size.y])
			_resolution.set_item_metadata(_resolution.item_count - 1, size)
	if _resolution.item_count == 0:
		_resolution.add_item("1280 × 720")
		_resolution.set_item_metadata(0, Vector2i(1280, 720))
	_load_display_preferences()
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
		if _kit != null:
			_kit.call("play", "ui_back")
		_on_back_pressed()


func _refresh_labels() -> void:
	_master_value.text = str(int(_master.value))
	_sfx_value.text = str(int(_sfx.value))
	get_node(AUDIO_CARD + "/MusicRow/MusicValue").text = str(int(_music.value))
	get_node(AUDIO_CARD + "/AmbienceRow/AmbienceValue").text = str(int(_ambience.value))


func _apply_audio() -> void:
	if _loading:
		return
	_refresh_labels()
	_ambience_percent = _ambience.value
	_kit.call("set_volumes", _master.value, _ambience_percent, _sfx.value,
		_mute.button_pressed, _music.value)
	var save_manager := _save_manager()
	if save_manager != null:
		save_manager.call("update_settings", {
			"master_volume": _master.value / 100.0,
			"sfx_volume": _sfx.value / 100.0,
		})

func _on_master_changed(_v: float) -> void:
	_apply_audio()


func _on_sfx_changed(_v: float) -> void:
	_apply_audio()
	if not _loading:
		_kit.call("play", "ui_click")


func _on_voice_mode_selected(index: int) -> void:
	if _loading:
		return
	var speech := get_node_or_null("/root/Speech")
	if speech != null:
		speech.call("set_voice_mode", ["cadence", "tts", "off"][clampi(index, 0, 2)])

func _on_music_changed(_value: float) -> void:
	_apply_audio()

func _on_ambience_changed(_value: float) -> void:
	_apply_audio()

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
	var backdrop := get_node_or_null("CinematicBackdrop")
	if backdrop != null and backdrop.has_method("set_motion_enabled"):
		backdrop.call("set_motion_enabled", not pressed)


func _on_quality_selected(index: int) -> void:
	if _loading:
		return
	GraphicsQuality.set_tier(index)


func _on_window_mode_selected(index: int) -> void:
	if _loading:
		return
	var fullscreen := index == 1
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	_resolution.disabled = fullscreen
	_resolution_note.text = "Resolution selection is available in windowed mode." if fullscreen else "Select a display size. Higher resolutions need more GPU power."
	_save_display_preferences()


func _on_resolution_selected(index: int) -> void:
	if _loading or index < 0:
		return
	var size: Vector2i = _resolution.get_item_metadata(index)
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED:
		DisplayServer.window_set_size(size)
		var screen := DisplayServer.screen_get_size()
		DisplayServer.window_set_position(Vector2i(maxi(0, (screen.x - size.x) / 2), maxi(0, (screen.y - size.y) / 2)))
	_save_display_preferences()


func _load_display_preferences() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load(DISPLAY_CONFIG)
	var desired: Vector2i = cfg.get_value("display", "resolution", Vector2i(1280, 720)) if err == OK else Vector2i(1280, 720)
	var selected := 0
	for i in _resolution.item_count:
		if _resolution.get_item_metadata(i) == desired:
			selected = i
			break
	_resolution.select(selected)
	var save_manager := _save_manager()
	var saved_settings: Dictionary = save_manager.call("get_settings") if save_manager != null else {}
	var fullscreen := bool(saved_settings.get("fullscreen", true))
	_window_mode.select(1 if fullscreen else 0)
	_resolution.disabled = fullscreen
	_resolution_note.text = "Resolution selection is available in windowed mode." if fullscreen else "Select a display size. Higher resolutions need more GPU power."
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	if not fullscreen:
		DisplayServer.window_set_size(_resolution.get_item_metadata(selected))


func _save_display_preferences() -> void:
	var cfg := ConfigFile.new()
	cfg.load(DISPLAY_CONFIG)
	cfg.set_value("display", "resolution", _resolution.get_item_metadata(_resolution.selected))
	cfg.set_value("display", "fullscreen", _window_mode.selected == 1)
	if cfg.save(DISPLAY_CONFIG) != OK:
		push_warning("SettingsMenu: could not save display preferences")
	var save_manager := _save_manager()
	if save_manager != null:
		save_manager.call("update_settings", {"fullscreen": _window_mode.selected == 1})


func _on_reset_save_pressed() -> void:
	if not _reset_confirmation_armed:
		_reset_confirmation_armed = true
		_reset_save_button.text = "CLICK AGAIN TO CONFIRM RESET"
		_reset_confirmation_timer.start()
		_kit.call("play", "ui_notice")
		return

	_reset_confirmation_armed = false
	_reset_confirmation_timer.stop()
	var save_manager := _save_manager()
	if save_manager == null:
		push_error("SettingsMenu: SaveManager autoload is unavailable.")
		return
	save_manager.call("reset_save")
	var reset_settings: Dictionary = save_manager.call("get_settings")
	_loading = true
	_master.value = float(reset_settings.get("master_volume", 1.0)) * 100.0
	_sfx.value = float(reset_settings.get("sfx_volume", 0.80)) * 100.0
	_mute.button_pressed = false
	_window_mode.select(1 if bool(reset_settings.get("fullscreen", true)) else 0)
	_refresh_labels()
	_loading = false
	_kit.call("set_volumes", _master.value, _ambience_percent, _sfx.value, false)
	_save_display_preferences()
	_reset_save_button.text = "CAREER SAVE RESET"
	_reset_confirmation_timer.start(1.8)


func _on_reset_confirmation_timeout() -> void:
	_reset_confirmation_armed = false
	if is_instance_valid(_reset_save_button):
		_reset_save_button.text = "RESET CAREER SAVE"


func _on_back_pressed() -> void:
	await MenuStyle.transition_to(get_tree(), BACK)
