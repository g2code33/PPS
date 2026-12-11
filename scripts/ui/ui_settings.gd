extends RefCounted
## UI preferences shared by the menu, splash and settings screens.
##
## Stored in the same versioned ConfigFile as the audio kit
## (user://pps_ui_settings.cfg). Schema versioning lets a later release migrate
## instead of silently discarding a student's setup.
##
## UI scale is applied to the root window's content_scale_factor, which scales
## the whole canvas; nobody should have to re-lay-out a HUD to support 150%.

const CONFIG_PATH := "user://pps_ui_settings.cfg"
const SCHEMA_VERSION := 1

const UI_SCALE_OPTIONS := [1.0, 1.25, 1.5]


## True when the file exists and its schema version is the one we write.
static func _config_current(cfg: ConfigFile) -> bool:
	if cfg.load(CONFIG_PATH) != OK:
		return false
	return int(cfg.get_value("meta", "schema_version", 1)) == SCHEMA_VERSION


## All keys in a section, or an empty array when the section is absent.
static func _section_keys(cfg: ConfigFile, section: String) -> PackedStringArray:
	if not cfg.has_section(section):
		return PackedStringArray()
	return cfg.get_section_keys(section)


static func ui_scale() -> float:
	var cfg := ConfigFile.new()
	if not _config_current(cfg):
		return 1.0
	return float(cfg.get_value("display", "ui_scale", 1.0))


static func set_ui_scale(scale: float) -> void:
	if scale not in UI_SCALE_OPTIONS and not is_equal_approx(scale, 1.0):
		var expected := str(UI_SCALE_OPTIONS)
		push_warning("ui_settings: unsupported UI scale %.2f; expected one of %s" % [scale, expected])
		scale = clampf(scale, 1.0, 1.5)
	var cfg := ConfigFile.new()
	cfg.load(CONFIG_PATH)
	cfg.set_value("meta", "schema_version", SCHEMA_VERSION)
	cfg.set_value("display", "ui_scale", scale)
	if cfg.save(CONFIG_PATH) != OK:
		push_warning("ui_settings: could not write %s" % CONFIG_PATH)


static func reduced_motion() -> bool:
	var cfg := ConfigFile.new()
	if not _config_current(cfg):
		return false
	return bool(cfg.get_value("display", "reduced_motion", false))


static func set_reduced_motion(enabled: bool) -> void:
	var cfg := ConfigFile.new()
	cfg.load(CONFIG_PATH)
	cfg.set_value("meta", "schema_version", SCHEMA_VERSION)
	cfg.set_value("display", "reduced_motion", enabled)
	if cfg.save(CONFIG_PATH) != OK:
		push_warning("ui_settings: could not write %s" % CONFIG_PATH)


## Kept in lockstep with AudioKit.set_volumes; both write the same file and
## each preserves the other's section.
static func _preserve_audio(cfg: ConfigFile) -> void:
	var existing := ConfigFile.new()
	if existing.load(CONFIG_PATH) != OK:
		return
	var keys := _section_keys(existing, "audio")
	for key in keys:
		cfg.set_value("audio", key, existing.get_value("audio", key))


static func apply_ui_scale(tree: SceneTree) -> void:
	var window := tree.root as Window
	if window != null:
		window.content_scale_factor = ui_scale()
