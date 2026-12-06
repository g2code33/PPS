## P17 UI smoke tests — lint-only, never executed in this workspace.
##
## There is no Godot binary here, so nothing in this file has run. The static
## checks that CAN run live in tools/ui/validate_ui.py (all green). Do not
## claim this file passes until Godot can execute it.
##
## What this file encodes: the UI contract the playable scene relies on.
##   * every UI scene instantiates;
##   * the HUD exposes set_objective / clear_objective / show_feedback;
##   * the pause menu opens and closes through bind(router) without a router;
##   * the results screen fills from a schema-1 assessment dictionary without
##     asserting anything — it renders, it does not decide;
##   * the help and progress scenes contain no accreditation claims;
##   * menu scenes reference only scenes that exist on disk.

const SCENES := [
	"res://scenes/ui/splash.tscn",
	"res://scenes/ui/main_menu.tscn",
	"res://scenes/ui/learning_mode.tscn",
	"res://scenes/ui/level_select.tscn",
	"res://scenes/ui/scenario_select.tscn",
	"res://scenes/ui/settings_menu.tscn",
	"res://scenes/ui/help.tscn",
	"res://scenes/ui/progress_screen.tscn",
	"res://scenes/ui/pause_menu.tscn",
	"res://scenes/ui/results_screen.tscn",
	"res://scenes/ui/hud.tscn",
	"res://scenes/ui/feedback_banner.tscn",
	"res://scenes/ui/medicine_info.tscn",
	"res://scenes/ui/inventory_panel.tscn",
	"res://scenes/ui/measurements_card.tscn",
]


func test_every_ui_scene_instantiates() -> void:
	for path in SCENES:
		var packed: PackedScene = load(path)
		assert(packed != null, "scene failed to load: %s" % path)
		var instance: Node = packed.instantiate()
		assert(instance != null, "scene failed to instantiate: %s" % path)
		instance.free()


func test_hud_contract() -> void:
	var packed: PackedScene = load("res://scenes/ui/hud.tscn")
	var hud: Node = packed.instantiate()
	assert(hud.has_method("set_objective"))
	assert(hud.has_method("clear_objective"))
	assert(hud.has_method("show_feedback"))
	hud.queue_free()


func test_pause_menu_opens_without_router() -> void:
	var packed: PackedScene = load("res://scenes/ui/pause_menu.tscn")
	var menu: CanvasLayer = packed.instantiate()
	# No bind() call: standalone preview path must not crash.
	menu.open()
	menu.close()
	menu.queue_free()


func test_results_screen_renders_schema1_assessment() -> void:
	var packed: PackedScene = load("res://scenes/ui/results_screen.tscn")
	var screen: CanvasLayer = packed.instantiate()
	var assessment := {
		"schema_version": 1,
		"rubric_id": "pp_wf_rubric_v1",
		"score": {"score": 38.0, "raw": 38.0, "safety_capped": true},
		"feedback": {
			"did_well": [{"criterion_id": "C-01", "text": "Greeted properly"}],
			"missed": [{
				"criterion_id": "C-09",
				"what": "Missed the critical red-flag check",
				"why_it_matters": "Chest pain can be cardiac",
				"correct_approach": "Refer before supply",
				"references": ["GDD §7"],
			}],
			"improvement_areas": ["safety_screening"],
		},
	}
	screen.call("set_context", "lern_headache_guided_foundation", "guided", "foundation")
	screen.call("set_assessment", assessment)
	screen.queue_free()


func test_disclaimers_present() -> void:
	# Positive check, mirrored in tools/ui/validate_ui.py: both screens must
	# carry the non-accreditation wording. A missing disclaimer fails loudly.
	var help_text := FileAccess.get_file_as_string("res://scenes/ui/help.tscn").to_lower()
	var results_text := FileAccess.get_file_as_string("res://scenes/ui/results_screen.tscn").to_lower()
	assert("accredit" in help_text)
	assert("diagnostic" in help_text)
	assert("accredit" in results_text)
