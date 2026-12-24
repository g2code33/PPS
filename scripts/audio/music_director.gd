extends Node
## MusicDirector — the menu soundtrack: a playlist, and the one rule about when it
## may be heard.
##
## Why this is an autoload
## -----------------------
## ADR-004 asks for an autoload only when a global service has independent
## consumers. The music bed is exactly that: it has to start on the first screen and
## survive every scene change. Started from the splash instead, the playlist would
## restart on every menu transition, which is the difference between a soundtrack
## and a stutter. ADR-014 records the decision.
##
## Why a playlist rather than one track
## ------------------------------------
## The soundtrack is supplied as several pieces, not one. A single player with a
## list behind it means a new piece is a file in a folder, not a code change: the
## director plays them in a fixed order and starts again at the top of the list.
##
## No shuffle. GDD §6 makes repeatability a requirement of the teaching case, and a
## soundtrack that picks a different order each launch makes a bug report
## irreproducible for no benefit.
##
## When it plays
## -------------
## It starts with the first screen and keeps playing through the menus. It fades
## out in the pharmacy, because GDD §10 forbids music during a consultation — a
## student listening to a tune is a student not listening to the patient — and the
## room's own ambience takes over there.
##
## The rule is applied by watching `get_tree().current_scene` rather than by asking
## each screen to announce itself. A menu added later cannot forget to call
## anything, and the pause menu (a CanvasLayer inside the play scene) is correctly
## treated as "still in play".
##
## When there is no track
## ----------------------
## Silence, and one warning in the log. A missing music file must never be a crash
## or a blocked boot: the game is complete without it.

## Where the soundtrack lives. One folder rather than hard-coded filenames: Godot
## only exposes an audio file once it has been imported, so the loader asks the
## folder what is there instead of insisting on a name a deliverer may not have
## used.
const MUSIC_DIR := "res://assets/audio/music"
## Played only when the folder above holds no supplied track. Holds the generated
## `menu_theme.ogg` from tools/audio/generate_music.py, so the game is not silent
## while the licensed soundtrack is on its way — and so a supplied track, dropped
## in the folder above, immediately takes over without any code change.
const FALLBACK_DIR := "res://assets/audio/music/fallback"
## Tried first, in this order, before the rest of the folder. `menu_theme` is the
## conventional name for "the one track", kept so a single-file delivery still
## plays first.
const PREFERRED_NAMES := ["menu_theme.ogg", "menu_theme.mp3", "menu_theme.wav"]
## Formats Godot can import. `.m4a`, `.aac` and `.flac` are not among them; the
## README in `assets/audio/music/` carries the ffmpeg line that converts them.
const TRACK_EXTENSIONS := ["ogg", "mp3", "wav"]
## The Web runtime used by this project has no imported OGG Vorbis loader. Keep
## Web on PCM (or MP3) so a missing loader cannot produce a wall of boot errors;
## native builds retain the supplied OGG playlist and its original ordering.
const WEB_TRACK_EXTENSIONS := ["mp3", "wav"]
## Music belongs to menus, not to rooms. The rule is stated as "which scenes may
## have music" rather than "which scenes may not", because the second form silently
## grants music to every scene added later — a candidate greybox, a test room, a
## second pharmacy. A room has no soundtrack; it has its furniture, its people and
## their voices.
const MENU_PREFIX := "res://scenes/ui/"

## Bus the music plays through. Created at runtime like Ambience and SFX, so the
## Master volume and the mute switch reach it without any extra wiring.
const BUS_NAME := "Music"
## Quiet enough to sit under a conversation, loud enough to be heard on a laptop.
const VOLUME_DB := -15.0
## Bottom of the fade. Not -80: the player should not hear the bed "switch off",
## it should simply not be there any more.
const SILENT_DB := -42.0

