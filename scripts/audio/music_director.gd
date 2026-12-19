extends Node
## MusicDirector — the menu theme, and the one rule about when it plays.
##
## Why this is an autoload
## -----------------------
## ADR-004 asks for an autoload only when a global service has independent
## consumers. The theme bed is exactly that: it has to start on the first screen
## and survive every scene change. Started from the splash instead, the loop would
## restart on every menu transition, which is the difference between a soundtrack
## and a stutter. ADR-014 records the decision.
##
## When it plays
## -------------
## It starts with the first screen and keeps playing through the menus. It fades
## out in the pharmacy, because GDD §10 forbids music during a consultation — a
## student listening to a tune is a student not listening to the patient — and the
## room's own ambience takes over there.
##
## The rule is applied by watching `get_tree().current_scene` rather than by
## asking each screen to announce itself. A menu added later cannot forget to call
## anything, and the pause menu (a CanvasLayer inside the play scene) is correctly
## treated as "still in play".
##
## When there is no track
## ----------------------
## Silence, and one warning in the log. A missing music file must never be a crash
## or a blocked boot: the game is complete without it.

## Where the theme lives. One folder rather than three hard-coded filenames: Godot
## only exposes an audio file once it has been imported, so the loader asks the
## folder what is there instead of insisting on a name the deliverer may not have
## used.
const MUSIC_DIR := "res://assets/audio/music"
## Preferred names, tried in order before anything else in the folder.
const TRACK_NAMES := ["menu_theme.ogg", "menu_theme.mp3", "menu_theme.wav"]
## Formats Godot can import. `.m4a`, `.aac` and `.flac` are not among them; the
## README in `assets/audio/music/` carries the ffmpeg line that converts them.
const TRACK_EXTENSIONS := ["ogg", "mp3", "wav"]
const GAMEPLAY_PREFIX := "res://scenes/gameplay/"

## Bus the theme plays through. Created at runtime like Ambience and SFX, so the
## Master volume and the mute switch reach it without any extra wiring.
const BUS_NAME := "Music"
## Quiet enough to sit under a conversation, loud enough to be heard on a laptop.
const VOLUME_DB := -15.0
## Bottom of the fade. Not -80: the player should not hear the bed "switch off",
## it should simply not be there any more.
const SILENT_DB := -42.0

var _music_player: AudioStreamPlayer = null
var _bus: int = -1
## What the director wants, not what the player is doing: a fade-out is still
## "wanted until it finishes".
var _wanted: bool = false
var _fade: Tween

@export var fade_seconds: float = 1.2
## Off leaves the theme silent but keeps the system wired, e.g. for a headless
## test run where an audio driver is not guaranteed.
@export var enabled: bool = true


func _ready() -> void:
	# The bed outlives scene changes and must keep ticking while anything is
	# paused, or a pause menu would silence the music by accident.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus()
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "Theme"
	_music_player.bus = BUS_NAME
	_music_player.stream = load_track()
	add_child(_music_player)
	if _music_player.stream == null:
		push_warning("MusicDirector: no theme in %s; running without music."
			% MUSIC_DIR)
		return
	# The first screen is already up by the time an autoload is ready, so this is
	# "when the game starts", not "when the splash finishes".
	_play()


## The theme stream, or null when no track is installed. Loaded at runtime rather
## than preloaded so a missing file is a warning and not a parse-time failure.
func load_track() -> AudioStream:
	for file_name in TRACK_NAMES:
		var preferred := _ready_stream("%s/%s" % [MUSIC_DIR, file_name])
		if preferred != null:
			return preferred
	# Anything else the deliverer dropped in the folder, in a stable order so two
	# builds of the same project cannot pick different tracks.
	var dir := DirAccess.open(MUSIC_DIR)
	if dir == null:
		return null
	var names := dir.get_files()
	names.sort()
	for raw_name in names:
		# In an exported build the folder also lists import sidecars.
		var file_name := raw_name.trim_suffix(".import").trim_suffix(".remap")
		if not (file_name.get_extension().to_lower() in TRACK_EXTENSIONS):
			continue
		var stream := _ready_stream("%s/%s" % [MUSIC_DIR, file_name])
		if stream != null:
			return stream
	return null


func _ready_stream(path: String) -> AudioStream:
	if not ResourceLoader.exists(path):
		return null
	var stream := load(path) as AudioStream
	if stream == null:
		return null
	# Loop the bed: the track is a menu theme, and a theme that stops after one
	# pass leaves the main menu in silence for however long it is read.
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	elif stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	return stream


func _ensure_bus() -> void:
	_bus = AudioServer.get_bus_index(BUS_NAME)
	if _bus != -1:
		return
	AudioServer.add_bus(AudioServer.bus_count)
	_bus = AudioServer.bus_count - 1
	AudioServer.set_bus_name(_bus, BUS_NAME)
	AudioServer.set_bus_send(_bus, "Master")
	AudioServer.set_bus_volume_db(_bus, VOLUME_DB)


## Menu side. Idempotent: called every frame from `_process` while a menu is up.
func _play() -> void:
	if not enabled or _music_player == null or _music_player.stream == null:
		return
	_wanted = true
	if _music_player.playing:
		return
	_kill_fade()
	AudioServer.set_bus_volume_db(_bus, SILENT_DB)
	_music_player.play()
	_fade_to(VOLUME_DB)


## Gameplay side. Fades out, then stops, so the loop cannot be heard running under
## the fade.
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


func _process(_delta: float) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var in_play := scene.scene_file_path.begins_with(GAMEPLAY_PREFIX)
	if in_play and _wanted:
		_stop()
	elif not in_play and not _wanted:
		_play()


## True while the bed is meant to be audible. Read by the smoke test, and by
## anyone who needs to know whether music is a thing in this build.
func is_playing() -> bool:
	return _wanted and _music_player != null and _music_player.playing


## True when a track was found. False means the game is running silent by design
## (no file committed yet), not that something broke.
func has_track() -> bool:
	return _music_player != null and _music_player.stream != null
