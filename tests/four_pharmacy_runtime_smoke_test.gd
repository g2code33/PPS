extends SceneTree
## Milestone 0 cross-pharmacy runtime smoke test.
## This proves scene instantiation and shared runtime contracts only; it does not
## claim interactive clinical, NPC navigation, performance, or device coverage.

const PHARMACIES := [
	{"id": "DADMUM", "scene": "res://scenes/gameplay/pharmacy_play.tscn", "root": "PharmacyPlay"},
	{"id": "J_AND_J", "scene": "res://scenes/candidates/jj_pharmacy_stage2_greybox.tscn", "root": "JJPharmacyStage2Greybox"},
	{"id": "ADOM", "scene": "res://scenes/pharmacy_02/pharmacy_02_entry.tscn", "root": "Pharmacy02Entry"},
	{"id": "KRONUM", "scene": "res://scenes/pharmacy_03/kronum_community_pharmacy_entry.tscn", "root": "KronumCommunityPharmacyEntry"},
]

var _checks := 0
var _failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	for pharmacy in PHARMACIES:
		await _check_pharmacy(pharmacy)
	await _stop_test_ambience()
	_report()

func _stop_test_ambience() -> void:
	var pharmacy_audio := root.get_node_or_null("PharmacyAudio")
	if pharmacy_audio == null or not pharmacy_audio.has_method("stop_pharmacy_ambience"):
		return
	pharmacy_audio.call("stop_pharmacy_ambience")
	await create_timer(0.75).timeout
	var ambience_player := pharmacy_audio.get("_ambience_player") as AudioStreamPlayer
	if ambience_player != null:
		ambience_player.stream = null
	pharmacy_audio.set("_ambience_stream", null)
	await process_frame

func _check_pharmacy(spec: Dictionary) -> void:
	var id := str(spec["id"])
	if id == "J_AND_J":
		# Godot's text scene parser must not be given a Unicode escape that it
		# turns into a raw byte. Keep a real UTF-8 middle dot in the source.
		var unsupported_escape := "\\" + "u00b7"
		_check(not FileAccess.get_file_as_string(str(spec["scene"])).contains(unsupported_escape),
			id + ": scene text has no unsupported Unicode escape")
	var packed := load(str(spec["scene"])) as PackedScene
	_check(packed != null, id + ": PackedScene loads")
	if packed == null:
		return
	var world := packed.instantiate() as Node3D
	_check(world != null, id + ": root instantiates as Node3D")
	if world == null:
		return
	root.add_child(world)
	current_scene = world
	await process_frame
	await physics_frame
	_check(world.name == str(spec["root"]), id + ": expected root name")
	var environment := world.get_node_or_null("Environment")
	var player := world.get_node_or_null("Player")
	_check(environment != null, id + ": shared Environment instance exists")
	_check(player != null, id + ": shared Player instance exists")
	if player != null:
		_check(player.get_node_or_null("Body") is CharacterBody3D, id + ": player Body is CharacterBody3D")
		_check(player.get_node_or_null("Body/CameraRig") != null, id + ": player CameraRig exists")
	# Some pharmacies keep static geometry under Environment; Adom builds its
	# collision and fixtures from the entry director. Validate the assembled world
	# rather than imposing one scene-tree layout on every pharmacy.
	var collision_count := world.find_children("*", "CollisionShape3D", true, false).size()
	var nav_count := world.find_children("*", "NavigationRegion3D", true, false).size()
	_check(collision_count > 0, id + ": assembled runtime exposes collision geometry")
	_check(nav_count > 0 or world.find_children("*", "StaticBody3D", true, false).size() > 0,
		id + ": assembled runtime exposes navigation or static world geometry")
	if id == "DADMUM":
		_check(world.get_node_or_null("Patients") != null, id + ": patient subsystem is present")
		_check(world.get_node_or_null("ResultsScreen") != null, id + ": results surface is present")
	else:
		_check(world.get_node_or_null("Player/Body") != null, id + ": entry scene has playable body")
	var station := world.get_node_or_null("PrescriptionStation")
	_check(station != null and station.has_method("get_case_count")
		and world.get_node_or_null("Hud") != null,
		id + ": selected facility includes the live prescription station and shift HUD")
	world.queue_free()
	await process_frame

func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("PASS ", label)
	else:
		_failures.append(label)
		push_error("FAIL " + label)

func _report() -> void:
	print("FOUR PHARMACY RUNTIME SMOKE: %d checks, %d failures" % [_checks, _failures.size()])
	for failure in _failures:
		print("FAILED ", failure)
	quit(1 if not _failures.is_empty() else 0)
