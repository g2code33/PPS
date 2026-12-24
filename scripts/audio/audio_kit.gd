extends Node
## AudioKit — the per-scene audio owner. Deliberately not an autoload (ADR-004
## keeps those for state that outlives a scene): every top-level scene that wants
## sound carries one of these as a child node.
##
## What it does: guarantees the two extra buses exist (Ambience, SFX under
## Master), applies the persisted volume configuration from
## user://pps_ui_settings.cfg, plays one-shot UI and object sounds, and fades the
## room ambience in and out. The beds are 12 s seamless loops imported with
## edit/loop_mode=1, so this never re-arms them on `finished`: the earlier version
## faded both edges and restarted, which put a hole of silence in the room every
## 12 s and was reported as a broken background sound.
##
## What it deliberately does not do: no music (the `Music` autoload owns it, and
## the GDD forbids music during consultations), no voice (spoken dialogue is the
## `Speech` autoload, ADR-015 — OS speech bypasses these buses entirely), no
## spatialisation of UI sounds.
##
## Persistence matches player_settings.gd: a small ConfigFile in user://, keyed
## and versioned. Failing to load or save must never block play.

const CONFIG_PATH := "user://pps_ui_settings.cfg"
const SCHEMA_VERSION := 1

const BUS_AMBIENCE := "Ambience"
const BUS_SFX := "SFX_World"
const BUS_SFX_UI := "SFX_UI"
const BUS_MUSIC := "Music"
const BUS_VOICE := "Voice"

## Bottom of a fade. Not -80: the bed should not be heard switching off.
const SILENT_DB := -36.0
## Long enough to feel like a room settling, short enough not to be an event.
const AMBIENCE_FADE_SECONDS := 1.4
## Default share of the ambience bus. The beds are quiet in absolute terms, but
## 70 % of a noise floor is still a noise floor; 45 % sits under the room.
const DEFAULT_AMBIENCE_PERCENT := 45.0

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
	for bus_name in [BUS_AMBIENCE, BUS_SFX, BUS_SFX_UI, BUS_MUSIC, BUS_VOICE]:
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
	var has_legacy_config := cfg.load(CONFIG_PATH) == OK \
		and int(cfg.get_value("meta", "schema_version", 1)) == SCHEMA_VERSION
	var master_percent := float(cfg.get_value("audio", "master_percent", 100.0)) \
		if has_legacy_config else 100.0
	var ambience_percent := float(cfg.get_value("audio", "ambience_percent", DEFAULT_AMBIENCE_PERCENT)) \
		if has_legacy_config else DEFAULT_AMBIENCE_PERCENT
	var sfx_percent := float(cfg.get_value("audio", "sfx_percent", 80.0)) \
		if has_legacy_config else 80.0
	var voice_percent := float(cfg.get_value("audio", "voice_percent", 80.0)) \
		if has_legacy_config else 80.0
	var music_percent := float(cfg.get_value("audio", "music_percent", 70.0)) \
		if has_legacy_config else 70.0
	var muted := bool(cfg.get_value("audio", "muted", false)) if has_legacy_config else false
	_set_bus("Master", master_percent)
	_set_bus(BUS_AMBIENCE, ambience_percent)
	_set_bus(BUS_SFX, sfx_percent)
	_set_bus(BUS_SFX_UI, sfx_percent)
	_set_bus(BUS_VOICE, voice_percent)
	var music := get_node_or_null("/root/Music")
	if music != null:
		music.call("set_volume", music_percent / 100.0)
	# SaveManager is the canonical owner of Master and SFX preferences. Keep the
	# legacy file as the migration source for Ambience, Voice, Music, and mute.
	var save_manager := get_node_or_null("/root/SaveManager")
	if save_manager != null and save_manager.has_method("get_settings"):
		var persisted: Dictionary = save_manager.call("get_settings")
		master_percent = clampf(float(persisted.get("master_volume", 1.0)) * 100.0, 0.0, 100.0)
		sfx_percent = clampf(float(persisted.get("sfx_volume", 0.80)) * 100.0, 0.0, 100.0)
		_set_bus("Master", master_percent)
		_set_bus(BUS_SFX, sfx_percent)
		_set_bus(BUS_SFX_UI, sfx_percent)
	AudioServer.set_bus_mute(bus_index("Master"), muted)
	# A muted Master silences music, effects and voices at once, which is
	# indistinguishable from "the game has no sound". Say it instead of leaving the
	# player to guess, and point at the one screen that undoes it.
	var master_db := AudioServer.get_bus_volume_db(bus_index("Master"))
	if muted or master_db < -60.0:
		push_warning("AudioKit: Master is %s (%.1f dB) — every sound is inaudible "
			% ["muted" if muted else "near zero", master_db]
			+ "until it is raised in Settings.")

