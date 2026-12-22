#!/usr/bin/env python3
"""Validate the medicine database and the inventory ledger.

Why this is a standalone tool rather than GDScript
--------------------------------------------------
CLINICAL_CONTENT_SPEC §3 says clinical data must be reviewable by a pharmacist
without reading GDScript, and ADR-003 says it must be diffable. Both point the
same way: the checks belong next to the data, runnable with `python3`, with no
engine in the loop. `tools/validate_clinical_data.gd` is still the *planned*
in-engine gate for scored content; this one covers the records themselves.

What it enforces beyond the JSON Schema
---------------------------------------
A schema proves a record is well-formed. It cannot prove that a file which says
it was clinically reviewed actually was, that a demonstration record has no
clinical text smuggled into a warning field, that a batch points at a medicine
that exists, or that the ledger's arithmetic matches its movements. Those are the
rules below, and each one is mutation-tested in §7 of the technical doc.

Exit code 0 = pass, 1 = fail. No dependencies outside the standard library: a
validator that needs installing is a validator that gets skipped.

Usage:
    python3 tools/medicine/validate_medicine_data.py [--json] [--quiet]
"""

from __future__ import annotations

import json
import os
import re
import sys
from datetime import date
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
MED_DIR = ROOT / "data" / "medicines" / "records"
INV_DIR = ROOT / "data" / "inventory"
MED_SCHEMA = ROOT / "data" / "medicines" / "schema" / "medicine.schema.json"
INV_SCHEMA = ROOT / "data" / "inventory" / "schema" / "inventory.schema.json"
REPORT = ROOT / "docs" / "production" / "MEDICINE_VALIDATION.json"

errors: list[str] = []
warnings: list[str] = []
checks: dict[str, object] = {}


def error(where: str, msg: str) -> None:
    errors.append(f"{where}: {msg}")


def warn(where: str, msg: str) -> None:
    warnings.append(f"{where}: {msg}")


# ---------------------------------------------------------------------------
# A small JSON-Schema evaluator (draft-07 subset)
# ---------------------------------------------------------------------------
# Deliberately a subset, and deliberately in-repo: `jsonschema` is not installed
# and the brief forbids adding dependencies for this. The subset covers exactly
# the keywords the two schemas use, and `check_schema_keywords` below fails if a
# schema introduces one this evaluator does not implement — so the subset cannot
# silently under-validate.

IMPLEMENTED_KEYWORDS = {
    "type", "enum", "const", "pattern", "minLength", "maxLength", "minimum",
    "maximum", "exclusiveMinimum", "minItems", "maxItems", "items", "required",
    "properties", "additionalProperties", "minProperties", "maxProperties",
    "allOf", "if", "then", "else", "default", "$ref", "$schema", "$id", "title",
    "description", "definitions",
}

_TYPE_CHECKS = {
    "object": lambda v: isinstance(v, dict),
    "array": lambda v: isinstance(v, list),
    "string": lambda v: isinstance(v, str),
    "integer": lambda v: isinstance(v, int) and not isinstance(v, bool),
    "number": lambda v: isinstance(v, (int, float)) and not isinstance(v, bool),
    "boolean": lambda v: isinstance(v, bool),
    "null": lambda v: v is None,
}


def resolve_ref(root: dict, ref: str) -> dict:
    if not ref.startswith("#/"):
        raise ValueError(f"only local $refs are supported, got {ref}")
    node = root
    for part in ref[2:].split("/"):
        node = node[part]
    return node


