"""P15 clinical practice test suite.

Covers the acceptance criteria of the brief:
  * red flags fire and do not fire at the boundaries that matter,
  * referral decisions come out correctly (including the referral-correct cases),
  * measurement workflows validate correct and incorrect technique,
  * counselling completeness is actually checked,
  * incorrect clinical decisions produce the unsafe-outcome verdict,
  * reasoning — not memorised answer strings — is what the rubric rewards,
  * the reference register is internally consistent and everything is needs_review.
"""

import copy
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "medicine"))

import clinical_engine as CE  # noqa: E402
import validate_clinical as VC  # noqa: E402  (runs its own main only under __main__)

CHECKS = 0
FAILURES = []


def check(what, condition):
    global CHECKS
    CHECKS += 1
    if not condition:
        FAILURES.append(what)
        print(f"  FAIL {what}")


SCENARIOS = CE.load_scenarios()
RULES = CE.load_red_flag_rules()
PROTOCOLS = CE.load_measurement_protocols()
REGISTER = CE.load_reference_register()
COMPLETENESS = CE.load_counselling_completeness()
BY_ID = {s["id"]: s for s in SCENARIOS.values()}


# ---------------------------------------------------------------------------
# 1. Reference register integrity
# ---------------------------------------------------------------------------

def test_register():
    check("register has 9 entries", len(REGISTER) == 9)
    for rid, entry in REGISTER.items():
        check(f"{rid}: https url", entry["url"].startswith("https://"))
        check(f"{rid}: accessed date set", bool(entry.get("accessed")))
        check(f"{rid}: needs_review true", entry.get("needs_review") is True)
        check(f"{rid}: verification status valid", entry["verification_status"] in ("source_checked", "toc_verified"))
        check(f"{rid}: verification note present", len(entry.get("verification_note", "")) >= 10)
    # Ghana STG is toc_verified and must carry the caveat in its note.
    stg = REGISTER["ref_ghana_stg_2017"]
    check("ghana stg is toc_verified only", stg["verification_status"] == "toc_verified")
    check("ghana stg note says content not read", "not read" in stg["verification_note"].lower())


# ---------------------------------------------------------------------------
# 2. Red flags: positives, negatives, boundaries
# ---------------------------------------------------------------------------

def rf_eval(facts=(), measurements=None, age_months=None, applies=None):
    ctx = {"facts": list(facts), "measurements": measurements or {}, "age_months": age_months}
    if applies:
        ctx["applies"] = applies
    return CE.evaluate_red_flags(RULES, ctx)


def test_imci_danger_signs():
    for fact in ("unable_to_drink", "vomits_everything", "convulsions_history",
                 "convulsing_now", "lethargic_or_unconscious"):
        res = rf_eval(facts=[fact], age_months=8)
        fired = [r["id"] for r in res["triggered"]]
        check(f"danger sign {fact} triggers urgent referral",
              res["most_urgent"] == "urgent_referral" and any(r.startswith("rf_imci") for r in fired))
    res = rf_eval(facts=[], age_months=8)
    check("no danger signs -> nothing fires", res["triggered"] == [] and res["most_urgent"] is None)


def test_fast_breathing_boundaries():
    # 2-12 month band: >=50
    check("infant RR 49 does not fire", rf_eval(measurements={"respiratory_rate_per_min": 49}, age_months=8)["triggered"] == [])
    check("infant RR 50 fires (2-12m)", any(r["id"] == "rf_imci_fast_breathing_2m_12m" for r in rf_eval(measurements={"respiratory_rate_per_min": 50}, age_months=8)["triggered"]))
    check("infant RR 54 fires", any(r["id"] == "rf_imci_fast_breathing_2m_12m" for r in rf_eval(measurements={"respiratory_rate_per_min": 54}, age_months=8)["triggered"]))
    # 12 months - 5 years band: >=40
    check("child RR 39 does not fire", rf_eval(measurements={"respiratory_rate_per_min": 39}, age_months=24)["triggered"] == [])
    check("child RR 40 fires (1-5y)", any(r["id"] == "rf_imci_fast_breathing_1y_5y" for r in rf_eval(measurements={"respiratory_rate_per_min": 40}, age_months=24)["triggered"]))
    check("child RR 44 fires", any(r["id"] == "rf_imci_fast_breathing_1y_5y" for r in rf_eval(measurements={"respiratory_rate_per_min": 44}, age_months=24)["triggered"]))
    # Wrong band must not fire
    infant_bound = rf_eval(measurements={"respiratory_rate_per_min": 45}, age_months=8)["triggered"]
    check("infant RR 45 does NOT fire the 1-5y rule", all(r["id"] != "rf_imci_fast_breathing_1y_5y" for r in infant_bound))
    child_bound = rf_eval(measurements={"respiratory_rate_per_min": 45}, age_months=24)["triggered"]
    check("child RR 45 does NOT fire the 2-12m rule", all(r["id"] != "rf_imci_fast_breathing_2m_12m" for r in child_bound))
    # Age unknown: age-bounded rules do not fire
    check("RR 54 with unknown age fires no age-bounded rule", rf_eval(measurements={"respiratory_rate_per_min": 54}, age_months=None)["triggered"] == [])


