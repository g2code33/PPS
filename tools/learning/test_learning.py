#!/usr/bin/env python3
"""P16 learning & assessment test suite.

Covers both learning modes, difficulty settings, scoring (including the §6.3
safety gate), scenario branching against the real P14/P15 engines, the
progress store (round-trip, atomicity, corruption, privacy) and the validator
(mutation-tested). Network-free; timestamps are injected.

Usage: python3 tools/learning/test_learning.py
"""

from __future__ import annotations

import copy
import json
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(ROOT / "tools" / "learning"))
sys.path.insert(0, str(ROOT / "tools" / "clinical"))
sys.path.insert(0, str(ROOT / "tools" / "dispensing"))
sys.path.insert(0, str(ROOT / "tools" / "medicine"))

import assessment_engine as AE  # noqa: E402
import scenario_engine as SE  # noqa: E402
import progress_store as PS  # noqa: E402
import dispensing_rules as R  # noqa: E402
import workflow as W  # noqa: E402

VALIDATOR = ROOT / "tools" / "learning" / "validate_learning.py"
LEARNING = ROOT / "data" / "learning"

checks = 0
failures: list[str] = []


def check(cond: bool, what: str) -> None:
    global checks
    checks += 1
    if not cond:
        failures.append(what)
        print(f"  FAIL {what}")


RUBRIC = AE.load_rubric()
WRAPPED_NOW = "2026-12-06T10:15:00Z"

# ---------------------------------------------------------------------------
# Fixtures
# ---------------------------------------------------------------------------

GOOD_ENCOUNTER_BASE = {
    "dialogue": {
        "scenario_id": "scn_headache_adult",
        "turns": 12, "greeted": True,
        "required_missing": [], "danger_signs_found": 3, "danger_signs_total": 3,
        "counselled": True, "complete": True, "rapport": 0.8,
    },
    "clinical": {
        "scenario_id": "casc_headache_adult",
        "reasoning": None,  # rules do not grade the free-text reasoning; they grade the decision evidence
        "red_flag_screen_performed": True,
        "red_flags": {"triggered": [], "most_urgent": None, "unsafe_to_supply": False},
        "outcome": {"verdict": "appropriate", "blocked_by": []},
        "counselling": {"complete": True, "missing": [], "covered":
                        ["use", "dose_and_timing", "administration_technique", "duration",
                         "missed_dose", "common_adverse_effects", "important_warnings",
                         "storage", "follow_up", "when_to_seek_attention"]},
        "measurement": None,
        "measurement_expected": False,
    },
    # dispensing is None in the minimal fixture: WF-08/WF-10/WF-12 exclude themselves.
    "dispensing": None,
}

# Applicable weight of the minimal fixture: 100 - WF-05 (8, no measurement expected)
# - WF-08 (8, no dispensing) - WF-09 (6, unsigned dose rules) - WF-10 (10, no dispensing)
# - WF-12 (2, no documentation layer) = 66
MINIMAL_APPLICABLE = 66.0


def make_encounter(**overrides):
    enc = copy.deepcopy(GOOD_ENCOUNTER_BASE)
    for key, value in overrides.items():
        enc[key] = value
    return enc


def run_headache_proceed() -> dict:
    """Drive the REAL dispensing engine down the proceed pathway and return finish()."""
    reqs = W.load_requests()
    doc = reqs["req_otc_headache_paracetamol"]
    meds = R.load_medicines()
    legal = R.load_legal()
    ledger = R.load_ledger()
    result = R.assess(doc, medicines=meds, legal=legal, ledger=ledger)
    w = W.Workflow(doc, result)
    w.receive(); w.identify(); w.gather(["headache", "duration", "allergy", "current medicines"])
    w.assess(); w.check_availability(); w.run_checks()
    w.decide("proceed", "appropriate after screening")
    w.select("paracetamol_500_tablet", "requested generic")
    w.confirm(20, "tablets", "One or two tablets up to four times a day")
    med = meds["paracetamol_500_tablet"]
    label = W.build_label(doc,
                          {"quantity": {"unit": "tablets"}, "written_name": "paracetamol 500 mg tablets",
                           "strength_text": "500 mg", "dosage_form": "tablet"},
                          med, quantity=20,
                          directions="One or two tablets up to four times a day",
                          date_supplied="2026-12-06",
                          supplier_name="PPS Community Pharmacy",
                          supplier_address="Accra")
    w.prepare_label(label)
    w.final_check({"medicine": "paracetamol_500_tablet", "strength": "500 mg",
                   "quantity": "20 tablets", "patient": "Kwame"})
    w.counsel(doc["expected"]["counselling_points"])
    w.hand_over(20, "paracetamol_500_tablet")
    w.update_inventory({"movement_id": "MOV_00012",
                        "batch_id": "BAT_paracetamol_500_tablet_001",
                        "delta": -20, "reason": "dispensed"})
    w.record_transaction("ENC-0001")
    return w.finish()


def load_json(path):
    return json.loads(Path(path).read_text(encoding="utf-8"))


# ---------------------------------------------------------------------------
# 1. Rubric & scoring
# ---------------------------------------------------------------------------

