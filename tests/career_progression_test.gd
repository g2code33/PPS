extends SceneTree
## Headless progression domain test:
## godot --headless --path . --script res://tests/career_progression_test.gd
const Career = preload("res://scripts/progression/career_progression.gd")
const SAVE := "user://saves/career_progression_test.json"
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
	var path := ProjectSettings.globalize_path(SAVE)
	if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	var career = Career.new(SAVE)
	check(career.snapshot().clinical_xp == 0 and career.snapshot().rank_id == "pharmacy_student", "new profile defaults to student with zero XP")
	check(not career.can_access("advanced"), "advanced content is rank-gated")
	check(career.can_access("advanced", true), "sandbox override grants access without progression")
	var result: Dictionary = career.complete_encounter({"score":100.0,"safe":true,"attempt_id":"attempt-1","competencies":{"triage":100,"otc_counseling":100}}, "independent", "foundation", "lern_headache_guided_foundation")
	check(result.ok and result.xp_gained == 15, "XP uses score, independent-mode and foundation multipliers")
	check(not career.is_unlocked("intermediate_cases"), "rank promotion waits for XP threshold")
	check(not career.complete_encounter({"score":100.0,"safe":true,"attempt_id":"attempt-1"}, "independent", "foundation", "duplicate").ok, "duplicate attempt id cannot award twice")
	for i in range(1, 18):
		career.complete_encounter({"score":100.0,"safe":true,"patient_safety":100.0,"attempt_id":"attempt-%d" % (i + 1),"competencies":{"triage":100,"otc_counseling":100}}, "independent", "foundation", "foundation_case")
	check(career.snapshot().rank_id == "clinical_clerkship_student", "XP plus safety and competencies promote to clerkship")
	check(career.is_unlocked("intermediate_cases"), "rank and competency thresholds trigger unlock")
	var restored = Career.new(SAVE)
	check(restored.snapshot().clinical_xp == career.snapshot().clinical_xp and restored.is_unlocked("intermediate_cases"), "save/load restores XP, rank and unlock")
	var before: int = restored.snapshot().clinical_xp
	restored.complete_encounter({"score":100.0,"safe":false,"critical_failure":true,"attempt_id":"unsafe-1"}, "independent", "advanced", "unsafe_case")
	check(restored.snapshot().clinical_xp == before and restored.snapshot().safe_streak == 0, "unsafe encounter awards no XP and resets safety streak")
	print("CAREER PROGRESSION TESTS — %d failure(s)" % failures)
	quit(1 if failures else 0)