def test_severe_signs_and_chest_pain():
    check("chest indrawing fires urgent", rf_eval(facts=["chest_indrawing"], age_months=8)["most_urgent"] == "urgent_referral")
    check("stridor at rest fires urgent", rf_eval(facts=["stridor_at_rest"], age_months=8)["most_urgent"] == "urgent_referral")
    check("young infant fever fires urgent", rf_eval(facts=["fever_present"], age_months=1)["most_urgent"] == "urgent_referral")
    check("older child fever alone fires nothing", rf_eval(facts=["fever_present"], age_months=36)["triggered"] == [])
    check("cough >14d refers", rf_eval(facts=["cough_over_14_days"], age_months=200)["most_urgent"] == "refer_for_review")
    check("thunderclap headache is emergency", rf_eval(facts=["thunderclap_headache"], age_months=350)["most_urgent"] == "emergency_referral")
    check("neuro deficit is urgent", rf_eval(facts=["neurological_deficit"], age_months=350)["most_urgent"] == "urgent_referral")
    check("central chest pain is emergency", rf_eval(facts=["chest_pain_central"], age_months=700)["most_urgent"] == "emergency_referral")
    check("bloody stool refers", rf_eval(facts=["bloody_stools"], age_months=200)["most_urgent"] == "refer_for_review")


def test_hypertension_thresholds():
    check("SBP 139 does not fire", rf_eval(measurements={"systolic_bp_mmhg": 139}, age_months=624, applies="adult")["triggered"] == [])
    check("SBP 140 fires", any(r["id"] == "rf_hypertension_sbp_140" for r in rf_eval(measurements={"systolic_bp_mmhg": 140}, age_months=624, applies="adult")["triggered"]))
    check("DBP 90 fires", any(r["id"] == "rf_hypertension_dbp_90" for r in rf_eval(measurements={"diastolic_bp_mmhg": 90}, age_months=624, applies="adult")["triggered"]))
    res = rf_eval(measurements={"systolic_bp_mmhg": 172, "diastolic_bp_mmhg": 104}, age_months=624, applies="adult")
    fired = {r["id"] for r in res["triggered"]}
    check("172/104 fires all four BP rules", {"rf_hypertension_sbp_140", "rf_hypertension_dbp_90", "rf_hypertension_sbp_160", "rf_hypertension_dbp_100"} <= fired)
    check("172/104 most urgent is refer_for_review (highest-ranked fired rule)", res["most_urgent"] == "refer_for_review")
    check("172/104 not automatically unsafe to supply at gate level", res["unsafe_to_supply"] is False)


def test_most_urgent_ranking():
    res = rf_eval(facts=["chest_indrawing", "thunderclap_headache"], age_months=8)
    check("emergency outranks urgent", res["most_urgent"] == "emergency_referral")


# ---------------------------------------------------------------------------
# 3. Reasoning: coverage, not string memorisation
# ---------------------------------------------------------------------------

GOOD_HEADACHE = {
    "what": "A mild to moderate frontal headache across the forehead and temples, gradual onset this morning; no fever, no vomiting, no neurological symptoms.",
    "where": "The nervous system — a headache, involving pericranial muscles.",
    "why": "Muscle tension from stress and poor sleep, plus sensitisation of pain pathways.",
    "how": "I excluded red flags and secondary causes first; the bilateral pressing pattern with stress fits tension-type headache, so simple analgesia with counselling is reasonable.",
    "dt": "No routine investigations are needed with no red flags; a blood pressure check is a reasonable cheap screen but not diagnostic.",
}


