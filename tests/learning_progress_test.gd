## P16 progress store mirror — lint-only tests.
##
## No Godot binary exists in this workspace; this file has never executed.
## Python coverage lives in tools/learning/test_learning.py, which runs the same
## invariants against tools/learning/progress_store.py. Do not claim this passes
## until Godot can run it.

const STORE := preload("res://scripts/learning/progress_store.gd")


func test_schema_version_is_one() -> void:
	assert(STORE.SCHEMA_VERSION == 1)
	assert(STORE.MAX_ATTEMPTS == 200)
	assert(STORE.LEVELS == ["foundation", "intermediate", "advanced"])
	assert(STORE.MODES == ["guided", "independent"])


func test_competency_areas_ten() -> void:
	assert(STORE.COMPETENCY_AREAS.size() == 10)
	assert("patient_safety" in STORE.COMPETENCY_AREAS)
	assert("dispensing_accuracy" in STORE.COMPETENCY_AREAS)


func test_identifier_validation() -> void:
	assert(STORE._valid_id("stu_0123456789ab", "stu_", 3, 32))
	assert(STORE._valid_id("att_0123456789ab", "att_", 6, 32))
	assert(not STORE._valid_id("John Doe", "stu_", 3, 32))
	assert(not STORE._valid_id("patient@example.com", "att_", 6, 32))


func test_timestamp_validation() -> void:
	assert(STORE._valid_timestamp("2026-12-06T10:30:00Z"))
	assert(not STORE._valid_timestamp("2026-12-06 10:30:00"))
	assert(not STORE._valid_timestamp("2026-12-6T10:30:00Z"))
	assert(not STORE._valid_timestamp("yesterday"))
