#!/usr/bin/env python3
"""Validate patient scenarios and the dialogue data they drive.

Why these rules exist
---------------------
A scenario is clinical content, so it gets the same treatment as the medicine
database: a schema for shape, and cross-record rules for the things a schema
cannot see. The rules below are all failure modes that would produce a patient who
teaches something false or a conversation that cannot end:

  * a fact no question can reach (the patient knows something unreachable);
  * a question intent no fact answers (a question that always deflects);
  * a danger sign declared in `danger_signs` with no fact behind it (the student
    screens for a red flag that the patient can never confirm or deny);
  * a required fact that no required intent can unlock (the scenario is
    unwinnable — completion can never be reached);
  * a completion requirement naming a fact that does not exist;
  * patient speech containing a dose or a diagnosis (the patient reports
    experience; a patient who says "take 500 mg" is a leaflet, not a patient);
  * a staged character that has not been exported (the scene would show nothing);
  * a scenario claiming clinical review without a reviewer.

Every rule is mutation-tested in tools/patient/test_dialogue.py.

Usage: python3 tools/patient/validate_scenarios.py [--quiet]
"""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
SCN_DIR = ROOT / "data" / "scenarios" / "records"
SCHEMA = ROOT / "data" / "scenarios" / "schema" / "scenario.schema.json"
EXPORTS = ROOT / "production_assets" / "exports" / "characters"
REPORT = ROOT / "docs" / "production" / "SCENARIO_VALIDATION.json"
CHARACTER_PROFILES = {
    "PPS_CHAR_PATIENT_ADULT_M": {"sex": "male", "age_min": 18, "age_max": 64},
    "PPS_CUSTOMER_MANNEQUIN_CORE_BOYS_D_V14": {"sex": "male", "age_min": 18, "age_max": 64},
}

# These local files are preserved for comparison only. They are not accepted
# staging assets, and must not inflate the exported-character count.
UNACCEPTED_PROVISIONAL_CHARACTERS = {
    "PPS_CUSTOMER_IVAN_1304",
    "PPS_CUSTOMER_MANNEQUIN_CORE_BOYS_D",
}

sys.path.insert(0, str(ROOT / "tools" / "medicine"))
import validate_medicine_data as MV  # noqa: E402

errors: list[str] = []
warnings: list[str] = []
checks: dict[str, object] = {}


def error(where: str, msg: str) -> None:
    errors.append(f"{where}: {msg}")


def warn(where: str, msg: str) -> None:
    warnings.append(f"{where}: {msg}")


#: A dose in patient speech. The patient may say what they *took* ("two tablets"),
#: never a strength — a patient quoting "500 mg" is reading a label, not talking.
DOSE_PATTERN = re.compile(r"\b\d+\s*(?:mg|mcg|ml|g)\b", re.I)

#: Assertions of diagnosis or instruction. Deliberately narrow: "nothing
#: diagnosed" and "my doctor diagnosed X last year" are ordinary patient
#: reporting and must not trip it — the first version of this pattern did, which
#: is why it now anchors on *second person* and on the prescribing verbs.
DIAGNOSIS_PATTERN = re.compile(
    r"\b(?:you (?:have|need|should)|prescrib\w*|take \d|dose of|dosage)\b", re.I)
#: It cannot catch every way of asserting a diagnosis ("it's just a chest
#: infection") without also rejecting ordinary speech, so it does not try. It
#: catches the forms a patient should never utter; the rest is the reviewer's job.
#: Claiming otherwise would be a false guarantee.


def load_scenarios() -> dict[str, dict]:
    out: dict[str, dict] = {}
    if not SCN_DIR.exists():
        error("data/scenarios/records", "directory is missing")
        return out
    files = sorted(SCN_DIR.glob("*.json"))
    checks["scenario_files"] = len(files)
    for path in files:
        rel = MV.relpath(path)
        try:
            doc = json.loads(path.read_text())
        except json.JSONDecodeError as exc:
            error(rel, f"not valid JSON: {exc}")
            continue
        sid = str(doc.get("scenario_id", ""))
        if not sid:
            error(rel, "no scenario_id")
            continue
        if sid in out:
            error(rel, f"duplicate scenario_id '{sid}'")
        if path.stem != sid:
            error(rel, f"filename '{path.stem}' does not match scenario_id '{sid}'")
        doc["__file__"] = rel
        out[sid] = doc
    return out


