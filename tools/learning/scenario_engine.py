"""P16 learning-scenario encounter engine.

Deterministic state machine for a single encounter, covering both learning
modes. State is a plain JSON-serializable dict (mirrors GDScript Dictionary
conventions); no wall-clock is read inside the engine — callers pass
timestamps in, which keeps the engine testable.

Both modes produce IDENTICAL assessment evidence. They differ only in:
  * hint budget (Guided: min(level hint_allowance, hints authored per task);
    Independent: always 0),
  * step-by-step instruction visibility,
  * timing of feedback (Guided: immediate after each important decision;
    Independent: end of encounter only).
"""

import copy
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
LEARNING = ROOT / "data" / "learning"

STATE_VERSION = 1


class ScenarioError(ValueError):
    pass


def load_learning_scenarios():
    out = {}
    for path in sorted((LEARNING / "scenarios").glob("lern_*.json")):
        with open(path, encoding="utf-8") as fh:
            doc = json.load(fh)
        out[doc["scenario_id"]] = doc
    return out


def load_level(level_id, levels_doc=None):
    levels_doc = levels_doc or json.load(open(LEARNING / "levels.json", encoding="utf-8"))
    for level in levels_doc["levels"]:
        if level["id"] == level_id:
            return level
    raise ScenarioError(f"unknown level {level_id}; configure it in data/learning/levels.json")


def load_mode(mode_id, modes_doc=None):
    modes_doc = modes_doc or json.load(open(LEARNING / "modes.json", encoding="utf-8"))
    for mode in modes_doc["modes"]:
        if mode["id"] == mode_id:
            return mode
    raise ScenarioError(f"unknown mode {mode_id}; configure it in data/learning/modes.json")


def start_encounter(scenario, level_id, modes_doc=None, levels_doc=None):
    level = load_level(level_id, levels_doc)
    mode = load_mode(scenario["mode"], modes_doc)
    if mode["id"] == "independent":
        hint_budget = 0
    else:
        hint_budget = min(int(level["difficulty"]["hint_allowance"]),
                          sum(len(t["hints"]) for t in scenario["tasks"]))
    tasks = []
    for t in scenario["tasks"]:
        task = {"id": t["id"], "instruction": t["instruction"], "wf_step": t["wf_step"],
                "required": t["required"], "status": "pending", "hints_shown": 0}
        if mode["id"] == "guided":
            task["hints"] = list(t["hints"])
            task["demonstration"] = t.get("demonstration")
        else:
            task["hints"] = []
            task["demonstration"] = None
        tasks.append(task)
    return {
        "schema_version": STATE_VERSION,
        "scenario_id": scenario["scenario_id"],
        "mode": mode["id"],
        "level": level_id,
        "hint_budget": hint_budget,
        "hints_used": 0,
        "tasks": tasks,
        "decisions": [],
        "feedback_log": [],
        "finished": False,
        "assessment": None,
    }


def available_hints(state, task_id):
    task = _task(state, task_id)
    if state["mode"] == "independent":
        return []
    if state["hints_used"] >= state["hint_budget"]:
        return []
    remaining = task["hints"][task["hints_shown"]:]
    return list(remaining)


def use_hint(state, task_id):
    task = _task(state, task_id)
    if state["mode"] == "independent":
        return {"ok": False, "reason": "hints are not available in Independent Practice mode"}
    if state["hints_used"] >= state["hint_budget"]:
        return {"ok": False, "reason": f"hint budget exhausted ({state['hint_budget']} for this level)"}
    if task["hints_shown"] >= len(task["hints"]):
        return {"ok": False, "reason": "no more hints authored for this task"}
    hint = task["hints"][task["hints_shown"]]
    task["hints_shown"] += 1
    state["hints_used"] += 1
    return {"ok": True, "hint": hint, "hints_used": state["hints_used"],
            "hints_remaining": state["hint_budget"] - state["hints_used"]}


def complete_task(state, task_id):
    task = _task(state, task_id)
    task["status"] = "done"
    return {"ok": True, "task_id": task_id, "remaining": [t["id"] for t in state["tasks"] if t["status"] != "done"]}


def all_required_tasks_done(state):
    return all(t["status"] == "done" for t in state["tasks"] if t["required"])


def completion_conditions_met(scenario, state):
    required = scenario["completion_conditions"]["required_task_ids"]
    done = {t["id"] for t in state["tasks"] if t["status"] == "done"}
    missing = [t for t in required if t not in done]
    scored = state.get("assessment") is not None
    if scenario["completion_conditions"].get("encounter_must_be_scored", True) and not scored:
        missing.append("__encounter_scoring__")
    return {"met": not missing, "missing": missing}


def record_decision(state, wf_step, action, scenario, clinical_feedback=None):
    """Record the student's decision at a decision task.

    clinical_feedback: optional dict returned by the caller after checking the
    decision against the clinical engine (e.g. outcome verdict). In Guided mode
    the feedback payload is returned to the caller immediately; in Independent
    mode the caller must withhold it until the end. Either way the DECISION and
    its evidence are identical.
    """
    decision = {"wf_step": wf_step, "action": action}
    state["decisions"].append(decision)
    mode = state["mode"]
    feedback_text = None
    if clinical_feedback is not None:
        feedback_text = clinical_feedback.get("feedback") or clinical_feedback.get("detail") or ""
        state["feedback_log"].append({"wf_step": wf_step, "action": action, "feedback": feedback_text})
    return {
        "recorded": True,
        "mode": mode,
        "feedback": feedback_text if mode == "guided" else None,
        "feedback_pending_until_end": mode == "independent" and feedback_text is not None,
    }


def snapshot(state):
    return copy.deepcopy(state)


def resume(snapshot_dict):
    if snapshot_dict.get("schema_version") != STATE_VERSION:
        raise ScenarioError("unsupported encounter snapshot version")
    return copy.deepcopy(snapshot_dict)


def finish_encounter(state, encounter, rubric=None):
    """Close the encounter: run the assessment. Identical rubric in both modes."""
    import assessment_engine as AE  # local import to keep module import cheap

    result = AE.assess_encounter(encounter, rubric)
    state["assessment"] = result
    state["finished"] = True
    return result


def _task(state, task_id):
    for task in state["tasks"]:
        if task["id"] == task_id:
            return task
    raise ScenarioError(f"unknown task {task_id} in encounter for {state.get('scenario_id')}")
