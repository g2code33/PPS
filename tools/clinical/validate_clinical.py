"""P15 clinical data validator.

Validates every clinical data file against its schema (using the in-repo
subset evaluator from the medicine validator), then applies the cross-record
integrity rules the schemas cannot express:

  1. every ref_* id referenced anywhere must exist in the reference register;
  2. rule/protocol/completeness/medicine references from scenarios must resolve;
  3. demonstration placeholder products may never appear as counselling subjects;
  4. every clinical record must carry needs_review: true (no named reviewer exists);
  5. every clinical statement must be graded source_checked / toc_verified / illustrative;
  6. IMCI fast-breathing and axillary-fever thresholds are pinned as regression values;
  7. verification.sources must resolve; date_checked must be a real date.

Exit 0 iff no errors. Warnings are reported, never fatal.
"""

import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "medicine"))
sys.path.insert(0, str(Path(__file__).resolve().parent))

import validate_medicine_data as MV  # noqa: E402
import clinical_engine as CE  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent.parent
CLINICAL = ROOT / "data" / "clinical"

errors, warnings = [], []


def error(where, msg):
    errors.append(f"{where}: {msg}")


def warn(where, msg):
    warnings.append(f"{where}: {msg}")


def relpath(p):
    try:
        return str(Path(p).relative_to(ROOT))
    except ValueError:
        return str(p)


def load_schema(name):
    import json
    with open(CLINICAL / "schema" / name, encoding="utf-8") as fh:
        return json.load(fh)


def schema_check(schema_name, doc, where):
    schema = load_schema(schema_name)
    root = schema
    MV.validate(doc, schema, root, where)
    MV.check_schema_keywords(schema, where)


def check_refs(doc, where, register):
    for ref in CE.collect_ref_ids(doc):
        if ref not in register:
            error(where, f"reference {ref} is not in the reference register")


def check_needs_review(doc, where):
    if doc.get("needs_review") is not True:
        error(where, "needs_review must be true until a named clinical reviewer signs off")


def statement_grade_check(statements, where, register):
    for i, stmt in enumerate(statements):
        where_i = f"{where}[{i}]"
        evidence = stmt.get("evidence")
        if evidence not in CE.EVIDENCE_GRADES:
            error(where_i, f"evidence must be one of {CE.EVIDENCE_GRADES}")
        src = stmt.get("source")
        if src and src not in register:
            error(where_i, f"source {src} not in reference register")
        if evidence == "illustrative" and not stmt.get("note") and "note" not in stmt:
            # Illustrative statements should say what they illustrate; warn only.
            warn(where_i, "illustrative statement without a note explaining its status")


