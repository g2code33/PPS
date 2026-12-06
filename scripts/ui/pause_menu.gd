extends CanvasLayer
## Pause menu — opened from the HUD's Menu button (or programmatically).
##
## Design decisions
## ----------------
##   * Escape is NOT handled here. The shipped Escape behaviour belongs to the
##     mouse/camera settings panel; two consumers of one key is how overlays
##     end up stacked on each other.
##   * The game is not paused. There is no clock-critical simulation in the
##     pharmacy yet; pretending to pause would imply one.
##   * On open, the mouse is released through the same router interface
##     player_settings.gd uses (release_mouse / capture_mouse), so camera
##     control never fights the overlay.

const MAIN_MENU := "res://scenes/ui/main_menu.tscn"

var _input: Node = null

@onready var _panel: PanelContainer = $Panel
@onready var _kit: Node = $AudioKit


func _ready() -> void:
	_panel.visible = false


## Injected by the owning scene; optional so the panel can also be previewed
## standalone.
func bind(router: Node) -> void:
	_input = router


func open() -> void:
	_panel.visible = true
	if _input != null:
		_input.set("look_enabled", false)
		_input.call("release_mouse")
	$Panel/Margin/VBox/Resume.grab_focus()
	if _kit != null:
		_kit.call("play", "ui_panel_open")


func close() -> void:
	_panel.visible = false
	if _input != null:
		_input.set("look_enabled", true)
		_input.call("capture_mouse")
	if _kit != null:
		_kit.call("play", "ui_panel_close")


func toggle() -> void:
	if _panel.visible:
		close()
	else:
		open()


func _on_restart_pressed() -> void:
	get_tree().reload_current_scene()


func _on_return_pressed() -> void:
	get_tree().change_scene_to_file(MAIN_MENU)


func _on_quit_pressed() -> void:
	get_tree().quit()
