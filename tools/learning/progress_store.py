"""P16 progress store — privacy-conscious, reliability-first persistence.

Guarantees:
  * No PII: the schema admits only a pseudonymous student_id, an optional
    nickname (≤32 chars), the chosen level and structured attempt results.
    Unknown keys at any level are rejected on load AND on save.
  * Reliability: writes are atomic (temp file + fsync + os.replace). Loading a
    corrupt file NEVER overwrites it — it raises ProgressError. A backup of the
    last good file is kept next to it (<path>.bak) before replacement.
  * Bounded: attempts are capped at 200 (newest kept).
"""

import copy
import json
import os
import re
import sys
import uuid
from pathlib import Path

try:
    import validate_medicine_data as MV
except ModuleNotFoundError:
    sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "medicine"))
    import validate_medicine_data as MV

ROOT = Path(__file__).resolve().parent.parent.parent
LEARNING = ROOT / "data" / "learning"
PROGRESS_SCHEMA = LEARNING / "schema" / "progress.schema.json"
MILESTONES = LEARNING / "milestones.json"

MAX_ATTEMPTS = 200
SCHEMA_VERSION = 1
STUDENT_ID_RE = re.compile(r"^stu_[a-z0-9_]{3,32}$")
TIMESTAMP_RE = re.compile(r"^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$")

ATTEMPT_KEYS = {"attempt_id", "scenario_id", "mode", "level", "score",
                "safety_capped", "critical_failure", "competency",
                "weak_criteria", "timestamp", "dispensing_completed"}


class ProgressError(ValueError):
    pass


def _validate(record):
    schema = json.loads(PROGRESS_SCHEMA.read_text(encoding="utf-8"))
    before = len(MV.errors)
    try:
        MV.validate(record, schema, schema, "progress.json")
        # privacy gate: reject anything outside the schema, even if MV allowed it
        _reject_unknown(record, schema, "progress.json")
    finally:
        problems = list(MV.errors[before:])
        del MV.errors[before:]
    if problems:
        raise ProgressError("; ".join(problems))
    return record


def _reject_unknown(value, schema, path, name_maps=None):
    name_maps = name_maps or {"properties", "definitions", "items"}
    if isinstance(schema, dict):
        props = schema.get("properties")
        if isinstance(value, dict) and isinstance(props, dict):
            for key in value:
                if key not in props:
                    raise ProgressError(f"unknown key {key!r} at {path} — refusing to store unapproved data")
                _reject_unknown(value[key], props[key], f"{path}.{key}", name_maps)
            if schema.get("type") == "object" and schema.get("additionalProperties", True) is False:
                pass  # keys checked above
            return
        if "items" in schema and isinstance(value, list):
            for i, item in enumerate(value):
                _reject_unknown(item, schema["items"], f"{path}[{i}]", name_maps)
            return
        for key, sub in schema.items():
            if key in ("properties", "items", "definitions"):
                continue
            if isinstance(sub, dict):
                _reject_unknown(value, sub, path, name_maps)
    elif isinstance(schema, list):
        for sub in schema:
            _reject_unknown(value, sub, path, name_maps)


def new_progress(student_id, current_level="foundation", nickname=None):
    if not STUDENT_ID_RE.match(student_id or ""):
        raise ProgressError("student_id must look like 'stu_xxx' (lowercase, 3-32 chars) — pseudonymous, never a real name")
    if nickname is not None and len(nickname) > 32:
        raise ProgressError("nickname must be 32 characters or fewer")
    record = {"schema_version": SCHEMA_VERSION, "student_id": student_id,
              "nickname": nickname, "current_level": current_level, "attempts": []}
    return _validate(record)


def load(path):
    p = Path(path)
    try:
        raw = p.read_text(encoding="utf-8")
    except FileNotFoundError as exc:
        raise ProgressError(f"progress file not found: {p} — start with new_progress()") from exc
    try:
        record = json.loads(raw)
    except json.JSONDecodeError as exc:
        # Never overwrite an unreadable file.
        raise ProgressError(f"progress file is corrupt and was NOT overwritten ({exc}); restore {p}.bak or start fresh") from exc
    try:
        return _validate(record)
    except ProgressError as exc:
        raise ProgressError(f"progress file failed validation and was NOT overwritten: {exc}") from exc


def save(path, record):
    record = copy.deepcopy(record)
    _validate(record)
    p = Path(path)
    if p.exists():
        backup = p.with_suffix(p.suffix + ".bak")
        backup.write_text(p.read_text(encoding="utf-8"), encoding="utf-8")
    tmp = p.with_suffix(p.suffix + ".tmp")
    with open(tmp, "w", encoding="utf-8") as fh:
        fh.write(json.dumps(record, indent=2, ensure_ascii=False) + "\n")
        fh.flush()
        os.fsync(fh.fileno())
    os.replace(tmp, p)
    return record