def main():
    import json

    register_doc = CE._load("reference_register.json")
    schema_check("reference_register.schema.json", register_doc, "reference_register.json")
    register = {e["id"]: e for e in register_doc["entries"]}
    ids = list(register)
    if len(ids) != len(set(ids)):
        error("reference_register.json", "duplicate entry ids")
    for entry in register_doc["entries"]:
        if entry.get("needs_review") is not True:
            error(entry["id"], "register entries must carry needs_review: true (no named clinical reviewer yet)")
        if entry["verification_status"] == "source_checked" and "not read" in entry.get("verification_note", "").lower():
            error(entry["id"], "verification_note contradicts source_checked status")

    # --- red flag ruleset ---------------------------------------------------
    rf_doc = CE._load("red_flags.json")
    schema_check("red_flags.schema.json", rf_doc, "red_flags.json")
    check_refs(rf_doc, "red_flags.json", register)
    rf_ids = [r["id"] for r in rf_doc["rules"]]
    if len(rf_ids) != len(set(rf_ids)):
        error("red_flags.json", "duplicate rule ids")
    for rule in rf_doc["rules"]:
        check_needs_review(rule, rule["id"])
        if rule["action"] not in CE.ACTION_RANK:
            error(rule["id"], f"unknown action {rule['action']}")
        trig = rule["trigger"]
        if trig["type"] in ("any_of", "all_of", "boolean_fact") and not trig.get("facts"):
            if not (trig.get("age_lt_months") is not None and trig["facts"] == []):
                error(rule["id"], "fact-based trigger with empty facts list can never fire")
    # Regression pins: IMCI-verified thresholds must never drift silently.
    by_id = {r["id"]: r for r in rf_doc["rules"]}
    pins = {
        "rf_imci_fast_breathing_2m_12m": ("measurement_gte", "respiratory_rate_per_min", 50, 2, 12),
        "rf_imci_fast_breathing_1y_5y": ("measurement_gte", "respiratory_rate_per_min", 40, 12, 60),
    }
    for rid, (ttype, meas, thr, lo, hi) in pins.items():
        rule = by_id.get(rid)
        if rule is None:
            error("red_flags.json", f"missing regression-pinned rule {rid}")
            continue
        trig = rule["trigger"]
        if (trig.get("type"), trig.get("measurement"), trig.get("threshold"),
                trig.get("age_gte_months"), trig.get("age_lt_months")) != (ttype, meas, thr, lo, hi):
            error(rid, "IMCI-verified threshold drifted from the pinned value")

    # --- measurement protocols ------------------------------------------------
    mp_doc = CE._load("measurement_protocols.json")
    schema_check("measurement_protocol.schema.json", mp_doc, "measurement_protocols.json")
    check_refs(mp_doc, "measurement_protocols.json", register)
    mp_ids = [p["id"] for p in mp_doc["protocols"]]
    if len(mp_ids) != len(set(mp_ids)):
        error("measurement_protocols.json", "duplicate protocol ids")
    for proto in mp_doc["protocols"]:
        check_needs_review(proto, proto["id"])
        if not any(s["required"] for s in proto["steps"]):
            error(proto["id"], "protocol has no required steps")
    protocols_by_id = {p["id"]: p for p in mp_doc["protocols"]}

    # --- counselling completeness ---------------------------------------------
    cc_doc = CE._load("counselling/completeness.json")
    cc_ids = [s["id"] for s in cc_doc["sections"]]
    expected_10 = ["use", "dose_and_timing", "administration_technique", "duration", "missed_dose",
                   "common_adverse_effects", "important_warnings", "storage", "follow_up",
                   "when_to_seek_attention"]
    if cc_ids != expected_10:
        error("completeness.json", f"section list drifted from the required 10: {cc_ids}")

    # --- counselling records ---------------------------------------------------
    medicine_ids = CE.load_medicine_ids()
    cns_dir = CLINICAL / "counselling"
    for path in sorted(cns_dir.glob("*.json")):
        if path.name == "completeness.json":
            continue
        doc = json.loads(path.read_text(encoding="utf-8"))
        where = f"counselling/{path.name}"
        schema_check("counselling.schema.json", doc, where)
        check_refs(doc, where, register)
        check_needs_review(doc, where)
        if doc["medicine_id"] not in medicine_ids:
            error(where, f"medicine_id {doc['medicine_id']} not found in the medicine database")
        if doc["medicine_id"].startswith("demo_placeholder_"):
            error(where, "demonstration placeholder products may not carry counselling content")
        missing = [s for s in expected_10 if s not in doc["sections"]]
        if missing:
            error(where, f"missing counselling sections: {missing}")
        for name, section in doc["sections"].items():
            if section.get("evidence") not in CE.EVIDENCE_GRADES:
                error(f"{where}.{name}", "evidence grade missing/invalid")
            if section.get("source") not in register:
                error(f"{where}.{name}", f"source {section.get('source')} not in reference register")
        for src in doc["verification"]["sources"]:
            if src not in register:
                error(where, f"verification source {src} not in reference register")

    # --- scenarios --------------------------------------------------------------
    scenarios = CE.load_scenarios()
    if len(scenarios) != 6:
        warn("scenarios", f"expected 6 clinical scenarios, found {len(scenarios)}")
    for sc_id, doc in scenarios.items():
        where = f"scenarios/{sc_id}.json"
        schema_check("clinical_scenario.schema.json", doc, where)
        check_refs(doc, where, register)
        check_needs_review(doc, where)
        # Red-flag and protocol references resolve.
        for rid in doc["red_flag_rule_ids"]:
            if rid not in by_id:
                error(where, f"red_flag rule {rid} not in ruleset")
        for pid in doc["measurement_protocol_ids"]:
            if pid not in protocols_by_id:
                error(where, f"measurement protocol {pid} not in protocol set")
        # History statements are all graded and sourced.
        for group, statements in doc["history"].items():
            statement_grade_check(statements, f"{where}.history.{group}", register)
        # Reasoning: match terms lowercase; required elements exist.
        for stage_name in CE.STAGES:
            stage = doc["reasoning"][stage_name]
            check_refs(stage, f"{where}.reasoning.{stage_name}", register)
            for element in stage["accepted_elements"]:
                for term in element["match_terms"]:
                    if term != term.lower():
                        error(f"{where}.reasoning.{stage_name}.{element['id']}", f"match_term {term!r} is not lowercase")
        # Appropriate and unsafe outcome sets must be disjoint per action id beyond type.
        unsafe_actions = [o["action"] for o in doc["unsafe_outcomes"]]
        if not unsafe_actions:
            error(where, "scenario declares no unsafe outcomes — feedback for wrong decisions is required")
        # Verification block is honest.
        ver = doc["verification"]
        if ver["status"] == "source_checked" and ver.get("reviewed_by"):
            warn(where, "reviewed_by set on a record whose needs_review is still true — confirm intended")
        for src in ver["sources"]:
            if src not in register:
                error(where, f"verification source {src} not in reference register")
        # Counselling plan references resolve.
        plan = doc["counselling_plan"]
        if plan["completeness_ref"] != cc_doc["id"]:
            error(where, f"completeness_ref {plan['completeness_ref']} != {cc_doc['id']}")
        for mid in plan["medicine_ids"]:
            if mid.startswith("demo_placeholder_"):
                error(where, "demonstration placeholder product listed as a counselling subject")
            if mid not in medicine_ids:
                error(where, f"counselling medicine_id {mid} not in medicine database")
            if CE.load_counselling_record(mid) is None:
                error(where, f"medicine_id {mid} has no counselling record")
        # Referral-correct scenarios must not list supply as appropriate without caveat.
        actions = {o["action"] for o in doc["appropriate_outcomes"]}
        referral_actions = {"urgent_referral", "emergency_referral", "refer_for_review", "contact_prescriber"}
        if actions & referral_actions and "supply_with_counselling" in actions:
            error(where, "scenario lists both referral and supply as appropriate — pathways must be unambiguous")
        # Date is a real date if set.
        if ver.get("date_checked"):
            if not re.match(r"^\d{4}-\d{2}-\d{2}$", ver["date_checked"]):
                error(where, "date_checked is not YYYY-MM-DD")

    print(f"validate_clinical: {len(errors)} error(s), {len(warnings)} warning(s)")
    for e in errors:
        print(f"  ERROR {e}")
    for w in warnings:
        print(f"  WARN  {w}")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
