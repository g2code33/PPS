"""P15 clinical practice reference implementation.

Deterministic educational logic for the PPS clinical scenarios. This module
contains NO clinical claims of its own — every clinical threshold, rule and
protocol it evaluates lives in data/clinical/ and carries a source and a
review status. What lives here is:

  * loading and cross-referencing clinical data files,
  * evaluating red-flag rules against an observed context,
  * evaluating WHAT/WHERE/WHY/HOW/DT reasoning element coverage,
  * evaluating measurement-technique checklists,
  * evaluating counselling completeness,
  * the safety gate that turns a red flag + a proposed supply into an
    unsafe-outcome verdict.

It is NOT a diagnostic service, NOT a triage service and NOT a prescribing
service. Correct answers here demonstrate reasoning; they do not establish
that a patient is safe.
"""

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
CLINICAL = ROOT / "data" / "clinical"

REF_ID = re.compile(r"^ref_[a-z0-9_]+$")

#: Action escalation ladder. Higher outranks lower when several rules fire.
ACTION_RANK = {
    "emergency_referral": 4,
    "urgent_referral": 3,
    "refer_for_review": 2,
    "contact_prescriber": 1,
}

#: Actions that must never be paired with an untreated urgent-or-worse red flag.
SUPPLY_ACTIONS = {"supply_with_counselling", "home_care_with_safety_netting"}

EVIDENCE_GRADES = ("source_checked", "toc_verified", "illustrative")


# ---------------------------------------------------------------------------
# Loading
# ---------------------------------------------------------------------------

def _load(name):
    with open(CLINICAL / name, encoding="utf-8") as fh:
        return json.load(fh)


def load_reference_register():
    doc = _load("reference_register.json")
    return {e["id"]: e for e in doc["entries"]}


def load_red_flag_rules():
    doc = _load("red_flags.json")
    return doc["rules"]


def load_measurement_protocols():
    doc = _load("measurement_protocols.json")
    return {p["id"]: p for p in doc["protocols"]}


def load_counselling_completeness():
    doc = _load("counselling/completeness.json")
    return doc


def load_counselling_record(medicine_id):
    path = CLINICAL / "counselling" / f"{medicine_id}.json"
    if not path.exists():
        return None
    with open(path, encoding="utf-8") as fh:
        return json.load(fh)


def load_scenarios():
    out = {}
    for path in sorted((CLINICAL / "scenarios").glob("casc_*.json")):
        with open(path, encoding="utf-8") as fh:
            doc = json.load(fh)
        out[doc["id"]] = doc
    return out


def load_medicine_ids():
    records = ROOT / "data" / "medicines" / "records"
    return {p.stem for p in records.glob("*.json")}


# ---------------------------------------------------------------------------
# Reference integrity
# ---------------------------------------------------------------------------

def collect_ref_ids(node, found=None):
    """Walk any JSON structure and collect every ref_* id string it contains."""
    if found is None:
        found = set()
    if isinstance(node, dict):
        for value in node.values():
            collect_ref_ids(value, found)
    elif isinstance(node, list):
        for value in node:
            collect_ref_ids(value, found)
    elif isinstance(node, str) and REF_ID.match(node):
        found.add(node)
    return found


# ---------------------------------------------------------------------------
# Red flags
# ---------------------------------------------------------------------------

def _age_in_range(trigger, age_months):
    lo = trigger.get("age_gte_months")
    hi = trigger.get("age_lt_months")
    if lo is None and hi is None:
        return True
    if age_months is None:
        # An age-bounded rule cannot fire without an age; record but do not fire.
        return False
    if lo is not None and age_months < lo:
        return False
    if hi is not None and age_months >= hi:
        return False
    return True


def _rule_fires(rule, context):
    trigger = rule["trigger"]
    if not _age_in_range(trigger, context.get("age_months")):
        return False
    ttype = trigger["type"]
    facts = set(context.get("facts", []))
    if ttype in ("any_of", "all_of", "boolean_fact"):
        wanted = set(trigger.get("facts", []))
        if not wanted:
            return False
        if ttype == "any_of":
            return bool(wanted & facts)
        return wanted <= facts
    if ttype in ("measurement_gte", "measurement_lte"):
        name = trigger.get("measurement")
        threshold = trigger.get("threshold")
        if name is None or threshold is None:
            return False
        value = context.get("measurements", {}).get(name)
        if value is None:
            return False
        return value >= threshold if ttype == "measurement_gte" else value <= threshold
    return False


def _rule_applies(rule, context):
    applies_to = rule.get("applies_to", ["any"])
    if "any" in applies_to:
        return True
    setting = context.get("applies")
    if setting:
        return setting in applies_to
    # Derive from age if not stated: <60 months -> child band, else adult.
    age = context.get("age_months")
    if age is None:
        return True
    return ("child_2m_to_5y" if age < 60 else "adult") in applies_to


def evaluate_red_flags(rules, context):
    """Evaluate the ruleset against a context.

    context = {
        "facts": [flag ids present...],
        "measurements": {"respiratory_rate_per_min": 54, ...},
        "age_months": 8,           # optional
        "applies": "child_2m_to_5y",  # optional override
    }
    Returns {"triggered": [...], "most_urgent": action|None, "unsafe_to_supply": bool}
    """
    triggered = [r for r in rules if _rule_applies(r, context) and _rule_fires(r, context)]
    if not triggered:
        return {"triggered": [], "most_urgent": None, "unsafe_to_supply": False}
    most_urgent = max((r["action"] for r in triggered), key=lambda a: ACTION_RANK[a])
    return {
        "triggered": triggered,
        "most_urgent": most_urgent,
        "unsafe_to_supply": ACTION_RANK[most_urgent] >= ACTION_RANK["urgent_referral"],
    }