def exported_characters() -> set[str]:
    if not EXPORTS.exists():
        return set()
    return {p.stem for p in EXPORTS.glob("*.glb")
            if p.stem not in UNACCEPTED_PROVISIONAL_CHARACTERS}


def check_scenario(doc: dict) -> None:
    sid = str(doc["scenario_id"])
    where = f"{MV.relpath(ROOT / doc['__file__'])} [{sid}]"

    intents = {str(i["intent_id"]) for i in doc.get("question_intents", [])}
    facts = {str(f["fact_id"]): f for f in doc.get("facts", [])}
    triggered: set[str] = set()
    used_intents: set[str] = set()
    for fid, f in facts.items():
        for t in f.get("triggers", []):
            triggered.add(str(t))
            used_intents.add(str(t))
        if not f.get("triggers"):
            error(where, f"fact '{fid}' has no triggers and can never be disclosed")

    # 1. A fact whose trigger does not exist is unreachable.
    for fid, f in facts.items():
        for t in f.get("triggers", []):
            if str(t) not in intents:
                error(where, f"fact '{fid}' triggers unknown intent '{t}'")

    # 2. An intent that no fact answers is a question that always deflects. Not
    #    always an error (a closing question legitimately has no fact), so it is
    #    reported only for content-bearing categories.
    silent = []
    for i in doc.get("question_intents", []):
        iid = str(i["intent_id"])
        cat = str(i.get("category", ""))
        if iid in used_intents:
            continue
        if cat in ("symptom", "history", "medication", "allergy", "social"):
            silent.append(iid)
    if silent:
        error(where, f"intents in content categories that no fact answers: {silent}")

    # 3. Every declared danger sign must be reachable, or the student screens for
    #    a red flag the patient cannot confirm or deny.
    danger_facts = [fid for fid, f in facts.items() if f.get("is_danger_sign")]
    if doc.get("danger_signs") and not danger_facts:
        error(where, "declares danger_signs but no fact is marked is_danger_sign")
    checks.setdefault("danger_signs_total", 0)
    checks["danger_signs_total"] = int(checks["danger_signs_total"]) + len(danger_facts)

    # 4. The scenario must be completable: every required fact must be reachable
    #    from an intent, and completion must name facts that exist.
    comp = doc.get("completion", {})
    for fid in comp.get("required_facts", []):
        if str(fid) not in facts:
            error(where, f"completion requires unknown fact '{fid}'")
        elif not facts[str(fid)].get("triggers"):
            error(where, f"completion requires '{fid}', which nothing can trigger")

    reachable_required = [f for f in facts.values()
                          if f.get("is_required") and f.get("triggers")]
    if not reachable_required:
        error(where, "no required fact is reachable; the scenario cannot be completed")

    # 4b. Requiring counselling means the student must be able to counsel: there
    #     must be an intent in the counselling category.
    if comp.get("requires_counselling", True):
        cats = {str(i.get("category")) for i in doc.get("question_intents", [])}
        if "counselling" not in cats:
            error(where, "completion requires counselling but no counselling intent exists")

    # 5. Patient speech must be experience, not instruction or diagnosis.
    for fid, f in facts.items():
        content = str(f.get("content", ""))
        if DOSE_PATTERN.search(content):
            error(where, f"fact '{fid}' contains a dose; the patient reports what "
                         f"they took, not what should be taken")
        if DIAGNOSIS_PATTERN.search(content):
            error(where, f"fact '{fid}' reads as a diagnosis or instruction; the "
                         f"patient reports experience and the student reasons")
        if len(content) > 400:
            error(where, f"fact '{fid}' is longer than 400 characters; nobody says "
                         f"a paragraph at a counter")
        if f.get("follow_up") and len(str(f["follow_up"])) > 300:
            error(where, f"fact '{fid}' follow_up is too long")

    # 6. The staged character must exist as an export.
    hero = str(doc.get("hero_character", ""))
    available = exported_characters()
    if hero and hero not in available:
        error(where, f"hero_character '{hero}' has no GLB in production_assets/"
                     f"exports/characters (have: {sorted(available)})")
    checks.setdefault("exported_characters", len(available))
    checks["exported_characters"] = len(available)

    # 7. Patient identity must be present and marked fictional.
    pat = doc.get("patient", {})
    for field in ("patient_id", "display_name", "age", "sex"):
        if field not in pat:
            error(where, f"patient.{field} is missing")
    model_profile = CHARACTER_PROFILES.get(hero)
    age = pat.get("age")
    age_matches = (
        isinstance(age, int) and not isinstance(age, bool)
        and model_profile is not None
        and model_profile["age_min"] <= age <= model_profile["age_max"]
    )
    if model_profile is not None and (
            pat.get("sex") != model_profile["sex"]
            or pat.get("age_unit", "years") != "years"
            or not age_matches):
        warn(where, f"hero_character '{hero}' does not match patient sex/age; "
                    "the runtime will leave this scenario unstaged until a matching model exists")
    if pat.get("sex") == "not_stated" and doc.get("academic_level", 100) >= 200:
        warn(where, "sex is 'not_stated' on a level 200+ scenario; confirm it is "
                    "genuinely irrelevant rather than omitted")
    v = doc.get("verification", {})
    if v.get("fictional_patient") is not True:
        error(where, "verification.fictional_patient must be true; a scenario built "
                     "on a real person's history is a privacy problem")

    # 8. Same review gate as medicine records.
    if v.get("status") == "clinically_reviewed":
        if v.get("needs_review") is not False:
            error(where, "clinically_reviewed requires needs_review = false")
        if not v.get("reviewed_by"):
            error(where, "clinically_reviewed with no reviewer named")
        if not v.get("date_checked"):
            error(where, "clinically_reviewed with no date_checked")
    elif v.get("needs_review") is not True:
        error(where, f"status '{v.get('status')}' must keep needs_review = true")
    if v.get("reviewed_by") and v.get("status") != "clinically_reviewed":
        error(where, "names a reviewer but is not clinically_reviewed")

    # 9. The presenting complaint must not be a diagnosis.
    complaint = str(doc.get("presenting_complaint", ""))
    if DIAGNOSIS_PATTERN.search(complaint):
        error(where, "presenting_complaint reads as a diagnosis; it should be the "
                     "patient's own words")

    # 10. Free-text support: at least one intent per content category should carry
    #     keywords, or the free-text box would never match anything useful.
    without_kw = [str(i["intent_id"]) for i in doc.get("question_intents", [])
                  if not i.get("keywords")]
    if without_kw:
        warn(where, f"intents without keywords (free text cannot reach them): {without_kw}")