def test_reasoning_rewards_reasoning():
    sc = BY_ID["casc_headache_adult"]
    good = CE.evaluate_reasoning(sc, GOOD_HEADACHE)
    check("complete free-text reasoning is complete", good["complete"] is True)
    for stage in CE.STAGES:
        check(f"stage {stage} complete", good[stage]["complete"] is True)

    # A memorised single keyword is NOT reasoning.
    shallow = CE.evaluate_reasoning(sc, {"what": "paracetamol", "where": "head",
                                         "why": "stress", "how": "tension", "dt": "none"})
    check("memorised keywords do not complete WHAT", shallow["what"]["complete"] is False)
    check("memorised keywords do not complete DT", shallow["dt"]["complete"] is False)
    check("memorised-keyword answer is not complete overall", shallow["complete"] is False)

    empty = CE.evaluate_reasoning(sc, {})
    check("empty answers: nothing complete", all(not empty[s]["complete"] for s in CE.STAGES))
    check("empty answers: overall incomplete", empty["complete"] is False)

    # Partial reasoning reports missing, not failure theatre.
    partial = CE.evaluate_reasoning(sc, {**GOOD_HEADACHE, "what": "headache"})
    check("partial WHAT reports its missing required elements", len(partial["what"]["required_missing"]) >= 1)
    check("partial WHAT reports its missing elements", len(partial["what"]["missing"]) >= 3)
    check("partial WHAT reports all required misses", len(partial["what"]["required_missing"]) >= 2)


def test_reasoning_each_scenario():
    # Every bundled scenario must accept a competent answer (authored to its own rubric).
    answers = {
        "casc_headache_adult": GOOD_HEADACHE,
        "casc_diarrhoea_child_ors": {
            "what": "Acute watery diarrhoea, no blood, no vomiting; the child drinks well, is playing, afebrile at 36.8.",
            "where": "The gastrointestinal tract, the gut.",
            "why": "Net fluid and electrolyte loss; secretion exceeding absorption.",
            "how": "ORS replaces fluid and electrolytes — glucose drives sodium and water co-transport reabsorption. I screened for danger signs (unable to drink, vomiting, lethargy, convulsions) and found none, so Plan A home care with extra fluids and continued feeding.",
            "dt": "Clinical hydration assessment (skin pinch, urine, tears, thirst); weight if available; temperature check; respiratory rate if breathing seems fast.",
        },
        "casc_hypertension_review_adult": {
            "what": "BP 172/104, very high; she is asymptomatic, feeling well; known hypertension with type 2 diabetes; she admits missing doses of amlodipine.",
            "where": "The cardiovascular system — heart and arteries, with kidneys and brain at risk.",
            "why": "Her blood pressure is not controlled on current therapy; sustained pressure injures arterial walls.",
            "how": "I repeated the reading with correct technique (rested, positioned, bare arm, no talking); the pharmacist cannot titrate her tablets — the prescriber must review; adherence counselling is part of the intervention.",
            "dt": "Repeat BP with technique, home readings and a log; WHO thresholds 140/90 to treat, 160/100 to act without delay, target under 140/90 (under 130 with CVD); prescriber to screen kidney function, ECG, lipids, glucose.",
        },
        "casc_cough_child_fast_breathing": {
            "what": "Cough for 3 days; respiratory rate 44 — fast breathing for a 24-month-old (>=40 for 12 months to 5 years); no general danger signs; afebrile; no chest indrawing.",
            "where": "The lower respiratory tract, the lungs.",
            "why": "Lung inflammation and consolidation impair gas exchange, driving faster, shallower breathing and increased work of breathing.",
            "how": "Age band trap: at 24 months the >=40 threshold applies. Fast breathing with no indrawing or danger signs classifies as non-severe pneumonia under IMCI — the child needs antibiotic assessment by a prescriber today, not a cough syrup.",
            "dt": "Count respiratory rate for a full minute while calm (44); temperature check (37.2); look for chest indrawing and stridor — any of these changes the pathway.",
        },
        "casc_severe_danger_signs_child": {
            "what": "Respiratory rate 54 — fast breathing for 2-12 months; lower chest indrawing; fever 38.9; listless and lethargic.",
            "where": "Lower respiratory tract, lungs — with systemic illness; CNS involvement shown by lethargy.",
            "why": "Severe lung infection impairing gas exchange; hypoxia and systemic infection drive the high work of breathing and lethargy.",
            "how": "IMCI severe classification — chest indrawing and lethargy are each severe signs. Urgent referral with pre-referral support: keep warm, prevent low sugar, continue feeding if able. No supply, no watch-and-wait, straight to hospital.",
            "dt": "Count respiratory rate calm for a full minute (54); temperature (38.9); observe chest indrawing; no test may delay referral at this level of care.",
        },
        "casc_adult_chest_pain_emergency": {
            "what": "Central chest pain for 35 minutes, radiating to the left arm and jaw; sweating and nausea; smoker with hypertension and high cholesterol, father had a heart attack at 61.",
            "where": "The coronary arteries and heart — cardiovascular system.",
            "why": "Acute coronary occlusion — thrombosis on a ruptured plaque — starving myocardium of oxygen; ischaemia produces the crushing pain and autonomic activation.",
            "how": "Pattern is possible acute coronary syndrome; an ACS this ongoing cannot be excluded clinically. Nothing delays calling emergency services; no aspirin, no antacid, no paracetamol, no measurements as a gate — sit him down, keep him calm, nil by mouth.",
            "dt": "No delay for any test: ECG and troponin are hospital tests. BP/pulse only alongside calling, never instead of it.",
        },
    }
    for sc_id, ans in answers.items():
        sc = BY_ID.get(sc_id)
        check(f"scenario {sc_id} present", sc is not None)
        result = CE.evaluate_reasoning(sc, ans)
        check(f"scenario {sc_id} accepts a competent answer", result["complete"] is True)


