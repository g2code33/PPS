extends Control
## Feedback banner — the quiet end of most interactions.
##
## Rules from the brief and the design bible: no blinking, no pulsing, no
## looping animation, nothing that demands attention longer than the message
## deserves. The banner appears, stays READ_SECONDS, hides. Reduced motion
## changes nothing here today because there is no fade — and any fade added
## later must check UiSettings.reduced_motion() first.

const READ_SECONDS := 2.4
const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")

const ICONS := {
	"info": "res://assets/ui/icons/icon_info.svg",
	"success": "res://assets/ui/icons/icon_check.svg",
	"warning": "res://assets/ui/icons/icon_warning.svg",
	"safety": "res://assets/ui/icons/icon_warning.svg",
}

const COLORS := {
	"info": Color(0.72, 0.85, 0.95, 1),
	"success": Color(0.176471, 0.831373, 0.749020, 1),
	"warning": Color(0.960784, 0.721569, 0.254902, 1),
	"safety": Color(1.0, 0.45, 0.42, 1),
}

@onready var _panel: PanelContainer = $Panel
@onready var _icon: TextureRect = $Panel/Row/Icon
@onready var _message: Label = $Panel/Row/Message
@onready var _timer: Timer = $Timer


func _ready() -> void:
	MenuStyle.style_panel(_panel)
	_message.add_theme_color_override("font_color", COLORS["info"])


func show_feedback(text: String, kind: String = "info") -> void:
	var key := kind if ICONS.has(kind) else "info"
	_message.text = text
	_message.add_theme_color_override("font_color", COLORS[key])
	_icon.texture = load(ICONS[key]) as Texture2D
	_icon.modulate = COLORS[key]
	_panel.visible = true
	_timer.start(READ_SECONDS)


func hide_now() -> void:
	_panel.visible = false
	_timer.stop()


func _on_timeout() -> void:
	_panel.visible = false