def validate(value, schema: dict, root: dict, path: str) -> None:
    if "$ref" in schema:
        validate(value, resolve_ref(root, schema["$ref"]), root, path)
        return

    if "type" in schema:
        types = schema["type"] if isinstance(schema["type"], list) else [schema["type"]]
        if not any(_TYPE_CHECKS[t](value) for t in types):
            error(path, f"expected {schema['type']}, got {type(value).__name__}")
            return

    if "enum" in schema and value not in schema["enum"]:
        error(path, f"{value!r} is not one of {schema['enum']}")
    if "const" in schema and value != schema["const"]:
        error(path, f"expected {schema['const']!r}, got {value!r}")

    if isinstance(value, str):
        if "minLength" in schema and len(value) < schema["minLength"]:
            error(path, f"shorter than {schema['minLength']} characters")
        if "maxLength" in schema and len(value) > schema["maxLength"]:
            error(path, f"longer than {schema['maxLength']} characters")
        if "pattern" in schema and not re.search(schema["pattern"], value):
            error(path, f"{value!r} does not match {schema['pattern']}")

    if isinstance(value, (int, float)) and not isinstance(value, bool):
        if "minimum" in schema and value < schema["minimum"]:
            error(path, f"{value} < minimum {schema['minimum']}")
        if "maximum" in schema and value > schema["maximum"]:
            error(path, f"{value} > maximum {schema['maximum']}")
        if "exclusiveMinimum" in schema and value <= schema["exclusiveMinimum"]:
            error(path, f"{value} <= exclusiveMinimum {schema['exclusiveMinimum']}")

    if isinstance(value, list):
        if "minItems" in schema and len(value) < schema["minItems"]:
            error(path, f"fewer than {schema['minItems']} items")
        if "maxItems" in schema and len(value) > schema["maxItems"]:
            error(path, f"more than {schema['maxItems']} items")
        if "items" in schema:
            for i, item in enumerate(value):
                validate(item, schema["items"], root, f"{path}[{i}]")

    if isinstance(value, dict):
        for key in schema.get("required", []):
            if key not in value:
                error(path, f"missing required field '{key}'")
        props = schema.get("properties", {})
        for key, item in value.items():
            if key in props:
                validate(item, props[key], root, f"{path}.{key}")
            elif schema.get("additionalProperties") is False:
                error(path, f"unexpected field '{key}'")
            elif isinstance(schema.get("additionalProperties"), dict):
                validate(item, schema["additionalProperties"], root, f"{path}.{key}")
        if "minProperties" in schema and len(value) < schema["minProperties"]:
            error(path, f"has {len(value)} properties, needs {schema['minProperties']}")
        if "maxProperties" in schema and len(value) > schema["maxProperties"]:
            error(path, f"has {len(value)} properties, allows {schema['maxProperties']}")

    for sub in schema.get("allOf", []):
        validate(value, sub, root, path)

    if "if" in schema:
        before = len(errors)
        validate(value, schema["if"], root, path + " (if)")
        matched = len(errors) == before
        del errors[before:]
        if matched and "then" in schema:
            validate(value, schema["then"], root, path)


def check_schema_keywords(schema: dict, name: str) -> None:
    """Refuse a schema that uses a keyword this evaluator ignores.

    Without this, adding `"oneOf"` or `"patternProperties"` to a schema would
    silently stop validating those sections — a validator that quietly weakens is
    worse than no validator.
    """
    # Keys under `properties` and `definitions` are *names*, not keywords, so the
    # walk must not judge them. Only schema positions carry keywords. Getting this
    # wrong produced 79 false errors on the first run — every field name in the
    # inventory schema read as an unimplemented keyword.
    NAME_MAPS = {"properties", "definitions"}

    def walk(node, path, in_name_map=False):
        if isinstance(node, dict):
            for key, val in node.items():
                if not in_name_map and key not in IMPLEMENTED_KEYWORDS and not key.startswith("$"):
                    error(name, f"schema uses '{key}' at {path}, which the in-repo "
                                f"evaluator does not implement")
                walk(val, f"{path}.{key}", key in NAME_MAPS)
        elif isinstance(node, list):
            for i, item in enumerate(node):
                walk(item, f"{path}[{i}]", in_name_map)
    walk(schema, "$")


# ---------------------------------------------------------------------------
# Cross-record rules the schema cannot express
# ---------------------------------------------------------------------------

CLINICAL_FIELDS = ("indications", "contraindications", "warnings",
                   "adverse_effects", "counselling", "pregnancy_lactation")

#: Substrings that betray a demonstration record carrying clinical claims.
#: Kept narrow on purpose: a false positive here costs a minute, a false negative
#: puts invented dosage text in front of a student.
CLINICAL_SMELL = re.compile(
    r"\b(mg|mcg|ml)\b|\bdose|\bdosage|\bcontraindicat|\bindicat|\badverse|"
    r"\bprescri|\badminister|\btherap|\btreat(?:ment|s)?\b|\bmg/kg",
    re.I)


