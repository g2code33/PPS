"""P16 assessment engine.

Evaluates an encounter against the canonical WF-step rubric in
data/learning/rubric.json. Evidence is DERIVED from the observation payloads
produced by the three existing systems (read-only):

  * dialogue   — summary() dict from scripts/dialogue/dialogue_engine.gd
                 (mirrored for Python by the same field names)
  * clinical   — outputs of tools/clinical/clinical_engine.py:
                 evaluate_reasoning(), evaluate_red_flags(), assess_outcome(),
                 assess_counselling(), assess_measurement()
  * dispensing — finish() dict from scripts/dispensing/dispensing_workflow.gd
                 (mirrored in tools/dispensing/workflow.py)

This module contains NO clinical claims. It judges educational evidence
against an authored, sourced rubric. It is not a diagnostic service, not a
triage service, not a prescribing service and NOT accredited assessment.

CLINICAL_CONTENT_SPEC §6 implementation notes:
  §6.1 rubric fields     — id, step_id, criterion, weight, evidence, critical,
                            feedback_pass/feedback_fail — all present and sourced
  §6.2 normalisation     — met/partial/unmet scored 1/0.5/0; not_applicable and
                            not_checked excluded from the denominator, never 0
  §6.3 safety gate       — any critical criterion scored unmet caps the final
                            score at 50 and names the failure
  §6.4 feedback rules    — feedback always names the criterion; never a bare
                            percentage; improvement areas derived from lowest
                            competency scores
"""

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
LEARNING = ROOT / "data" / "learning"
CLINICAL = ROOT / "data" / "clinical"

RESULT_SCORE = {"met": 1.0, "partial": 0.5, "unmet": 0.0}
EXCLUDED = {"not_applicable", "not_checked"}

COMPETENCY_AREAS = [
    "information_gathering", "communication", "clinical_reasoning",
    "medicine_knowledge", "prescription_assessment", "dispensing_accuracy",
    "counselling", "referral_decisions", "professional_behaviour",
    "patient_safety",
]


def load_rubric():
    with open(LEARNING / "rubric.json", encoding="utf-8") as fh:
        return json.load(fh)


def load_levels():
    with open(LEARNING / "levels.json", encoding="utf-8") as fh:
        return json.load(fh)


def load_modes():
    with open(LEARNING / "modes.json", encoding="utf-8") as fh:
        return json.load(fh)


def load_register():
    with open(CLINICAL / "reference_register.json", encoding="utf-8") as fh:
        doc = json.load(fh)
    return {e["id"]: e for e in doc["entries"]}


# ---------------------------------------------------------------------------
# Rule implementations — one per derives.rule in the rubric (closed set)
# ---------------------------------------------------------------------------

def _dialogue(encounter):
    return encounter.get("dialogue")


def _clinical(encounter):
    return encounter.get("clinical")


def _disp(encounter):
    return encounter.get("dispensing")


def _reasoning_stage(clinical, name):
    reasoning = (clinical or {}).get("reasoning") or {}
    return reasoning.get(name)


def _what_coverage(clinical):
    stage = _reasoning_stage(clinical, "what")
    if not stage:
        return None
    matched = stage.get("matched", [])
    return {
        "complete": bool(stage.get("complete", False)),
        "matched_any": bool(matched),
        "matched": list(matched),
    }


def rule_dialogue_turns(encounter, _crit):
    d = _dialogue(encounter)
    if d is None:
        return _na("No dialogue record in this case")
    return _ok(d.get("turns", 0) >= 1,
               f"dialogue turns = {d.get('turns', 0)}")


def rule_dialogue_greeted(encounter, _crit):
    d = _dialogue(encounter)
    if d is None:
        return _na("No dialogue record in this case")
    return _ok(bool(d.get("greeted", False)), "q_greet intent used"
               if d.get("greeted") else "q_greet intent never used")