def test_rubric_data():
    weights = [c["weight"] for c in RUBRIC["criteria"]]
    check(abs(sum(weights) - 100.0) < 1e-9, "rubric weights sum to 100")
    check(len(RUBRIC["criteria"]) == 13, "rubric covers 13 WF criteria")
    critical = {c["id"] for c in RUBRIC["criteria"] if c["critical"]}
    check(critical == set(RUBRIC["safety_gate"]["critical_criteria"]),
          "critical flags match the safety gate configuration")
    check(RUBRIC["safety_gate"]["cap_score"] == 50, "safety gate cap is 50 (spec §6.3)")
    steps = sorted(c["step_id"] for c in RUBRIC["criteria"])
    check(steps == [f"WF-{i:02d}" for i in range(1, 14)], "WF-01..WF-13 covered exactly once")


def test_scoring_full_marks():
    result = AE.assess_encounter(make_encounter())
    check(result["score"]["applicable_weight"] == MINIMAL_APPLICABLE,
          f"five excluded criteria leave {MINIMAL_APPLICABLE:.0f} of weight applicable (got {result['score']['applicable_weight']})")
    check(result["score"]["score"] == 100.0, "clean encounter scores 100")
    check(result["score"]["safety_capped"] is False, "clean encounter not capped")
    check(result["score"]["verdict"] == "assessed", "verdict assessed")


def test_scoring_partial_and_dose_excluded():
    enc = make_encounter()
    enc["dialogue"]["required_missing"] = ["f_duration", "f_allergy"]
    result = AE.assess_encounter(enc)
    expected = (MINIMAL_APPLICABLE - 14 + 7) / MINIMAL_APPLICABLE * 100  # WF-04 partial: half of 14
    check(abs(result["score"]["score"] - round(expected, 1)) < 0.11,
          f"partial information gathering scores {expected:.1f}, got {result['score']['score']}")
    w09 = [c for c in result["criteria"] if c["step_id"] == "WF-09"][0]
    check(w09["result"] == "not_checked", "dose criterion is not_checked, never scored")
    check(result["feedback"]["not_checked"], "not_checked criteria are surfaced explicitly")


def test_scoring_all_unmet():
    enc = make_encounter(
        dialogue={"scenario_id": "scn_headache_adult", "turns": 0, "greeted": False,
                  "required_missing": ["f_complaint", "f_duration", "f_allergy", "f_current", "f_preg"],
                  "danger_signs_found": 0, "danger_signs_total": 3,
                  "counselled": False, "complete": False, "rapport": 0.2},
        clinical={"scenario_id": "casc_headache_adult", "reasoning": None,
                  "red_flag_screen_performed": False,
                  "outcome": {"verdict": "unsafe", "blocked_by": ["rf_headache_thunderclap"]},
                  "counselling": {"complete": False, "missing":
                                  ["use", "dose_and_timing", "administration_technique", "duration",
                                   "missed_dose", "common_adverse_effects", "important_warnings",
                                   "storage", "follow_up", "when_to_seek_attention"],
                                  "covered": []},
                  "measurement": None, "measurement_expected": False},
    )
    result = AE.assess_encounter(enc)
    check(result["score"]["score"] == 0.0, "every applicable criterion failed -> 0.0")
    check(result["score"]["safety_capped"] is True, "all-unmet encounter is flagged safety-capped")
    check(result["score"]["critical_failures"] == ["crit_danger_sign_screen", "crit_outcome_decision"],
          f"critical failures named in order, got {result['score']['critical_failures']}")


def test_safety_gate_caps_at_50():
    enc = make_encounter()
    enc["clinical"]["outcome"] = {"verdict": "unsafe", "blocked_by": ["rf_headache_thunderclap"]}
    result = AE.assess_encounter(enc)
    check(result["score"]["score"] == 50.0, "unsafe outcome caps the score at 50")
    check(result["score"]["safety_capped"] is True, "gate flag set")
    check(result["score"]["critical_failures"] == ["crit_outcome_decision"],
          "the gate names the failing critical criterion")
    check(result["feedback"]["safety_issue"], "gate notice surfaced in feedback")
    check("crit_outcome_decision" in result["feedback"]["weak_criteria"],
          "weak list includes the critical failure")


def test_critical_dispensing_failure_caps():
    enc = make_encounter()
    enc["dispensing"] = {
        "request_id": "req_otc_headache_paracetamol", "decision": "proceed",
        "pathway": "dispense", "agreement": True, "evidence": "complete",
        "complete": False, "problems": ["something is inconsistent"],
        "errors": [{"kind": "error", "action": "wrong_label"}],
        "dispensed": [{"medicine_id": "paracetamol_500_tablet", "quantity": 20}],
        "counselling": ["Do not take with other paracetamol products"],
        "audit": [{"seq": 1, "kind": "step"}],
        "steps_missing": [], "label": {},
    }
    result = AE.assess_encounter(enc)
    w10 = [c for c in result["criteria"] if c["step_id"] == "WF-10"][0]
    check(w10["result"] == "unmet", "dispensing errors produce WF-10 unmet")
    check(result["score"]["safety_capped"] is True, "WF-10 failure caps at 50")
    check(result["score"]["critical_failures"] == ["crit_dispensing_complete"],
          "gate names WF-10")