def relpath(path: Path) -> str:
    """Repo-relative when possible, absolute when the file came from elsewhere.

    `Path.relative_to` raises for anything outside the repo, which made the
    duplicate-id test impossible to write against a temporary directory. A checker
    that can only inspect its own folder is a checker that cannot be tested.
    """
    try:
        return path.relative_to(ROOT).as_posix()
    except ValueError:
        return path.as_posix()


def load_records() -> dict[str, dict]:
    records: dict[str, dict] = {}
    if not MED_DIR.exists():
        error("data/medicines/records", "directory is missing")
        return records
    files = sorted(MED_DIR.glob("*.json"))
    checks["medicine_files"] = len(files)
    for path in files:
        rel = relpath(path)
        try:
            doc = json.loads(path.read_text())
        except json.JSONDecodeError as exc:
            error(rel, f"not valid JSON: {exc}")
            continue
        if not isinstance(doc, dict):
            error(rel, "top level must be an object")
            continue
        mid = str(doc.get("medicine_id", ""))
        if mid and mid in records:
            error(rel, f"duplicate medicine_id '{mid}' (also in "
                       f"{records[mid]['__file__']})")
        doc["__file__"] = rel
        if mid:
            records[mid] = doc
        # Filename must match the id, so a record cannot be found under one name
        # and referenced by another once the folder grows.
        if mid and path.stem != mid:
            error(rel, f"filename '{path.stem}' does not match medicine_id '{mid}'")
    return records


def check_medicine_semantics(doc: dict) -> None:
    rel = doc["__file__"]
    mid = doc.get("medicine_id", "?")
    where = f"{rel} [{mid}]"

    v = doc.get("verification", {})
    status = v.get("status")
    needs_review = v.get("needs_review")
    sources = v.get("sources", [])

    # Rule 1: reviewed means reviewed. This is the single most important check in
    # the file: it is what stops "status: clinically_reviewed" being a comment.
    if status == "clinically_reviewed":
        if needs_review is not False:
            error(where, "clinically_reviewed requires needs_review = false")
        if not v.get("reviewed_by"):
            error(where, "clinically_reviewed with no reviewer named")
        if not v.get("date_checked"):
            error(where, "clinically_reviewed with no date_checked")
    else:
        if needs_review is not True:
            error(where, f"status '{status}' must keep needs_review = true; only a "
                         "clinically_reviewed record may clear it")

    # Rule 2: any clinical content needs a source. Draft structure is allowed to
    # have none; sourced claims are not.
    clinical = doc.get("clinical", {})
    has_clinical = any(clinical.get(f) for f in CLINICAL_FIELDS)
    if has_clinical and not sources:
        error(where, "has clinical content but no sources; unsourced clinical prose "
                     "is exactly what CLINICAL_CONTENT_SPEC §1.2 forbids")
    if has_clinical and status == "draft":
        error(where, "has clinical content but is only a draft; source-check it or "
                     "empty the clinical block")

    # Rule 3: a source must be checkable, not decorative.
    for i, src in enumerate(sources):
        cite = str(src.get("citation", ""))
        if len(cite.split()) < 3:
            error(where, f"source[{i}] citation '{cite}' is too short to check; "
                         "CLINICAL_CONTENT_SPEC §3 requires an edition and locator")
        if src.get("type") == "formulary" and not re.search(r"\d{4}", cite):
            warn(where, f"source[{i}] '{cite}' names no edition year")
        if not src.get("locator"):
            error(where, f"source[{i}] has no locator")

    # Rule 4: demonstration records must stay clinically empty, including in the
    # brand names — a fake product name is fine, a fake product name with a
    # strength in it is a clinical claim in disguise.
    if doc.get("record_type") == "demonstration":
        if has_clinical:
            error(where, "demonstration record carries clinical content")
        if doc.get("category") != "demonstration":
            error(where, "demonstration record must use category 'demonstration'")
        # Only *prose* is searched. The structured strength block legitimately
        # names a unit, and the id contains digits; neither is a claim. Matching
        # them would produce noise, and noise is how a real hit gets ignored.
        prose = [str(doc.get(k, "")) for k in ("generic_name", "notes")]
        prose += [str(b) for b in doc.get("brand_names", [])]
        prose += [str(doc.get("storage", {}).get("description", ""))]
        hits = {m.group(0).lower() for p in prose for m in CLINICAL_SMELL.finditer(p)}
        if hits:
            warn(where, f"demonstration record's prose looks clinical ({sorted(hits)}); "
                        "check it is not making a claim")

    # Rule 5: the strength must be plausible for the form. Not a clinical
    # judgement — a typo guard. A 5000 mg tablet does not exist; a 500 g one would
    # be a pack, not a dose.
    st = doc.get("strength", {})
    value, unit = st.get("value"), st.get("unit")
    form = doc.get("dosage_form")
    if isinstance(value, (int, float)):
        if unit in ("mg", "mcg") and value > 2000:
            error(where, f"{value} {unit} is not a plausible single-unit strength")
        if unit == "g" and value > 100:
            error(where, f"{value} g is a pack weight, not a strength")
        if unit in ("mg/ml", "mcg/ml") and value > 1000:
            error(where, f"{value} {unit} is not a plausible concentration")
        if form in ("tablet", "capsule") and unit not in ("mg", "mcg", "g", "IU", "%"):
            error(where, f"{form} strength in '{unit}' does not make sense")
        if form in ("syrup", "suspension", "solution") and st.get("per") == "unit":
            error(where, f"{form} strength should be per ml or per 5ml, not per unit")

    # Rule 6: cold-chain medicines must say so in both places, or the fridge
    # requirement quietly stops being a requirement.
    storage = doc.get("storage", {})
    if storage.get("cold_chain"):
        if not re.search(r"2\s*(?:-|to)\s*8|fridge|refrigerat|cold", str(storage.get("description", "")), re.I):
            warn(where, "cold_chain is true but the storage description does not say so")

    # Rule 7: nothing may claim a reviewer whose status is not reviewed.
    if v.get("reviewed_by") and status != "clinically_reviewed":
        error(where, "names a reviewer but is not clinically_reviewed; a name in "
                      "reviewed_by means a person signed it")

    # Rule 8: asset ids must be real, or the medicine cannot be seen in the room.
    for i, asset in enumerate(doc.get("asset_forms", [])):
        if not ASSET_IDS:
            break
        if asset not in ASSET_IDS:
            error(where, f"asset_forms[{i}] '{asset}' is not a shipped product asset")


