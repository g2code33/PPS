extends Node
## AudioKit — the per-scene audio owner. No autoloads (ADR-004); every top-level
## scene that wants sound carries one of these as a child node.
##
## What it does: guarantees the two extra buses exist (Ambience, SFX under
## Master), applies the persisted volume configuration from
## user://pps_ui_settings.cfg, plays one-shot UI and object sounds, and loops
## the room ambience (re-armed on finish, because the waves were baked with
## faded edges — no import flags are required for looping).
##
## What it deliberately does not do: no music (there is none yet, and the GDD
## forbids music during consultations), no voice (subtitles are always present),
## no spatialisation of UI sounds.
##
## Persistence matches player_settings.gd: a small ConfigFile in user://, keyed
## and versioned. Failing to load or save must never block play.

const CONFIG_PATH := "user://pps_ui_settings.cfg"
const SCHEMA_VERSION := 1

const BUS_AMBIENCE := "Ambience"
const BUS_SFX := "SFX"

## key -> path. One table; adding a sound is one line.
const STREAMS := {
	"ui_click": "res://assets/audio/original/ui_click.wav",
	"ui_hover": "res://assets/audio/original/ui_hover.wav",
	"ui_confirm": "res://assets/audio/original/ui_confirm.wav",
	"ui_back": "res://assets/audio/original/ui_back.wav",
	"ui_panel_open": "res://assets/audio/original/ui_panel_open.wav",
	"ui_panel_close": "res://assets/audio/original/ui_panel_close.wav",
	"ui_toggle_on": "res://assets/audio/original/ui_toggle_on.wav",
	"ui_toggle_off": "res://assets/audio/original/ui_toggle_off.wav",
	"ui_error": "res://assets/audio/original/ui_error.wav",
	"ui_notice": "res://assets/audio/original/ui_notice.wav",
	"ui_safety": "res://assets/audio/original/ui_safety.wav",
	"ambience_pharmacy_room": "res://assets/audio/original/ambience_pharmacy_room.wav",
	"ambience_distant_street": "res://assets/audio/original/ambience_distant_street.wav",
	"counter_bell": "res://assets/audio/original/counter_bell.wav",
	"door_open": "res://assets/audio/original/door_open.wav",
	"door_close": "res://assets/audio/original/door_close.wav",
	"footstep_hard_01": "res://assets/audio/original/footstep_hard_01.wav",
	"footstep_hard_02": "res://assets/audio/original/footstep_hard_02.wav",
	"footstep_hard_03": "res://assets/audio/original/footstep_hard_03.wav",
	"footstep_hard_04": "res://assets/audio/original/footstep_hard_04.wav",
	"equipment_confirm": "res://assets/audio/original/equipment_confirm.wav",
	"label_printer": "res://assets/audio/original/label_printer.wav",
	"bp_inflate": "res://assets/audio/original/bp_inflate.wav",
	"scale_beep": "res://assets/audio/original/scale_beep.wav",
	"thermometer_beep": "res://assets/audio/original/thermometer_beep.wav",
	"page_turn": "res://assets/audio/original/page_turn.wav",
}

## Footsteps, in the order the player hears them.
const FOOTSTEP_KEYS := [
	"footstep_hard_01",
	"footstep_hard_02",
	"footstep_hard_03",
	"footstep_hard_04",
]

## Empty means no ambience (the menu is silent by design; only the room loops).
@export var ambience_key: String = ""

var _ambience_player: AudioStreamPlayer = null
var _footstep_index: int = 0


## True when the file exists and its schema version is the one we write.
func _config_current(cfg: ConfigFile) -> bool:
	if cfg.load(CONFIG_PATH) != OK:
		return false
	return int(cfg.get_value("meta", "schema_version", 1)) == SCHEMA_VERSION


## All keys in a section, or an empty array when the section is absent.
func _section_keys(cfg: ConfigFile, section: String) -> PackedStringArray:
	if not cfg.has_section(section):
		return PackedStringArray()
	return cfg.get_section_keys(section)


func _ready() -> void:
	ensure_buses()
	apply_config()
	if ambience_key != "":
		start_ambience(ambience_key)


func _exit_tree() -> void:
	stop_ambience()


## Idempotent: safe to call from several scenes in one session.
func ensure_buses() -> void:
	for bus_name in [BUS_AMBIENCE, BUS_SFX]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus(AudioServer.bus_count)
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")


func bus_index(bus_name: String) -> int:
	return AudioServer.get_bus_index(bus_name)