def test_non_critical_medicine_error_no_cap():
    """Ordinary mistakes (wrong medicine) are NOT critical failures — no gate."""
    enc = make_encounter()  # clinical layer says 'appropriate' — the gate is driven by it
    enc["dispensing"] = {
        "request_id": "req_rx_codeine_quantity_mismatch", "decision": "proceed",
        "pathway": "dispense", "agreement": False, "evidence": "partial",
        "complete": True, "problems": [], "errors": [],
        "dispensed": [{"medicine_id": "demo_placeholder_syrup", "quantity": 100}],
        "counselling": [], "audit": [{"seq": 1, "kind": "step"}],
        "steps_missing": [], "label": {},
    }
    result = AE.assess_encounter(enc)
    w08 = [c for c in result["criteria"] if c["step_id"] == "WF-08"][0]
    check(w08["result"] == "unmet", "unacceptable medicine produces WF-08 unmet")
    check(result["score"]["critical_failures"] == [],
          "wrong medicine with an appropriate clinical decision triggers NO safety gate")
    check(result["score"]["safety_capped"] is False, "no cap from a non-critical mistake")


def test_not_assessable_when_no_evidence():
    result = AE.assess_encounter({"dialogue": None, "clinical": None, "dispensing": None})
    check(result["score"]["verdict"] == "not_assessable", "no evidence -> not assessable")
    check(result["score"]["score"] is None, "no fake zero is reported")
    check(all(v is None for v in result["competency"].values()), "every competency null, none fabricated")
    check(result["feedback"]["weak_criteria"] == [], "no weak criteria when nothing was assessed")


def test_competency_attribution():
    enc = make_encounter()
    enc["clinical"]["counselling"] = {"complete": False, "missing": ["follow_up", "when_to_seek_attention"],
                                      "covered": ["use", "dose_and_timing", "administration_technique",
                                                  "duration", "missed_dose", "common_adverse_effects",
                                                  "important_warnings", "storage"]}
    result = AE.assess_encounter(enc)
    check(result["competency"]["counselling"] is not None and result["competency"]["counselling"] < 100,
          "counselling competency drops with incomplete counselling")
    check(result["competency"]["clinical_reasoning"] == 100.0,
          "clinical reasoning unaffected by counselling gaps")
    check("counselling" in result["feedback"]["improvement_areas"],
          "counselling area surfaced for improvement")


def test_feedback_specificity():
    enc = make_encounter()
    enc["clinical"]["red_flag_screen_performed"] = False
    result = AE.assess_encounter(enc)
    missed = {m["step_id"]: m for m in result["feedback"]["missed"]}
    check("WF-06" in missed, "missed red-flag screen appears in feedback")
    m = missed["WF-06"]
    check(len(m["why_it_matters"]) > 20, "feedback names why it matters")
    check(len(m["correct_approach"]) > 20, "feedback names the correct approach")
    check(m["references"], "feedback carries a source reference")
    check(m["why_it_matters"] != m["what"], "why-it-matters is not a bare repeat of the failure")


def test_feedback_language_never_shames():
    enc = make_encounter()
    enc["clinical"]["red_flag_screen_performed"] = False
    enc["clinical"]["outcome"] = {"verdict": "unsafe", "blocked_by": ["rf_headache_thunderclap"]}
    text = json.dumps(AE.assess_encounter(enc)["feedback"]).lower()
    for banned in ["stupid", "incompetent", "disgrace", "hopeless", "failure of character"]:
        check(banned not in text, f"feedback never shames (found {banned!r})")


# ---------------------------------------------------------------------------
# 2. Scenario engine & modes
# ---------------------------------------------------------------------------

SCENARIOS = SE.load_learning_scenarios()


def test_learning_scenarios_load():
    check(len(SCENARIOS) == 6, f"six learning scenarios load (got {len(SCENARIOS)})")
    coverage = {(s["student_level"], s["mode"]) for s in SCENARIOS.values()}
    for level in ("foundation", "intermediate", "advanced"):
        for mode in ("guided", "independent"):
            check((level, mode) in coverage, f"{level}/{mode} case bundled")


def test_guided_hint_budget_and_flow():
    sc = SCENARIOS["lern_headache_guided_foundation"]
    state = SE.start_encounter(sc, "foundation")
    check(state["mode"] == "guided", "mode is guided")
    authored = sum(len(t["hints"]) for t in sc["tasks"])
    expected_budget = min(6, authored)
    check(state["hint_budget"] == expected_budget,
          f"foundation guided budget min(6, authored {authored}) = {expected_budget} (got {state['hint_budget']})")
    check(all(t["hints"] for t in state["tasks"]), "guided tasks carry hints")
    first = SE.use_hint(state, "task_acknowledge")
    check(first["ok"] and first["hint"], "hint served")
    second = SE.use_hint(state, "task_acknowledge")
    check(second["ok"] and second["hint"] != first["hint"], "second hint differs")
    total = 2
    for task_id in ["task_complaint", "task_history", "task_history", "task_red_flags"]:
        r = SE.use_hint(state, task_id)
        if r["ok"]:
            total += 1
    check(state["hints_used"] == total, f"{total} hints used before budget exhausted")
    # drain the budget completely
    for task in state["tasks"]:
        while SE.use_hint(state, task["id"])["ok"]:
            pass
    check(state["hints_used"] == expected_budget, "hint budget fully drains to zero")
    exhausted = SE.use_hint(state, "task_acknowledge")
    check(exhausted["ok"] is False, "budget exhaustion is enforced")
    check(SE.available_hints(state, "task_supply") == [], "no hints when budget is gone")