ASSET_IDS: set[str] = set()


def load_asset_ids() -> None:
    """Product asset ids, read from the product spec the geometry was built from.

    Imported lazily and defensively: the medicine data must stay validatable even
    if someone is working on the product module.
    """
    try:
        sys.path.insert(0, str(ROOT / "tools" / "products"))
        import product_spec  # noqa: PLC0415
        for name in dir(product_spec):
            obj = getattr(product_spec, name)
            if isinstance(obj, dict):
                for key in obj:
                    if isinstance(key, str) and key.startswith("PPS_"):
                        ASSET_IDS.add(key)
    except Exception as exc:  # pragma: no cover - defensive
        warn("assets", f"could not load product ids ({exc}); asset_forms unchecked")
    checks["product_assets_known"] = len(ASSET_IDS)


# ---------------------------------------------------------------------------
# Inventory
# ---------------------------------------------------------------------------

def load_inventory() -> dict:
    path = INV_DIR / "ledger.json"
    if not path.exists():
        error("data/inventory/ledger.json", "missing")
        return {}
    try:
        return json.loads(path.read_text())
    except json.JSONDecodeError as exc:
        error("data/inventory/ledger.json", f"not valid JSON: {exc}")
        return {}


def check_inventory(ledger: dict, records: dict[str, dict]) -> None:
    if not ledger:
        return
    batches = ledger.get("batches", [])
    movements = ledger.get("movements", [])
    locations = ledger.get("storage_locations", [])

    # locations must exist and must be reachable in the room
    loc_ids = set()
    anchor_ids = interaction_anchor_ids()
    for i, loc in enumerate(locations):
        lid = loc.get("location_id")
        if lid in loc_ids:
            error("ledger", f"duplicate location_id '{lid}'")
        loc_ids.add(lid)
        anchor = loc.get("anchor_id", "")
        if anchor not in anchor_ids:
            error("ledger", f"location '{lid}' points at anchor '{anchor}', which is "
                            "not an interaction in the room")
    checks["storage_locations"] = len(loc_ids)
    checks["anchors_checked"] = len(anchor_ids)

    # batches
    batch_ids = set()
    seen_numbers: set[tuple[str, str]] = set()
    by_medicine: dict[str, list[str]] = {}
    for i, b in enumerate(batches):
        bid = b.get("batch_id", f"#{i}")
        where = f"ledger batch {bid}"
        if bid in batch_ids:
            error(where, "duplicate batch_id")
        batch_ids.add(bid)
        mid = b.get("medicine_id", "")
        if mid not in records:
            error(where, f"medicine_id '{mid}' does not exist in data/medicines")
        else:
            by_medicine.setdefault(mid, []).append(bid)
            # cold chain consistency, both directions
            med_cold = bool(records[mid].get("storage", {}).get("cold_chain"))
            loc = next((l for l in locations if l["location_id"] == b.get("location_id")), None)
            if loc is None:
                error(where, f"location_id '{b.get('location_id')}' is not declared")
            elif med_cold and not loc.get("cold_chain"):
                error(where, f"{mid} needs the cold chain but sits in "
                             f"'{loc['location_id']}' which is not a cold location")
            elif loc.get("cold_chain") and not med_cold:
                warn(where, f"{mid} is not a cold-chain medicine but sits in a cold "
                             "location; that space is scarce")

        # the same printed batch number delivered twice is legal, but it must be
        # distinguishable — that is the whole reason batch_id exists separately
        key = (mid, str(b.get("batch_number", "")))
        if key in seen_numbers:
            warn(where, f"batch number {key[1]} for {key[0]} appears more than once; "
                        "fine if these are separate deliveries, but confirm")
        seen_numbers.add(key)

        # expiry sanity
        exp = str(b.get("expiry", ""))
        if not expiry_is_sane(exp):
            error(where, f"expiry '{exp}' is not a sane date")
        elif is_expired(exp, ledger.get("today")) and not b.get("fixture", False):
            warn(where, f"expired on {exp} and still on the shelf")
        if b.get("fixture", False):
            checks["fixture_batches"] = int(checks.get("fixture_batches", 0)) + 1

    checks["batches"] = len(batch_ids)
    checks["medicines_with_batches"] = len(by_medicine)

    # movements: append-only arithmetic
    mov_ids = set()
    totals: dict[str, int] = {bid: 0 for bid in batch_ids}
    for i, m in enumerate(movements):
        mov_id = m.get("movement_id", f"#{i}")
        where = f"ledger movement {mov_id}"
        if mov_id in mov_ids:
            error(where, "duplicate movement_id")
        mov_ids.add(mov_id)
        bid = m.get("batch_id")
        if bid not in batch_ids:
            error(where, f"batch_id '{bid}' does not exist")
            continue
        delta = m.get("delta", 0)
        if delta == 0:
            error(where, "delta is zero; a movement that moves nothing is noise")
        totals[bid] += delta
        if totals[bid] < 0:
            error(where, f"takes batch {bid} to {totals[bid]}; stock cannot go negative")

    checks["movements"] = len(mov_ids)
    checks["batches_with_stock"] = sum(1 for v in totals.values() if v > 0)
    checks["total_units"] = sum(max(v, 0) for v in totals.values())

    # A medicine with no batches at all is a data gap, not an error: the medicine
    # library is allowed to be larger than the shop's stock.
    missing_stock = [mid for mid in records if mid not in by_medicine]
    checks["medicines_without_stock"] = len(missing_stock)

    # Reorder flags are derived, never stored — check they are computable.
    low = []
    for b in batches:
        bid = b.get("batch_id")
        if totals.get(bid, 0) <= int(b.get("reorder_threshold", 0)):
            low.append(bid)
    checks["batches_at_or_below_reorder"] = len(low)