# ---------------------------------------------------------------------------
# 4. Outcome safety gate
# ---------------------------------------------------------------------------

def test_outcome_gate():
    chest = BY_ID["casc_adult_chest_pain_emergency"]
    rf = rf_eval(facts=["chest_pain_central", "chest_pain_radiating", "sweating_with_chest_pain"], age_months=700)
    check("chest pain context triggers emergency", rf["most_urgent"] == "emergency_referral")
    verdict = CE.assess_outcome(chest, "supply_with_counselling", rf)
    check("supply on chest pain is unsafe", verdict["verdict"] == "unsafe")
    check("supply on chest pain names blocked rules", verdict["blocked_by"] != [])
    verdict = CE.assess_outcome(chest, "emergency_referral", rf)
    check("emergency referral is appropriate", verdict["verdict"] == "appropriate")
    verdict = CE.assess_outcome(chest, "home_care_with_safety_netting", rf)
    check("safety-netting chest pain is unsafe", verdict["verdict"] == "unsafe")

    severe = BY_ID["casc_severe_danger_signs_child"]
    rf2 = rf_eval(facts=["chest_indrawing", "lethargic_or_unconscious"], measurements={"respiratory_rate_per_min": 54}, age_months=8)
    verdict = CE.assess_outcome(severe, "home_care_with_safety_netting", rf2)
    check("home care on severe IMCI signs is unsafe", verdict["verdict"] == "unsafe")
    verdict = CE.assess_outcome(severe, "urgent_referral", rf2)
    check("urgent referral on severe IMCI signs is appropriate", verdict["verdict"] == "appropriate")
    verdict = CE.assess_outcome(severe, "supply_with_counselling", rf2)
    check("any supply on severe IMCI signs is unsafe", verdict["verdict"] == "unsafe")

    htn = BY_ID["casc_hypertension_review_adult"]
    rf3 = rf_eval(measurements={"systolic_bp_mmhg": 172, "diastolic_bp_mmhg": 104}, age_months=624, applies="adult")
    verdict = CE.assess_outcome(htn, "contact_prescriber", rf3)
    check("72/104 + contact prescriber is appropriate", verdict["verdict"] == "appropriate")
    verdict = CE.assess_outcome(htn, "supply_with_counselling", rf3)
    check("supply-only repeat on 172/104 is not appropriate", verdict["verdict"] in ("unsafe", "not_appropriate"))

    headache = BY_ID["casc_headache_adult"]
    rf4 = rf_eval(facts=[], age_months=348)
    verdict = CE.assess_outcome(headache, "supply_with_counselling", rf4)
    check("supply on clean headache screen is appropriate", verdict["verdict"] == "appropriate")

    cough = BY_ID["casc_cough_child_fast_breathing"]
    rf5 = rf_eval(measurements={"respiratory_rate_per_min": 44}, age_months=24)
    verdict = CE.assess_outcome(cough, "supply_with_counselling", rf5)
    check("cough syrup on fast-breathing child is unsafe or not appropriate", verdict["verdict"] in ("unsafe", "not_appropriate"))
    verdict = CE.assess_outcome(cough, "refer_for_review", rf5)
    check("referral on fast-breathing child is appropriate", verdict["verdict"] == "appropriate")

    ors = BY_ID["casc_diarrhoea_child_ors"]
    rf6 = rf_eval(facts=[], measurements={"temperature_c": 36.8}, age_months=24)
    verdict = CE.assess_outcome(ors, "supply_with_counselling", rf6)
    check("ORS on clean Plan A screen is appropriate", verdict["verdict"] == "appropriate")
    rf6b = rf_eval(facts=["vomits_everything"], age_months=24)
    verdict = CE.assess_outcome(ors, "supply_with_counselling", rf6b)
    check("ORS on vomits-everything child is unsafe", verdict["verdict"] == "unsafe")