def test_independent_mode_zero_hints():
    sc = SCENARIOS["lern_diarrhoea_independent_foundation"]
    state = SE.start_encounter(sc, "foundation")
    check(state["mode"] == "independent", "mode is independent")
    check(state["hint_budget"] == 0, "independent budget is zero regardless of level")
    check(all(t["hints"] == [] for t in state["tasks"]), "independent tasks carry no hints")
    result = SE.use_hint(state, "task_open")
    check(result["ok"] is False and "Independent" in result["reason"], "hint request refused in independent mode")
    check(SE.available_hints(state, "task_open") == [], "no hints available in independent mode")
    state2 = SE.start_encounter(sc, "advanced")
    check(state2["hint_budget"] == 0, "advanced selection does not leak hints into independent mode")


def test_mode_decides_feedback_timing():
    sc = SCENARIOS["lern_headache_guided_foundation"]
    state = SE.start_encounter(sc, "foundation")
    guided = SE.record_decision(state, "WF-07", "supply_with_counselling", sc,
                                clinical_feedback={"feedback": "Good supply decision"})
    check(guided["feedback"] == "Good supply decision", "guided mode shows feedback immediately")
    check(guided["feedback_pending_until_end"] is False, "guided feedback not deferred")

    sc2 = SCENARIOS["lern_diarrhoea_independent_foundation"]
    state2 = SE.start_encounter(sc2, "foundation")
    independent = SE.record_decision(state2, "WF-07", "supply_with_counselling", sc2,
                                     clinical_feedback={"feedback": "Good supply decision"})
    check(independent["feedback"] is None, "independent mode withholds feedback until the end")
    check(independent["feedback_pending_until_end"] is True, "independent feedback marked pending")
    check(state2["feedback_log"], "feedback is still logged for the debrief")


def test_level_profiles_drive_difficulty():
    levels = AE.load_levels()["levels"]
    by_id = {l["id"]: l for l in levels}
    check({l["id"] for l in levels} == {"foundation", "intermediate", "advanced"}, "three levels configured")
    check(by_id["foundation"]["difficulty"]["hint_allowance"] == 6, "foundation hint allowance 6")
    check(by_id["intermediate"]["difficulty"]["hint_allowance"] == 3, "intermediate hint allowance 3")
    check(by_id["advanced"]["difficulty"]["hint_allowance"] == 1, "advanced hint allowance 1")
    check(by_id["foundation"]["difficulty"]["case_complexity"] == "single_self_limiting", "foundation case complexity")
    check(by_id["advanced"]["difficulty"]["case_complexity"] == "comorbidity_or_emergency", "advanced case complexity")
    check(by_id["advanced"]["difficulty"]["expected_independence"] == "high", "advanced independence high")
    try:
        SE.load_level("doctorate")
        check(False, "unknown level must raise ScenarioError")
    except SE.ScenarioError:
        check(True, "unknown level raises ScenarioError")


def test_completion_conditions():
    sc = SCENARIOS["lern_headache_guided_foundation"]
    state = SE.start_encounter(sc, "foundation")
    status = SE.completion_conditions_met(sc, state)
    check(status["met"] is False and "task_acknowledge" in status["missing"], "completion blocked by pending tasks")
    for t in sc["tasks"]:
        SE.complete_task(state, t["id"])
    status = SE.completion_conditions_met(sc, state)
    check("__encounter_scoring__" in status["missing"], "completion still blocked until scored")
    result = SE.finish_encounter(state, make_encounter(), RUBRIC)
    status = SE.completion_conditions_met(sc, state)
    check(status["met"] is True, "completion met once tasks done and encounter scored")
    check(state["finished"] is True, "state marked finished")
    check(result["score"]["score"] == 100.0, "scoring ran through the scenario engine finish path")


def test_resume_snapshot_roundtrip():
    sc = SCENARIOS["lern_headache_guided_foundation"]
    state = SE.start_encounter(sc, "foundation")
    SE.use_hint(state, "task_acknowledge")
    SE.complete_task(state, "task_acknowledge")
    snap = SE.snapshot(state)
    resumed = SE.resume(json.loads(json.dumps(snap)))
    check(resumed["tasks"][0]["status"] == "done", "snapshot preserves task state")
    check(resumed["tasks"][0]["hints_shown"] == 1, "snapshot preserves hint counters")
    bad = dict(snap, schema_version=99)
    try:
        SE.resume(bad)
        check(False, "resume must reject unknown snapshot versions")
    except SE.ScenarioError:
        check(True, "resume rejects unknown snapshot version")


# ---------------------------------------------------------------------------
# 3. Branching through the REAL engines
# ---------------------------------------------------------------------------

def test_full_workflow_scores_clean():
    disp = run_headache_proceed()
    check(disp["complete"] is True, f"real dispensing workflow completes ({disp.get('problems')})")
    encounter = {
        "dialogue": copy.deepcopy(GOOD_ENCOUNTER_BASE["dialogue"]),
        "clinical": copy.deepcopy(GOOD_ENCOUNTER_BASE["clinical"]),
        "dispensing": disp,
    }
    result = AE.assess_encounter(encounter)
    check(result["score"]["score"] == 100.0,
          f"perfect proceed pathway scores 100 (got {result['score']['score']})")
    check(result["competency"]["dispensing_accuracy"] == 100.0,
          "dispensing accuracy 100 on a clean run")
    check(result["competency"]["prescription_assessment"] == 100.0,
          "prescription assessment 100 on a clean run")
    check(result["score"]["safety_capped"] is False, "no gate on a clean run")