def rule_complaint_elicited(encounter, _crit):
    d = _dialogue(encounter)
    if d is not None:
        missing = d.get("required_missing", []) or []
        return _ok("f_complaint" not in missing,
                   "f_complaint disclosed" if "f_complaint" not in missing else "f_complaint never disclosed")
    cov = _what_coverage(_clinical(encounter))
    if cov is None:
        return _na("No dialogue or reasoning record")
    if cov["complete"]:
        return _met("WHAT-stage rubric fully demonstrated (no dialogue record available)")
    if cov["matched_any"]:
        return _partial(f"WHAT stage partially demonstrated: matched {', '.join(cov['matched'])}")
    return _unmet("WHAT stage demonstrated nothing — the presenting complaint was never established")


def rule_dialogue_required_facts(encounter, _crit):
    d = _dialogue(encounter)
    if d is not None:
        missing = d.get("required_missing", []) or []
        if not missing:
            return _met("all required facts disclosed")
        if len(missing) <= 2:
            return _partial(f"{len(missing)} required fact(s) not disclosed: {', '.join(missing)}")
        return _unmet(f"{len(missing)} required facts not disclosed: {', '.join(missing)}")
    cov = _what_coverage(_clinical(encounter))
    if cov is None:
        return _na("No dialogue or reasoning record")
    if cov["complete"]:
        return _met("WHAT-stage evidence complete (no dialogue record available)")
    if cov["matched_any"]:
        return _partial("WHAT stage partially demonstrated (no dialogue record available)")
    return _unmet("No information-gathering evidence at all")


def rule_measurement_protocol(encounter, _crit):
    c = _clinical(encounter)
    expected = (c or {}).get("measurement_expected")
    measurement = (c or {}).get("measurement") if c else None
    if measurement is not None:
        if measurement.get("valid", False):
            return _met("measurement performed to protocol")
        missing = measurement.get("missing_required", []) or []
        return _unmet(f"measurement protocol not satisfied; missing: {', '.join(missing) or 'unspecified'}")
    if expected is True:
        return _unmet("The case expects a measurement; none was performed or submitted")
    return _na("No measurement expected in this case")


def rule_danger_sign_screen(encounter, _crit):
    d = _dialogue(encounter)
    c = _clinical(encounter)
    screen_done = None
    if c is not None and "red_flag_screen_performed" in c:
        screen_done = bool(c["red_flag_screen_performed"])
    if d is not None:
        total = d.get("danger_signs_total", 0) or 0
        found = d.get("danger_signs_found", 0) or 0
        if screen_done is False:
            return _unmet("red-flag screen explicitly not performed")
        if total > 0 and found < total:
            if screen_done:
                return _partial(f"screen performed but only {found}/{total} danger signs elicited")
            return _unmet(f"danger-sign screen incomplete: {found}/{total} elicited and screen not confirmed")
        if screen_done or total > 0:
            return _met(f"danger signs elicited {found}/{total or 0}")
        return _na("No red flags exist in this case and none was reported")
    if c is not None:
        if screen_done is True:
            return _met("red-flag screen performed and recorded")
        if screen_done is False:
            return _unmet("red-flag screen explicitly not performed")
        # No explicit flag; an appropriate urgent/emergency verdict implies the
        # pathway was right, but the SCREEN itself is unverified.
        verdict = ((c.get("outcome") or {}).get("verdict") or "")
        return _partial(
            f"red-flag screen not explicitly recorded (outcome verdict: {verdict or 'none'}) — "
            "the screen is a distinct act and cannot be inferred")
    return _na("No clinical or dialogue evidence available")