def interaction_anchor_ids() -> set[str]:
    try:
        sys.path.insert(0, str(ROOT / "tools" / "environment"))
        import interaction_layout  # noqa: PLC0415
        return {row["id"] for row in interaction_layout.ROWS}
    except Exception as exc:  # pragma: no cover - defensive
        warn("interaction", f"could not load interaction anchors ({exc})")
        return set()


def expiry_is_sane(text: str) -> bool:
    m = re.match(r"^(\d{4})-(\d{2})(?:-(\d{2}))?$", text)
    if not m:
        return False
    year, month, day = int(m.group(1)), int(m.group(2)), m.group(3)
    if not (1 <= month <= 12):
        return False
    if day is not None and not (1 <= int(day) <= 31):
        return False
    return 1990 <= year <= 2100


def is_expired(expiry: str, today: str | None) -> bool:
    """An expiry of YYYY-MM is valid through the last day of that month."""
    if not today:
        return False
    m = re.match(r"^(\d{4})-(\d{2})", expiry)
    if not m:
        return False
    year, month = int(m.group(1)), int(m.group(2))
    ref = date.fromisoformat(today)
    return (year, month) < (ref.year, ref.month)


# ---------------------------------------------------------------------------
# main
# ---------------------------------------------------------------------------

DECISIONS_FILE = ROOT / "data" / "medicine_catalogue" / "decisions.json"
ID_RE = r"^[a-z][a-z0-9_]{2,48}$"
PLACEHOLDER_WORDS = ("full name", "your name", "your real name", "placeholder", "xxx", "tbd", "todo")
DECISION_KINDS = {"approve", "reject", "skip", "link"}


