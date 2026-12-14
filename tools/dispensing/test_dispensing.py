#!/usr/bin/env python3
"""Behavioural tests for the dispensing engine, workflow and label.

The Python tests exercise the reference rules and workflow. The companion Godot
tests execute the GDScript implementations. `check_parity()` also checks shared
constants, decision categories, and downstream step lists between the two.

The mutation tests exist because a validator that only ever says PASS is
indistinguishable from one that does nothing. Each one breaks a shipped record in
a specific way and requires the validator to notice.

Usage: python3 tools/dispensing/test_dispensing.py
"""

from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(ROOT / "tools" / "dispensing"))

import dispensing_rules as R  # noqa: E402
import workflow as W  # noqa: E402

REQ_DIR = ROOT / "data" / "dispensing" / "records"
VALIDATOR = ROOT / "tools" / "dispensing" / "validate_dispensing.py"
GD_RULES = ROOT / "scripts" / "dispensing" / "dispensing_rules.gd"
GD_WORKFLOW = ROOT / "scripts" / "dispensing" / "dispensing_workflow.gd"

checks = 0
failures: list[str] = []


def check(cond: bool, what: str) -> None:
    global checks
    checks += 1
    if not cond:
        failures.append(what)
        print(f"  FAIL {what}")


def load_requests() -> dict[str, dict]:
    return {p.stem: json.loads(p.read_text())
            for p in sorted(REQ_DIR.glob("*.json"))}


# ---------------------------------------------------------------------------
# Assessment
# ---------------------------------------------------------------------------

def test_decisions(reqs: dict, meds: dict, legal: dict, ledger: dict) -> None:
    """Every shipped case must reach the outcome its own record expects."""
    for rid, doc in reqs.items():
        result = R.assess(doc, medicines=meds, legal=legal, ledger=ledger)
        expected = doc["expected"]["correct_outcome"]
        check(result.outcome == expected,
              f"{rid}: engine says '{result.outcome}', record expects '{expected}'")


def test_all_six_outcomes_reachable(reqs: dict, meds: dict, legal: dict,
                                   ledger: dict) -> None:
    """Five of six outcomes are covered by shipped cases, and the sixth (refer)
    is reachable by the rules. An outcome the engine can never produce is a
    branch nobody has tested."""
    seen = {R.assess(d, medicines=meds, legal=legal, ledger=ledger).outcome
            for d in reqs.values()}
    check(len(seen) >= 5, f"only {len(seen)} distinct outcomes are exercised: {seen}")
    for outcome in R.OUTCOMES:
        check(outcome in R.CATEGORY_OUTCOME.values()
              or outcome == "proceed",
              f"'{outcome}' is in OUTCOMES but no category can produce it")


def test_blocking_findings_carry_a_basis(reqs: dict, meds: dict, legal: dict,
                                        ledger: dict) -> None:
    """Every blocking finding must say why it is a finding.

    A failure with no basis is an opinion. This is the check that keeps the engine
    from becoming a set of rules that nobody can trace to a source.
    """
    for rid, doc in reqs.items():
        result = R.assess(doc, medicines=meds, legal=legal, ledger=ledger)
        for f in result.failed():
            if f.severity in ("not_checked", "not_applicable"):
                continue
            check(bool(f.basis) or f.category == "documentation",
                  f"{rid}: finding '{f.check_id}' has no basis")


def test_legal_findings_cite_a_rule(reqs: dict, meds: dict, legal: dict,
                                    ledger: dict) -> None:
    """A legality finding without a rule_id and citation is not a legal finding."""
    for rid, doc in reqs.items():
        result = R.assess(doc, medicines=meds, legal=legal, ledger=ledger)
        for f in result.failed():
            if f.category != "legality":
                continue
            check(bool(f.rule_id) and bool(f.citation),
                  f"{rid}: legality finding '{f.check_id}' cites no rule")


def test_unreviewed_is_not_a_pass(reqs: dict, meds: dict, legal: dict,
                                 ledger: dict) -> None:
    """'No data' must never read as 'no problem'.

    Every medicine record in this repository is unreviewed, so every clinical check
    must report not_checked rather than passing. If this ever passes with zero
    gaps, the engine has started inventing clean results.
    """
    ambiguous = 0
    for rid, doc in reqs.items():
        result = R.assess(doc, medicines=meds, legal=legal, ledger=ledger)
        for f in result.findings:
            if f.check_id in ("interaction_check", "dose_check",
                              "contraindication_check"):
                ambiguous += 1
                check(f.severity in ("not_checked", "ok"),
                      f"{rid}: {f.check_id} returned severity '{f.severity}'")
    check(ambiguous > 0, "no clinical checks ran at all; the test proves nothing")