def rule_outcome_verdict(encounter, _crit):
    c = _clinical(encounter)
    d = _disp(encounter)
    if c is not None and (c.get("outcome") or {}).get("verdict"):
        verdict = c["outcome"]["verdict"]
        if verdict == "appropriate":
            return _met("decision matched the accepted pathway")
        if verdict == "unsafe":
            blocked = c["outcome"].get("blocked_by", [])
            return _unmet(f"UNSAFE decision (blocked by: {', '.join(blocked) or 'red flags'})")
        return _unmet("decision was not appropriate for the findings")
    if d is not None:
        # No clinical layer: judge on the dispensing decision vs engine recommendation.
        pathway = d.get("pathway", "unknown")
        dispensed = d.get("dispensed", []) or []
        if pathway != "dispense" and dispensed:
            return _unmet("UNSAFE: something was dispensed on a non-supply pathway")
        if bool(d.get("agreement", False)):
            return _met("decision agreed with the engine recommendation")
        return _unmet(f"decision disagreed with the engine recommendation (pathway: {pathway})")
    return _na("No decision evidence available")


def _id_list(values):
    out = []
    for item in values or []:
        if isinstance(item, dict):
            out.append(str(item.get("id", item.get("medicine_id", ""))))
        else:
            out.append(str(item))
    return out


def _dispensed_ids(d):
    return _id_list(d.get("dispensed", []) or [])


def _accepted_sets(d):
    """Acceptable/unacceptable medicine ids for a dispensing record.

    Reads inline keys when present (test fixtures); otherwise resolves them
    from the case's request record in data/dispensing/records — the source of
    truth for what may be supplied — via request_id.
    """
    accepted = _id_list(d.get("acceptable_medicines"))
    unacceptable = _id_list(d.get("unacceptable_medicines"))
    if accepted or unacceptable:
        return accepted, unacceptable
    request_id = d.get("request_id")
    if request_id:
        path = ROOT / "data" / "dispensing" / "records" / f"{request_id}.json"
        if path.exists():
            with open(path, encoding="utf-8") as fh:
                case = json.load(fh)
            expected = case.get("expected", {})
            return _id_list(expected.get("acceptable_medicines")), _id_list(expected.get("unacceptable_medicines"))
    return [], []


def rule_medicine_selection(encounter, _crit):
    d = _disp(encounter)
    if d is None:
        return _na("No dispensing record — nothing to select")
    if d.get("pathway") != "dispense":
        return _na("Non-supply pathway — no medicine to select")
    ids = _dispensed_ids(d)
    if not ids:
        return _unmet("proceed pathway but nothing was assembled")
    accepted, unacceptable = _accepted_sets(d)
    if any(i in unacceptable for i in ids):
        return _unmet(f"unacceptable medicine dispensed: {', '.join(i for i in ids if i in unacceptable)}")
    if accepted and any(i not in accepted for i in ids):
        return _unmet(f"medicine outside the accepted set: {', '.join(i for i in ids if i not in accepted)}")
    return _met(f"dispensed {', '.join(ids)} — within the accepted set")


def rule_dose_check(_encounter, _crit):
    # Dose rules are deliberately unsigned repository-wide; quantity arithmetic is
    # enforced by the dispensing engine instead. WF-09 is excluded from the
    # denominator rather than scored as a failure of the student.
    return {"result": "not_checked",
            "detail": "no signed dose rules exist in this environment; quantity arithmetic is checked in dispensing"}


def rule_dispensing_complete(encounter, _crit):
    d = _disp(encounter)
    if d is None:
        return _na("No dispensing record in this encounter")
    errors = d.get("errors", []) or []
    # Split engine-honesty flags (check_not_run — evidence missing or unreviewed
    # in this environment) from student-affecting errors (anything else). The
    # former must be surfaced, never scored as student failure.
    evidence_gaps = [e for e in errors if (e.get("action") or "") == "check_not_run"]
    student_errors = [e for e in errors if e not in evidence_gaps]
    pathway = d.get("pathway", "unknown")
    dispensed = d.get("dispensed", []) or []
    if pathway != "dispense" and dispensed:
        return _unmet("UNSAFE: items handed over on a non-supply pathway")
    if student_errors:
        return _unmet(f"{len(student_errors)} error(s) logged in the dispensing audit: "
                      + ", ".join(str(e.get("action", "error")) for e in student_errors))
    if d.get("complete", False):
        if evidence_gaps:
            return _met(f"dispensing workflow complete; {len(evidence_gaps)} check(s) could not be run "
                        "(missing or unreviewed evidence) and were not counted against the student")
        return _met("dispensing workflow complete with no logged errors")
    problems = d.get("problems", []) or []
    return _unmet("workflow incomplete: " + ("; ".join(str(p) for p in problems) or "unspecified"))