var _music_player: AudioStreamPlayer = null
var _bus: int = -1
var _tracks: Array[AudioStream] = []
## Which entry of `_tracks` is loaded. Survives a fade-out, so coming back from the
## pharmacy resumes the soundtrack where it left off instead of at track one.
var _index: int = 0
## What the director wants, not what the player is doing: a fade-out is still
## "wanted until it finishes".
var _wanted: bool = false
var _fade: Tween
var _music_volume_db: float = VOLUME_DB

@export var fade_seconds: float = 1.2
## Off leaves the soundtrack silent but keeps the system wired, e.g. for a headless
## test run where an audio driver is not guaranteed.
@export var enabled: bool = true


func _exit_tree() -> void:
	_wanted = false
	_kill_fade()
	if is_instance_valid(_music_player):
		_music_player.stop()
		_music_player.stream = null
	_tracks.clear()
	if _bus > 0 and _bus < AudioServer.bus_count \
			and AudioServer.get_bus_name(_bus) == BUS_NAME:
		AudioServer.remove_bus(_bus)
	_bus = -1


func _ready() -> void:
	# Headless smoke/unit runs have no audience and some audio backends keep an
	# OGG playback resource alive until the process exits. Keep those runs silent.
	if DisplayServer.get_name() == "headless":
		enabled = false
	if not enabled:
		return
	# The bed outlives scene changes and must keep ticking while anything is
	# paused, or a pause menu would silence the music by accident.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus()
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "Theme"
	_music_player.bus = BUS_NAME
	# Advance the playlist, do not repeat one stream: a `finished` signal per track
	# is the handover point, and a looping stream would never emit it.
	_music_player.finished.connect(_on_finished)
	add_child(_music_player)
	_tracks = load_tracks()
	if _tracks.is_empty():
		push_warning("MusicDirector: no importable track in %s or %s; running without music."
			% [MUSIC_DIR, FALLBACK_DIR])
		return
	# The first screen is already up by the time an autoload is ready, so this is
	# "when the game starts", not "when the splash finishes".
	_play()
	# One line in the Output panel that answers "is music a thing in this build?".
	# A soundtrack that is silent because the folder is empty and one that is silent
	# because a bus is muted look identical to a player, and this says which.
	print("Music: %d track(s) from %s — playing '%s' on the %s bus at %.1f dB"
		% [_tracks.size(), MUSIC_DIR if _scan(MUSIC_DIR).size() > 0 else FALLBACK_DIR,
		current_track_name(), BUS_NAME, AudioServer.get_bus_volume_db(_bus)])


# --- playlist ---------------------------------------------------------------

## The supplied tracks, or — when there are none — the generated fallback. A
## delivery dropped into the folder always wins; the fallback never plays over it.
func load_tracks() -> Array[AudioStream]:
	var supplied := _scan(MUSIC_DIR)
	if not supplied.is_empty():
		return supplied
	return _scan(FALLBACK_DIR)


## Every importable track in one folder, preferred names first, then the rest in
## alphabetical order. Alphabetical rather than discovery order because a folder
## listing is not guaranteed to be stable between platforms.
func _scan(folder: String) -> Array[AudioStream]:
	var found: Array[AudioStream] = []
	var seen := {}
	for file_name in PREFERRED_NAMES:
		_add_track(found, seen, folder, file_name)
	var dir := DirAccess.open(folder)
	if dir != null:
		var names := dir.get_files()
		names.sort()
		for raw_name in names:
			# An exported build also lists import sidecars.
			_add_track(found, seen, folder,
				raw_name.trim_suffix(".import").trim_suffix(".remap"))
	return found


func _add_track(into: Array[AudioStream], seen: Dictionary, folder: String,
		file_name: String) -> void:
	if file_name == "" or seen.has(file_name):
		return
	seen[file_name] = true
	var allowed_extensions := WEB_TRACK_EXTENSIONS if OS.has_feature("web") else TRACK_EXTENSIONS
	if not (file_name.get_extension().to_lower() in allowed_extensions):
		return
	var path := "%s/%s" % [folder, file_name]
	if not ResourceLoader.exists(path):
		return
	var stream := load(path) as AudioStream
	if stream != null:
		into.append(stream)


