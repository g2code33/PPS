## P15 clinical reasoning mirror (GDScript).
##
## Lint-only: no Godot binary exists in this workspace. This file is a
## hand-kept mirror of tools/clinical/clinical_engine.py for the engine-side
## red-flag evaluation. It must NEVER fabricate a clinical value; every
## threshold below is authored data from data/clinical/red_flags.json and is
## pinned there by regression tests. Parity with the Python implementation is
## checked by tests/clinical_reasoning_test.gd (lint-only) and by
## tools/clinical/test_clinical.py::parity_checks().

const ACTION_RANK := {
	"contact_prescriber": 1,
	"refer_for_review": 2,
	"urgent_referral": 3,
	"emergency_referral": 4,
}

const SUPPLY_ACTIONS := ["supply_with_counselling", "home_care_with_safety_netting"]

## IMCI anchors, mirrored from data/clinical/red_flags.json (source_checked).
const FAST_BREATHING_2M_TO_12M := 50
const FAST_BREATHING_1Y_TO_5Y := 40
const AXILLARY_FEVER_C := 37.5

## Evaluate clinical red flags. Context:
##   facts: PackedStringArray of fact ids present (e.g. "chest_indrawing")
##   measurements: Dictionary of measurement name -> float
##   age_months: int, or -1 when unknown (age-bounded rules then never fire)
##   applies: "adult" | "child_2m_to_5y" | "any"
## Returns {"triggered": Array[String], "most_urgent": String, "unsafe_to_supply": bool}
static func evaluate_red_flags(facts: PackedStringArray, measurements: Dictionary,
		age_months: int, applies: String) -> Dictionary:
	var triggered: Array[String] = []
	var fact_set := {}
	for f in facts:
		fact_set[f] = true

	# General danger signs (IMCI, source_checked).
	for danger in ["unable_to_drink", "vomits_everything", "convulsions_history",
			"convulsing_now", "lethargic_or_unconscious"]:
		if fact_set.has(danger) and _applies("child_2m_to_5y", applies, age_months):
			triggered.append("rf_imci_danger")

	if fact_set.has("chest_indrawing") and _applies("child_2m_to_5y", applies, age_months):
		triggered.append("rf_imci_chest_indrawing")
	if fact_set.has("stridor_at_rest") and _applies("child_2m_to_5y", applies, age_months):
		triggered.append("rf_imci_stridor_calm")
	if fact_set.has("fever_present") and age_months >= 0 and age_months < 2:
		triggered.append("rf_imci_fever_young_infant")
	if fact_set.has("cough_over_14_days"):
		triggered.append("rf_imci_cough_over_14_days")
	if fact_set.has("thunderclap_headache"):
		triggered.append("rf_headache_thunderclap")
	if fact_set.has("neurological_deficit") or fact_set.has("stiff_neck") \
			or fact_set.has("vision_loss") or fact_set.has("papilloedema"):
		triggered.append("rf_headache_neuro_deficit")
	if fact_set.has("chest_pain_central") or fact_set.has("chest_pain_radiating") \
			or fact_set.has("sweating_with_chest_pain") or fact_set.has("chest_pain_exertional"):
		triggered.append("rf_chest_pain_acs")
	if fact_set.has("bloody_stools"):
		triggered.append("rf_diarrhoea_bloody_stool")

	# Counted respiratory rate, IMCI bands.
	if measurements.has("respiratory_rate_per_min") and age_months >= 0:
		var rr: float = float(measurements["respiratory_rate_per_min"])
		if age_months >= 2 and age_months < 12 and rr >= FAST_BREATHING_2M_TO_12M:
			triggered.append("rf_imci_fast_breathing_2m_12m")
		elif age_months >= 12 and age_months < 60 and rr >= FAST_BREATHING_1Y_TO_5Y:
			triggered.append("rf_imci_fast_breathing_1y_5y")

	# Blood pressure thresholds (WHO 2021, source_checked).
	if applies == "adult" or (applies == "any" and age_months >= 60):
		if measurements.has("systolic_bp_mmhg"):
			var sbp: float = float(measurements["systolic_bp_mmhg"])
			if sbp >= 140.0:
				triggered.append("rf_hypertension_sbp_140")
			if sbp >= 160.0:
				triggered.append("rf_hypertension_sbp_160")
		if measurements.has("diastolic_bp_mmhg"):
			var dbp: float = float(measurements["diastolic_bp_mmhg"])
			if dbp >= 90.0:
				triggered.append("rf_hypertension_dbp_90")
			if dbp >= 100.0:
				triggered.append("rf_hypertension_dbp_100")

	var most_urgent := ""
	var most_rank := 0
	for t in triggered:
		var rank := _rank_of(t)
		if rank > most_rank:
			most_rank = rank
			most_urgent = _action_of(t)
	return {
		"triggered": triggered,
		"most_urgent": most_urgent,
		"unsafe_to_supply": most_rank >= ACTION_RANK["urgent_referral"],
	}

static func _applies(band: String, applies: String, age_months: int) -> bool:
	if applies == "any":
		return true
	if applies == band:
		return true
	if age_months < 0:
		return true  # age unknown: do not suppress a possible danger sign
	return (age_months < 60) == (band == "child_2m_to_5y")

static func _rank_of(rule_id: String) -> int:
	return ACTION_RANK[_action_of(rule_id)]

static func _action_of(rule_id: String) -> String:
	match rule_id:
		"rf_chest_pain_acs", "rf_headache_thunderclap":
			return "emergency_referral"
		"rf_imci_danger", "rf_imci_chest_indrawing", "rf_imci_stridor_calm", \
			"rf_imci_fever_young_infant", "rf_headache_neuro_deficit":
			return "urgent_referral"
		"rf_imci_fast_breathing_2m_12m", "rf_imci_fast_breathing_1y_5y", \
			"rf_imci_cough_over_14_days", "rf_diarrhoea_bloody_stool", \
			"rf_hypertension_sbp_140", "rf_hypertension_dbp_90":
			return "refer_for_review"
		_:
			return "contact_prescriber"  # rf_hypertension_sbp_160 / dbp_100

## Safety gate: would supplying (or home-caring) now be unsafe given the
## triggered red flags? Mirror of the Python assess_outcome() gate.
static func supply_is_unsafe(proposed_action: String, red_flag_result: Dictionary) -> bool:
	if not SUPPLY_ACTIONS.has(proposed_action):
		return false
	return bool(red_flag_result.get("unsafe_to_supply", false))

## Element coverage for the WHAT/WHERE/WHY/HOW/DT reasoning stages. Returns
## matched/missing element ids; deliberately computes NO score or grade. The
## result is feedback for the student, mirroring tools/clinical/clinical_engine.py.
static func match_terms_coverage(match_terms: Array, text: String) -> Array[String]:
	var matched: Array[String] = []
	var haystack := " ".join(text.to_lower().split(" ", false))
	for term in match_terms:
		if haystack.contains(str(term).to_lower()):
			matched.append(str(term))
	return matched