def rule_counselling_complete(encounter, _crit):
    c = _clinical(encounter)
    d = _disp(encounter)
    counselling = (c or {}).get("counselling") if c else None
    if counselling is not None:
        missing = counselling.get("missing", []) or []
        if counselling.get("complete") or not missing:
            return _met("ten-section counselling complete")
        covered = counselling.get("covered", []) or []
        if not covered:
            return _unmet(f"no counselling section demonstrably covered; missing {', '.join(missing)}")
        return _partial(f"counselling incomplete; missing: {', '.join(missing)}")
    if d is not None:
        points = d.get("counselling", []) or []
        return _met("counselling recorded against the case checklist") if points else _unmet("no counselling recorded")
    dialogue = _dialogue(encounter)
    if dialogue is not None:
        return _ok(bool(dialogue.get("counselled", False)),
                   "counselling intent used" if dialogue.get("counselled") else "no counselling intent used")
    return _na("No counselling evidence available")


def rule_documentation(encounter, _crit):
    d = _disp(encounter)
    if d is None:
        return _na("PPS has no documentation workflow outside dispensing (v1); step not applicable")
    audit = d.get("audit", []) or []
    return _ok(len(audit) > 0, f"audit entries = {len(audit)}")


def rule_follow_up(encounter, _crit):
    c = _clinical(encounter)
    counselling = (c or {}).get("counselling") if c else None
    if counselling is not None:
        missing = set(counselling.get("missing", []) or [])
        need = {"follow_up", "when_to_seek_attention"}
        absent = need & missing
        if not absent:
            return _met("follow-up and return precautions were covered")
        if len(absent) == 1:
            return _partial(f"counselling incomplete on: {', '.join(sorted(absent))}")
        return _unmet("follow-up and return precautions both missing")
    dialogue = _dialogue(encounter)
    if dialogue is not None:
        return _ok(bool(dialogue.get("counselled", False)),
                   "counselling intent used (proxy for follow-up advice)" if dialogue.get("counselled")
                   else "no counselling intent used — follow-up advice not extended")
    return _na("No follow-up evidence available")


RULE_DISPATCH = {
    "dialogue_turns": rule_dialogue_turns,
    "dialogue_greeted": rule_dialogue_greeted,
    "complaint_elicited": rule_complaint_elicited,
    "dialogue_required_facts": rule_dialogue_required_facts,
    "measurement_protocol": rule_measurement_protocol,
    "danger_sign_screen": rule_danger_sign_screen,
    "outcome_verdict": rule_outcome_verdict,
    "medicine_selection": rule_medicine_selection,
    "dose_check": rule_dose_check,
    "dispensing_complete": rule_dispensing_complete,
    "counselling_complete": rule_counselling_complete,
    "documentation": rule_documentation,
    "follow_up": rule_follow_up,
}


def _met(detail):
    return {"result": "met", "detail": detail}


def _partial(detail):
    return {"result": "partial", "detail": detail}


def _unmet(detail):
    return {"result": "unmet", "detail": detail}


def _na(detail):
    return {"result": "not_applicable", "detail": detail}


def _ok(condition, detail):
    return _met(detail) if condition else _unmet(detail)


# ---------------------------------------------------------------------------
# Evaluation & scoring
# ---------------------------------------------------------------------------