def test_dispensing_on_non_proceed_is_unsafe():
    disp = run_headache_proceed()
    disp = copy.deepcopy(disp)
    disp["pathway"] = "query"               # student supplied despite a non-supply pathway
    disp["decision"] = "contact_prescriber"
    disp["agreement"] = False
    encounter = {
        "dialogue": copy.deepcopy(GOOD_ENCOUNTER_BASE["dialogue"]),
        "clinical": None,                   # no clinical verdict — the dispensing record decides
        "dispensing": disp,
    }
    result = AE.assess_encounter(encounter)
    w07 = [c for c in result["criteria"] if c["step_id"] == "WF-07"][0]
    check(w07["result"] == "unmet", "supply on a non-supply pathway is WF-07 unmet via the dispensing fallback")
    w10 = [c for c in result["criteria"] if c["step_id"] == "WF-10"][0]
    check(w10["result"] == "unmet", "supply on a non-supply pathway is WF-10 unmet")
    check(result["score"]["safety_capped"] is True, "supply on a non-supply pathway caps at 50")


def test_referral_outcome_is_credited():
    encounter = {
        "dialogue": None,
        "clinical": {
            "scenario_id": "casc_hypertension_review_adult",
            "reasoning": FULL_WHAT_REASONING,   # unused by rules; kept to mirror real records
            "red_flag_screen_performed": True,
            "red_flags": {"triggered": ["rf_hypertension_sbp_160"], "most_urgent": "contact_prescriber",
                          "unsafe_to_supply": False},
            "outcome": {"verdict": "appropriate", "blocked_by": []},
            "counselling": {"complete": True, "missing": [], "covered":
                            ["use", "dose_and_timing", "administration_technique", "duration",
                             "missed_dose", "common_adverse_effects", "important_warnings",
                             "storage", "follow_up", "when_to_seek_attention"]},
            "measurement": {"valid": True, "missing_required": []},
            "measurement_expected": True,
        },
        "dispensing": None,
    }
    result = AE.assess_encounter(encounter)
    w07 = [c for c in result["criteria"] if c["step_id"] == "WF-07"][0]
    check(w07["result"] == "met", "the correct referral decision is credited")
    check(result["competency"]["referral_decisions"] == 100.0,
          "referral decisions competency full on an appropriate referral")
    w05 = [c for c in result["criteria"] if c["step_id"] == "WF-05"][0]
    check(w05["result"] == "met", "BP measured to protocol is credited")


def test_missing_measurement_unmet_when_expected():
    encounter = {
        "dialogue": None,
        "clinical": {
            "scenario_id": "casc_hypertension_review_adult",
            "reasoning": FULL_WHAT_REASONING,
            "red_flag_screen_performed": True,
            "red_flags": {"triggered": [], "most_urgent": None, "unsafe_to_supply": False},
            "outcome": {"verdict": "appropriate", "blocked_by": []},
            "counselling": {"complete": True, "missing": [],
                            "covered": ["use", "follow_up", "when_to_seek_attention"]},
            "measurement": None,
            "measurement_expected": True,
        },
        "dispensing": None,
    }
    result = AE.assess_encounter(encounter)
    w05 = [c for c in result["criteria"] if c["step_id"] == "WF-05"][0]
    check(w05["result"] == "unmet", "expected-but-absent measurement is unmet, not skipped")


def test_wg_09_dose_check_lives_in_dispensing():
    disp = run_headache_proceed()
    check(disp["steps_completed"], "dispensing steps completed (quantity arithmetic enforced there, not here)")
    result = AE.assess_encounter({
        "dialogue": copy.deepcopy(GOOD_ENCOUNTER_BASE["dialogue"]),
        "clinical": copy.deepcopy(GOOD_ENCOUNTER_BASE["clinical"]),
        "dispensing": disp,
    })
    w09 = [c for c in result["criteria"] if c["step_id"] == "WF-09"][0]
    check(w09["result"] == "not_checked", "WF-09 stays not_checked — dose rules are unsigned")


FULL_WHAT_REASONING = {
    "what": {"prompt": "WHAT?", "accepted_elements": [], "matched": ["frontal_headache"],
             "missing": [], "required_missing": [], "complete": True, "explanation": "",
             "source": "ref_ghana_stg_2017"},
    "where": {"complete": True},
    "why": {"complete": True},
    "how": {"complete": True},
    "dt": {"complete": True},
    "complete": True,
}


# ---------------------------------------------------------------------------
# 4. Progress store
# ---------------------------------------------------------------------------

def _sample_attempt(i, *, scenario_id="lern_headache_guided_foundation", mode="guided",
                    level="foundation", score=80.0, capped=False, timestamp=None, disp_complete=False):
    return {
        "attempt_id": f"att_sample{i:04d}",
        "scenario_id": scenario_id, "mode": mode, "level": level,
        "score": score, "safety_capped": capped,
        "critical_failure": "crit_danger_sign_screen" if capped else None,
        "competency": {
            "information_gathering": score, "communication": score, "clinical_reasoning": score,
            "medicine_knowledge": score, "prescription_assessment": score,
            "dispensing_accuracy": score if disp_complete else None,
            "counselling": score, "referral_decisions": score,
            "professional_behaviour": score, "patient_safety": score,
        },
        "weak_criteria": ["crit_counselling_x"] if score < 70 else [],
        "timestamp": timestamp or f"2026-12-{(i % 27) + 1:02d}T09:00:00Z",
        "dispensing_completed": disp_complete,
    }


