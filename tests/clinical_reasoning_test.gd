## P15 clinical reasoning mirror — lint-only tests.
##
## No Godot binary exists in this workspace; this file has never executed.
## Python coverage lives in tools/clinical/test_clinical.py (which runs and
## pins the same thresholds). This mirror keeps the same invariants visible on
## the GDScript side; do not claim it passes until Godot can run it.

const MIRROR := preload("res://scripts/clinical/clinical_reasoning.gd")


func test_fast_breathing_bands_exist() -> void:
	assert(MIRROR.FAST_BREATHING_2M_TO_12M == 50)
	assert(MIRROR.FAST_BREATHING_1Y_TO_5Y == 40)
	assert(MIRROR.AXILLARY_FEVER_C == 37.5)


func test_emergency_outranks_urgent() -> void:
	assert(MIRROR.ACTION_RANK["emergency_referral"] > MIRROR.ACTION_RANK["urgent_referral"])
	assert(MIRROR.ACTION_RANK["urgent_referral"] > MIRROR.ACTION_RANK["refer_for_review"])
	assert(MIRROR.ACTION_RANK["refer_for_review"] > MIRROR.ACTION_RANK["contact_prescriber"])


func test_chest_indrawing_blocks_supply() -> void:
	var facts := PackedStringArray(["chest_indrawing"])
	var result: Dictionary = MIRROR.evaluate_red_flags(facts, {}, 8, "child_2m_to_5y")
	assert(bool(result["unsafe_to_supply"]))
	assert(MIRROR.supply_is_unsafe("supply_with_counselling", result))
	assert(not MIRROR.supply_is_unsafe("urgent_referral", result))


func test_fast_breathing_fires_only_in_band() -> void:
	var ctx := {"respiratory_rate_per_min": 50}
	var infant: Dictionary = MIRROR.evaluate_red_flags(PackedStringArray(), ctx, 8, "child_2m_to_5y")
	assert(infant["triggered"].size() == 1)
	var ctx39 := {"respiratory_rate_per_min": 39}
	var child: Dictionary = MIRROR.evaluate_red_flags(PackedStringArray(), ctx39, 24, "child_2m_to_5y")
	assert(child["triggered"].size() == 0)
	var ctx44 := {"respiratory_rate_per_min": 44}
	var adult: Dictionary = MIRROR.evaluate_red_flags(PackedStringArray(), ctx44, 24, "child_2m_to_5y")
	assert(adult["triggered"].size() == 1)


func test_chest_pain_forces_emergency() -> void:
	var facts := PackedStringArray(["chest_pain_central", "sweating_with_chest_pain"])
	var result: Dictionary = MIRROR.evaluate_red_flags(facts, {}, 700, "adult")
	assert(result["most_urgent"] == "emergency_referral")
	assert(MIRROR.supply_is_unsafe("supply_with_counselling", result))
	assert(MIRROR.supply_is_unsafe("home_care_with_safety_netting", result))