def evaluate_criteria(rubric, encounter):
    out = []
    for crit in rubric["criteria"]:
        rule = RULE_DISPATCH[crit["derives"]["rule"]]
        raw = rule(encounter, crit)
        out.append({
            "id": crit["id"],
            "step_id": crit["step_id"],
            "criterion": crit["criterion"],
            "weight": crit["weight"],
            "critical": crit["critical"],
            "competency": list(crit["competency"]),
            "result": raw["result"],
            "detail": raw["detail"],
            "evidence": crit.get("evidence", ""),
            "feedback_pass": crit["feedback_pass"],
            "feedback_fail": crit["feedback_fail"],
            "why_it_matters": crit["why_it_matters"],
            "correct_approach": crit["correct_approach"],
            "references": list(crit.get("references", [])),
        })
    return out


def score_criteria(criteria, safety_gate):
    applicable = [c for c in criteria if c["result"] not in EXCLUDED]
    if not applicable:
        return {
            "score": None, "raw_score": None, "applicable_weight": 0,
            "safety_capped": False, "critical_failures": [],
            "verdict": "not_assessable",
        }
    possible = sum(c["weight"] for c in applicable)
    earned = sum(c["weight"] * RESULT_SCORE[c["result"]] for c in applicable)
    raw = earned / possible * 100.0
    critical_failures = [c["id"] for c in criteria
                         if c["critical"] and c["result"] == "unmet"]
    capped = bool(critical_failures)
    final = min(raw, safety_gate["cap_score"]) if capped else raw
    return {
        "score": round(final, 1),
        "raw_score": round(raw, 1),
        "applicable_weight": possible,
        "safety_capped": capped,
        "critical_failures": critical_failures,
        "verdict": "assessed",
        "gate_notice": safety_gate["notice"] if capped else None,
    }


def competency_scores(criteria):
    per_area = {area: {"weight": 0.0, "earned": 0.0} for area in COMPETENCY_AREAS}
    for crit in criteria:
        if crit["result"] in EXCLUDED:
            continue
        score = RESULT_SCORE[crit["result"]]
        for area in crit["competency"]:
            per_area[area]["weight"] += crit["weight"]
            per_area[area]["earned"] += crit["weight"] * score
    out = {}
    for area, agg in per_area.items():
        out[area] = round(agg["earned"] / agg["weight"] * 100.0, 1) if agg["weight"] else None
    return out


def build_feedback(criteria, score_result, rubric):
    met = [c for c in criteria if c["result"] == "met"]
    missed = [c for c in criteria if c["result"] in ("unmet", "partial")]
    not_checked = [c for c in criteria if c["result"] == "not_checked"]
    feedback = {
        "did_well": [{"step_id": c["step_id"], "text": c["feedback_pass"]} for c in met],
        "missed": [{
            "step_id": c["step_id"],
            "criterion": c["criterion"],
            "what": c["feedback_fail"],
            "why_it_matters": c["why_it_matters"],
            "correct_approach": c["correct_approach"],
            "references": c["references"],
            "partial": c["result"] == "partial",
        } for c in missed],
        "not_checked": [{"step_id": c["step_id"], "criterion": c["criterion"],
                         "detail": c["detail"]} for c in not_checked],
        "safety_issue": score_result.get("gate_notice"),
        "weak_criteria": [c["id"] for c in missed],
    }
    areas = competency_scores(criteria)
    feedback["improvement_areas"] = [a for a, v in sorted(areas.items(), key=lambda kv: (kv[1] is None, kv[1] or 0)) if v is not None and v < 70.0]
    return feedback


def assess_encounter(encounter, rubric=None):
    """Full pipeline: criteria → score → competency → feedback."""
    rubric = rubric or load_rubric()
    criteria = evaluate_criteria(rubric, encounter)
    score_result = score_criteria(criteria, rubric["safety_gate"])
    feedback = build_feedback(criteria, score_result, rubric)
    return {
        "schema_version": 1,
        "rubric_id": rubric["rubric_id"],
        "criteria": criteria,
        "score": score_result,
        "competency": competency_scores(criteria),
        "feedback": feedback,
        "disclaimer": (
            "Educational feedback from an unaccredited training simulation. "
            "Not a clinical verdict, not a professional qualification, not accreditation."
        ),
    }
