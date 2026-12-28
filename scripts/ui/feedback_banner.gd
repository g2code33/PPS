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
const ThemeFactory := preload("res://scripts/ui/pps_ui_theme.gd")

const ICONS := {
	"info": "res://assets/ui/icons/icon_info.svg",
	"success": "res://assets/ui/icons/icon_check.svg",
	"warning": "res://assets/ui/icons/icon_warning.svg",
	"safety": "res://assets/ui/icons/icon_warning.svg",
}

const COLORS := {
	"info": Color(0.72, 0.85, 0.95, 1),
	"success": ThemeFactory.COL_EMERALD,
	"warning": Color(0.960784, 0.721569, 0.254902, 1),
	"safety": Color(1.0, 0.45, 0.42, 1),
}

@onready var _panel: PanelContainer = $Panel
@onready var _icon: TextureRect = $Panel/Row/Icon
@onready var _message: Label = $Panel/Row/Message
@onready var _timer: Timer = $Timer

var _base_panel_style: StyleBoxFlat
var _text_scale := 1.0
var _high_contrast_alerts := false
var _current_kind := "info"


func _ready() -> void:
	MenuStyle.style_panel(_panel)
	_base_panel_style = _panel.get_theme_stylebox("panel") as StyleBoxFlat
	_message.add_theme_color_override("font_color", COLORS["info"])
	add_to_group("pps_accessibility_alert")
	var save_manager := get_node_or_null("/root/SaveManager")
	if save_manager != null and save_manager.has_method("get_settings"):
		apply_accessibility_settings(save_manager.call("get_settings") as Dictionary)


func show_feedback(text: String, kind: String = "info") -> void:
	var key := kind if ICONS.has(kind) else "info"
	_current_kind = key
	_message.text = text
	_message.add_theme_color_override("font_color", Color.WHITE if _high_contrast_alerts \
		and key in ["warning", "safety"] else COLORS[key])
	_apply_accessibility_style()
	_icon.texture = load(ICONS[key]) as Texture2D
	_icon.modulate = COLORS[key]
	_panel.visible = true
	_timer.start(READ_SECONDS)


func apply_accessibility_settings(settings: Dictionary) -> void:
	_text_scale = clampf(float(settings.get("text_scale", 1.0)), 0.80, 1.50)
	_high_contrast_alerts = bool(settings.get("high_contrast_alerts", false))
	_apply_accessibility_style()


func _apply_accessibility_style() -> void:
	if not is_instance_valid(_message) or not is_instance_valid(_panel):
		return
	_message.add_theme_font_size_override("font_size", maxi(12, roundi(15.0 * _text_scale)))
	if _base_panel_style == null:
		return
	var style := _base_panel_style.duplicate(true) as StyleBoxFlat
	if _high_contrast_alerts and _current_kind in ["warning", "safety"]:
		style.bg_color = Color(0.012, 0.022, 0.018, 1.0)
		style.border_color = Color(1.0, 0.94, 0.66, 1.0) if _current_kind == "warning" else Color(1.0, 0.52, 0.48, 1.0)
		style.set_border_width_all(3)
	_panel.add_theme_stylebox_override("panel", style)


func hide_now() -> void:
	_panel.visible = false
	_timer.stop()


func _on_timeout() -> void:
	_panel.visible = false
