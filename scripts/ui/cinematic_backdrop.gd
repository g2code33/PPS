extends Control
## Shared cinematic pharmacy artwork for the opening screens.
##
## The TextureRect keeps a fixed size and position. Its canvas shader samples the
## image with a slow, bounded UV drift and a gentle lighting change, so the
## background is alive without moving the menu or exposing an edge. Reduced
## motion samples the original image frame instead.

const UiSettings := preload("res://scripts/ui/ui_settings.gd")

@onready var _pharmacy: TextureRect = $Pharmacy


func _ready() -> void:
	# A previous version animated this Control's scale. Keep the transform stable
	# as well as the anchors so no hover, resize, or scene change can shake it.
	_pharmacy.scale = Vector2.ONE
	set_motion_enabled(not UiSettings.reduced_motion())


## The shader is shared by every cinematic screen. Keeping this as a uniform also
## lets the settings screen and regression tests verify the reduced-motion path.
func set_motion_enabled(enabled: bool) -> void:
	var material := _pharmacy.material as ShaderMaterial
	if material != null:
		material.set_shader_parameter("motion_enabled", 1.0 if enabled else 0.0)