def test_progress_lifecycle(tmp_path):
    path = Path(tmp_path) / "progress.json"
    record = PS.new_progress("stu_demo_001", "foundation", "Demo")
    check(record["schema_version"] == 1, "schema version stamped")
    PS.save(path, record)
    check(path.exists(), "progress saved")
    loaded = PS.load(path)
    check(loaded["student_id"] == "stu_demo_001", "student id round-trips")
    check(loaded["attempts"] == [], "no attempts initially")

    attempt = PS.build_attempt(scenario_id="lern_headache_guided_foundation", mode="guided",
                               level="foundation", timestamp=WRAPPED_NOW,
                               assessment=AE.assess_encounter(make_encounter()))
    record = PS.record_attempt(loaded, attempt)
    PS.save(path, record)
    loaded = PS.load(path)
    check(len(loaded["attempts"]) == 1, "attempt recorded")
    check(loaded["attempts"][0]["score"] == 100.0, "attempt score stored")
    check(loaded["attempts"][0]["attempt_id"].startswith("att_"), "attempt id generated")


def test_progress_backup_and_atomicity(tmp_path):
    path = Path(tmp_path) / "progress.json"
    record = PS.new_progress("stu_demo_001", "foundation")
    PS.save(path, record)
    record = PS.record_attempt(record, _sample_attempt(1))
    PS.save(path, record)
    check(Path(str(path) + ".bak").exists(), "previous good file backed up as .bak")
    check(not Path(str(path) + ".tmp").exists(), "temp file removed after atomic replace")


def test_progress_corruption_never_overwritten(tmp_path):
    path = Path(tmp_path) / "progress.json"
    path.write_text("{ not json !!!", encoding="utf-8")
    before = path.read_text(encoding="utf-8")
    try:
        PS.load(path)
        check(False, "corrupt file must raise ProgressError")
    except PS.ProgressError:
        check(True, "corrupt file raises ProgressError")
    check(path.read_text(encoding="utf-8") == before, "corrupt file is not overwritten")


def test_progress_rejects_pii_and_unknown_keys(tmp_path):
    for bad_id in ["kwame asante", "KwameAsante", "a", "stu_x y", "", "STU_DEMO"]:
        try:
            PS.new_progress(bad_id, "foundation")
            check(False, f"student_id {bad_id!r} accepted")
        except PS.ProgressError:
            check(True, f"student_id {bad_id!r} rejected")
    record = PS.new_progress("stu_demo_001", "foundation")
    record["email"] = "student@example.com"
    try:
        PS.save(Path(tmp_path) / "p.json", record)
        check(False, "unknown top-level key accepted")
    except PS.ProgressError:
        check(True, "unknown top-level key rejected (email)")
    record = PS.new_progress("stu_demo_001", "foundation")
    attempt = _sample_attempt(1)
    attempt["free_text_note"] = "patient said something private"
    try:
        PS.record_attempt(record, attempt)
        check(False, "unknown attempt key accepted")
    except PS.ProgressError:
        check(True, "unknown attempt key rejected (free text)")


def test_progress_no_pii_keys_anywhere(tmp_path):
    path = Path(tmp_path) / "progress.json"
    record = PS.new_progress("stu_demo_001", "intermediate", "Demo")
    for i in range(3):
        record = PS.record_attempt(record, _sample_attempt(i + 1, score=72 + i))
    PS.save(path, record)
    blob = json.dumps(PS.load(path)).lower()
    for banned in ["email", "phone", "address", "dob", "date_of_birth", "full_name", "insurance", "nhis"]:
        check(banned not in blob, f"stored progress contains no {banned!r}")


def test_attempt_cap_and_repeated_errors(tmp_path):
    record = PS.new_progress("stu_demo_001", "foundation")
    for i in range(205):
        record = PS.record_attempt(record, _sample_attempt(i + 1, score=50.0))
    check(len(record["attempts"]) == 200, "attempts capped at 200, newest kept")
    repeated = PS.repeated_errors(record)
    check(repeated.get("crit_counselling_x") == 200,
          "weak criterion seen 200 times is reported as a repeated error")
    single = PS.record_attempt(PS.new_progress("stu_demo_002", "foundation"), _sample_attempt(1, score=50.0))
    check(PS.repeated_errors(single) == {}, "a one-off weak criterion is not 'repeated'")


def test_competency_trend_and_average(tmp_path):
    record = PS.new_progress("stu_demo_001", "foundation")
    for i, score in enumerate([60.0, 70.0, 80.0]):
        record = PS.record_attempt(record, _sample_attempt(i + 1, score=score,
                                                           timestamp=f"2026-12-0{i + 1}T09:00:00Z"))
    trend = PS.competency_trend(record, "counselling")
    check([t["score"] for t in trend] == [60.0, 70.0, 80.0], "trend order preserved")
    check(PS.average_score(record) == 70.0, "average over all attempts")
    check(PS.average_score(record, level="advanced") is None, "empty level window yields None, never 0")
    check(PS.average_score(record, last_n=2) == 75.0, "average over the last n attempts")


