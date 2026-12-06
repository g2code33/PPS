## P16 assessment gate mirror — lint-only tests.
##
## No Godot binary exists in this workspace; this file has never executed.
## Python coverage lives in tools/learning/test_learning.py, which runs the same
## invariants. Do not claim this passes until Godot can run it.

const GATE := preload("res://scripts/learning/assessment_gate.gd")


func test_safety_cap_is_50() -> void:
	assert(GATE.SAFETY_CAP == 50)
	var gated: Dictionary = GATE.apply_safety_gate(93.0, true)
	assert(gated.get("capped", false) == true)
	assert(is_equal_approx(gated.get("score", 0.0), 50.0))


func test_gate_leaves_low_scores_alone() -> void:
	var unchanged: Dictionary = GATE.apply_safety_gate(38.0, true)
	assert(unchanged.get("capped", true) == false)
	assert(is_equal_approx(unchanged.get("score", 0.0), 38.0))


func test_gate_absent_failure_changes_nothing() -> void:
	var clean: Dictionary = GATE.apply_safety_gate(88.0, false)
	assert(clean.get("capped", true) == false)
	assert(is_equal_approx(clean.get("score", 0.0), 88.0))


func test_normalise_excludes_nothing() -> void:
	assert(is_equal_approx(GATE.normalise(7.0, 10.0), 70.0))
	assert(is_equal_approx(GATE.normalise(0.0, 0.0), -1.0))


func test_competency_areas_ten() -> void:
	assert(GATE.COMPETENCY_AREAS.size() == 10)