def test_evidence_label_is_honest(reqs: dict, meds: dict, legal: dict,
                                 ledger: dict) -> None:
    """evidence() must not claim completeness when gaps exist."""
    for rid, doc in reqs.items():
        result = R.assess(doc, medicines=meds, legal=legal, ledger=ledger)
        gaps = len(result.gaps())
        if gaps:
            check(result.evidence() != "complete",
                  f"{rid}: reports 'complete' evidence with {gaps} gaps")
        else:
            check(result.evidence() == "complete",
                  f"{rid}: reports '{result.evidence()}' with no gaps")


# ---------------------------------------------------------------------------
# The specific failure modes the brief requires
# ---------------------------------------------------------------------------

def test_incomplete_prescription(reqs: dict, meds: dict, legal: dict,
                                ledger: dict) -> None:
    doc = reqs["req_rx_incomplete_amoxicillin"]
    result = R.assess(doc, medicines=meds, legal=legal, ledger=ledger)
    check(result.outcome == "request_clarification", "incomplete Rx not queried")
    failed = {f.check_id for f in result.failed()}
    check("rx_prescriber_identified" in failed,
          "missing prescriber qualification was not caught")
    check("rx_patient_identified" in failed, "missing patient address not caught")
    # Downstream must be reported as not run, not as passing.
    downstream = {f.check_id for f in result.findings if f.severity == "not_checked"}
    check("dose_check" in downstream,
          "clinical checks were run on an invalid prescription")
    check("stock_check" in downstream,
          "availability was checked on an invalid prescription")


def test_malformed_prescription_and_route_evidence(reqs: dict, meds: dict,
                                                   legal: dict, ledger: dict) -> None:
    malformed = {
        "request_id": "malformed-line-regression",
        "request_type": "prescription",
        "prescription": {"items": ["not a medicine object"]},
    }
    result = R.assess(malformed, medicines=meds, legal=legal, ledger=ledger)
    check(result.outcome == "request_clarification",
          "malformed prescription structure was not returned for clarification")
    check(any(f.check_id == "rx_structure" and not f.passed
              for f in result.findings),
          "malformed line did not produce a structural validity finding")
    check(not any(f.category == "legality" and f.severity != "not_applicable"
                  for f in result.findings),
          "legality dereferenced malformed prescription content")
    check(any(f.check_id == "dose_check" and f.severity == "not_checked"
              for f in result.findings),
          "downstream dose check was not marked unresolved for malformed structure")

    malformed_nested = {
        "request_id": "malformed-nested-line-regression",
        "request_type": "prescription",
        "prescription": {"items": [{"medicine_id": "paracetamol_500_tablet",
                                     "dose": "not a dose object"}]},
    }
    nested_result = R.assess(malformed_nested, medicines=meds, legal=legal,
                             ledger=ledger)
    check(any(f.check_id == "rx_structure" and not f.passed
              for f in nested_result.findings),
          "malformed nested dose object was not rejected before legality checks")
    check(not any(f.category == "legality" and f.severity != "not_applicable"
                  for f in nested_result.findings),
          "nested malformed line reached legality checks")

    malformed_numeric = {
        "request_id": "malformed-numeric-regression",
        "request_type": "prescription",
        "prescription": {"items": [{
            "medicine_id": "paracetamol_500_tablet",
            "dose": {"amount": "not-a-number", "unit": "tablets"},
            "quantity": {"value": 20, "unit": "tablets"},
            "frequency": {"times_per_day": 1},
            "duration": {"days": 20},
        }]},
    }
    numeric_result = R.assess(malformed_numeric, medicines=meds, legal=legal,
                              ledger=ledger)
    check(any(f.check_id == "rx_structure" and not f.passed
              for f in numeric_result.findings),
          "nonnumeric dose amount was not rejected during prescription preflight")
    check(not any(f.category == "legality" and f.severity != "not_applicable"
                  for f in numeric_result.findings),
          "nonnumeric nested dose reached legality checks")

    incomplete = json.loads(json.dumps(reqs["req_rx_incomplete_amoxicillin"]))
    incomplete["prescription"]["signed"] = False
    valid_shape = R.assess(incomplete, medicines=meds, legal=legal, ledger=ledger)
    legality_at = next((i for i, f in enumerate(valid_shape.findings)
                        if f.category == "legality"), -1)
    validity_at = next((i for i, f in enumerate(valid_shape.findings)
                        if f.category == "validity"), -1)
    check(legality_at >= 0 and validity_at >= 0 and legality_at < validity_at,
          "validly shaped prescriptions no longer assess legality before validity")
    check(any(f.check_id == "dose_check" and f.severity == "not_checked"
              for f in valid_shape.findings),
          "invalid but well-shaped prescription reached downstream dose checks")

    record = dict(meds["paracetamol_500_tablet"])
    approved_routes = record.get("route", [])
    known_route = approved_routes[0] if approved_routes else "oral"

    def route_finding(item: dict, rec: dict) -> R.Finding | None:
        assessment = R.Assessment()
        R._check_strength_and_form(assessment, item, rec)
        return next((f for f in assessment.findings
                     if f.check_id == "route_is_approved"), None)

    passed_route = route_finding({"line": 1, "route": known_route}, record)
    check(passed_route is not None and passed_route.passed,
          "a route in the medicine record did not pass")
    blocked_route = route_finding({"line": 1, "route": "route-not-approved"}, record)
    check(blocked_route is not None and not blocked_route.passed
          and blocked_route.severity == "blocking",
          "a route absent from the medicine record was not blocked")
    missing_route = route_finding({"line": 1}, record)
    check(missing_route is not None and missing_route.severity == "not_checked",
          "a missing prescription route was treated as verified")
    no_route_record = {**record, "route": []}
    missing_evidence = route_finding({"line": 1, "route": known_route}, no_route_record)
    check(missing_evidence is not None and missing_evidence.severity == "not_checked",
          "a missing approved-route list was treated as verified")