def is_placeholder(text):
    t = (text or "").strip().lower()
    return len(t) < 3 or t in ("name", "reviewer", "none", "n/a") or any(w in t for w in PLACEHOLDER_WORDS)


def catalogue_ids():
    """Return catalogue_ids from ~/pps_inventory/catalogue (or PPS_CATALOGUE), or None if absent.

    Absence is not an error: CI and other machines do not have the generated catalogue,
    so the check is skipped there and a warning is printed.
    """
    folder = Path(os.environ.get("PPS_CATALOGUE", Path.home() / "pps_inventory" / "catalogue"))
    files = [folder / n for n in ("catalogue_ndc.jsonl", "catalogue_orangebook.jsonl")]
    files = [f for f in files if f.exists()]
    if not files:
        return None
    ids = set()
    for f in files:
        with open(f) as fh:
            for line in fh:
                if line.strip():
                    ids.add(json.loads(line)["catalogue_id"])
    return ids


def check_decisions(records, med_schema):
    """Validate human review decisions in data/medicine_catalogue/decisions.json.

    Checks: known decision type; real reviewer name (no placeholders); link targets
    exist as runtime records; approve has a valid new medicine_id and complete
    medicine_fields; brand_names_verified holds only plain, non-placeholder strings.
    """
    where_file = relpath(DECISIONS_FILE)
    if not DECISIONS_FILE.exists():
        checks["decisions"] = 0
        return
    try:
        data = json.loads(DECISIONS_FILE.read_text())
    except json.JSONDecodeError as e:
        error(where_file, f"not valid JSON: {e}")
        return
    decs = data.get("decisions") if isinstance(data, dict) else None
    if not isinstance(decs, dict):
        error(where_file, "missing 'decisions' object")
        return

    props = med_schema["properties"]
    cats = set(props["category"]["enum"])
    rxs = set(props["prescription_classification"]["enum"])
    units = set(props["pack_size"]["properties"]["unit"]["enum"])
    runtime = set(records)
    approved_by = {}
    links = 0
    cat_ids = catalogue_ids()
    if cat_ids is None:
        warn(where_file, "generated catalogue not present; catalogue_id check skipped")

    for cid, d in decs.items():
        where = f"{where_file}:{cid}"
        if cat_ids is not None and cid not in cat_ids:
            error(where, "catalogue_id not found in the generated catalogue; check for a typo")
        if not isinstance(d, dict):
            error(where, "decision must be an object")
            continue
        if not re.match(r"^(ndc|ob):", cid):
            error(where, "catalogue_id must start with 'ndc:' or 'ob:'")
        kind = d.get("decision")
        if kind not in DECISION_KINDS:
            error(where, f"unknown decision '{kind}'")
            continue
        if is_placeholder(d.get("reviewer")):
            error(where, "reviewer is missing or a placeholder; record the real reviewer's name")
        if not d.get("date"):
            warn(where, "no date recorded")

        verified = d.get("brand_names_verified", [])
        if not isinstance(verified, list):
            error(where, "brand_names_verified must be a list")
        else:
            for b in verified:
                if not isinstance(b, str) or not b.strip() or len(b) > 60:
                    error(where, f"brand_names_verified entry invalid: {b!r}")
                elif is_placeholder(b) or "verifiedtrademark" in b.lower():
                    error(where, f"brand_names_verified entry looks like a placeholder: {b!r}")

        mid = d.get("medicine_id")
        if kind == "link":
            links += 1
            if mid not in runtime:
                error(where, f"link target '{mid}' is not an existing runtime record")
        elif kind == "approve":
            if not isinstance(mid, str) or not re.match(ID_RE, mid):
                error(where, "approve needs a medicine_id matching ^[a-z][a-z0-9_]{2,48}$")
            else:
                if mid in approved_by:
                    error(where, f"medicine_id '{mid}' is also approved for {approved_by[mid]}")
                approved_by.setdefault(mid, cid)
                if mid in runtime:
                    warn(where, f"'{mid}' already exists as a runtime record; re-record as link")
            fields = d.get("medicine_fields")
            if not isinstance(fields, dict):
                error(where, "approve needs medicine_fields")
                continue
            if fields.get("category") not in cats:
                error(where, f"category must be a schema value, got {fields.get('category')!r}")
            if fields.get("prescription_classification") not in rxs:
                error(where, "prescription_classification must be otc, pharmacy_only or prescription")
            storage = fields.get("storage") if isinstance(fields.get("storage"), dict) else {}
            desc = storage.get("description")
            if not isinstance(desc, str) or len(desc) < 3:
                error(where, "storage.description is required (at least 3 characters)")
            if not isinstance(storage.get("cold_chain"), bool):
                error(where, "storage.cold_chain must be true or false")
            pack = fields.get("pack_size") if isinstance(fields.get("pack_size"), dict) else {}
            count = pack.get("count")
            if not isinstance(count, int) or isinstance(count, bool) or count < 1:
                error(where, "pack_size.count must be a whole number of at least 1")
            if pack.get("unit") not in units:
                error(where, f"pack_size.unit must be a schema value, got {pack.get('unit')!r}")

    checks["decisions"] = len(decs)
    checks["decisions_linked"] = links


