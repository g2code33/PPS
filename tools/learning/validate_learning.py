"""P16 learning & assessment validator.

Validates every file in data/learning against its schema, then applies the
cross-record rules:

  * rubric: exactly WF-01..WF-13 once each, weights sum to 100, critical flags
    match safety_gate.critical_criteria, derives rules all implemented,
    references resolve in the clinical reference register, needs_review true;
  * levels: the three required levels exist with unique orders and ids;
  * modes: guided and independent exist; independent grants zero hints;
  * milestones: rule types are implemented by the progress store;
  * learning scenarios: every clinical/dialogue/dispensing/medicine/register
    reference resolves; Independent scenarios carry no hints and no
    demonstrations; guided scenarios carry at least one hint or demonstration;
    completion required task ids exist;
  * schemas themselves use only keywords the in-repo evaluator implements.

Exit 0 iff no errors. Warnings are reported, never fatal.
"""

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "medicine"))
sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "clinical"))

import validate_medicine_data as MV  # noqa: E402
import clinical_engine as CE  # noqa: E402
import assessment_engine as AE  # noqa: E402
import progress_store as PS  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent.parent
LEARNING = ROOT / "data" / "learning"

errors, warnings = [], []


def error(where, msg):
    errors.append(f"{where}: {msg}")


def warn(where, msg):
    warnings.append(f"{where}: {msg}")


def load(name):
    with open(LEARNING / name, encoding="utf-8") as fh:
        return json.load(fh)


def schema_check(schema_name, doc, where):
    schema = json.loads((LEARNING / "schema" / schema_name).read_text(encoding="utf-8"))
    MV.validate(doc, schema, schema, where)
    MV.check_schema_keywords(schema, where)