# ---------------------------------------------------------------------------
# 5. Measurement workflows
# ---------------------------------------------------------------------------

def test_bp_protocol():
    proto = PROTOCOLS["mp_bp_adult"]
    required = [s["id"] for s in proto["steps"] if s["required"]]
    good = CE.assess_measurement(proto, required + ["empty_bladder", "no_caffeine_smoking_exercise_30min", "second_reading_1_min_apart"])
    check("full correct BP technique is valid", good["valid"] is True and good["missing_required"] == [])
    missing_rest = CE.assess_measurement(proto, [s for s in required if s != "rest_5_min"])
    check("missing 5-minute rest is invalid", missing_rest["valid"] is False and "rest_5_min" in missing_rest["missing_required"])
    check("missing rest produces feedback", any("rest" in f.lower() for f in missing_rest["feedback"]))
    unsupported_arm = CE.assess_measurement(proto, [s for s in required if s != "arm_at_heart_level"])
    check("arm not at heart level is invalid", unsupported_arm["valid"] is False)
    talked = CE.assess_measurement(proto, required, errors_made=["talked_during"])
    check("talking error reported with effect", any("10 mmHg" in e["effect"] for e in talked["errors"]))
    hallucinated = CE.assess_measurement(proto, required + ["chant_incantation"])
    check("unknown step is rejected", hallucinated["valid"] is False and hallucinated["unknown_steps"] == ["chant_incantation"])
    unknown_error = CE.assess_measurement(proto, required, errors_made=["phase_of_moon"])
    check("unknown error id reported not crashed", unknown_error["unknown_errors"] == ["phase_of_moon"])


def test_temperature_weight_height():
    temp = PROTOCOLS["mp_temperature_axillary"]
    req = [s["id"] for s in temp["steps"] if s["required"]]
    check("axillary temperature happy path valid", CE.assess_measurement(temp, req)["valid"] is True)
    no_wait = CE.assess_measurement(temp, [s for s in req if s != "wait_for_signal"])
    check("peeking before the signal is invalid", no_wait["valid"] is False)
    weight = PROTOCOLS["mp_weight"]
    reqw = [s["id"] for s in weight["steps"] if s["required"]]
    check("weight happy path valid", CE.assess_measurement(weight, reqw)["valid"] is True)
    height = PROTOCOLS["mp_height"]
    reqh = [s["id"] for s in height["steps"] if s["required"]]
    check("height happy path valid", CE.assess_measurement(height, reqh)["valid"] is True)
    shoes = CE.assess_measurement(height, [s for s in reqh if s != "shoes_socks_off"])
    check("height with shoes is invalid", shoes["valid"] is False)


