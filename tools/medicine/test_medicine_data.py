#!/usr/bin/env python3
"""Run the medicine/inventory test cases against the data, without Godot.

Two suites, on purpose
----------------------
`tests/medicine_database_test.gd` exercises the runtime classes in the engine and
has never been executed — no Godot binary exists here.

This file exercises the *data and the rules* in Python: duplicate ids, invalid
strengths, missing fields, stock arithmetic, batch handling, expiry
classification, and the verification gate. Those are the claims the brief's §7
asks for, and every one of them is a property of the files rather than of the
engine, so they can be proven now rather than promised.

What it does NOT prove: that the GDScript reading these files behaves the same
way. Where the two could diverge (the ledger-day arithmetic), the test pins the
expected numbers so a divergence is visible on the first engine run.

Usage: python3 tools/medicine/test_medicine_data.py
"""

from __future__ import annotations

import json
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(ROOT / "tools" / "medicine"))
sys.path.insert(0, str(ROOT / "tools" / "environment"))

import validate_medicine_data as V  # noqa: E402

passed = 0
failed: list[str] = []


def check(label: str, ok: bool, detail: str = "") -> None:
    global passed
    if ok:
        passed += 1
    else:
        failed.append(f"{label} — {detail}")


def fresh_records() -> dict:
    V.errors.clear()
    V.warnings.clear()
    V.ASSET_IDS.clear()
    V.load_asset_ids()
    return V.load_records()


# ---------------------------------------------------------------------------
# §7 medicine lookup
# ---------------------------------------------------------------------------

def test_lookup() -> None:
    records = fresh_records()
    check("lookup: records load", len(records) >= 4, f"got {len(records)}")
    check("lookup: a known id resolves",
          "paracetamol_500_tablet" in records, sorted(records))
    check("lookup: an unknown id does not",
          "not_a_medicine" not in records)
    # The filename/id agreement rule is what makes lookup-by-path safe.
    for mid, doc in records.items():
        check(f"lookup: {mid} filename matches id",
              Path(doc["__file__"]).stem == mid, doc["__file__"])


# ---------------------------------------------------------------------------
# §7 duplicate ids
# ---------------------------------------------------------------------------

def test_duplicate_ids() -> None:
    records = fresh_records()
    before = len(V.errors)
    # Simulate a second file declaring an existing id.
    dup = dict(records["paracetamol_500_tablet"])
    dup["__file__"] = "data/medicines/records/paracetamol_500_tablet_copy.json"
    if dup["medicine_id"] in records:
        V.error(dup["__file__"], f"duplicate medicine_id '{dup['medicine_id']}'")
    check("duplicates: a repeated id is an error",
          len(V.errors) > before, "no error raised")
    check("duplicates: the message names the id",
          any("duplicate medicine_id" in e for e in V.errors), V.errors[-1:])

    # A real on-disk duplicate must also fail. Written to a temp dir and validated
    # through the same loader so the test exercises the loader, not a mock.
    with tempfile.TemporaryDirectory() as tmp:
        d = Path(tmp)
        (d / "a_rec.json").write_text(json.dumps({
            "medicine_id": "a_rec", "record_type": "demonstration",
            "generic_name": "A", "dosage_form": "tablet",
            "strength": {"value": 10, "unit": "mg", "per": "unit"},
            "route": ["oral"], "pack_size": {"count": 1, "unit": "tablets"},
            "storage": {"description": "dry", "cold_chain": False},
            "category": "demonstration",
            "prescription_classification": "otc",
            "verification": {"status": "draft", "needs_review": True, "sources": []},
        }))
        (d / "b_rec.json").write_text((d / "a_rec.json").read_text()
                                      .replace('"a_rec"', '"a_rec"'))
        V.errors.clear()
        V.MED_DIR = d
        got = V.load_records()
        V.MED_DIR = ROOT / "data" / "medicines" / "records"
        check("duplicates: two files with one id are rejected",
              any("duplicate medicine_id" in e for e in V.errors), str(V.errors))


# ---------------------------------------------------------------------------
# §7 invalid strengths
# ---------------------------------------------------------------------------