def main():
    register = CE.load_reference_register()
    register_ids = set(register)

    # ---------------- rubric ----------------
    rubric = load("rubric.json")
    schema_check("rubric.schema.json", rubric, "rubric.json")
    expected_steps = [f"WF-{i:02d}" for i in range(1, 14)]
    steps = [c["step_id"] for c in rubric["criteria"]]
    if sorted(steps) != sorted(expected_steps):
        error("rubric.json", f"criteria must cover WF-01..WF-13 exactly once; got {sorted(steps)}")
    if len(set(steps)) != len(steps):
        error("rubric.json", "duplicate WF step coverage")
    total_weight = sum(c["weight"] for c in rubric["criteria"])
    if abs(total_weight - 100.0) > 1e-6:
        error("rubric.json", f"criterion weights sum to {total_weight}, expected 100")
    crit_ids = {c["id"] for c in rubric["criteria"]}
    if len(crit_ids) != len(rubric["criteria"]):
        error("rubric.json", "duplicate criterion ids")
    flagged = {c["id"] for c in rubric["criteria"] if c["critical"]}
    gate = set(rubric["safety_gate"]["critical_criteria"])
    if flagged != gate:
        error("rubric.json", f"critical flags {sorted(flagged)} do not match safety_gate.critical_criteria {sorted(gate)}")
    if rubric["safety_gate"]["cap_score"] != 50:
        error("rubric.json", "safety gate cap must be 50 (CLINICAL_CONTENT_SPEC §6.3)")
    for crit in rubric["criteria"]:
        where = f"rubric.json.{crit['id']}"
        if crit["derives"]["rule"] not in AE.RULE_DISPATCH:
            error(where, f"derives rule {crit['derives']['rule']} has no implementation in assessment_engine.py")
        if crit["needs_review"] is not True:
            error(where, "needs_review must be true (no named reviewer yet)")
        for ref in crit["references"]:
            if ref not in register_ids:
                error(where, f"reference {ref} not in the clinical reference register")
        if not crit["feedback_fail"].strip() or not crit["correct_approach"].strip():
            error(where, "feedback_fail and correct_approach are required coaching text")

    # ---------------- levels ----------------
    levels = load("levels.json")
    schema_check("level.schema.json", levels, "levels.json")
    ids = [l["id"] for l in levels["levels"]]
    orders = [l["order"] for l in levels["levels"]]
    if sorted(ids) != ["advanced", "foundation", "intermediate"]:
        error("levels.json", f"expected exactly foundation/intermediate/advanced, got {ids}")
    if len(set(orders)) != len(orders):
        error("levels.json", "level orders must be unique")
    for level in levels["levels"]:
        d = level["difficulty"]
        if d["hint_allowance"] < 0 or d["hint_allowance"] > 20:
            error(f"levels.json.{level['id']}", "hint_allowance out of range")

    # ---------------- modes ----------------
    modes = load("modes.json")
    mode_ids = [m["id"] for m in modes["modes"]]
    if sorted(mode_ids) != ["guided", "independent"]:
        error("modes.json", "expected exactly guided and independent")
    by_mode = {m["id"]: m for m in modes["modes"]}
    ind = by_mode.get("independent", {})
    if ind.get("hints") != "none" or ind.get("hint_budget_from_level"):
        error("modes.json", "independent mode must grant zero hints")
    if by_mode.get("guided", {}).get("feedback_timing") != "immediate_after_decision":
        error("modes.json", "guided mode must give feedback after important decisions")

    # ---------------- milestones ----------------
    milestones = load("milestones.json")
    schema_check("milestone.schema.json", milestones, "milestones.json")
    implemented = {"completed_count_at_least", "max_consecutive_without_critical",
                   "competency_at_least_over_attempts", "dispensing_pathway_completed",
                   "average_score_at_least"}
    ms_ids = [m["id"] for m in milestones["milestones"]]
    if len(set(ms_ids)) != len(ms_ids):
        error("milestones.json", "duplicate milestone ids")
    for m in milestones["milestones"]:
        if m["rule"]["type"] not in implemented:
            error(m["id"], f"rule type {m['rule']['type']} not implemented by progress_store.py")
        r = m["rule"]
        if r["type"] in ("competency_at_least_over_attempts",) and ("area" not in r or "threshold" not in r or "attempts" not in r):
            error(m["id"], "competency_at_least_over_attempts requires area, threshold, attempts")
        if r["type"] == "average_score_at_least" and ("attempts" not in r or "threshold" not in r):
            error(m["id"], "average_score_at_least requires attempts and threshold")

    # ---------------- scenarios ----------------
    clinical_ids = {s["id"] for s in CE.load_scenarios().values()}
    dialogue_ids = {p.stem for p in (ROOT / "data" / "scenarios" / "records").glob("scn_*.json")}
    dispensing_ids = {p.stem for p in (ROOT / "data" / "dispensing" / "records").glob("req_*.json")}
    medicine_ids = {p.stem for p in (ROOT / "data" / "medicines" / "records").glob("*.json")}

    scenarios = {}
    for path in sorted((LEARNING / "scenarios").glob("lern_*.json")):
        doc = json.loads(path.read_text(encoding="utf-8"))
        where = f"scenarios/{path.name}"
        schema_check("learning_scenario.schema.json", doc, where)
        sid = doc["scenario_id"]
        if sid in scenarios:
            error(where, f"duplicate scenario_id {sid}")
        scenarios[sid] = doc
        if doc.get("needs_review") is not True:
            error(where, "needs_review must be true (no named reviewer yet)")
        refs = doc["clinical_reference_data"]
        if refs["clinical_scenario_id"] and refs["clinical_scenario_id"] not in clinical_ids:
            error(where, f"clinical_scenario_id {refs['clinical_scenario_id']} not found")
        if refs["dialogue_scenario_id"] and refs["dialogue_scenario_id"] not in dialogue_ids:
            error(where, f"dialogue_scenario_id {refs['dialogue_scenario_id']} not found")
        if refs["dispensing_request_id"] and refs["dispensing_request_id"] not in dispensing_ids:
            error(where, f"dispensing_request_id {refs['dispensing_request_id']} not found")
        for mid in refs["medicine_ids"]:
            if mid not in medicine_ids:
                error(where, f"medicine_id {mid} not found")
        for ref in refs["references"]:
            if ref not in register_ids:
                error(where, f"reference {ref} not in the clinical reference register")
        task_ids = [t["id"] for t in doc["tasks"]]
        if len(set(task_ids)) != len(task_ids):
            error(where, "duplicate task ids")
        for req in doc["completion_conditions"]["required_task_ids"]:
            if req not in task_ids:
                error(where, f"completion required task {req} does not exist")
        declared_required = {t["id"] for t in doc["tasks"] if t["required"]}
        if set(doc["completion_conditions"]["required_task_ids"]) != declared_required:
            error(where, "completion_conditions.required_task_ids must equal the tasks flagged required")
        if doc["mode"] == "independent":
            for t in doc["tasks"]:
                if t["hints"] or t.get("demonstration"):
                    error(where, f"independent scenario carries hints/demonstration on task {t['id']}")
        else:
            if not any(t["hints"] or t.get("demonstration") for t in doc["tasks"]):
                error(where, "guided scenario carries no hints and no demonstrations — Guided Learning is undefined without them")
        for dec in doc["expected_decisions"]:
            if dec["source"] not in register_ids:
                error(where, f"expected decision source {dec['source']} not in the clinical reference register")
    if len(scenarios) < 4:
        warn("scenarios", f"only {len(scenarios)} learning scenarios bundled; expected at least 4")
    level_coverage = {s["student_level"] for s in scenarios.values()}
    mode_coverage = {s["mode"] for s in scenarios.values()}
    if level_coverage != {"foundation", "intermediate", "advanced"}:
        error("scenarios", f"levels not all covered: {sorted(level_coverage)}")
    if mode_coverage != {"guided", "independent"}:
        error("scenarios", f"modes not both covered: {sorted(mode_coverage)}")
    for level in ("foundation", "intermediate", "advanced"):
        for mode in ("guided", "independent"):
            if not any(s["student_level"] == level and s["mode"] == mode for s in scenarios.values()):
                warn("scenarios", f"no {level}/{mode} case bundled")

    print(f"validate_learning: {len(errors)} error(s), {len(warnings)} warning(s)")
    for e in errors:
        print(f"  ERROR {e}")
    for w in warnings:
        print(f"  WARN  {w}")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