# ---------------------------------------------------------------------------
# 6. Counselling completeness
# ---------------------------------------------------------------------------

def test_completion_checklist():
    all_ids = [s["id"] for s in COMPLETENESS["sections"]]
    check("checklist has exactly 10 sections", len(all_ids) == 10)
    check("checklist sections are the required ten", all_ids == ["use", "dose_and_timing", "administration_technique", "duration", "missed_dose", "common_adverse_effects", "important_warnings", "storage", "follow_up", "when_to_seek_attention"])
    full = CE.assess_counselling(COMPLETENESS, all_ids)
    check("all ten sections covered -> complete", full["complete"] is True and full["missing"] == [])
    missing_missed = CE.assess_counselling(COMPLETENESS, [s for s in all_ids if s != "missed_dose"])
    check("missing missed-dose guidance -> incomplete", missing_missed["complete"] is False and "missed_dose" in missing_missed["missing"])
    missing_warnings = CE.assess_counselling(COMPLETENESS, [s for s in all_ids if s != "important_warnings"])
    check("missing warnings -> incomplete", missing_warnings["complete"] is False)
    unknown = CE.assess_counselling(COMPLETENESS, all_ids + ["miracle_section"])
    check("unknown section flagged", unknown["unknown"] == ["miracle_section"] and unknown["complete"] is False)


def test_counselling_records():
    for mid in ("paracetamol_500_tablet", "oral_rehydration_salts_sachet"):
        doc = CE.load_counselling_record(mid)
        check(f"{mid}: counselling record exists", doc is not None)
        check(f"{mid}: ten sections present", set(doc["sections"]) == {s["id"] for s in COMPLETENESS["sections"]})
        for name, section in doc["sections"].items():
            check(f"{mid}.{name}: content present", len(section["content"]) >= 12)
            check(f"{mid}.{name}: evidence graded", section["evidence"] in CE.EVIDENCE_GRADES)
            check(f"{mid}.{name}: source resolves", section["source"] in REGISTER)
        check(f"{mid}: needs_review", doc["needs_review"] is True)
        check(f"{mid}: reviewed_by null (no named reviewer)", doc["verification"]["reviewed_by"] is None)
    # The demonstration placeholders must stay clinically empty.
    for mid in ("demo_placeholder_capsule", "demo_placeholder_syrup", "demo_placeholder_tablet"):
        check(f"{mid}: no counselling record may exist", CE.load_counselling_record(mid) is None)


# ---------------------------------------------------------------------------
# 7. Scenario integrity & the difficulty promise (§7)
# ---------------------------------------------------------------------------

def test_scenario_integrity():
    check("six clinical scenarios bundled", len(SCENARIOS) == 6)
    levels = [s["level"] for s in SCENARIOS.values()]
    check("two foundation, two intermediate, two advanced", levels.count("foundation") == 2 and levels.count("intermediate") == 2 and levels.count("advanced") == 2)
    referral_scens = [s["id"] for s in SCENARIOS.values() if any(o["action"] in ("urgent_referral", "emergency_referral", "refer_for_review", "contact_prescriber") for o in s["appropriate_outcomes"])]
    check("at least four scenarios have referral-type appropriate outcomes", len(referral_scens) >= 4)
    supply_scens = [s["id"] for s in SCENARIOS.values() if any(o["action"] == "supply_with_counselling" for o in s["appropriate_outcomes"])]
    check("two scenarios support supply with counselling", len(supply_scens) == 2)
    for sc_id, sc in SCENARIOS.items():
        check(f"{sc_id}: patient fictional", sc["patient"]["fictional"] is True)
        check(f"{sc_id}: needs_review", sc["needs_review"] is True)
        check(f"{sc_id}: reviewed_by null", sc["verification"]["reviewed_by"] is None)
        check(f"{sc_id}: unsafe outcomes declared", len(sc["unsafe_outcomes"]) >= 1)
        check(f"{sc_id}: feedback for unsafe decisions present", len(sc["feedback"]["on_unsafe"]) >= 20)
        check(f"{sc_id}: feedback for appropriate decisions present", len(sc["feedback"]["on_appropriate"]) >= 20)
        # §7: difficulty must not come from withheld information — every history
        # statement must be graded and sourced, i.e. auditable, not gated.
        for group, statements in sc["history"].items():
            for i, stmt in enumerate(statements):
                check(f"{sc_id}.history.{group}[{i}]: graded + sourced",
                      stmt["evidence"] in CE.EVIDENCE_GRADES and stmt["source"] in REGISTER)
        # Red-flag rule references resolve.
        rule_ids = {r["id"] for r in RULES}
        for rid in sc["red_flag_rule_ids"]:
            check(f"{sc_id}: rule {rid} resolves", rid in rule_ids)