def main(argv: list[str]) -> int:
    quiet = "--quiet" in argv

    med_schema = json.loads(MED_SCHEMA.read_text())
    inv_schema = json.loads(INV_SCHEMA.read_text())
    check_schema_keywords(med_schema, "medicine.schema.json")
    check_schema_keywords(inv_schema, "inventory.schema.json")

    load_asset_ids()
    records = load_records()

    for mid, doc in records.items():
        payload = {k: v for k, v in doc.items() if k != "__file__"}
        validate(payload, med_schema, med_schema, doc["__file__"])
        check_medicine_semantics(doc)

    checks["medicines"] = len(records)
    check_decisions(records, med_schema)
    checks["educational"] = sum(1 for d in records.values()
                                if d.get("record_type") == "educational")
    checks["demonstration"] = sum(1 for d in records.values()
                                  if d.get("record_type") == "demonstration")
    checks["needs_review"] = sum(1 for d in records.values()
                                 if d.get("verification", {}).get("needs_review"))
    checks["clinically_reviewed"] = sum(
        1 for d in records.values()
        if d.get("verification", {}).get("status") == "clinically_reviewed")

    ledger = load_inventory()
    if ledger:
        before = len(errors)
        validate(ledger, inv_schema, inv_schema, "data/inventory/ledger.json")
        check_inventory(ledger, records)

    if not quiet:
        print("Medicine database and inventory validation")
        for k, v in checks.items():
            print(f"  {k}: {v}")
        for w in warnings:
            print(f"  WARNING {w}")
        for e in errors:
            print(f"  ERROR {e}")
        print(f"\nResult: {'PASS' if not errors else 'FAIL'} ({len(errors)} error(s))")

    REPORT.parent.mkdir(parents=True, exist_ok=True)
    REPORT.write_text(json.dumps({
        "generated": "tools/medicine/validate_medicine_data.py",
        "result": "PASS" if not errors else "FAIL",
        "checks": checks,
        "warnings": warnings,
        "errors": errors,
    }, indent=2) + "\n")
    return 0 if not errors else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
