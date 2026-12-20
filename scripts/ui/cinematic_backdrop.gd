extends Control
## Shared cinematic pharmacy artwork for the opening screens.
##
## A small canvas shader provides a bounded camera drift and lighting cycle. The
## clock is driven here instead of relying on implicit renderer time, which keeps
## the effect consistent in native and Web builds. The image is overscanned in
## the shader, so motion never exposes an edge or moves the menu layout.
## Reduced motion samples the original image and stops the clock.

const UiSettings := preload("res://scripts/ui/ui_settings.gd")

@onready var _pharmacy: TextureRect = $Pharmacy

var _motion_enabled := true
var _motion_time := 0.0


func _ready() -> void:
	# Keep the Control transform stable. Only the shader samples move.
	_pharmacy.scale = Vector2.ONE
	visibility_changed.connect(_on_visibility_changed)
	set_motion_enabled(not UiSettings.reduced_motion())


func _process(delta: float) -> void:
	if not _motion_enabled or not is_visible_in_tree():
		return
	# Avoid a large jump when a hidden scene becomes visible again.
	_motion_time += minf(delta, 0.1)
	_set_shader_time(_motion_time)


## Enable or disable the ambient motion without rebuilding the scene/material.
func set_motion_enabled(enabled: bool) -> void:
	_motion_enabled = enabled
	if not enabled:
		_motion_time = 0.0
	var material := _pharmacy.material as ShaderMaterial
	if material != null:
		material.set_shader_parameter("motion_enabled", 1.0 if enabled else 0.0)
		_set_shader_time(_motion_time)
	set_process(enabled and is_visible_in_tree())


func _set_shader_time(value: float) -> void:
	var material := _pharmacy.material as ShaderMaterial
	if material != null:
		material.set_shader_parameter("motion_time", value)


func _on_visibility_changed() -> void:
	# Hidden menu scenes must not keep a render clock alive while another screen
	# is active. The phase is retained when the same backdrop becomes visible.
	set_process(_motion_enabled and is_visible_in_tree())