def build_attempt(*, scenario_id, mode, level, assessment, timestamp, attempt_id=None, dispensing_completed=False):
    score = assessment["score"]
    return {
        "attempt_id": attempt_id or ("att_" + uuid.uuid4().hex[:12]),
        "scenario_id": scenario_id,
        "mode": mode,
        "level": level,
        "score": float(score["score"] if score["score"] is not None else 0.0),
        "safety_capped": bool(score["safety_capped"]),
        "critical_failure": (score["critical_failures"][0] if score["critical_failures"] else None),
        "competency": dict(assessment["competency"]),
        "weak_criteria": list(assessment["feedback"]["weak_criteria"]),
        "timestamp": timestamp,
        "dispensing_completed": bool(dispensing_completed),
    }


def record_attempt(record, attempt):
    unknown = set(attempt) - ATTEMPT_KEYS
    if unknown:
        raise ProgressError(f"attempt carries unapproved keys: {sorted(unknown)}")
    if not TIMESTAMP_RE.match(attempt["timestamp"]):
        raise ProgressError("timestamp must be 'YYYY-MM-DDTHH:MM:SSZ' (UTC)")
    record = copy.deepcopy(record)
    record["attempts"] = (record["attempts"] + [attempt])[-MAX_ATTEMPTS:]
    return _validate(record)


def repeated_errors(record):
    counts = {}
    for attempt in record["attempts"]:
        for crit in attempt["weak_criteria"]:
            counts[crit] = counts.get(crit, 0) + 1
    return {k: v for k, v in sorted(counts.items()) if v >= 2}


def competency_trend(record, area):
    out = []
    for attempt in record["attempts"]:
        value = attempt["competency"].get(area)
        if value is not None:
            out.append({"timestamp": attempt["timestamp"], "scenario_id": attempt["scenario_id"], "score": value})
    return out


def average_score(record, level=None, last_n=None):
    attempts = [a for a in record["attempts"] if level is None or a["level"] == level]
    if last_n is not None:
        attempts = attempts[-last_n:]
    if not attempts:
        return None
    return round(sum(a["score"] for a in attempts) / len(attempts), 1)


def milestone_states(record, milestones_doc=None):
    milestones_doc = milestones_doc or json.loads(MILESTONES.read_text(encoding="utf-8"))
    attempts = record["attempts"]
    out = []
    for ms in milestones_doc["milestones"]:
        rule = ms["rule"]
        rtype = rule["type"]
        achieved = False
        detail = ""
        if rtype == "completed_count_at_least":
            achieved = len(attempts) >= rule["count"]
            detail = f"{len(attempts)}/{rule['count']} encounters complete"
        elif rtype == "max_consecutive_without_critical":
            run = best = 0
            for a in attempts:
                if a["safety_capped"] or a["critical_failure"]:
                    run = 0
                else:
                    run += 1
                    best = max(best, run)
            achieved = best >= rule["count"]
            detail = f"best streak {best}/{rule['count']} without a safety issue"
        elif rtype == "competency_at_least_over_attempts":
            area, threshold, need = rule["area"], rule["threshold"], rule["attempts"]
            series = [a["competency"].get(area) for a in attempts if a["competency"].get(area) is not None]
            window = series[-need:]
            if len(window) >= need:
                avg = sum(window) / len(window)
                achieved = avg >= threshold
                detail = f"avg {avg:.1f} over last {need} ({area})"
            else:
                detail = f"{len(window)}/{need} assessable encounters for {area}"
        elif rtype == "dispensing_pathway_completed":
            count = sum(1 for a in attempts if a.get("dispensing_completed"))
            achieved = count >= rule["count"]
            detail = f"{count}/{rule['count']} dispensing encounters completed"
        elif rtype == "average_score_at_least":
            pool = [a for a in attempts if a["level"] == rule.get("level")] if rule.get("level") else attempts[:]
            window = pool[-rule["attempts"]:]
            if len(window) >= rule["attempts"]:
                avg = sum(a["score"] for a in window) / len(window)
                critical_free = all(not a["safety_capped"] and not a["critical_failure"] for a in window)
                achieved = avg >= rule["threshold"] and (not rule.get("require_no_critical") or critical_free)
                detail = f"avg {avg:.1f} over last {len(window)} at {rule.get('level', 'any')} level" + ("; critical failure present" if rule.get("require_no_critical") and not critical_free else "")
            else:
                detail = f"{len(window)}/{rule['attempts']} encounters at {rule.get('level', 'any')} level"
        else:  # pragma: no cover - validator rejects unknown rule types
            detail = f"unknown rule type {rtype}"
        out.append({"id": ms["id"], "label": ms["label"], "description": ms["description"],
                    "achieved": achieved, "detail": detail})
    return out