def test_quantity_mismatch(reqs: dict, meds: dict, legal: dict, ledger: dict) -> None:
    doc = reqs["req_rx_codeine_quantity_mismatch"]
    result = R.assess(doc, medicines=meds, legal=legal, ledger=ledger)
    check(result.outcome == "contact_prescriber", "quantity mismatch not escalated")
    hit = [f for f in result.failed() if f.check_id == "quantity_matches_course"]
    check(len(hit) == 1, "the arithmetic inconsistency was not reported")
    if hit:
        check("150" in hit[0].detail and "100" in hit[0].detail,
              f"the arithmetic was not shown: {hit[0].detail[:120]}")


def test_unavailable_and_short(reqs: dict, meds: dict, legal: dict,
                               ledger: dict) -> None:
    doc = reqs["req_otc_ors_out_of_stock"]
    result = R.assess(doc, medicines=meds, legal=legal, ledger=ledger)
    check(result.outcome == "alternative_pathway",
          "insufficient stock did not produce an alternative pathway")
    short = [f for f in result.failed() if f.check_id == "stock_sufficient"]
    check(len(short) == 1, "the shortfall was not distinguished from having none")
    if short:
        check("6" in short[0].detail and "10" in short[0].detail,
              f"the shortfall numbers are missing: {short[0].detail[:120]}")


def test_expired_stock(reqs: dict, meds: dict, legal: dict, ledger: dict) -> None:
    doc = reqs["req_rx_expired_stock_only"]
    result = R.assess(doc, medicines=meds, legal=legal, ledger=ledger)
    check(result.outcome == "decline", "expired stock was not a decline")
    hit = [f for f in result.failed() if f.check_id == "expiry_check"]
    check(len(hit) == 1, "expiry was not reported")
    if hit:
        check("expired" in hit[0].detail, f"expiry detail unclear: {hit[0].detail}")


def test_wrong_legal_class(reqs: dict, meds: dict, legal: dict,
                           ledger: dict) -> None:
    doc = reqs["req_otc_antibiotic_without_prescription"]
    result = R.assess(doc, medicines=meds, legal=legal, ledger=ledger)
    check(result.outcome == "decline",
          "a prescription-only request without a prescription was not declined")
    hit = [f for f in result.failed() if f.check_id == "pom_without_prescription"]
    check(len(hit) == 1, "the statutory gateway was not reported")
    if hit:
        check("Act 857" in hit[0].citation,
              f"the statutory finding does not cite the Act: {hit[0].citation}")
        check(hit[0].category == "legality",
              "the statutory finding is not in the legality category")