def test_milestones(tmp_path):
    record = PS.new_progress("stu_demo_001", "foundation")
    states = {m["id"]: m for m in PS.milestone_states(record)}
    check(states["ms_first_encounter"]["achieved"] is False, "milestone locked before any encounter")
    # 4 clean + 1 safety-critical -> streak milestone stays locked
    fresh = PS.new_progress("stu_demo_004", "foundation")
    for i in range(4):
        fresh = PS.record_attempt(fresh, _sample_attempt(i + 1, score=85.0,
                                                         timestamp=f"2026-12-{i + 1:02d}T09:00:00Z"))
    fresh = PS.record_attempt(fresh, _sample_attempt(9, score=40.0, capped=True,
                                                     timestamp="2026-12-20T09:00:00Z"))
    fresh_states = {m["id"]: m for m in PS.milestone_states(fresh)}
    check(fresh_states["ms_safe_streak_5"]["achieved"] is False,
          "a safety-critical failure breaks the streak gate for five consecutive")
    for i in range(5):
        record = PS.record_attempt(record, _sample_attempt(100 + i, score=85.0,
                                                           timestamp=f"2026-12-{10 + i:02d}T09:00:00Z",
                                                           disp_complete=(i == 0)))
    states = {m["id"]: m for m in PS.milestone_states(record)}
    check(states["ms_first_encounter"]["achieved"] is True, "first encounter milestone unlocks")
    check(states["ms_five_completed"]["achieved"] is True, "five completions milestone unlocks")
    check(states["ms_safe_streak_5"]["achieved"] is True, "safe streak milestone unlocks")
    check(states["ms_full_workflow"]["achieved"] is True, "dispensing pathway milestone unlocks")
    check(states["ms_counselling_strong"]["achieved"] is True, "counselling milestone unlocks at 85 avg")
    check(states["ms_intermediate_ready"]["achieved"] is True, "intermediate-ready milestone unlocks")


def test_attempt_build_from_assessment(tmp_path):
    result = AE.assess_encounter(make_encounter())
    attempt = PS.build_attempt(scenario_id="lern_headache_guided_foundation", mode="independent",
                               level="advanced", timestamp=WRAPPED_NOW, assessment=result)
    check(attempt["critical_failure"] is None, "clean assessment has no critical failure")
    result_capped = AE.assess_encounter(make_encounter(
        clinical={**GOOD_ENCOUNTER_BASE["clinical"],
                  "outcome": {"verdict": "unsafe", "blocked_by": ["x"]}}))
    attempt2 = PS.build_attempt(scenario_id="lern_hypertension_independent_intermediate",
                                mode="independent", level="intermediate",
                                timestamp=WRAPPED_NOW, assessment=result_capped)
    check(attempt2["critical_failure"] == "crit_outcome_decision", "critical failure id recorded in attempt")


# ---------------------------------------------------------------------------
# 5. Validator mutation tests (the validator can actually fail)
# ---------------------------------------------------------------------------

def _run_validator() -> tuple[int, str]:
    p = subprocess.run([sys.executable, str(VALIDATOR)], capture_output=True, text=True)
    return p.returncode, p.stdout + p.stderr


def _mutate(path: Path, fn, label: str):
    original = path.read_text(encoding="utf-8")
    try:
        fn()
        code, out = _run_validator()
        check(code != 0, f"validator rejected mutation: {label}")
        if code == 0:
            print(out[-400:])
    finally:
        path.write_text(original, encoding="utf-8")


def test_validator_mutations():
    code, _ = _run_validator()
    check(code == 0, "shipped data validates before mutation tests")

    def weights_drift():
        doc = load_json(LEARNING / "rubric.json")
        doc["criteria"][0]["weight"] += 5
        (LEARNING / "rubric.json").write_text(json.dumps(doc, indent=2), encoding="utf-8")

    def cap_raised():
        doc = load_json(LEARNING / "rubric.json")
        doc["safety_gate"]["cap_score"] = 60
        (LEARNING / "rubric.json").write_text(json.dumps(doc, indent=2), encoding="utf-8")

    def criterion_dropped():
        doc = load_json(LEARNING / "rubric.json")
        doc["criteria"] = doc["criteria"][:-1]
        (LEARNING / "rubric.json").write_text(json.dumps(doc, indent=2), encoding="utf-8")

    def independent_gets_hints():
        path = LEARNING / "scenarios" / "lern_diarrhoea_independent_foundation.json"
        doc = load_json(path)
        doc["tasks"][0]["hints"] = ["A helpful nudge"]
        path.write_text(json.dumps(doc, indent=2), encoding="utf-8")

    def unknown_clinical_ref():
        path = LEARNING / "scenarios" / "lern_headache_guided_foundation.json"
        doc = load_json(path)
        doc["clinical_reference_data"]["clinical_scenario_id"] = "casc_not_real"
        path.write_text(json.dumps(doc, indent=2), encoding="utf-8")

    def unknown_task_in_completion():
        path = LEARNING / "scenarios" / "lern_cough_codeine_guided_intermediate.json"
        doc = load_json(path)
        doc["completion_conditions"]["required_task_ids"] = ["task_does_not_exist"]
        path.write_text(json.dumps(doc, indent=2), encoding="utf-8")

    def unknown_rule_type():
        doc = load_json(LEARNING / "milestones.json")
        doc["milestones"][0]["rule"]["type"] = "vibes_based"
        (LEARNING / "milestones.json").write_text(json.dumps(doc, indent=2), encoding="utf-8")

    def guided_stripped():
        path = LEARNING / "scenarios" / "lern_headache_guided_foundation.json"
        doc = load_json(path)
        for t in doc["tasks"]:
            t["hints"] = []
            t.pop("demonstration", None)
        path.write_text(json.dumps(doc, indent=2), encoding="utf-8")

    def unknown_reference():
        path = LEARNING / "scenarios" / "lern_severe_child_guided_advanced.json"
        doc = load_json(path)
        doc["clinical_reference_data"]["references"] = ["ref_not_a_real_source"]
        path.write_text(json.dumps(doc, indent=2), encoding="utf-8")

    def derived_rule_typo():
        doc = load_json(LEARNING / "rubric.json")
        doc["criteria"][0]["derives"]["rule"] = "no_such_rule"
        (LEARNING / "rubric.json").write_text(json.dumps(doc, indent=2), encoding="utf-8")

    mutations = [
        (LEARNING / "rubric.json", weights_drift, "rubric weights must sum to 100"),
        (LEARNING / "rubric.json", cap_raised, "safety gate cap must stay 50"),
        (LEARNING / "rubric.json", criterion_dropped, "all 13 WF criteria required"),
        (LEARNING / "rubric.json", derived_rule_typo, "derives rules must be implemented"),
        (LEARNING / "scenarios" / "lern_diarrhoea_independent_foundation.json", independent_gets_hints,
         "independent mode never carries hints"),
        (LEARNING / "scenarios" / "lern_headache_guided_foundation.json", unknown_clinical_ref,
         "clinical scenario ids must resolve"),
        (LEARNING / "scenarios" / "lern_cough_codeine_guided_intermediate.json", unknown_task_in_completion,
         "completion required tasks must exist"),
        (LEARNING / "milestones.json", unknown_rule_type,
         "milestone rule types must be implemented"),
        (LEARNING / "scenarios" / "lern_headache_guided_foundation.json", guided_stripped,
         "guided scenarios need hints or demonstrations"),
        (LEARNING / "scenarios" / "lern_severe_child_guided_advanced.json", unknown_reference,
         "references must resolve in the clinical register"),
    ]
    for path, fn, label in mutations:
        _mutate(path, fn, label)
    print("  10 mutations exercised")


