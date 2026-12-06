## P16 assessment gate mirror (GDScript).
##
## Lint-only: no Godot binary exists in this workspace, and nothing under
## scripts/ has ever executed. Hand-kept mirror of the deterministic scoring
## constants in tools/learning/assessment_engine.py. It computes NOTHING about
## clinical content — only the §6.3 safety-gate arithmetic and the result
## vocabulary shared with the rubric data in data/learning/rubric.json.

## CLINICAL_CONTENT_SPEC §6.3: any critical failure caps the encounter at 50.
const SAFETY_CAP := 50

const RESULT_MET := "met"
const RESULT_PARTIAL := "partial"
const RESULT_UNMET := "unmet"
const RESULT_NOT_CHECKED := "not_checked"
const RESULT_NOT_APPLICABLE := "not_applicable"

const RESULT_SCORE := {
	RESULT_MET: 1.0,
	RESULT_PARTIAL: 0.5,
	RESULT_UNMET: 0.0,
}

const COMPETENCY_AREAS := [
	"information_gathering", "communication", "clinical_reasoning",
	"medicine_knowledge", "prescription_assessment", "dispensing_accuracy",
	"counselling", "referral_decisions", "professional_behaviour",
	"patient_safety",
]

## Applies the §6.3 safety gate: given a normalised raw score (0-100) and
## whether any critical criterion failed, returns the score to report.
static func apply_safety_gate(raw_score: float, any_critical_failure: bool) -> Dictionary:
	if any_critical_failure and raw_score > SAFETY_CAP:
		return {"score": float(SAFETY_CAP), "capped": true}
	return {"score": raw_score, "capped": false}

## Normalises earned/possible into 0-100, excluding not_applicable and
## not_checked from the denominator (§6.2). Returns -1.0 when nothing is
## assessable so callers can render "not assessable" rather than 0%.
static func normalise(earned: float, possible: float) -> float:
	if possible <= 0.0:
		return -1.0
	return earned / possible * 100.0