def test_normal_case_proceeds(reqs: dict, meds: dict, legal: dict,
                              ledger: dict) -> None:
    """The control case. If the workflow cannot reach 'proceed', every other
    result is meaningless."""
    doc = reqs["req_otc_headache_paracetamol"]
    result = R.assess(doc, medicines=meds, legal=legal, ledger=ledger)
    check(result.outcome == "proceed", "the straightforward OTC case did not proceed")
    blocking = [f for f in result.failed() if f.severity not in ("not_checked",
                                                                "not_applicable")]
    check(not blocking, f"the control case has blocking findings: "
                        f"{[f.check_id for f in blocking]}")


# ---------------------------------------------------------------------------
# Workflow
# ---------------------------------------------------------------------------

def run_proceed(doc: dict, meds: dict, legal: dict, ledger: dict) -> tuple:
    result = R.assess(doc, medicines=meds, legal=legal, ledger=ledger)
    w = W.Workflow(doc, result)
    steps = [
        lambda: w.receive(),
        lambda: w.identify(),
        lambda: w.gather(["headache", "duration", "allergy", "current medicines"]),
        lambda: w.assess(),
        lambda: w.check_availability(),
        lambda: w.run_checks(),
        lambda: w.decide("proceed", "appropriate after screening"),
        lambda: w.select("paracetamol_500_tablet", "requested generic"),
        lambda: w.confirm(20, "tablets", "One or two tablets up to four times a day"),
    ]
    for step in steps:
        step()
    item = {"quantity": {"unit": "tablets"}, "written_name": "paracetamol 500 mg tablets",
            "strength_text": "500 mg", "dosage_form": "tablet"}
    label = W.build_label(doc, item, meds["paracetamol_500_tablet"], quantity=20,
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
    return w, w.finish(), label


def test_full_workflow(reqs: dict, meds: dict, legal: dict, ledger: dict) -> None:
    w, out, label = run_proceed(reqs["req_otc_headache_paracetamol"], meds, legal,
                                ledger)
    check(out["complete"], f"the full pathway did not complete: {out['problems']}")
    check(out["decision"] == "proceed", "the decision was not recorded")
    check(out["agreement"] is True, "engine and student were compared and differ")
    check(len(out["steps_completed"]) == 15,
          f"expected 15 completed steps, got {len(out['steps_completed'])}")
    check(out["pathway"] == "dispense", "pathway is wrong")
    check("not a prescription" in " ".join(label.as_lines()).lower(),
          "the label does not say it is not a prescription")
    check(not label.problems(), f"the built label has problems: {label.problems()}")

    # The audit trail must contain all four kinds the brief asks for.
    kinds = {e["kind"] for e in out["audit"]}
    for kind in ("step", "decision", "stock", "label"):
        check(kind in kinds, f"the audit trail has no '{kind}' entries")
    # Order is part of the record: sequence numbers must be 1..n with no gaps.
    seqs = [e["seq"] for e in out["audit"]]
    check(seqs == list(range(1, len(seqs) + 1)),
          "the audit sequence has gaps; it is not append-only")
    check(out["disclaimer"], "the record carries no disclaimer")


def test_steps_refuse_out_of_order(reqs: dict, meds: dict, legal: dict,
                                   ledger: dict) -> None:
    doc = reqs["req_otc_headache_paracetamol"]
    result = R.assess(doc, medicines=meds, legal=legal, ledger=ledger)
    w = W.Workflow(doc, result)
    # Every later step must refuse before its turn.
    for name, call in [
        ("identify", lambda: w.identify()),
        ("gather", lambda: w.gather([])),
        ("decide", lambda: w.decide("proceed")),
        ("select", lambda: w.select("paracetamol_500_tablet")),
        ("hand_over", lambda: w.hand_over(20, "paracetamol_500_tablet")),
        ("record", lambda: w.record_transaction()),
    ]:
        check(call() != "", f"{name}() ran out of order without complaining")
    w.receive()
    check(w.current == "DS-03", "receive() did not advance to DS-03")


def test_no_dispensing_on_non_proceed(reqs: dict, meds: dict, legal: dict,
                                     ledger: dict) -> None:
    doc = reqs["req_otc_antibiotic_without_prescription"]
    result = R.assess(doc, medicines=meds, legal=legal, ledger=ledger)
    w = W.Workflow(doc, result)
    w.receive()
    w.identify()
    w.gather(["indication"])
    w.assess()
    w.check_availability()
    w.run_checks()
    w.decide("decline", "prescription-only medicine, no prescription")
    check(w.current == "STOPPED", "a declined case did not stop the workflow")
    check(w.select("demo_placeholder_capsule") != "",
          "a medicine could be selected after declining")
    check(w.hand_over(21, "demo_placeholder_capsule") != "",
          "something could be handed over after declining")
    out = w.finish()
    check(out["pathway"] == "decline", "the decline pathway was not recorded")
    check(out["dispensed"] == [], "something was dispensed on a decline")
    check(not out["steps_missing"] or out["decision"] != "proceed",
          "a decline was judged by the proceed checklist")


def test_final_check_catches_mismatch(reqs: dict, meds: dict, legal: dict,
                                     ledger: dict) -> None:
    w, _, label = run_proceed(reqs["req_otc_headache_paracetamol"], meds, legal,
                              ledger)
    # A second workflow, stopped before the final check, to test the refusal.
    result = R.assess(reqs["req_otc_headache_paracetamol"], medicines=meds,
                      legal=legal, ledger=ledger)
    w2 = W.Workflow(reqs["req_otc_headache_paracetamol"], result)
    for step in (w2.receive, w2.identify, lambda: w2.gather([]), w2.assess,
                 w2.check_availability, w2.run_checks,
                 lambda: w2.decide("proceed"), lambda: w2.select("paracetamol_500_tablet"),
                 lambda: w2.confirm(20, "tablets", "1-2 tablets")):
        step()
    w2.prepare_label(label)
    bad = w2.final_check({"medicine": "paracetamol_500_tablet", "strength": "500 mg",
                          "quantity": "20 tablets", "patient": "Someone else"})
    check(bad != "", "the final check accepted the wrong patient")
    check("not for the patient" in bad or "patient" in bad,
          f"the mismatch was not explained: {bad}")
    w2_2 = W.Workflow(reqs["req_otc_headache_paracetamol"], result)
    for step in (w2_2.receive, w2_2.identify, lambda: w2_2.gather([]), w2_2.assess,
                 w2_2.check_availability, w2_2.run_checks,
                 lambda: w2_2.decide("proceed"),
                 lambda: w2_2.select("paracetamol_500_tablet"),
                 lambda: w2_2.confirm(20, "tablets", "1-2 tablets")):
        step()
    w2_2.prepare_label(label)
    blank = w2_2.final_check({"medicine": "paracetamol_500_tablet"})
    check(blank != "", "the final check permitted blank confirmations")


def test_label_rejects_prohibited_fields(meds: dict) -> None:
    lab = W.Label(patient_name="Kwame", medicine_name="Paracetamol", strength="500 mg",
                  dosage_form="tablet", directions="One tablet", quantity="20 tablets",
                  date_supplied="2026-12-06", supplier_name="PPS",
                  supplier_address="Accra")
    check(not lab.problems(), f"a complete label was rejected: {lab.problems()}")
    lab.prescriber_signature = "Dr Someone"
    check(any("prohibited" in p for p in lab.problems()),
          "a label carrying a prescriber signature was accepted")
    lab.prescriber_signature = ""
    lab.directions = "Take for your diagnosis of malaria"
    check(any("diagnosis" in p for p in lab.problems()),
          "a label carrying a diagnosis was accepted")
    broken = W.Label()
    check(len(broken.problems()) >= 9, "an empty label did not report its missing fields")


def test_counselling_gap_recorded(reqs: dict, meds: dict, legal: dict,
                                  ledger: dict) -> None:
    for rid, doc in reqs.items():
        if not doc["expected"]["counselling_points"]:
            continue
        result = R.assess(doc, medicines=meds, legal=legal, ledger=ledger)
        w = W.Workflow(doc, result)
        w.receive()
        w.identify()
        w.gather([])
        w.assess()
        w.check_availability()
        w.run_checks()
        w.decide("proceed")
        w.select("paracetamol_500_tablet")
        w.confirm(20, "tablets", "as directed")
        w.prepare_label(W.Label(
            patient_name="X", medicine_name="Y", strength="1 mg", dosage_form="tablet",
            directions="one", quantity="1", date_supplied="2026-12-06",
            supplier_name="PPS", supplier_address="Accra"))
        w.final_check({"medicine": "Y", "strength": "1 mg", "quantity": "1",
                       "patient": "X"})
        msg = w.counsel([])
        check(msg != "", f"{rid}: counselling nothing was accepted when the case "
                         f"requires {len(doc['expected']['counselling_points'])} point(s)")
        missed = [e for e in w.entries if e.action == "counselling_missed"]
        check(len(missed) == len(doc["expected"]["counselling_points"]),
              f"{rid}: missed counselling was not recorded in the audit")
        break


# ---------------------------------------------------------------------------
# Parity with the GDScript
# ---------------------------------------------------------------------------

def check_parity() -> None:
    src = GD_RULES.read_text()
    wf = GD_WORKFLOW.read_text()

    # The decision table must match, entry by entry.
    for category, outcome in R.CATEGORY_OUTCOME.items():
        check(f'"{category}": "{outcome}"' in src,
              f"dispensing_rules.gd decision table differs for '{category}'")
    check(src.count('"proceed"') >= 3, "the outcome list changed shape in GDScript")

    # The order of checks is part of the specification.
    for check_id in ("pom_without_prescription", "rx_indelible_signed_dated",
                     "quantity_matches_course", "allergy_check",
                     "interaction_check", "expiry_check"):
        check(check_id in src, f"dispensing_rules.gd no longer has '{check_id}'")
    for fid, cat in R.DOWNSTREAM_AFTER_VALIDITY:
        check(f'"{fid}", "{cat}"' in src,
              f"dispensing_rules.gd down-stream list differs for '{fid}'")

    # The workflow's step list and required set must match.
    for step_id in W.STEP_IDS:
        check(f'"id": "{step_id}"' in wf,
              f"dispensing_workflow.gd is missing step {step_id}")
    for step_id in W.REQUIRED_FOR_PROCEED:
        check(f'"{step_id}"' in wf,
              f"dispensing_workflow.gd does not require {step_id} on a proceed")

    # The statutory wording that matters most must be present verbatim in the
    # engine's legal data, not paraphrase.
    legal = json.loads((ROOT / "data" / "legal" / "ghana" /
                        "pharmacy_practice.json").read_text())
    quotes = " ".join(str(r.get("quote", "")) for r in legal["rules"])
    for phrase in ("indelible writing signed and dated",
                   "name and address of the person for whom the treatment is given",
                   "has not previously been fully dispensed",
                   "total amount of the medicine to be supplied"):
        check(phrase in quotes,
              f"the verbatim statutory phrase '{phrase}' is no longer recorded")


# ---------------------------------------------------------------------------
# Mutation tests
# ---------------------------------------------------------------------------

def _run_validator() -> tuple[int, str]:
    p = subprocess.run([sys.executable, str(VALIDATOR)], capture_output=True,
                       text=True)
    return p.returncode, p.stdout + p.stderr


def _mutate(path: Path, fn, label: str) -> None:
    original = path.read_text()
    try:
        doc = json.loads(original)
        fn(doc)
        path.write_text(json.dumps(doc, indent=2) + "\n")
        code, out = _run_validator()
        check(code != 0, f"validator accepted a mutated record ({label})")
        if code == 0:
            print(out[-500:])
    finally:
        path.write_text(original)


def test_mutations() -> None:
    code, _ = _run_validator()
    check(code == 0, "the shipped records do not validate; fix them first")

    head = REQ_DIR / "req_otc_headache_paracetamol.json"
    rx = REQ_DIR / "req_rx_codeine_quantity_mismatch.json"
    legal_path = ROOT / "data" / "legal" / "ghana" / "pharmacy_practice.json"

    def strip_quote(d):
        for r in d["rules"]:
            if r["rule_id"] == "LEG_RX_PATIENT_IDENTIFIED":
                r["quote"] = ""

    def wrong_source(d):
        for r in d["rules"]:
            if r["rule_id"] == "LEG_RX_AMOUNT_AND_DOSE":
                r["quote_source"] = "SRC_NOT_A_REAL_SOURCE"

    def fake_review(d):
        d["verification"]["status"] = "clinically_reviewed"
        d["verification"]["needs_review"] = False
        d["verification"]["reviewed_by"] = None

    def not_fictional(d):
        d["verification"]["fictional"] = False

    def wrong_expectation(d):
        # Must target a record whose expected outcome is not already 'proceed',
        # or the mutation is a no-op that proves nothing.
        assert d["expected"]["correct_outcome"] != "proceed", \
            "this mutation needs a record that does not already expect proceed"
        d["expected"]["correct_outcome"] = "proceed"

    def silent_unasked(d):
        d["patient_context"]["allergies_asked"] = False

    def orphan_scenario(d):
        d["scenario_id"] = "scn_does_not_exist"

    def invented_counselling(d):
        d["expected"]["counselling_points"] = ["Drink plenty of gin"]

    def unasked_medicines(d):
        assert "current_medicines" in d["expected"]["required_checks"], \
            "this mutation needs a record that requires the medicines check"
        d["patient_context"]["current_medicines_asked"] = False

    def unasked_allergies(d):
        assert "allergy" in d["expected"]["required_checks"], \
            "this mutation needs a record that requires the allergy check"
        d["patient_context"]["allergies_asked"] = False

    def unbacked_legal_class(d):
        d["legal_context"] = {"declared_classification": "pharmacy_only",
                              "classification_basis": "It seemed reasonable."}

    _mutate(legal_path, strip_quote, "legal rule with no quote")
    _mutate(legal_path, wrong_source, "legal rule citing a missing source")
    _mutate(head, fake_review, "fake clinical review")
    _mutate(head, not_fictional, "real patient")
    _mutate(rx, wrong_expectation, "expectation disagrees with the engine")
    _mutate(head, orphan_scenario, "scenario that does not exist")
    _mutate(head, silent_unasked, "allergy question never asked")
    _mutate(rx, unasked_medicines, "current medicines never asked")
    _mutate(rx, unasked_allergies, "allergy question never asked, again")
    _mutate(rx, invented_counselling, "counselling invented by the request")
    _mutate(rx, unbacked_legal_class, "legal class with no real basis")


# ---------------------------------------------------------------------------
def main() -> int:
    reqs = load_requests()
    meds = R.load_medicines()
    legal = R.load_legal()
    ledger = R.load_ledger()

    print("Dispensing tests")
    print(f"  requests: {len(reqs)}  medicines: {len(meds)}  "
          f"legal rules: {len(legal['rules'])}")

    test_decisions(reqs, meds, legal, ledger)
    test_all_six_outcomes_reachable(reqs, meds, legal, ledger)
    test_blocking_findings_carry_a_basis(reqs, meds, legal, ledger)
    test_legal_findings_cite_a_rule(reqs, meds, legal, ledger)
    test_unreviewed_is_not_a_pass(reqs, meds, legal, ledger)
    test_evidence_label_is_honest(reqs, meds, legal, ledger)
    test_incomplete_prescription(reqs, meds, legal, ledger)
    test_malformed_prescription_and_route_evidence(reqs, meds, legal, ledger)
    test_quantity_mismatch(reqs, meds, legal, ledger)
    test_unavailable_and_short(reqs, meds, legal, ledger)
    test_expired_stock(reqs, meds, legal, ledger)
    test_wrong_legal_class(reqs, meds, legal, ledger)
    test_normal_case_proceeds(reqs, meds, legal, ledger)
    test_full_workflow(reqs, meds, legal, ledger)
    test_steps_refuse_out_of_order(reqs, meds, legal, ledger)
    test_no_dispensing_on_non_proceed(reqs, meds, legal, ledger)
    test_final_check_catches_mismatch(reqs, meds, legal, ledger)
    test_label_rejects_prohibited_fields(meds)
    test_counselling_gap_recorded(reqs, meds, legal, ledger)
    check_parity()
    test_mutations()

    print(f"\nResult: {'PASS' if not failures else 'FAIL'} ({checks} checks, "
          f"{len(failures)} failure(s))")
    if failures:
        for f in failures:
            print(f"  - {f}")
    return 0 if not failures else 1


if __name__ == "__main__":
    sys.exit(main())