func set_volumes(master_percent: float, ambience_percent: float,
		sfx_percent: float, muted: bool, music_percent: float = -1.0) -> void:
	master_percent = clampf(master_percent, 0.0, 100.0)
	ambience_percent = clampf(ambience_percent, 0.0, 100.0)
	sfx_percent = clampf(sfx_percent, 0.0, 100.0)
	if music_percent < 0.0:
		music_percent = float(saved_volumes().get("music_percent", 70.0))
	else:
		music_percent = clampf(music_percent, 0.0, 100.0)
	_set_bus("Master", master_percent)
	_set_bus(BUS_AMBIENCE, ambience_percent)
	_set_bus(BUS_SFX, sfx_percent)
	_set_bus(BUS_SFX_UI, sfx_percent)
	var music := get_node_or_null("/root/Music")
	if music != null:
		music.call("set_volume", music_percent / 100.0)
	AudioServer.set_bus_mute(bus_index("Master"), muted)
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "schema_version", SCHEMA_VERSION)
	cfg.set_value("audio", "master_percent", master_percent)
	cfg.set_value("audio", "ambience_percent", ambience_percent)
	cfg.set_value("audio", "sfx_percent", sfx_percent)
	cfg.set_value("audio", "music_percent", music_percent)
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
	for audio_key in ["voice_mode", "voice_percent"]:
		if existing.has_section_key("audio", audio_key):
			cfg.set_value("audio", audio_key, existing.get_value("audio", audio_key))


func saved_volumes() -> Dictionary:
	var cfg := ConfigFile.new()
	if not _config_current(cfg):
		return {"master_percent": 100.0, "ambience_percent": DEFAULT_AMBIENCE_PERCENT,
		"sfx_percent": 80.0, "music_percent": 70.0, "muted": false}
	return {
		"master_percent": float(cfg.get_value("audio", "master_percent", 100.0)),
		"ambience_percent": float(cfg.get_value("audio", "ambience_percent", DEFAULT_AMBIENCE_PERCENT)),
		"sfx_percent": float(cfg.get_value("audio", "sfx_percent", 80.0)),
		"music_percent": float(cfg.get_value("audio", "music_percent", 70.0)),
		"muted": bool(cfg.get_value("audio", "muted", false)),
	}


func play(key: String) -> void:
	# One shared pool and routing policy for UI cues; legacy scene-owned effects
	# continue through this kit until their world positions are supplied.
	var manager := get_node_or_null("/root/AudioManager")
	if key.begins_with("ui_") and manager != null:
		manager.call("play_ui", key)
		return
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
	# The beds loop in the stream itself (`edit/loop_mode=1` in the .import files)
	# and are written without edge fades, so the loop point is inaudible. The old
	# arrangement — faded edges plus a re-arm on `finished` — dipped to silence
	# once per loop, which is heard as pumping and is why the room tone was
	# reported as bad.
	_ambience_player.volume_db = SILENT_DB
	add_child(_ambience_player)
	_ambience_player.play()
	var fade := create_tween()
	fade.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	fade.tween_property(_ambience_player, "volume_db", 0.0, AMBIENCE_FADE_SECONDS)


func stop_ambience() -> void:
	if _ambience_player == null:
		return
	var player := _ambience_player
	_ambience_player = null
	# Fade before freeing: cutting a running noise bed dead is a click.
	var fade := create_tween()
	fade.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	fade.tween_property(player, "volume_db", SILENT_DB, AMBIENCE_FADE_SECONDS * 0.5)
	fade.tween_callback(player.queue_free)


func _set_bus(bus_name: String, percent: float) -> void:
	var idx := bus_index(bus_name)
	if idx == -1:
		return
	if percent <= 0.0:
		AudioServer.set_bus_volume_db(idx, -80.0)
	else:
		AudioServer.set_bus_volume_db(idx, linear_to_db(percent / 100.0))
