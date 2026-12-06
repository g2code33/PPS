#!/usr/bin/env python3
"""Validate dispensing requests, the legal reference, and the link between them.

The rules fall into four groups, and the second group is the one that matters
most for this phase:

1. **Shape.** Schema, ids, references to real medicines and real scenarios.

2. **Legal integrity.** Every legal rule must carry a verbatim quote and a source
   that exists in the same file. The brief forbids claiming legal compliance
   without authoritative verification, and a rule with no quote is exactly that
   claim made in a data file. This check cannot verify that a quote is accurate —
   only that it is present, attributed, and that the source it points at is
   recorded with a URL. That limit is stated rather than papered over.

3. **Clinical integrity.** No dose rule and no interaction may exist on a record
   that has not been clinically reviewed. A dose is the most dangerous number in
   the repository; an unreviewed one is a hazard with a citation attached.

4. **Consistency.** Every request's `expected` block must agree with what the
   engine actually decides, every counselling point must exist in the medicine
   record it claims to come from, and every stock-dependent expectation must still
   be true of the ledger. Those three are what stop the teaching target and the
   engine drifting apart as either is edited.

Usage: python3 tools/dispensing/validate_dispensing.py [--quiet]
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(ROOT / "tools" / "medicine"))
sys.path.insert(0, str(ROOT / "tools" / "dispensing"))

import validate_medicine_data as MV  # noqa: E402
import dispensing_rules as R  # noqa: E402

REQ_DIR = ROOT / "data" / "dispensing" / "records"
REQ_SCHEMA = ROOT / "data" / "dispensing" / "schema" / "dispensing_request.schema.json"
LEGAL = ROOT / "data" / "legal" / "ghana" / "pharmacy_practice.json"
SCN_DIR = ROOT / "data" / "scenarios" / "records"
REPORT = ROOT / "docs" / "production" / "DISPENSING_VALIDATION.json"

errors: list[str] = []
warnings: list[str] = []
checks: dict[str, object] = {}


def error(where: str, msg: str) -> None:
    errors.append(f"{where}: {msg}")


def warn(where: str, msg: str) -> None:
    warnings.append(f"{where}: {msg}")


# ---------------------------------------------------------------------------
# 1. Shape and references
# ---------------------------------------------------------------------------

def check_request(doc: dict, meds: dict, scenarios: dict, schema: dict) -> None:
    where = f"{MV.relpath(ROOT / doc['__file__'])} [{doc['request_id']}]"

    MV.errors.clear()
    MV.warnings.clear()
    MV.validate({k: v for k, v in doc.items() if k != "__file__"},
                schema, schema, doc["__file__"])
    errors.extend(MV.errors)

    if doc["request_id"] + ".json" != Path(doc["__file__"]).name:
        error(where, "filename does not match request_id")

    sid = doc["scenario_id"]
    if sid not in scenarios:
        error(where, f"scenario_id '{sid}' has no record in data/scenarios/records")
    else:
        linked = scenarios[sid].get("dispensing_request_id")
        if linked != doc["request_id"]:
            error(where, f"scenario '{sid}' does not point back at this request "
                         f"(dispensing_request_id is {linked!r})")

    rx = doc.get("prescription")
    if doc["request_type"] == "prescription" and rx is None:
        error(where, "request_type is 'prescription' but there is no prescription")
    if doc["request_type"] != "prescription" and rx is not None:
        error(where, "a prescription is attached to a non-prescription request")

    for item in (rx or {}).get("items", []):
        mid = item.get("medicine_id")
        if mid is not None and mid not in meds:
            error(where, f"line {item['line']}: medicine_id '{mid}' is not a record")
        # A declared legal class is a claim about the law; it needs a basis.
        if item.get("declared_classification") and not item.get("classification_basis"):
            if item["declared_classification"] != "otc":
                error(where, f"line {item['line']}: declares "
                             f"'{item['declared_classification']}' with no "
                             f"classification_basis. A legal class is a legal claim.")

    ctx = doc.get("patient_context", {})
    if ctx.get("allergies_asked") and ctx.get("allergies") is None:
        error(where, "allergies_asked is true but allergies is null; an empty list "
                     "means 'asked and none', null means the field was omitted")

    # Safety-critical questions that a case claims to require must actually have
    # been asked in its own data. A record that requires an allergy check and
    # simultaneously records that nobody asked is self-contradictory, and the
    # contradiction would teach a student that not asking is acceptable.
    required = doc["expected"].get("required_checks", [])
    if "allergy" in required and not ctx.get("allergies_asked", False):
        error(where, "requires an allergy check but patient_context says the "
                     "allergy question was never asked")
    if "current_medicines" in required and not ctx.get("current_medicines_asked", False):
        error(where, "requires a current-medicines check but the question was "
                     "never asked")
    if ("allergy" in required or "current_medicines" in required) and \
            not ctx.get("name"):
        error(where, "answers safety questions about a patient with no name; the "
                     "history cannot belong to anyone")

    lc = doc.get("legal_context")
    if lc:
        if len(str(lc.get("classification_basis", ""))) < 20:
            error(where, "legal_context.classification_basis is too short to check")
        if lc.get("declared_classification") != "otc" and \
                not lc.get("requires_authoritative_confirmation", False):
            # A statutory class this repository cannot evidence must be flagged,
            # or the case silently asserts a legal fact nobody verified.
            error(where, "declares a restricted legal class without "
                         "requires_authoritative_confirmation = true")

    # The teaching target must be one of the six outcomes.
    outcome = doc["expected"]["correct_outcome"]
    if outcome not in R.OUTCOMES:
        error(where, f"expected.correct_outcome '{outcome}' is not one of {R.OUTCOMES}")

    acceptable = doc["expected"].get("acceptable_medicines", [])
    unacceptable = doc["expected"].get("unacceptable_medicines", [])
    for mid in acceptable + unacceptable:
        if mid not in meds:
            error(where, f"expected lists unknown medicine '{mid}'")
    overlap = set(acceptable) & set(unacceptable)
    if overlap:
        error(where, f"medicines both acceptable and unacceptable: {sorted(overlap)}")


def check_scenarios_link(requests: dict) -> None:
    """Every scenario that says it dispenses must have a request, and every
    request must be reachable from a scenario. A request nothing can start is
    dead content; a scenario promising a handoff to nothing is a broken scene."""
    for p in sorted(SCN_DIR.glob("*.json")):
        doc = json.loads(p.read_text())
        sid = doc["scenario_id"]
        nxt = doc.get("next_step") or {}
        kind = nxt.get("kind", "")
        rid = doc.get("dispensing_request_id")
        where = f"data/scenarios/records/{p.name} [{sid}]"
        if kind == "dispense" and not rid:
            error(where, "next_step.kind is 'dispense' but no dispensing_request_id")
        if rid and rid not in requests:
            error(where, f"dispensing_request_id '{rid}' has no request record")
        if kind and kind != "dispense" and rid:
            warn(where, f"next_step.kind is '{kind}' yet a dispensing request is "
                        f"linked; the workflow will never start")


# ---------------------------------------------------------------------------
# 2. Legal integrity
# ---------------------------------------------------------------------------

REQUIRED_LABEL_FIELDS = {
    "patient_name", "medicine_name", "strength", "dosage_form", "directions",
    "quantity", "date_supplied", "supplier_name", "supplier_address",
}


def check_legal(doc: dict) -> None:
    where = "data/legal/ghana/pharmacy_practice.json"
    source_ids = {s["source_id"] for s in doc.get("sources", [])}

    for s in doc.get("sources", []):
        if not s.get("urls"):
            error(where, f"source '{s['source_id']}' has no URL; an unlocatable "
                         f"source cannot be checked by a reviewer")
        if not s.get("status"):
            error(where, f"source '{s['source_id']}' has no status (in force / "
                         f"superseded); a student cannot tell which applies")

    rule_ids = set()
    for rule in doc.get("rules", []):
        rid = rule.get("rule_id", "?")
        rwhere = f"{where} [{rid}]"
        if rid in rule_ids:
            error(rwhere, "duplicate rule_id")
        rule_ids.add(rid)

        # The core check: a rule must quote its source, verbatim.
        quote = str(rule.get("quote", "")).strip()
        if len(quote) < 20:
            error(rwhere, "no verbatim quote. A legal rule without a quote is an "
                          "assertion, not a citation; the brief forbids claiming "
                          "legal compliance without authoritative verification.")
        if rule.get("quote_source") not in source_ids:
            error(rwhere, f"quote_source '{rule.get('quote_source')}' is not in "
                          f"the sources list")
        if not rule.get("citation"):
            error(rwhere, "no citation")
        if rule.get("quote_secondary") and len(str(rule["quote_secondary"])) < 20:
            error(rwhere, "quote_secondary is too short to be a quotation")

        if not rule.get("evaluates"):
            error(rwhere, "no `evaluates` list; the rule cannot be wired to a check")
        if rule.get("severity") not in ("blocking", "major", "minor"):
            error(rwhere, f"unknown severity '{rule.get('severity')}'")
        for cls in rule.get("applies_to_classifications", []):
            if cls not in ("otc", "pharmacy_only", "prescription_only"):
                error(rwhere, f"unknown classification '{cls}'")
        # A partial rule must say what is missing, or a reader will assume it is
        # complete and rely on it.
        if rule.get("completeness") == "partial" and not rule.get("limitation"):
            error(rwhere, "marked partial with no `limitation` explaining the gap")
        if rule.get("limitation") and rule.get("completeness") != "partial":
            warn(rwhere, "has a limitation but is not marked partial")

    checks["legal_rules"] = len(rule_ids)
    checks["legal_sources"] = len(source_ids)

    # The label field list is educational, and must say so.
    lf = doc.get("label_fields", {})
    declared = set(lf.get("required", []))
    if declared != REQUIRED_LABEL_FIELDS:
        missing = REQUIRED_LABEL_FIELDS - declared
        extra = declared - REQUIRED_LABEL_FIELDS
        error(where, f"label_fields.required drifted from the label builder: "
                     f"missing={sorted(missing)} extra={sorted(extra)}")
    if not lf.get("source", {}).get("citation"):
        error(where, "label_fields has no source. The statutory list is delegated "
                     "by s.97 to the Board, so the educational list must say where "
                     "it comes from instead of implying statute.")
    if not lf.get("prohibited"):
        error(where, "label_fields.prohibited is empty; a label must not be able to "
                     "become a prescription by accident")
    checks["label_fields"] = len(declared)


# ---------------------------------------------------------------------------
# 3. Clinical integrity (medicine records)
# ---------------------------------------------------------------------------

def check_medicine_clinical(meds: dict) -> None:
    """No unreviewed dose rule and no unreviewed interaction, anywhere.

    The medicine validator already enforces sourcing for clinical prose. These two
    fields are new in this phase and carry the highest risk, so they get their own
    gate rather than relying on the general one.
    """
    for mid, rec in meds.items():
        v = rec.get("verification", {})
        reviewed = (v.get("status") == "clinically_reviewed"
                    and v.get("needs_review") is False
                    and v.get("reviewed_by"))
        where = f"data/medicines/records/{mid}.json [{mid}]"
        rules = rec.get("dose_rules", [])
        interactions = rec.get("clinical", {}).get("interactions", [])
        if rules and not reviewed:
            error(where, f"{len(rules)} dose rule(s) on an unreviewed record. A dose "
                         f"is the most dangerous number in the repository; an "
                         f"unreviewed one is a hazard with a citation attached.")
        if interactions and not reviewed:
            error(where, f"{len(interactions)} interaction(s) on an unreviewed "
                         f"record")
        for r in rules:
            src = r.get("source", {})
            if not src.get("citation") or not src.get("locator"):
                error(where, f"dose rule '{r.get('rule_id', '?')}' has no checkable "
                             f"source")
        controlled = rec.get("controlled_schedule")
        if controlled and controlled not in (
                "schedule_1_1961", "schedule_2_1961",
                "schedule_3_1971", "schedule_4_1971"):
            error(where, f"unknown controlled_schedule '{controlled}'")
        checks["dose_rules"] = int(checks.get("dose_rules", 0)) + len(rules)
        checks["interactions"] = int(checks.get("interactions", 0)) + len(interactions)


# ---------------------------------------------------------------------------
# 4. Consistency between the teaching target and the engine
# ---------------------------------------------------------------------------

def check_engine_agreement(doc: dict, meds: dict, legal: dict, ledger: dict) -> None:
    where = f"req {doc['request_id']}"
    result = R.assess(doc, medicines=meds, legal=legal, ledger=ledger)
    expected = doc["expected"]["correct_outcome"]
    if result.outcome != expected:
        error(where, f"engine decides '{result.outcome}' but the record expects "
                     f"'{expected}'. Either the record or the rules is wrong; they "
                     f"cannot both be right.")
    checks["engine_agreements"] = int(checks.get("engine_agreements", 0)) + 1

    # The expected block's own medicine lists must match what the engine allows.
    blocking = [f for f in result.failed() if f.severity not in ("not_checked",
                                                                "not_applicable")]
    if expected == "proceed" and blocking:
        error(where, "expected 'proceed' but the engine reports blocking findings: "
                     f"{[f.check_id for f in blocking]}")
    if expected != "proceed" and doc["expected"].get("acceptable_medicines"):
        error(where, f"a '{expected}' outcome cannot have acceptable medicines")

    # Every counselling point must exist in a medicine record, or be justified.
    required_points = doc["expected"].get("counselling_points", [])
    if required_points:
        known = set()
        for rec in meds.values():
            known |= {str(c) for c in rec.get("clinical", {}).get("counselling", [])}
            known |= {str(w) for w in rec.get("clinical", {}).get("warnings", [])}
        for point in required_points:
            if point not in known:
                error(where, f"counselling point not found in any medicine record: "
                             f"'{point}'. Either the record lacks it or the request "
                             f"invented clinical content; both are drift.")

    # A stock-dependent case must still be short, or it stops teaching what it
    # exists to teach. Checked against the ledger rather than by grepping the
    # prose, because prose drifts and the ledger does not.
    if ("stock" in doc["expected"].get("required_checks", [])
            and expected in ("alternative_pathway", "decline")):
        shortages = [f for f in blocking
                     if f.check_id in ("stock_check", "stock_sufficient",
                                       "expiry_check")]
        if not shortages:
            error(where, f"expects '{expected}' on a stock case, but the engine "
                         f"finds no stock shortfall in the current ledger")

    # The not_applicable list must be real WF ids.
    for wf in doc["expected"].get("not_applicable", []):
        if not (wf.startswith("WF-") and wf[3:].isdigit() and 1 <= int(wf[3:]) <= 13):
            error(where, f"not_applicable lists '{wf}', which is not a WF-01..WF-13 id")


def check_review_gate(doc: dict) -> None:
    """Same gate as medicine and scenario records. Nothing here is reviewed."""
    where = f"req {doc['request_id']}"
    v = doc["verification"]
    if v.get("status") == "clinically_reviewed":
        if v.get("needs_review") is not False:
            error(where, "clinically_reviewed requires needs_review = false")
        if not v.get("reviewed_by"):
            error(where, "clinically_reviewed with no reviewer named")
        if not v.get("date_checked"):
            error(where, "clinically_reviewed with no date_checked")
    else:
        if v.get("needs_review") is not True:
            error(where, f"status '{v.get('status')}' must keep needs_review = true")
        if v.get("reviewed_by"):
            error(where, "names a reviewer but is not clinically_reviewed")
    if v.get("fictional") is not True:
        error(where, "verification.fictional must be true; every patient, prescriber "
                     "and prescription number here is invented")


# ---------------------------------------------------------------------------
def load_scenarios() -> dict:
    out = {}
    for p in sorted(SCN_DIR.glob("*.json")):
        d = json.loads(p.read_text())
        out[d["scenario_id"]] = d
    return out


def main(argv: list[str]) -> int:
    quiet = "--quiet" in argv
    schema = json.loads(REQ_SCHEMA.read_text())
    MV.check_schema_keywords(schema, "dispensing_request.schema.json")

    legal = json.loads(LEGAL.read_text())
    ledger = R.load_ledger()
    meds = R.load_medicines()
    scenarios = load_scenarios()

    check_legal(legal)
    check_medicine_clinical(meds)

    requests: dict[str, dict] = {}
    for p in sorted(REQ_DIR.glob("*.json")):
        doc = json.loads(p.read_text())
        if "request_id" not in doc:
            error(MV.relpath(p), "no request_id")
            continue
        if doc["request_id"] in requests:
            error(MV.relpath(p), f"duplicate request_id '{doc['request_id']}'")
        doc["__file__"] = MV.relpath(p)
        requests[doc["request_id"]] = doc

    for doc in requests.values():
        check_request(doc, meds, scenarios, schema)
        check_review_gate(doc)
        check_engine_agreement(doc, meds, legal, ledger)

    check_scenarios_link(requests)

    checks["requests"] = len(requests)
    checks["prescriptions"] = sum(1 for d in requests.values()
                                  if d["request_type"] == "prescription")
    checks["outcomes"] = len({d["expected"]["correct_outcome"]
                              for d in requests.values()})
    checks["clinically_reviewed"] = sum(
        1 for d in requests.values()
        if d["verification"]["status"] == "clinically_reviewed")

    if not quiet:
        print("Dispensing validation")
        for k, v in checks.items():
            print(f"  {k}: {v}")
        for w in warnings:
            print(f"  WARNING {w}")
        for e in errors:
            print(f"  ERROR {e}")
        print(f"\nResult: {'PASS' if not errors else 'FAIL'} "
              f"({len(errors)} error(s))")

    REPORT.parent.mkdir(parents=True, exist_ok=True)
    REPORT.write_text(json.dumps({
        "generated": "tools/dispensing/validate_dispensing.py",
        "result": "PASS" if not errors else "FAIL",
        "checks": checks,
        "warnings": warnings,
        "errors": errors,
    }, indent=2) + "\n")
    return 0 if not errors else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