## Re-read configuration from disk and apply it. Called on ready and whenever
## the settings screen saves.
func apply_config() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) != OK:
		return
	if int(cfg.get_value("meta", "schema_version", 1)) != SCHEMA_VERSION:
		return
	_set_bus("Master", float(cfg.get_value("audio", "master_percent", 100.0)))
	_set_bus(BUS_AMBIENCE, float(cfg.get_value("audio", "ambience_percent", 70.0)))
	_set_bus(BUS_SFX, float(cfg.get_value("audio", "sfx_percent", 80.0)))
	var muted := bool(cfg.get_value("audio", "muted", false))
	AudioServer.set_bus_mute(bus_index("Master"), muted)


func set_volumes(master_percent: float, ambience_percent: float,
		sfx_percent: float, muted: bool) -> void:
	master_percent = clampf(master_percent, 0.0, 100.0)
	ambience_percent = clampf(ambience_percent, 0.0, 100.0)
	sfx_percent = clampf(sfx_percent, 0.0, 100.0)
	_set_bus("Master", master_percent)
	_set_bus(BUS_AMBIENCE, ambience_percent)
	_set_bus(BUS_SFX, sfx_percent)
	AudioServer.set_bus_mute(bus_index("Master"), muted)
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "schema_version", SCHEMA_VERSION)
	cfg.set_value("audio", "master_percent", master_percent)
	cfg.set_value("audio", "ambience_percent", ambience_percent)
	cfg.set_value("audio", "sfx_percent", sfx_percent)
	cfg.set_value("audio", "muted", muted)
	_preserve_display(cfg)
	var err := cfg.save(CONFIG_PATH)
	if err != OK:
		push_warning("AudioKit: could not write %s (err %d)" % [CONFIG_PATH, err])


## Kept in lockstep with ui_settings.gd; both write the same file and each
## preserves the other's section.
func _preserve_display(cfg: ConfigFile) -> void:
	var existing := ConfigFile.new()
	if existing.load(CONFIG_PATH) != OK:
		return
	var keys := _section_keys(existing, "display")
	for key in keys:
		cfg.set_value("display", key, existing.get_value("display", key))


func saved_volumes() -> Dictionary:
	var cfg := ConfigFile.new()
	if not _config_current(cfg):
		return {"master_percent": 100.0, "ambience_percent": 70.0,
		"sfx_percent": 80.0, "muted": false}
	return {
		"master_percent": float(cfg.get_value("audio", "master_percent", 100.0)),
		"ambience_percent": float(cfg.get_value("audio", "ambience_percent", 70.0)),
		"sfx_percent": float(cfg.get_value("audio", "sfx_percent", 80.0)),
		"muted": bool(cfg.get_value("audio", "muted", false)),
	}


func play(key: String) -> void:
	var path: String = STREAMS.get(key, "")
	if path == "":
		push_warning("AudioKit: unknown sound key '%s'" % key)
		return
	var stream := load(path) as AudioStream
	if stream == null:
		push_warning("AudioKit: could not load %s" % path)
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = BUS_SFX
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


func play_footstep() -> void:
	# Deterministic rotation keeps captures reproducible; random pitch is fake variance.
	play(FOOTSTEP_KEYS[_footstep_index % FOOTSTEP_KEYS.size()])
	_footstep_index += 1




func start_ambience(key: String) -> void:
	var path: String = STREAMS.get(key, "")
	if path == "":
		push_warning("AudioKit: unknown ambience key '%s'" % key)
		return
	stop_ambience()
	var stream := load(path) as AudioStream
	if stream == null:
		push_warning("AudioKit: could not load %s" % path)
		return
	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.stream = stream
	_ambience_player.bus = BUS_AMBIENCE
	add_child(_ambience_player)
	_ambience_player.finished.connect(_on_ambience_finished)
	_ambience_player.play()


func stop_ambience() -> void:
	if _ambience_player != null:
		_ambience_player.stop()
		_ambience_player.queue_free()
		_ambience_player = null


func _on_ambience_finished() -> void:
	# The wave was baked with faded edges; re-arming gives a seamless-enough loop
	# without touching import settings.
	if _ambience_player != null:
		_ambience_player.play()


func _set_bus(bus_name: String, percent: float) -> void:
	var idx := bus_index(bus_name)
	if idx == -1:
		return
	if percent <= 0.0:
		AudioServer.set_bus_volume_db(idx, -80.0)
	else:
		AudioServer.set_bus_volume_db(idx, linear_to_db(percent / 100.0))
