extends SceneTree
## Headless career/tier persistence checks:
## godot --headless --path . --script res://tests/career_progression_test.gd
const Career = preload("res://scripts/progression/career_progression.gd")
const SAVE := "user://pps_career_progression_test.json"
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, description: String) -> void:
	if not value:
		failures += 1
		push_error("FAIL: " + description)
	else:
		print("PASS: " + description)

func _run() -> void:
	var absolute := ProjectSettings.globalize_path(SAVE)
	if FileAccess.file_exists(absolute): DirAccess.remove_absolute(absolute)
	var career = Career.new(SAVE)
	var initial: Dictionary = career.snapshot()
	check(initial.active_difficulty == "student" and initial.clinical_xp == 0 and initial.shift_day == 1 and not initial.has_started, "new profile starts at Day 01 in STUDENT tier")
	var tier_state: Dictionary = career.call("get_tier_save_state", "student")
	check(tier_state.pharmacy_progress == [0,0,0,0] and tier_state.shifts_completed == 0 and tier_state.best_grade == "N/A", "tier save exposes independent career fields")
	check(career.get_difficulty_profiles().size() == 6, "all six difficulty profiles are initialized independently")
	var start_state: Dictionary = career.call("start_or_continue_tier", "student", 0)
	check(start_state.ok and career.call("get_tier_save_state", "student").has_started, "start-or-continue activates only the selected tier save")
	var tiers: Array = career.call("get_difficulty_tiers")
	check(tiers.size() == 6 and tiers[0].id == "observer" and tiers[5].id == "consultant", "difficulty order and stable IDs load from data")
	check(tiers[0].has("guidance_level") and tiers[0].has("tempo_level") and tiers[0].has("strictness_level") and tiers[0].has("complexity_level") and tiers[0].has("rule_summary"), "tier dictionaries expose the shared UI contract")
	var observer: Dictionary = career.call("get_tier_definition", "observer")
	check(is_equal_approx(observer.xp_mult, 0.8) and is_equal_approx(observer.patience_mult, 1.4) and observer.hint_mode == "full_mentor", "observer runtime modifiers match data")
	var consultant: Dictionary = career.call("get_active_modifiers", "")
	career.call("set_active_difficulty", "consultant")
	consultant = career.call("get_active_modifiers", "")
	check(is_equal_approx(consultant.xp_multiplier, 2.0) and is_equal_approx(consultant.patience_multiplier, 0.65) and consultant.zero_tolerance_safety, "consultant runtime modifiers match data")

	career.call("set_active_difficulty", "student")
	var first: Dictionary = career.call("complete_encounter", {"score":10.0,"safe":true,"attempt_id":"student-run-1","competencies":{"triage":50}}, "guided", "student", "verified_scenario_fixture")
	check(first.ok and first.xp_gained == 10, "student tier XP applies configured multiplier")
	check(career.snapshot().competencies.triage == 2, "competency evidence updates mastery level")
	career.call("set_active_difficulty", "intern")
	check(career.snapshot().clinical_xp == 0 and career.snapshot().shift_day == 1, "switching tiers does not overwrite another tier")
	var intern_result: Dictionary = career.call("complete_encounter", {"score":10.0,"safe":true,"attempt_id":"intern-run-1"}, "independent", "intern", "verified_scenario_fixture")
	check(intern_result.xp_gained == 12, "intern tier XP uses 1.15 multiplier with integer rounding")
	career.call("set_active_difficulty", "student")
	check(career.snapshot().clinical_xp == 10 and career.snapshot().competencies.triage == 2, "student profile remains intact after another tier is played")
	var before: int = career.snapshot().clinical_xp
	var duplicate: Dictionary = career.call("complete_encounter", {"score":99.0,"safe":true,"attempt_id":"student-run-1"}, "guided", "student", "verified_scenario_fixture")
	check(not duplicate.ok and career.snapshot().clinical_xp == before, "duplicate attempt ID cannot award twice")
	var unsafe: Dictionary = career.call("complete_encounter", {"score":100.0,"safe":false,"critical_failure":true,"attempt_id":"student-unsafe"}, "guided", "student", "verified_scenario_fixture")
	check(unsafe.ok and unsafe.xp_gained == 0 and career.snapshot().zero_harm_streak == 0, "unsafe assessment earns no XP and resets the safety streak")

	var pharmacy_status: Array = career.call("get_pharmacy_progression_status", "student")
	check(pharmacy_status.size() == 4 and pharmacy_status[0].id == "dadmum_pharmacy" and pharmacy_status[0].unlocked, "status exposes four facilities with DADMUM as the open starter")
	check(pharmacy_status[1].id == "kronum_pharmacy" and pharmacy_status[1].required_difficulty_label == "INTERN+" and not pharmacy_status[1].unlocked, "Kronum follows DADMUM and requires INTERN+")
	check(not pharmacy_status[2].unlocked and pharmacy_status[2].required_difficulty_label == "PHARMACIST+", "Adom follows Kronum and requires PHARMACIST+")
	check(not pharmacy_status[3].unlocked and pharmacy_status[3].required_difficulty_label == "SPECIALIST+", "J&J follows Adom and requires SPECIALIST+")
	check(not career.call("complete_shift", "unknown_facility"), "shift progression rejects unknown pharmacy IDs")
	career.call("set_active_difficulty", "intern")
	for _i in range(3): check(career.call("complete_shift", "dadmum_pharmacy"), "qualifying DADMUM shift saves")
	var intern_status: Array = career.call("get_pharmacy_progression_status", "intern")
	check(intern_status[1].unlocked and intern_status[1].shifts_completed == 3 and intern_status[1].shifts_required == 3, "Kronum unlocks after three INTERN DADMUM shifts")
	career.call("set_active_difficulty", "student")
	check(career.snapshot().pharmacy_progress == [0, 0, 0, 0], "pharmacy progress remains independent by difficulty")
	career.call("set_active_difficulty", "pharmacist")
	for _i in range(3): career.call("complete_shift", "dadmum_pharmacy")
	for _i in range(3): career.call("complete_shift", "kronum_pharmacy")
	var pharmacist_status: Array = career.call("get_pharmacy_progression_status", "pharmacist")
	check(pharmacist_status[2].unlocked, "Adom unlocks after three Kronum shifts on PHARMACIST+")
	career.call("set_active_difficulty", "specialist")
	for _i in range(3): career.call("complete_shift", "dadmum_pharmacy")
	for _i in range(3): career.call("complete_shift", "kronum_pharmacy")
	for _i in range(3): career.call("complete_shift", "adom_pharmacy")
	check(career.call("get_pharmacy_progression_status", "specialist")[3].unlocked, "J&J unlocks after three Adom shifts on SPECIALIST+")
	check(career.call("get_pharmacy_progression_status", "specialist")[3].scene_available, "J&J has a named entry scene")
	check((career.call("get_blind_encounter_pool", "dadmum_pharmacy", "student") as Array).is_empty(), "no unmatched facility/tier scenarios are invented")
	career.call("set_sandbox_override", true)
	check(career.call("is_sandbox_override_active"), "debug build allows explicit sandbox override")
	var sandbox_status: Array = career.call("get_pharmacy_progression_status", "student")
	var all_facilities_unlocked := sandbox_status.size() == 4
	for facility in sandbox_status:
		if not bool(facility.get("unlocked", false)): all_facilities_unlocked = false
	check(all_facilities_unlocked, "debug sandbox unlocks all four facilities")
	var sandbox_start: Dictionary = career.call("start_or_continue_tier", "student", 3)
	check(sandbox_start.ok and sandbox_start.pharmacy_index == 3, "sandbox can jump to capstone J&J scene")
	check(not career.call("complete_shift", "dadmum_pharmacy"), "sandbox shifts do not award progression")
	var sandbox_encounter: Dictionary = career.call("complete_encounter", {"score":100.0,"safe":true,"attempt_id":"sandbox-run"}, "guided", "student", "lern_headache_guided_foundation")
	check(sandbox_encounter.sandbox and sandbox_encounter.xp_gained == 0, "direct encounter submission is also blocked in sandbox")
	check(career.call("can_access", "lern_headache_guided_foundation", true), "sandbox can inspect an existing scenario without progression")
	career.call("set_sandbox_override", false)
	check(not career.call("can_access", "invented_case", true), "sandbox does not grant access to unknown case IDs")

	var restored = Career.new(SAVE)
	check(restored.call("set_active_difficulty", "intern"), "difficulty can be switched after load")
	check(restored.snapshot().clinical_xp == 12, "per-tier XP round-trips through pps_save schema")
	restored.call("set_active_difficulty", "student")
	check(restored.snapshot().clinical_xp == 10 and restored.snapshot().zero_harm_streak == 0, "second tier's saved record remains distinct")
	var reset_result: Dictionary = restored.call("reset_difficulty_profile", "student")
	check(reset_result.ok and restored.snapshot().clinical_xp == 0 and restored.snapshot().shift_day == 1 and restored.snapshot().competencies.is_empty(), "reset clears only selected tier profile")
	restored.call("set_active_difficulty", "intern")
	check(restored.snapshot().clinical_xp == 12, "resetting student leaves intern profile unchanged")

	var corrupt_path := ProjectSettings.globalize_path(SAVE + ".corrupt")
	var corrupt_file := FileAccess.open(SAVE + ".corrupt", FileAccess.WRITE)
	corrupt_file.store_string("not-json")
	corrupt_file.close()
	var corrupt = Career.new(SAVE + ".corrupt")
	check(corrupt.snapshot().clinical_xp == 0 and corrupt.snapshot().active_difficulty == "student", "corrupt save uses safe defaults")
	print("CAREER PROGRESSION TESTS — %d failure(s)" % failures)
	quit(1 if failures else 0)
