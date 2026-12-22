#!/usr/bin/env python3
"""Candidate review tool. Humans decide; this tool never promotes anything automatically.

Reads generated candidates from ~/pps_inventory/catalogue (outside git).
Writes review decisions to data/medicine_catalogue/decisions.json (in git).
Does not write runtime records: promoting a decision into data/medicines/records
is a separate, explicit step.

The tool records the reviewer's name as given. It does not verify credentials.
"""
import argparse, json, os, re, sys, tempfile
from datetime import date
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
CAT_DIR = Path(os.environ.get("PPS_CATALOGUE", Path.home() / "pps_inventory" / "catalogue"))
DECISIONS = ROOT / "data" / "medicine_catalogue" / "decisions.json"
SCHEMA = ROOT / "data" / "medicines" / "schema" / "medicine.schema.json"
ID_PATTERN = re.compile(r"^[a-z][a-z0-9_]{2,48}$")


def load_candidates():
    out = {}
    for name in ("catalogue_ndc.jsonl", "catalogue_orangebook.jsonl"):
        path = CAT_DIR / name
        if not path.exists():
            sys.exit(f"Missing {path}. Run build_catalogue.py first.")
        with open(path) as f:
            for line in f:
                entry = json.loads(line)
                if entry.get("candidate"):
                    out[entry["catalogue_id"]] = entry
    return out


def load_decisions():
    if DECISIONS.exists():
        return json.loads(DECISIONS.read_text())
    return {"schema_version": 1, "decisions": {}}


def save_decisions(data):
    DECISIONS.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=DECISIONS.parent)
    with os.fdopen(fd, "w") as f:
        json.dump(data, f, indent=2, ensure_ascii=False, sort_keys=True)
        f.write("\n")
    os.replace(tmp, DECISIONS)


def schema_enums():
    props = json.loads(SCHEMA.read_text())["properties"]
    return {
        "category": props["category"]["enum"],
        "rx": props["prescription_classification"]["enum"],
        "pack_unit": props["pack_size"]["properties"]["unit"]["enum"],
    }


def searchable(entry):
    ident = entry["identity"]
    parts = [ident.get("generic_name") or ""]
    parts += ident.get("brand_names") or []
    parts += [i.get("name") or "" for i in ident.get("active_ingredients") or []]
    return " ".join(parts).lower()


def cmd_search(args):
    cands = load_candidates()
    decided = load_decisions()["decisions"]
    hits = sorted((e for e in cands.values() if args.term.lower() in searchable(e)),
                  key=lambda e: e["catalogue_id"])
    for e in hits[: args.limit]:
        ident = e["identity"]
        status = decided.get(e["catalogue_id"], {}).get("decision", "undecided")
        print(f"{e['catalogue_id']:24} {ident.get('generic_name') or '-':30.30} "
              f"{e['mapped']['dosage_form'] or 'UNMAPPED':12} [{status}]")
    print(f"\n{len(hits)} match(es), showing {min(len(hits), args.limit)}")


def cmd_show(args):
    cands = load_candidates()
    if args.id not in cands:
        sys.exit(f"{args.id} is not a candidate. Find it with: search")
    print(json.dumps(cands[args.id], indent=2, ensure_ascii=False))
    decision = load_decisions()["decisions"].get(args.id)
    print("\nCurrent decision:", json.dumps(decision, indent=2) if decision else "none")


def runtime_ids():
    folder = ROOT / "data" / "medicines" / "records"
    return {p.stem for p in folder.glob("*.json")}