# ---------------------------------------------------------------------------
# Reasoning (WHAT / WHERE / WHY / HOW / DT)
# ---------------------------------------------------------------------------

STAGES = ("what", "where", "why", "how", "dt")


def _normalise(text):
    return " ".join(str(text).lower().split())


def match_stage_elements(stage, text):
    matched, missing = [], []
    haystack = _normalise(text)
    for element in stage["accepted_elements"]:
        terms = [_normalise(t) for t in element["match_terms"]]
        if any(term and term in haystack for term in terms):
            matched.append(element["id"])
        else:
            missing.append(element["id"])
    required_ids = [e["id"] for e in stage["accepted_elements"] if e.get("required")]
    required_missing = [r for r in required_ids if r in missing]
    return {
        "matched": matched,
        "missing": missing,
        "required_missing": required_missing,
        "complete": not required_missing,
    }


def evaluate_reasoning(scenario, answers):
    """Evaluate free-text reasoning answers against the scenario rubric.

    answers = {"what": "...", "where": "...", "why": "...", "how": "...", "dt": "..."}
    Returns per-stage element coverage. No score is computed: the output is
    feedback (what was shown, what was missing), which is what rewards
    reasoning rather than memorised phrases.
    """
    out = {}
    for stage_name in STAGES:
        stage = scenario["reasoning"][stage_name]
        text = answers.get(stage_name, "")
        result = match_stage_elements(stage, text)
        result["prompt"] = stage["prompt"]
        result["explanation"] = stage["explanation"]
        out[stage_name] = result
    out["complete"] = all(out[s]["complete"] for s in STAGES)
    return out


# ---------------------------------------------------------------------------
# Outcome safety gate
# ---------------------------------------------------------------------------

def assess_outcome(scenario, proposed_action, red_flag_result=None):
    """Judge a proposed management action against the scenario and red flags.

    Returns {"verdict": "appropriate"|"unsafe"|"not_appropriate",
             "feedback": str, "blocked_by": [rule ids]}
    """
    appropriate = {o["action"] for o in scenario["appropriate_outcomes"]}
    unsafe = {o["action"] for o in scenario["unsafe_outcomes"]}
    triggered = red_flag_result["triggered"] if red_flag_result else []
    urgent_actions = {r["action"] for r in triggered
                      if ACTION_RANK[r["action"]] >= ACTION_RANK["urgent_referral"]}

    if proposed_action in SUPPLY_ACTIONS and urgent_actions:
        # A supply-type action against an untreated urgent-or-worse flag is unsafe.
        return {
            "verdict": "unsafe",
            "feedback": scenario["feedback"]["on_unsafe"],
            "blocked_by": [r["id"] for r in triggered
                           if ACTION_RANK[r["action"]] >= ACTION_RANK["urgent_referral"]],
        }
    if urgent_actions and proposed_action in urgent_actions:
        # The student proposed exactly the level of response the flags demand.
        feedback = scenario.get("feedback", {}).get("on_referral") or scenario["feedback"]["on_appropriate"]
        return {"verdict": "appropriate", "feedback": feedback, "blocked_by": []}
    if proposed_action in appropriate:
        return {
            "verdict": "appropriate",
            "feedback": scenario["feedback"]["on_appropriate"],
            "blocked_by": [],
        }
    if proposed_action in unsafe:
        return {
            "verdict": "unsafe",
            "feedback": scenario["feedback"]["on_unsafe"],
            "blocked_by": [r["id"] for r in triggered],
        }
    return {
        "verdict": "not_appropriate",
        "feedback": (
            "That action does not match an accepted pathway in this scenario. "
            "Re-read the findings and consider what the evidence supports."
        ),
        "blocked_by": [],
    }


# ---------------------------------------------------------------------------
# Measurement protocols
# ---------------------------------------------------------------------------

def assess_measurement(protocol, steps_done, errors_made=()):
    steps_done = list(steps_done)
    errors_made = list(errors_made)
    known_steps = {s["id"]: s for s in protocol["steps"]}
    known_errors = {e["id"]: e for e in protocol["common_errors"]}
    unknown_steps = [s for s in steps_done if s not in known_steps]
    unknown_errors = [e for e in errors_made if e not in known_errors]
    missing_required = [s["id"] for s in protocol["steps"] if s["required"] and s["id"] not in steps_done]
    error_details = [known_errors[e] for e in errors_made if e in known_errors]
    return {
        "valid": not missing_required and not unknown_steps,
        "missing_required": missing_required,
        "unknown_steps": unknown_steps,
        "unknown_errors": unknown_errors,
        "errors": error_details,
        "feedback": [e["feedback"] for e in error_details]
        + [f"Missing required step: {known_steps[m]['label']}" for m in missing_required],
    }


# ---------------------------------------------------------------------------
# Counselling completeness
# ---------------------------------------------------------------------------

def assess_counselling(completeness, covered_section_ids):
    covered = set(covered_section_ids)
    required = {s["id"] for s in completeness["sections"] if s.get("required")}
    known = {s["id"] for s in completeness["sections"]}
    missing = sorted(required - covered)
    unknown = sorted(covered - known)
    return {
        "complete": not missing and not unknown,
        "missing": missing,
        "unknown": unknown,
        "covered": sorted(required & covered),
    }