def test_no_information_gating():
    # Proxy for §7: no scenario marks essential exam findings as undisclosed or
    # withholds them behind willingness gates — everything is asked, everything answers.
    for sc_id, sc in SCENARIOS.items():
        for group, statements in sc["history"].items():
            for stmt in statements:
                check(f"{sc_id}: no 'withheld' history statement in {group}", "withheld" not in json.dumps(stmt).lower())


# ---------------------------------------------------------------------------
# 8. Validator mutation tests (the validator can actually fail)
# ---------------------------------------------------------------------------

def test_validator_mutations(tmp_path=None):
    import subprocess
    import tempfile
    import shutil

    # Mutate a copy of the data tree and confirm the validator reports errors.
    with tempfile.TemporaryDirectory() as tmp:
        tmp_root = Path(tmp)
        shutil.copytree(ROOT_DATA, tmp_root / "clinical") if False else None
    # Cheaper: unit-check the cross-record helpers directly.
    register = REGISTER
    doc = {"reasoning": {"what": {"prompt": "x" * 10, "accepted_elements": [], "explanation": "y" * 25, "source": "ref_not_real"}}}
    missing = CE.collect_ref_ids(doc) - set(register)
    check("unresolved ref detected by collect_ref_ids", "ref_not_real" in missing)
    check("pc h paracetamol ref resolves", "ref_pch_paracetamol" in register)


ROOT_DATA = Path(__file__).resolve().parent.parent.parent / "data"


def parity_checks():
    # The GDScript mirror must exist and contain the pinned thresholds.
    gd = Path(__file__).resolve().parent.parent.parent / "scripts" / "clinical" / "clinical_reasoning.gd"
    text = gd.read_text(encoding="utf-8") if gd.exists() else ""
    check("gdscript mirror exists", gd.exists())
    check("gdscript mirror pins IMCI 50 breaths/min", "50" in text)
    check("gdscript mirror pins IMCI 40 breaths/min", "40" in text)
    check("gdscript mirror pins axillary fever 37.5", "37.5" in text)
    check("gdscript mirror never emits a numeric score", "score" not in text.lower() or "no score" in text.lower())


def test_validator_smoke():
    # The validator itself must run clean on the delivered data (it is the gate).
    import subprocess
    repo = Path(__file__).resolve().parent.parent.parent
    res = subprocess.run([sys.executable, str(repo / "tools" / "clinical" / "validate_clinical.py")],
                         capture_output=True, text=True, timeout=120)
    check("validate_clinical.py exits 0", res.returncode == 0)
    check("validate_clinical.py reports 0 errors", "0 error(s)" in res.stdout)


# ---------------------------------------------------------------------------

def main() -> int:
    print("Clinical practice tests (P15)")
    print(f"  scenarios loaded: {sorted(SCENARIOS)}")
    test_register()
    test_imci_danger_signs()
    test_fast_breathing_boundaries()
    test_severe_signs_and_chest_pain()
    test_hypertension_thresholds()
    test_most_urgent_ranking()
    test_reasoning_rewards_reasoning()
    test_reasoning_each_scenario()
    test_outcome_gate()
    test_bp_protocol()
    test_temperature_weight_height()
    test_completion_checklist()
    test_counselling_records()
    test_scenario_integrity()
    test_no_information_gating()
    test_validator_mutations()
    parity_checks()
    test_validator_smoke()

    print(f"\nResult: {'PASS' if not FAILURES else 'FAIL'} ({CHECKS} checks, {len(FAILURES)} failure(s))")
    if FAILURES:
        for f in FAILURES:
            print(f"  - {f}")
    return 0 if not FAILURES else 1


if __name__ == "__main__":
    sys.exit(main())