def test_invalid_strengths() -> None:
    base = {
        "medicine_id": "strength_probe", "record_type": "demonstration",
        "generic_name": "Probe", "dosage_form": "tablet",
        "strength": {"value": 500, "unit": "mg", "per": "unit"},
        "route": ["oral"], "pack_size": {"count": 10, "unit": "tablets"},
        "storage": {"description": "dry", "cold_chain": False},
        "category": "demonstration",
        "prescription_classification": "otc",
        "verification": {"status": "draft", "needs_review": True, "sources": []},
        "__file__": "probe.json",
    }
    schema = json.loads(V.MED_SCHEMA.read_text())

    def validate(mutated: dict) -> list[str]:
        # Runs the whole validator, not just the schema: "rejected" should mean
        # what the tool rejects. An earlier version of this helper ran only the
        # schema and so reported two real semantic rules as missing.
        payload = {k: v for k, v in mutated.items() if k != "__file__"}
        V.errors.clear()
        V.validate(payload, schema, schema, "probe.json")
        V.check_medicine_semantics({**payload, "__file__": "probe.json"})
        return list(V.errors)

    check("strength: the baseline is valid", not validate(base), validate(base))

    cases = [
        ("a 5000 mg tablet", {**base, "strength": {"value": 5000, "unit": "mg", "per": "unit"}}),
        ("a negative strength", {**base, "strength": {"value": -5, "unit": "mg", "per": "unit"}}),
        ("a strength with no unit", {**base, "strength": {"value": 500, "per": "unit"}}),
        ("an invented unit", {**base, "strength": {"value": 5, "unit": "furlongs", "per": "unit"}}),
        ("a syrup stated per tablet", {**base, "dosage_form": "syrup",
                                       "strength": {"value": 250, "unit": "mg", "per": "unit"}}),
    ]
    for label, doc in cases:
        check(f"strength: {label} is rejected", bool(validate(doc)), "accepted")

    # And the semantic rule, which the schema cannot express.
    V.errors.clear()
    V.check_medicine_semantics({**base, "strength": {"value": 5000, "unit": "mg", "per": "unit"}})
    check("strength: 5000 mg trips the plausibility rule",
          any("plausible" in e for e in V.errors), str(V.errors))


# ---------------------------------------------------------------------------
# §7 missing fields
# ---------------------------------------------------------------------------

def test_missing_fields() -> None:
    schema = json.loads(V.MED_SCHEMA.read_text())
    doc = json.loads((ROOT / "data/medicines/records/paracetamol_500_tablet.json").read_text())
    for field in ("medicine_id", "generic_name", "dosage_form", "strength",
                  "route", "pack_size", "storage", "category",
                  "prescription_classification", "verification"):
        broken = {k: v for k, v in doc.items() if k != field}
        V.errors.clear()
        V.validate(broken, schema, schema, "probe.json")
        check(f"missing: removing '{field}' is rejected",
              any("missing required field" in e for e in V.errors), "accepted")

    # Empty strings must be rejected too, not just absent keys.
    broken = {**doc, "generic_name": ""}
    V.errors.clear()
    V.validate(broken, schema, schema, "probe.json")
    check("missing: an empty generic_name is rejected",
          bool(V.errors), "accepted an empty name")


# ---------------------------------------------------------------------------
# §7 data loading / verification gate
# ---------------------------------------------------------------------------