## Playlist length. Zero means the game is running silent by design (no files
## committed yet), not that something broke.
func track_count() -> int:
	return _tracks.size()


func has_track() -> bool:
	return not _tracks.is_empty()


## The track currently loaded, or "" when there is no soundtrack. For the log and
## for tests; nothing in gameplay should branch on it.
func current_track_name() -> String:
	if _tracks.is_empty():
		return ""
	var resource := _tracks[_index].resource_path
	return resource.get_file()


func _on_finished() -> void:
	# The playlist is the loop: with one track this means "play it again", with
	# three it means "next". No stream loops on its own, so a finished track always
	# hands over cleanly rather than restarting under the same player.
	if not _wanted or _tracks.is_empty():
		return
	_play_from(_index + 1, false)


func _play_from(index: int, fade_in: bool) -> void:
	if _music_player == null or _tracks.is_empty():
		return
	_index = posmod(index, _tracks.size())
	_music_player.stream = _tracks[_index]
	if fade_in:
		_kill_fade()
		AudioServer.set_bus_volume_db(_bus, SILENT_DB)
	_music_player.play()
	if fade_in:
		_fade_to(_music_volume_db)


## Set the category level in linear 0..1. The playlist fade always targets this level.
func set_volume(linear_volume: float) -> void:
	_music_volume_db = VOLUME_DB + linear_to_db(clampf(linear_volume, 0.0, 1.0)) if linear_volume > 0.0 else -80.0
	if _bus >= 0 and _wanted and _music_player != null and _music_player.playing:
		_fade_to(_music_volume_db)
	elif _bus >= 0 and not _wanted:
		AudioServer.set_bus_volume_db(_bus, _music_volume_db)


# --- scene rule -------------------------------------------------------------

func _process(_delta: float) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var in_menu := scene.scene_file_path.begins_with(MENU_PREFIX)
	if in_menu and not _wanted:
		_play()
	elif not in_menu and _wanted:
		_stop()


## Menu side. Idempotent: called every frame from `_process` while a menu is up.
func _play() -> void:
	if not enabled or _music_player == null or _tracks.is_empty():
		return
	_wanted = true
	if _music_player.playing:
		return
	_play_from(_index, true)


## Gameplay side. Fades out, then pauses, so nothing is heard running under the
## fade and the track resumes where it stopped rather than from the beginning.
func _stop() -> void:
	_wanted = false
	if _music_player == null or not _music_player.playing:
		return
	_kill_fade()
	_fade_to(SILENT_DB)
	_fade.tween_callback(func() -> void:
		if not _wanted and _music_player != null:
			_music_player.stop())


func _fade_to(target_db: float) -> void:
	_fade = create_tween()
	_fade.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_fade.tween_method(_set_db, AudioServer.get_bus_volume_db(_bus), target_db,
		maxf(0.0, fade_seconds))


func _set_db(value: float) -> void:
	AudioServer.set_bus_volume_db(_bus, value)


func _kill_fade() -> void:
	if _fade != null and _fade.is_valid():
		_fade.kill()
	_fade = null


func _ensure_bus() -> void:
	_bus = AudioServer.get_bus_index(BUS_NAME)
	if _bus != -1:
		return
	AudioServer.add_bus(AudioServer.bus_count)
	_bus = AudioServer.bus_count - 1
	AudioServer.set_bus_name(_bus, BUS_NAME)
	AudioServer.set_bus_send(_bus, "Master")
	AudioServer.set_bus_volume_db(_bus, _music_volume_db)


## True while the bed is meant to be audible. Read by the smoke test, and by anyone
## who needs to know whether music is a thing in this build.
func is_playing() -> bool:
	return _wanted and _music_player != null and _music_player.playing