def main(argv: list[str]) -> int:
    quiet = "--quiet" in argv
    schema = json.loads(SCHEMA.read_text())
    MV.check_schema_keywords(schema, "scenario.schema.json")

    scenarios = load_scenarios()
    for sid, doc in scenarios.items():
        payload = {k: v for k, v in doc.items() if k != "__file__"}
        MV.errors.clear()
        MV.warnings.clear()
        MV.validate(payload, schema, schema, doc["__file__"])
        for e in MV.errors:
            errors.append(e)
        check_scenario(doc)

    checks["scenarios"] = len(scenarios)
    checks["facts"] = sum(len(d.get("facts", [])) for d in scenarios.values())
    checks["intents"] = sum(len(d.get("question_intents", [])) for d in scenarios.values())
    checks["clinically_reviewed"] = sum(
        1 for d in scenarios.values()
        if d.get("verification", {}).get("status") == "clinically_reviewed")
    checks["needs_review"] = sum(
        1 for d in scenarios.values()
        if d.get("verification", {}).get("needs_review"))

    if not quiet:
        print("Patient scenario validation")
        for k, v in checks.items():
            print(f"  {k}: {v}")
        for w in warnings:
            print(f"  WARNING {w}")
        for e in errors:
            print(f"  ERROR {e}")
        print(f"\nResult: {'PASS' if not errors else 'FAIL'} ({len(errors)} error(s))")

    REPORT.parent.mkdir(parents=True, exist_ok=True)
    REPORT.write_text(json.dumps({
        "generated": "tools/patient/validate_scenarios.py",
        "result": "PASS" if not errors else "FAIL",
        "checks": checks, "warnings": warnings, "errors": errors,
    }, indent=2) + "\n")
    return 0 if not errors else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