def cmd_decide(args):
    cands = load_candidates()
    if args.id not in cands:
        sys.exit(f"{args.id} is not a candidate. Find it with: search")
    data = load_decisions()
    existing = runtime_ids()
    record = {"decision": args.decision, "reviewer": args.reviewer,
              "note": args.note or "", "date": date.today().isoformat(),
              "medicine_id": None, "medicine_fields": None,
              "brand_names_verified": sorted(set(args.brand or []))}

    if args.decision == "link":
        if args.medicine_id not in existing:
            sys.exit("--medicine-id must name an existing runtime record: "
                     + ", ".join(sorted(existing)))
        record["medicine_id"] = args.medicine_id

    elif args.decision == "approve":
        enums = schema_enums()
        errors = []
        if not args.medicine_id or not ID_PATTERN.match(args.medicine_id):
            errors.append("--medicine-id must match ^[a-z][a-z0-9_]{2,48}$")
        elif args.medicine_id in existing:
            errors.append(f"{args.medicine_id} already exists as a runtime record; use 'link' instead")
        else:
            clash = [k for k, v in data["decisions"].items()
                     if v.get("decision") == "approve" and v.get("medicine_id") == args.medicine_id
                     and k != args.id]
            if clash:
                errors.append(f"--medicine-id already approved for {clash[0]}")
        if args.category not in enums["category"]:
            errors.append(f"--category must be one of: {', '.join(enums['category'])}")
        if args.rx not in enums["rx"]:
            errors.append(f"--rx must be one of: {', '.join(enums['rx'])}")
        if args.pack_unit not in enums["pack_unit"]:
            errors.append(f"--pack-unit must be one of: {', '.join(enums['pack_unit'])}")
        if args.pack_count is None or args.pack_count < 1:
            errors.append("--pack-count must be a whole number of at least 1")
        if not args.storage or len(args.storage) < 3:
            errors.append("--storage description is required (at least 3 characters)")
        if errors:
            sys.exit("Not approved:\n  " + "\n  ".join(errors))
        record["medicine_id"] = args.medicine_id
        record["medicine_fields"] = {
            "category": args.category,
            "prescription_classification": args.rx,
            "storage": {"description": args.storage,
                        "cold_chain": args.cold_chain == "yes",
                        "protect_from_light": args.protect_light},
            "pack_size": {"count": args.pack_count, "unit": args.pack_unit},
        }

    data["decisions"][args.id] = record
    save_decisions(data)
    print(f"Recorded {args.decision} for {args.id} by {args.reviewer}.")
    print(f"Saved to {DECISIONS}")


def build_parser():
    p = argparse.ArgumentParser(description="Review medicine catalogue candidates.")
    sub = p.add_subparsers(dest="cmd", required=True)

    s = sub.add_parser("search", help="find candidates by name or ingredient")
    s.add_argument("term")
    s.add_argument("--limit", type=int, default=25)
    s.set_defaults(func=cmd_search)

    s = sub.add_parser("show", help="show one candidate in full")
    s.add_argument("id")
    s.set_defaults(func=cmd_show)

    s = sub.add_parser("decide", help="record a review decision")
    s.add_argument("id")
    s.add_argument("decision", choices=["approve", "reject", "skip", "link"])
    s.add_argument("--reviewer", required=True, help="reviewer's name, as they should appear")
    s.add_argument("--note", help="reason, or open questions for the reviewer")
    s.add_argument("--medicine-id", help="approve: new medicine_id; link: existing runtime medicine_id")
    s.add_argument("--category", help="approve only, e.g. analgesic")
    s.add_argument("--rx", help="approve only: otc, pharmacy_only or prescription")
    s.add_argument("--storage", help="approve only: storage description")
    s.add_argument("--cold-chain", choices=["yes", "no"], default="no")
    s.add_argument("--protect-light", action="store_true")
    s.add_argument("--pack-count", type=int)
    s.add_argument("--pack-unit", help="approve only, e.g. tablets")
    s.add_argument("--brand", action="append",
                   help="human-verified trademark; repeat for several. "
                        "Only if confirmed as a real trademark, not a description")
    s.set_defaults(func=cmd_decide)
    return p


if __name__ == "__main__":
    args = build_parser().parse_args()
    args.func(args)
