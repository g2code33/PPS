extends Node
## Graphics quality tiers for PPS. Autoloaded as "GraphicsQuality".
##
## Renderer: gl_compatibility (set in project.godot), so the same build runs on an
## Intel HD 520 and on modern GPUs. Tiers only change settings the Compatibility
## renderer supports: 3D resolution scale, MSAA, shadow atlas size and shadow
## filtering, and the frame cap.
##
## Tier selection:
##   * Saved player choice (user://graphics.cfg) always wins.
##   * Otherwise the tier is picked from the GPU name: integrated Intel HD/UHD 5xx-6xx
##     starts at LOW; newer discrete GPUs can use native 4K.
##   * Any tier can be chosen by the player; display resolution is selected
##     independently in the options menu. Presets cap the 3D render resolution,
##     not the display or 2D interface resolution.
##
## Resolution limits are tested, but frame rates still need profiling on target
## hardware because the simulation may be CPU- or GPU-bound.

signal tier_changed(tier: int)

enum Tier { LOW, MEDIUM, HIGH, ULTRA, ULTRA_PLUS }

const TIER_NAMES := [
	"Performance (720p 3D)",
	"Balanced (1080p 3D)",
	"High (1440p 3D)",
	"Ultra (4K 3D)",
	"Ultra+ (native 3D)",
]
const SAVE_PATH := "user://graphics.cfg"

# max_render_size caps the internal 3D resolution; Vector2i.ZERO means native.
# msaa: 0/2/4. shadow: atlas px, 0 = off. shadow_filter: 0 none, 1 PCF5, 2 PCF13.
# fps: frame cap (0 = uncapped).
const SETTINGS := {
	Tier.LOW: {
		"max_render_size": Vector2i(1280, 720),
		"msaa": 0, "shadow": 1024, "shadow_filter": 0, "fps": 60,
	},
	Tier.MEDIUM: {
		"max_render_size": Vector2i(1920, 1080),
		"msaa": 0, "shadow": 2048, "shadow_filter": 1, "fps": 60,
	},
	Tier.HIGH: {
		"max_render_size": Vector2i(2560, 1440),
		"msaa": 2, "shadow": 2048, "shadow_filter": 1, "fps": 60,
	},
	Tier.ULTRA: {
		"max_render_size": Vector2i(3840, 2160),
		"msaa": 2, "shadow": 4096, "shadow_filter": 2, "fps": 60,
	},
	Tier.ULTRA_PLUS: {
		"max_render_size": Vector2i.ZERO,
		"msaa": 4, "shadow": 4096, "shadow_filter": 2, "fps": 120,
	},
}

var tier: int = Tier.MEDIUM
var gpu_name: String = ""


func _ready() -> void:
	gpu_name = RenderingServer.get_video_adapter_name()
	var saved := _load_saved()
	tier = saved if saved >= 0 else _auto_tier(gpu_name)
	get_viewport().size_changed.connect(_apply_resolution_scale)
	apply(tier)


## Pick a starting tier from the adapter name. Deliberately conservative.
func _auto_tier(adapter: String) -> int:
	var n := adapter.to_lower()
	if n.contains("intel arc"):
		return Tier.HIGH
	if n.contains("intel") and (n.contains("hd") or n.contains("uhd") or n.contains("iris")):
		return Tier.LOW
	if n.contains("intel"):
		return Tier.MEDIUM
	if (n.contains("radeon") and not n.contains("rx ")) or n.contains("vega"):
		return Tier.MEDIUM
	if n.contains("rtx 4080") or n.contains("rtx 4090") \
			or n.contains("rtx 5080") or n.contains("rtx 5090") \
			or n.contains("rx 7900") or n.contains("rx 9070"):
		return Tier.ULTRA_PLUS
	if n.contains("rtx 4070") or n.contains("rtx 5070") or n.contains("rx 7800"):
		return Tier.ULTRA
	if n.contains("nvidia") or n.contains("radeon") or n.contains("amd"):
		return Tier.HIGH
	return Tier.MEDIUM


## Apply a tier to the running engine and remember it.
func set_tier(new_tier: int) -> void:
	apply(new_tier)
	_save(new_tier)
	tier_changed.emit(new_tier)


func apply(new_tier: int) -> void:
	new_tier = clampi(new_tier, Tier.LOW, Tier.ULTRA_PLUS)
	tier = new_tier
	var s: Dictionary = SETTINGS[new_tier]
	var vp := get_viewport()
	vp.scaling_3d_scale = _render_scale_for(
		vp.get_visible_rect().size, s["max_render_size"])
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][_msaa_index(s["msaa"])]
	RenderingServer.directional_shadow_atlas_set_size(s["shadow"], true)
	RenderingServer.directional_soft_shadow_filter_set_quality(_shadow_quality(s["shadow_filter"]))
	RenderingServer.positional_soft_shadow_filter_set_quality(_shadow_quality(s["shadow_filter"]))
	Engine.max_fps = s["fps"]
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if s["fps"] > 0 else DisplayServer.VSYNC_DISABLED)


func _apply_resolution_scale() -> void:
	var viewport := get_viewport()
	var s: Dictionary = SETTINGS[tier]
	viewport.scaling_3d_scale = _render_scale_for(
		viewport.get_visible_rect().size, s["max_render_size"])


func _render_scale_for(viewport_size: Vector2, max_render_size: Vector2i) -> float:
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return 1.0
	if max_render_size.x <= 0 or max_render_size.y <= 0:
		return 1.0
	var width_scale := float(max_render_size.x) / viewport_size.x
	var height_scale := float(max_render_size.y) / viewport_size.y
	return clampf(minf(width_scale, height_scale), 0.1, 1.0)


func _msaa_index(samples: int) -> int:
	return 0 if samples == 0 else (1 if samples == 2 else 2)


func _shadow_quality(level: int) -> int:
	match level:
		0: return RenderingServer.SHADOW_QUALITY_HARD
		1: return RenderingServer.SHADOW_QUALITY_SOFT_LOW
		_: return RenderingServer.SHADOW_QUALITY_SOFT_HIGH


func _load_saved() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return -1
	var t: int = cfg.get_value("graphics", "tier", -1)
	return t if t >= 0 and t <= Tier.ULTRA_PLUS else -1


func _save(t: int) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("graphics", "tier", t)
	cfg.save(SAVE_PATH)
