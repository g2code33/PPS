extends SceneTree
## Runtime checks for AudioManager buses, cached WAV fallbacks, live settings,
## and pooled UI/spatial playback. Run with an isolated HOME directory.

const EXPECTED_CUES := [
	"ui_hover", "ui_click", "ui_confirm", "ui_tab", "ui_open", "ui_close", "ui_back", "rx_stamp",
	"clinical_success", "clinical_error", "level_up", "dialogue_blip",
	"bottle_pickup", "bottle_place", "footstep", "counter_bell",
	"pharmacy_ambience",
]

var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	print("AUDIO MANAGER TESTS")
	var audio_manager := root.get_node_or_null("PharmacyAudio")
	var legacy_audio_manager := root.get_node_or_null("AudioManager")
	var save_manager := root.get_node_or_null("SaveManager")
	_check("PharmacyAudio, the mainline AudioManager, and SaveManager autoloads are registered",
		audio_manager != null and legacy_audio_manager != null and save_manager != null)
	if audio_manager == null or legacy_audio_manager == null or save_manager == null:
		_report_and_quit()
		return

	for bus_name in ["Master", "UI", "SFX3D", "Ambience"]:
		var bus_index := AudioServer.get_bus_index(bus_name)
		_check("%s audio bus exists" % bus_name, bus_index >= 0)
		if bus_index >= 0 and bus_name != "Master":
			_check("%s routes to Master" % bus_name,
				String(AudioServer.get_bus_send(bus_index)) == "Master")

	var fallback_cache: Dictionary = audio_manager.get("_fallback_cache") as Dictionary
	var stream_cache: Dictionary = audio_manager.get("_stream_cache") as Dictionary
	_check("all catalog cues have a cached procedural fallback",
		fallback_cache.size() == EXPECTED_CUES.size())
	for cue_id in EXPECTED_CUES:
		var fallback := fallback_cache.get(cue_id) as AudioStreamWAV
		_check("%s fallback is cached as PCM16 mono at 22050 Hz" % cue_id,
			fallback != null
				and fallback.format == AudioStreamWAV.FORMAT_16_BITS
				and fallback.mix_rate == 22050
				and not fallback.stereo
				and fallback.data.size() > 0
				and fallback.data.size() % 2 == 0)
		var resolved_stream: AudioStream = audio_manager.get("_ambience_stream") as AudioStream \
			if cue_id == "pharmacy_ambience" else stream_cache.get(cue_id) as AudioStream
		_check("%s resolves to an audio stream" % cue_id, resolved_stream != null)

	var authored_click := stream_cache.get("ui_click") as AudioStream
	var click_fallback := fallback_cache.get("ui_click") as AudioStream
	_check("existing authored UI WAV takes priority over the synthesized fallback",
		authored_click != null and click_fallback != null
			and authored_click.get_instance_id() != click_fallback.get_instance_id())

	var ambience_fallback := fallback_cache.get("pharmacy_ambience") as AudioStreamWAV
	_check("procedural pharmacy ambience is a seamless forward loop",
		ambience_fallback != null
			and ambience_fallback.loop_mode == AudioStreamWAV.LOOP_FORWARD
			and ambience_fallback.loop_begin == 0
			and ambience_fallback.loop_end == ambience_fallback.data.size() / 2)

	var saved_settings: Dictionary = save_manager.call("get_settings")
	var settings_scene := (load("res://scenes/ui/settings_menu.tscn") as PackedScene).instantiate()
	root.add_child(settings_scene)
	await process_frame
	var master_slider := settings_scene.get_node(
		"SafeArea/Column/Scroll/Body/AudioCard/VBox/MasterRow/MasterSlider") as HSlider
	var sfx_slider := settings_scene.get_node(
		"SafeArea/Column/Scroll/Body/AudioCard/VBox/SfxRow/SfxSlider") as HSlider
	var ambience_slider := settings_scene.get_node(
		"SafeArea/Column/Scroll/Body/AudioCard/VBox/AmbienceRow/AmbienceSlider") as HSlider
	master_slider.value = 42.0
	sfx_slider.value = 31.0
	ambience_slider.value = 57.0
	await process_frame
	_check("Settings sliders immediately drive AudioManager buses through SaveManager",
		_is_bus_at_linear("Master", 0.42)
			and _is_bus_at_linear("UI", 0.31)
			and _is_bus_at_linear("SFX3D", 0.31)
			and _is_bus_at_linear("Ambience", 0.57))
	settings_scene.queue_free()
	await process_frame
	save_manager.call("update_settings", saved_settings)
	await process_frame
	_check("restoring saved settings restores the same bus mix",
		_is_bus_at_linear("Master", float(saved_settings.get("master_volume", 1.0)))
			and _is_bus_at_linear("UI", float(saved_settings.get("sfx_volume", 0.80)))
			and _is_bus_at_linear("SFX3D", float(saved_settings.get("sfx_volume", 0.80)))
			and _is_bus_at_linear("Ambience", float(saved_settings.get("ambience_volume", 0.45))))

	audio_manager.call("play_ui", "ui_click")
	var ui_players: Array = audio_manager.get("_ui_players") as Array
	_check("UI playback uses the six-player pool", ui_players.size() == 6)
	_check("UI pool players route through the UI bus",
		ui_players.size() == 6 and (ui_players[0] as AudioStreamPlayer).bus == "UI")
	audio_manager.call("play_ui", "dialogue_blip", 0.07)
	var dialogue_pitch := (ui_players[1] as AudioStreamPlayer).pitch_scale
	_check("dialogue blips receive the specified 0.94–1.08 pitch variation",
		dialogue_pitch >= 0.94 and dialogue_pitch <= 1.08)

	var test_position := Vector3(1.25, 2.0, -3.5)
	audio_manager.call("play_sfx_3d", "bottle_pickup", test_position)
	var spatial_players: Array = audio_manager.get("_spatial_players") as Array
	_check("spatial playback uses the eight-player pool", spatial_players.size() == 8)
	var spatial_player := spatial_players[0] as AudioStreamPlayer3D
	_check("spatial pool uses inverse-distance attenuation on SFX3D",
		spatial_player.bus == "SFX3D"
			and spatial_player.attenuation_model
				== AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
			and spatial_player.global_position.is_equal_approx(test_position))

	audio_manager.call("start_pharmacy_ambience")
	await process_frame
	var ambience_player := audio_manager.get("_ambience_player") as AudioStreamPlayer
	_check("pharmacy ambience starts on the Ambience bus",
		ambience_player != null and ambience_player.is_playing()
			and ambience_player.bus == "Ambience")
	audio_manager.call("stop_pharmacy_ambience")
	await create_timer(0.75).timeout
	_check("pharmacy ambience stops cleanly after its fade",
		ambience_player != null and not ambience_player.is_playing())

	_report_and_quit()


func _is_bus_at_linear(bus_name: String, linear_volume: float) -> bool:
	var bus_index := AudioServer.get_bus_index(bus_name)
	if bus_index < 0:
		return false
	var expected_db := -80.0 if linear_volume <= 0.0 else linear_to_db(linear_volume)
	return is_equal_approx(AudioServer.get_bus_volume_db(bus_index), expected_db)


func _check(label: String, condition: bool) -> void:
	_checks += 1
	if condition:
		print("PASS ", label)
	else:
		_failures += 1
		push_error("FAIL " + label)


func _report_and_quit() -> void:
	print("AUDIO MANAGER TESTS — %d checks, %d failed" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)