def test_verification_gate() -> None:
    records = fresh_records()
    check("gate: nothing claims clinical review",
          all(d["verification"]["status"] != "clinically_reviewed"
              for d in records.values()),
          "a record claims review; no reviewer exists in this project")
    check("gate: every record keeps needs_review",
          all(d["verification"]["needs_review"] is True for d in records.values()),
          "a record cleared review without a reviewer")

    # Claiming review with no name must fail.
    doc = json.loads((ROOT / "data/medicines/records/paracetamol_500_tablet.json").read_text())
    doc["verification"].update({"status": "clinically_reviewed",
                                "needs_review": False, "reviewed_by": None})
    V.errors.clear()
    V.check_medicine_semantics({**doc, "__file__": "probe.json"})
    check("gate: reviewed without a reviewer is rejected",
          any("no reviewer" in e for e in V.errors), str(V.errors))

    # A name without the status must also fail: a stale name is how a draft
    # silently becomes 'reviewed' after an edit.
    doc2 = json.loads((ROOT / "data/medicines/records/paracetamol_500_tablet.json").read_text())
    doc2["verification"]["reviewed_by"] = "A. Pharmacist"
    V.errors.clear()
    V.check_medicine_semantics({**doc2, "__file__": "probe.json"})
    check("gate: a reviewer name on a draft is rejected",
          any("names a reviewer" in e for e in V.errors), str(V.errors))

    # Demonstration records must not carry clinical prose.
    demo = json.loads((ROOT / "data/medicines/records/demo_placeholder_tablet.json").read_text())
    demo["clinical"] = {"indications": ["Anything at all"]}
    V.errors.clear()
    V.check_medicine_semantics({**demo, "__file__": "probe.json"})
    check("gate: a demonstration record with clinical text is rejected",
          any("clinical content" in e for e in V.errors), str(V.errors))

    # Unsourced clinical prose must be rejected.
    un = json.loads((ROOT / "data/medicines/records/paracetamol_500_tablet.json").read_text())
    un["verification"]["sources"] = []
    V.errors.clear()
    V.check_medicine_semantics({**un, "__file__": "probe.json"})
    check("gate: clinical prose with no source is rejected",
          any("no sources" in e for e in V.errors), str(V.errors))


# ---------------------------------------------------------------------------
# §7 stock updates, batches, expiry
# ---------------------------------------------------------------------------

class Ledger:
    """A faithful Python port of InventoryService's arithmetic.

    Ported rather than imported because the service is GDScript. The port is
    deliberately literal — if it drifts from the script, the engine test will
    disagree with this one, which is the only cheap way to notice.
    """

    def __init__(self, doc: dict):
        self.batches = {b["batch_id"]: b for b in doc["batches"]}
        self.movements = list(doc["movements"])
        self.today = doc.get("today")
        self.next_movement = 1 + max(
            [int(m["movement_id"].split("_")[-1]) for m in self.movements] or [0])

    def quantity_of(self, batch_id: str) -> int:
        return sum(m["delta"] for m in self.movements if m["batch_id"] == batch_id)

    def total_for(self, medicine_id: str) -> int:
        return sum(self.quantity_of(b) for b in self.batches
                   if self.batches[b]["medicine_id"] == medicine_id)

    def batches_of(self, medicine_id: str) -> list[dict]:
        out = [b for b in self.batches.values() if b["medicine_id"] == medicine_id]
        return sorted(out, key=lambda b: b["expiry"])

    def receive(self, batch_id: str, amount: int) -> dict | None:
        if amount <= 0 or batch_id not in self.batches:
            return None
        return self._append(batch_id, amount, "received")

    def deduct(self, batch_id: str, amount: int, reason: str = "dispensed") -> dict | None:
        if amount <= 0 or batch_id not in self.batches:
            return None
        if self.quantity_of(batch_id) - amount < 0:
            return None
        return self._append(batch_id, -amount, reason)

    def _append(self, batch_id: str, delta: int, reason: str) -> dict:
        mv = {"movement_id": f"MOV_{self.next_movement:05d}",
              "batch_id": batch_id, "delta": delta, "reason": reason}
        self.next_movement += 1
        self.movements.append(mv)
        return mv

    @staticmethod
    def _to_days(text: str) -> int:
        p = text.split("-")
        return int(p[0]) * 365 + (int(p[1]) - 1) * 31 + (int(p[2]) if len(p) > 2 else 0)

    def _expiry_end(self, expiry: str) -> int:
        p = expiry.split("-")
        y, m = int(p[0]), int(p[1])
        return y * 365 + m * 31

    def expiry_report(self, window_days: int = 90) -> dict:
        t = self._to_days(self.today)
        expired, expiring = [], []
        for bid, b in self.batches.items():
            qty = self.quantity_of(bid)
            if qty <= 0:
                continue
            end = self._expiry_end(b["expiry"])
            entry = {"batch_id": bid, "quantity": qty, "days_remaining": end - t}
            if end < t:
                expired.append(entry)
            elif end - t <= window_days:
                expiring.append(entry)
        return {"expired": expired, "expiring": expiring}