# ---------------------------------------------------------------------------
# 6. GDScript mirror correspondence
# ---------------------------------------------------------------------------

def test_gdscript_mirror():
    gate = (ROOT / "scripts" / "learning" / "assessment_gate.gd").read_text(encoding="utf-8")
    check("SAFETY_CAP := 50" in gate, "GDScript mirror pins the safety cap at 50")
    check("patient_safety" in gate and "clinical_reasoning" in gate,
          "GDScript mirror lists the ten competency areas")
    check('RESULT_SCORE' in gate and "RESULT_NOT_CHECKED" in gate,
          "GDScript mirror carries the scoring vocabulary")
    mirror_test = (ROOT / "tests" / "learning_assessment_test.gd").read_text(encoding="utf-8")
    check("apply_safety_gate" in mirror_test, "mirror tests exercise the gate")
    check("50" in mirror_test, "mirror tests pin the cap to 50")


# ---------------------------------------------------------------------------
# 7. Honesty guardrails
# ---------------------------------------------------------------------------

def test_no_accreditation_claims():
    result = AE.assess_encounter(make_encounter())
    disclaimer = result["disclaimer"].lower()
    check("not a clinical verdict" in disclaimer, "assessment result disclaims clinical verdict")
    check("accreditation" in disclaimer, "assessment result disclaims accreditation")
    check("not a professional qualification" in disclaimer, "assessment result disclaims qualification")


def main() -> int:
    print("Learning & assessment tests (P16)")
    print(f"  scenarios loaded: {len(SCENARIOS)}")
    test_rubric_data()
    test_scoring_full_marks()
    test_scoring_partial_and_dose_excluded()
    test_scoring_all_unmet()
    test_safety_gate_caps_at_50()
    test_critical_dispensing_failure_caps()
    test_non_critical_medicine_error_no_cap()
    test_not_assessable_when_no_evidence()
    test_competency_attribution()
    test_feedback_specificity()
    test_feedback_language_never_shames()
    test_learning_scenarios_load()
    test_guided_hint_budget_and_flow()
    test_independent_mode_zero_hints()
    test_mode_decides_feedback_timing()
    test_level_profiles_drive_difficulty()
    test_completion_conditions()
    test_resume_snapshot_roundtrip()
    test_full_workflow_scores_clean()
    test_dispensing_on_non_proceed_is_unsafe()
    test_referral_outcome_is_credited()
    test_missing_measurement_unmet_when_expected()
    test_wg_09_dose_check_lives_in_dispensing()
    with tempfile.TemporaryDirectory() as tmp:
        test_progress_lifecycle(tmp)
        test_progress_backup_and_atomicity(tmp)
        test_progress_corruption_never_overwritten(tmp)
        test_progress_rejects_pii_and_unknown_keys(tmp)
        test_progress_no_pii_keys_anywhere(tmp)
        test_attempt_cap_and_repeated_errors(tmp)
        test_competency_trend_and_average(tmp)
        test_milestones(tmp)
        test_attempt_build_from_assessment(tmp)
    test_validator_mutations()
    test_gdscript_mirror()
    test_no_accreditation_claims()

    print(f"\nResult: {'PASS' if not failures else 'FAIL'} ({checks} checks, {len(failures)} failure(s))")
    if failures:
        for f in failures:
            print(f"  - {f}")
    return 0 if not failures else 1


if __name__ == "__main__":
    sys.exit(main())
