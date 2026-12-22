extends SceneTree
## Headless audio contract tests: godot --headless --path . --script res://tests/audio_test.gd

const EVENT_IDS := [
	"ui_click", "ui_confirm", "ui_error", "ui_hover", "ui_back", "ui_panel_open",
	"ui_panel_close", "ui_toggle_on", "ui_toggle_off", "ui_notice", "ui_safety",
	"prescription_stamp", "barcode_scan",
	"pill_bottle_clink", "dispense_bag", "door_chime", "ambience_hvac",
]
const REQUIRED_BUSES := ["Master", "Music", "SFX_World", "SFX_UI", "Ambience", "Voice"]
var _checks := 0
var _failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var layout := load("res://resources/default_bus_layout.tres") as AudioBusLayout
	_check(layout != null, "default audio bus layout loads")
	for bus_name in REQUIRED_BUSES:
		_check(AudioServer.get_bus_index(bus_name) >= 0, "bus exists: " + bus_name)
	var manager := root.get_node_or_null("AudioManager")
	_check(manager != null, "AudioManager autoload exists")
	if manager != null:
		for event_id in EVENT_IDS:
			manager.call("play_ui", event_id)
			manager.call("play_world", event_id, Vector3(1.0, 0.0, 2.0))
		manager.call("play_ui", "not_a_registered_event")
		manager.call("play_world", "not_a_registered_event", Vector3.ZERO)
		manager.call("set_ambience", "ambience_hvac")
		manager.call("set_ambience", "")
		manager.call("set_music_state", "off")
		manager.call("set_music_state", "menu")
		_check(manager.get("_ui_players").size() <= 3, "UI pool cap is <= 3")
		_check(manager.get("_world_players").size() <= 2, "world/footstep pool cap is <= 2")
		for value in [0.0, 0.5, 1.0]:
			manager.call("set_bus_volume", "SFX_UI", value)
			var bus := AudioServer.get_bus_index("SFX_UI")
			var expected_db := -80.0 if value == 0.0 else linear_to_db(value)
			_check(absf(AudioServer.get_bus_volume_db(bus) - expected_db) < 0.05,
				"linear bus volume maps correctly: %.1f" % value)
		manager.call("set_bus_volume", "SFX_UI", 1.0)
		manager.call("set_bus_volume", "Voice", 1.0)
	var speech := root.get_node_or_null("Speech")
	_check(speech != null, "Speech autoload exists")
	if speech != null:
		var original_mode := str(speech.call("voice_mode"))
		var speech_events: Array[String] = []
		speech.connect("speech_started", func(_speaker: String, _identity: String) -> void:
			speech_events.append("started"))
		speech.connect("speech_finished", func(_speaker: String, _identity: String) -> void:
			speech_events.append("finished"))
		for mode in ["cadence", "tts"]:
			_check(bool(speech.call("set_voice_mode", mode)), "voice mode accepted: " + mode)
			speech.call("speak", "patient", "A warm test sentence.", true, "audio_test_patient")
			_check(speech_events.size() >= 2 and speech_events[-2] == "started"
				and speech_events[-1] == "finished", "speech signals emit for " + mode)
			_check(not bool(speech.call("is_speaking")), "headless speech completes for " + mode)
		var clean := str(speech.call("sanitize_tts_text", "[aside] *Take* #one (quiet)"))
		_check("aside" not in clean and "quiet" not in clean and "*" not in clean
			and "#" not in clean, "TTS text strips annotations and markdown")
		var count_before_off := speech_events.size()
		_check(bool(speech.call("set_voice_mode", "off")), "off voice mode accepted")
		speech.call("speak", "patient", "This remains text only.", true, "audio_test_patient")
		_check(speech_events.size() == count_before_off, "off mode emits no speech activity")
		speech.call("set_voice_mode", original_mode)
		for index in range(1, 7):
			var voice_path := "res://assets/audio/original/voice_cadence_%02d.wav" % index
			_check(ResourceLoader.exists(voice_path) and load(voice_path) is AudioStream,
				"cadence syllable imports: " + voice_path)
		# Let the playlist fade settle so its own menu-to-gameplay transition does
		# not compete with the speech-ducking tween in this bus-level contract.
		var music_director := root.get_node_or_null("Music")
		if music_director != null:
			music_director.set("enabled", false)
			music_director.call("_stop")
			await create_timer(float(music_director.get("fade_seconds")) + 0.1).timeout
		var music_bus := AudioServer.get_bus_index("Music")
		var start_db := AudioServer.get_bus_volume_db(music_bus)
		speech.emit_signal("speaking_changed", true)
		await create_timer(0.28).timeout
		_check(AudioServer.get_bus_volume_db(music_bus) <= start_db - 4.9,
			"speech ducks music bus by approximately 5 dB")
		speech.emit_signal("speaking_changed", false)
		await create_timer(0.52).timeout
		_check(absf(AudioServer.get_bus_volume_db(music_bus) - start_db) < 0.1,
			"speech restores music bus volume")
	print("AUDIO TESTS — %d checks, %d failed" % [_checks, _failures])
	quit(1 if _failures else 0)

func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("TEST PASS: " + description)
	else:
		_failures += 1
		push_error("TEST FAIL: " + description)