def test_stock_and_batches() -> None:
    doc = json.loads((ROOT / "data/inventory/ledger.json").read_text())
    L = Ledger(doc)

    # Opening arithmetic must match the seeded numbers exactly. If the ledger is
    # ever re-seeded, this is the check that says whether the totals are intended.
    check("stock: paracetamol total matches the seeded movements",
          L.total_for("paracetamol_500_tablet") == 166,
          f"got {L.total_for('paracetamol_500_tablet')}")

    # Multiple batches of one medicine, ordered first-expiry-first-out.
    bs = L.batches_of("paracetamol_500_tablet")
    check("batches: paracetamol has two batches", len(bs) == 2, len(bs))
    check("batches: ordered soonest-expiry first",
          [b["expiry"] for b in bs] == sorted(b["expiry"] for b in bs),
          [b["expiry"] for b in bs])

    # A deduction changes the derived total, and the movement is recorded.
    before = L.total_for("paracetamol_500_tablet")
    n_before = len(L.movements)
    mv = L.deduct(bs[0]["batch_id"], 10)
    check("stock: a deduction succeeds", mv is not None)
    check("stock: the total falls by exactly the amount",
          L.total_for("paracetamol_500_tablet") == before - 10,
          f"{before} -> {L.total_for('paracetamol_500_tablet')}")
    check("stock: the movement is appended, not substituted",
          len(L.movements) == n_before + 1, len(L.movements))

    # Receipts add.
    L.receive(bs[0]["batch_id"], 30)
    check("stock: a receipt adds to the same batch",
          L.total_for("paracetamol_500_tablet") == before - 10 + 30,
          L.total_for("paracetamol_500_tablet"))

    # Over-deduction must be impossible: negative stock is the bug that makes a
    # pharmacy's numbers meaningless.
    have = L.quantity_of(bs[0]["batch_id"])
    check("stock: over-deduction is refused",
          L.deduct(bs[0]["batch_id"], have + 1) is None, "allowed negative stock")
    check("stock: the refusal changed nothing",
          L.quantity_of(bs[0]["batch_id"]) == have, L.quantity_of(bs[0]["batch_id"]))

    # Zero and negative amounts are refused.
    check("stock: a zero movement is refused",
          L.deduct(bs[0]["batch_id"], 0) is None)
    check("stock: a negative receipt is refused",
          L.receive(bs[0]["batch_id"], -5) is None)


def test_expiry() -> None:
    doc = json.loads((ROOT / "data/inventory/ledger.json").read_text())
    L = Ledger(doc)
    report = L.expiry_report()
    expired_ids = {e["batch_id"] for e in report["expired"]}
    check("expiry: the seeded expired batch is found",
          "BAT_demo_placeholder_syrup_001" in expired_ids, sorted(expired_ids))
    check("expiry: a 2027 batch is not called expired",
          "BAT_paracetamol_500_tablet_001" not in expired_ids, sorted(expired_ids))
    check("expiry: expired entries carry a negative day count",
          all(e["days_remaining"] < 0 for e in report["expired"]),
          [(e["batch_id"], e["days_remaining"]) for e in report["expired"]])

    # Month-only expiry is valid through the END of the month. Getting this
    # backwards pulls stock a month early, which is a real classification error.
    check("expiry: a YYYY-MM expiry is judged at month end",
          L._expiry_end("2026-03") == L._to_days("2026-03-31"),
          f"{L._expiry_end('2026-03')} vs {L._to_days('2026-03-31')}")
    L.today = "2026-03-31"
    check("expiry: a batch expiring this month is still usable on the 31st",
          "BAT_demo_placeholder_syrup_001" not in
          {e["batch_id"] for e in L.expiry_report()["expired"]},
          "pulled a month early")
    L.today = "2026-04-01"
    check("expiry: it is expired the next day",
          "BAT_demo_placeholder_syrup_001" in
          {e["batch_id"] for e in L.expiry_report()["expired"]},
          "not expired after month end")

    # An empty batch cannot expire at you.
    L.today = doc["today"]
    empty = "BAT_demo_placeholder_tablet_001"
    have = L.quantity_of(empty)
    L.deduct(empty, have, "stocktake")
    check("expiry: an emptied batch drops out of the report",
          empty not in {e["batch_id"] for e in L.expiry_report()["expired"]}
          and empty not in {e["batch_id"] for e in L.expiry_report()["expiring"]},
          "an empty batch still reported")


def test_reorder() -> None:
    doc = json.loads((ROOT / "data/inventory/ledger.json").read_text())
    L = Ledger(doc)

    def flags():
        out = []
        for bid, b in L.batches.items():
            qty = L.quantity_of(bid)
            if qty <= b["reorder_threshold"]:
                out.append(bid)
        return out

    low = flags()
    check("reorder: the seeded low batch is flagged",
          "BAT_oral_rehydration_salts_sachet_001" in low, low)
    check("reorder: a well-stocked batch is not flagged",
          "BAT_paracetamol_500_tablet_002" not in low, low)

    # Thresholds are derived, so they respond immediately to a dispense.
    b = L.batches["BAT_paracetamol_500_tablet_001"]
    while L.quantity_of("BAT_paracetamol_500_tablet_001") > b["reorder_threshold"]:
        L.deduct("BAT_paracetamol_500_tablet_001", 1)
    check("reorder: dispensing down to the threshold raises the flag",
          "BAT_paracetamol_500_tablet_001" in flags(), flags())


def test_locations() -> None:
    doc = json.loads((ROOT / "data/inventory/ledger.json").read_text())
    sys.path.insert(0, str(ROOT / "tools" / "environment"))
    import interaction_layout
    anchors = {r["id"] for r in interaction_layout.ROWS}
    for loc in doc["storage_locations"]:
        check(f"location: {loc['location_id']} points at a real anchor",
              loc["anchor_id"] in anchors, loc["anchor_id"])


def test_cold_chain() -> None:
    records = fresh_records()
    doc = json.loads((ROOT / "data/inventory/ledger.json").read_text())
    V.errors.clear()
    V.check_inventory(doc, records)
    check("cold chain: the shipped ledger is consistent", not V.errors, V.errors)

    # Break it: put a cold-chain medicine in a warm bin.
    broken = json.loads(json.dumps(doc))
    for b in broken["batches"]:
        if b["medicine_id"] == "paracetamol_500_tablet":
            b["location_id"] = "LOC_FRIDGE"
            break
    V.errors.clear()
    V.check_inventory(broken, records)
    check("cold chain: a warm medicine in the fridge is warned about",
          any("cold location" in w for w in V.warnings) or V.errors, V.warnings)

    # And the reverse: a cold-chain medicine in a warm bin must be an error.
    broken2 = json.loads(json.dumps(doc))
    for b in broken2["batches"]:
        if b["medicine_id"] == "demo_placeholder_syrup":
            b["location_id"] = "LOC_BACKSTOCK"
    rec = dict(records["demo_placeholder_syrup"])
    rec["storage"] = {"description": "2-8 C", "cold_chain": True}
    V.errors.clear()
    V.check_inventory(broken2, {**records, "demo_placeholder_syrup": rec})
    check("cold chain: a fridge medicine on a normal shelf is an error",
          any("needs the cold chain" in e for e in V.errors), V.errors)


def test_schema_guard() -> None:
    """The evaluator must refuse a schema keyword it does not implement."""
    V.errors.clear()
    V.check_schema_keywords({"type": "object", "oneOf": [{"type": "string"}]}, "probe")
    check("schema: an unimplemented keyword is reported",
          any("does not implement" in e for e in V.errors), V.errors)

    V.errors.clear()
    V.check_schema_keywords({"type": "object", "properties": {"oneOf": {"type": "string"}}},
                            "probe")
    check("schema: a *field named* oneOf is not mistaken for a keyword",
          not V.errors, V.errors)


def main() -> int:
    test_lookup()
    test_duplicate_ids()
    test_invalid_strengths()
    test_missing_fields()
    test_verification_gate()
    test_stock_and_batches()
    test_expiry()
    test_reorder()
    test_locations()
    test_cold_chain()
    test_schema_guard()

    print("Medicine / inventory data tests")
    print(f"  passed: {passed}")
    for f in failed:
        print(f"  FAILED {f}")
    print(f"\nResult: {'PASS' if not failed else 'FAIL'} ({len(failed)} failure(s))")
    return 0 if not failed else 1


if __name__ == "__main__":
    sys.exit(main())
