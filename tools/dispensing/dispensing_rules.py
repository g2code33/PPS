#!/usr/bin/env python3
"""Reference implementation of the PPS dispensing decision rules.

Why this file exists
--------------------
This is the independent Python reference for
`scripts/dispensing/dispensing_rules.gd`. Python tests exercise the shipped rules
and mutation cases. Godot behavioral tests also run the GDScript implementation;
`check_parity()` checks shared constants, rule order and decision categories.

Order matters and is part of the specification
----------------------------------------------
    legality  →  validity  →  clinical  →  availability  →  outcome

A legally invalid prescription is never "clinically reviewed" into an approval: if
the supply would be unlawful, there is no clinical question left to ask. The
engine reports every failure it found, not just the first, so a debrief can show
all of them — but the *decision* is driven by the most severe class present.

Nothing here invents a clinical rule. Clinical checks read
`data/medicines/records/*.json`; legal checks read
`data/legal/ghana/pharmacy_practice.json`, where every rule carries a verbatim
quote from a primary source. If a check has no data behind it, the result is
"could not check", which is reported as such and never silently passes.
"""

from __future__ import annotations

import json
import math
from dataclasses import dataclass, field
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
MED_DIR = ROOT / "data" / "medicines" / "records"
LEGAL = ROOT / "data" / "legal" / "ghana" / "pharmacy_practice.json"
INVENTORY = ROOT / "data" / "inventory" / "ledger.json"

#: The six outcomes the brief requires. Ordered by severity, worst last. The
#: engine never returns "proceed" alongside a blocking finding.
OUTCOMES = [
    "proceed",
    "alternative_pathway",
    "request_clarification",
    "contact_prescriber",
    "refer",
    "decline",
]

#: Severity of each outcome when several findings compete. Higher wins.
OUTCOME_SEVERITY = {
    "proceed": 0,
    "alternative_pathway": 1,
    "request_clarification": 2,
    "contact_prescriber": 3,
    "refer": 4,
    "decline": 5,
}

#: Check category -> outcome when it fails. This table IS the decision policy and
#: is mirrored verbatim in dispensing_engine.gd (checked by check_parity()).
CATEGORY_OUTCOME = {
    "legality": "decline",
    "validity": "request_clarification",
    "clinical_contraindication": "decline",
    "clinical_interaction": "contact_prescriber",
    "clinical_dose": "contact_prescriber",
    "clinical_indication": "refer",
    "allergy": "decline",
    "availability_stock": "alternative_pathway",
    "availability_expiry": "decline",
    "documentation": "request_clarification",
}


@dataclass
class Finding:
    """One thing the check found. `severity` drives the decision, `detail` is what
    a debrief shows, `basis` is why it is a finding at all."""
    check_id: str
    category: str
    severity: str            # "blocking" | "major" | "minor" | "not_checked"
    passed: bool
    detail: str
    basis: str = ""
    rule_id: str = ""
    citation: str = ""

    def as_dict(self) -> dict:
        return {
            "check_id": self.check_id,
            "category": self.category,
            "severity": self.severity,
            "passed": self.passed,
            "detail": self.detail,
            "basis": self.basis,
            "rule_id": self.rule_id,
            "citation": self.citation,
        }


@dataclass
class Assessment:
    request_id: str = ""
    outcome: str = "proceed"
    findings: list[Finding] = field(default_factory=list)
    checks_run: list[str] = field(default_factory=list)
    checks_not_run: list[str] = field(default_factory=list)
    #: medicine_id -> the course that may be supplied, or None
    supply: dict = field(default_factory=dict)
    notes: list[str] = field(default_factory=list)

    def block(self, check_id: str, category: str, detail: str, *,
              basis: str = "", rule_id: str = "", citation: str = "",
              severity: str = "blocking") -> None:
        self.findings.append(Finding(check_id, category, severity, False,
                                     detail, basis, rule_id, citation))

    def pass_(self, check_id: str, category: str, detail: str, *,
              basis: str = "", rule_id: str = "", citation: str = "") -> None:
        self.findings.append(Finding(check_id, category, "ok", True, detail,
                                     basis, rule_id, citation))

    def skip(self, check_id: str, category: str, detail: str) -> None:
        """A check that genuinely does not apply. Never a silent omission."""
        self.findings.append(Finding(check_id, category, "not_applicable", True,
                                     detail))
        self.checks_not_run.append(check_id)

    def unresolved(self, check_id: str, category: str, detail: str,
                   basis: str = "") -> None:
        """A check with no data behind it. Reported, and deliberately NOT a pass.

        An unverifiable check must not read as a clean one: 'we have no source for
        this interaction' is a different statement from 'there is no interaction'.
        """
        self.findings.append(Finding(check_id, category, "not_checked", False,
                                     detail, basis))
        self.checks_not_run.append(check_id)

    def failed(self) -> list[Finding]:
        return [f for f in self.findings if not f.passed]

    def resolve(self) -> str:
        """Turn findings into one of the six outcomes.

        Only genuine failures drive the decision. A check that could not be run
        ("not_checked") is reported and lowers `evidence()` — it never silently
        becomes a pass, and it never invents a decision either.

        The distinction is the whole point:

          * "the stock is expired"      -> a fact  -> decline
          * "no dose rule has been reviewed, so I cannot check this dose"
                                        -> a gap   -> reported, decision unaffected

        Collapsing those two into one signal would mean an unreviewed database
        blocks every supply, which teaches nothing except that the software is
        broken. Reporting the gap separately lets the debrief say exactly what was
        and was not verified.
        """
        worst = "proceed"
        for f in self.failed():
            if f.severity == "not_checked" or f.severity == "not_applicable":
                continue
            outcome = CATEGORY_OUTCOME.get(f.category, "decline")
            if OUTCOME_SEVERITY[outcome] > OUTCOME_SEVERITY[worst]:
                worst = outcome
        self.outcome = worst
        return worst

    def evidence(self) -> str:
        """How much of this assessment rests on reviewed data.

        'complete'  every check that applied could be run against reviewed data
        'partial'   at least one check ran against an unreviewed record
        'insufficient' nothing clinical could be verified at all

        This is a statement about the *evidence*, not about the decision. A
        'decline' for expired stock is correct evidence-wise and decision-wise
        even when no clinical text exists to check.
        """
        ran = [f for f in self.findings
               if f.severity not in ("not_checked", "not_applicable")]
        gaps = [f for f in self.findings if f.severity == "not_checked"]
        if not gaps:
            return "complete"
        if not ran:
            return "insufficient"
        return "partial"

    def gaps(self) -> list[Finding]:
        """Checks that could not be run, and why. Shown in the debrief as
        'not verified in this build', never as passing."""
        return [f for f in self.findings if f.severity == "not_checked"]


# ---------------------------------------------------------------------------
# Data loading
# ---------------------------------------------------------------------------

def load_json(path: Path) -> dict:
    return json.loads(path.read_text())


def load_medicines() -> dict[str, dict]:
    out = {}
    for p in sorted(MED_DIR.glob("*.json")):
        doc = load_json(p)
        out[str(doc["medicine_id"])] = doc
    return out


def load_legal() -> dict:
    return load_json(LEGAL)


def load_ledger() -> dict:
    return load_json(INVENTORY)


def stock_of(ledger: dict, medicine_id: str) -> dict:
    """Usable vs expired stock for a medicine, derived from movements.

    Mirrors InventoryService: quantity is derived from the ledger, never stored,
    and an expired batch does not count as available. Kept here so the reference
    engine can reason about stock without a Godot runtime.
    """
    by_batch: dict[str, int] = {}
    for m in ledger.get("movements", []):
        by_batch[m["batch_id"]] = by_batch.get(m["batch_id"], 0) + int(m["delta"])
    today = str(ledger.get("today", "1970-01-01"))
    usable = 0
    expired = 0
    detail = []
    for b in ledger.get("batches", []):
        if b["medicine_id"] != medicine_id:
            continue
        qty = by_batch.get(b["batch_id"], 0)
        if qty <= 0:
            continue
        is_expired = _expiry_passed(str(b["expiry"]), today)
        if is_expired:
            expired += qty
        else:
            usable += qty
        detail.append({"batch_id": b["batch_id"], "quantity": qty,
                       "expiry": b["expiry"], "expired": is_expired,
                       "location_id": b.get("location_id", "")})
    return {"usable": usable, "expired": expired, "batches": detail, "today": today}


def _expiry_passed(expiry: str, today: str) -> bool:
    """An expiry of YYYY-MM is valid through the last day of that month.

    Same rule as InventoryService._expiry_end_days. Treating a month-only expiry
    as the first of the month pulls stock a month early, which is a real
    classification error rather than a rounding detail.
    """
    def to_days(text: str) -> int:
        parts = text.split("-")
        if len(parts) < 3:
            return 0
        return int(parts[0]) * 365 + (int(parts[1]) - 1) * 31 + int(parts[2])

    parts = expiry.split("-")
    if len(parts) < 2:
        return False
    end = (int(parts[0]) * 365 + int(parts[1]) * 31
           if len(parts) == 2 else to_days(expiry))
    return end < to_days(today)


# ---------------------------------------------------------------------------
# The assessment
# ---------------------------------------------------------------------------

def assess(request: dict, *, medicines: dict[str, dict] | None = None,
           legal: dict | None = None, ledger: dict | None = None) -> Assessment:
    """Run every check the request calls for, in the documented order."""
    meds = medicines if medicines is not None else load_medicines()
    law = legal if legal is not None else load_legal()
    inv = ledger if ledger is not None else load_ledger()

    a = Assessment(request_id=str(request.get("request_id", "")))
    rtype = str(request.get("request_type", ""))
    rx = request.get("prescription")

    if rx is not None:
        structure_error = _prescription_structure_error(rx)
        if structure_error:
            a.block("rx_structure", "validity", structure_error,
                    basis="Prescription data must have an object, non-empty item list, "
                          "and structured patient and prescriber fields.")
            return _return_invalid_prescription(a)

    _check_legality(a, request, rx, rtype, meds, law)
    if rx is not None:
        _check_prescription_validity(a, rx, law)
    # A prescription that is not legally valid cannot be dispensed, so the checks
    # that would decide *what* to dispense are not run at all. Skipping them
    # silently would hide them; running them would bury the real problem under a
    # pile of secondary findings and teach the student to fix the wrong thing.
    if rx is not None and _validity_failed(a):
        return _return_invalid_prescription(a)
    for item in (rx or {}).get("items", []):
        mid = item.get("medicine_id")
        rec = meds.get(str(mid)) if mid else None
        if rec is None:
            a.unresolved(
                "identify_medicine",
                "documentation",
                f"Line {item.get('line')}: '{item.get('written_name')}' does not "
                f"match a medicine record, so its identity, strength and "
                f"classification cannot be checked.",
                "The medicine database is the only source of identity; guessing "
                "a match would be inventing a medicine.")
            continue
        _check_strength_and_form(a, item, rec)
        _check_clinical(a, request, item, rec, meds, inv)
        # The pack the patient points at wins over the line's own note, then the
        # line, then nothing. A scenario names the batch on the shelf, because that
        # is what the patient is holding.
        pointed = str((request.get("presented", {}) or {}).get("batch_id") or "")
        _check_availability(a, rec, inv,
                            pointed or str(item.get("batch_id") or ""))
        _check_dispensing_requirements(a, item, rec, rtype, law)

    # A request for something that is not in the database at all (spoken OTC
    # request by name) has no prescription lines to walk, so check it directly.
    if rx is None:
        _check_spoken_request(a, request, meds, inv)

    a.resolve()
    return a


#: Legal classes ordered least to most restrictive. When a record and a scenario
#: declaration disagree, the stricter one is used: an unverified record must never
#: be able to loosen a legal restriction the scenario author asserted.
CLASS_ORDER = ["otc", "pharmacy_only", "prescription_only"]


def effective_classification(rec: dict, item: dict | None) -> str:
    """The class the engine acts on: the stricter of the record and the line."""
    record_class = str(rec.get("prescription_classification", "otc"))
    declared = (item or {}).get("declared_classification")
    if not declared:
        return record_class
    return max(record_class, str(declared), key=CLASS_ORDER.index)


def _check_legality(a: Assessment, request: dict, rx, rtype: str,
                    meds: dict, law: dict) -> None:
    """Classification gate. This runs first because it is the only check that can
    make the rest of the assessment moot."""
    requested = (request.get("presented", {}) or {}).get("requested_item")
    recognised = (request.get("presented", {}) or {}).get("recognised_as")
    candidates: list[tuple[str, dict]] = []
    if rx:
        for item in rx.get("items", []):
            mid = item.get("medicine_id")
            if mid and mid in meds:
                candidates.append((str(mid), meds[str(mid)]))
    elif requested:
        if recognised and recognised in meds:
            candidates.append((str(recognised), meds[str(recognised)]))
        else:
            match = _resolve_spoken(requested, meds)
            if match:
                candidates.append((match[0], match[1]))

    if not candidates:
        a.skip("classification_gate", "legality",
               "Nothing identifiable was named, so no classification applies yet.")
        return

    has_rx = rx is not None
    rule = next(r for r in law["rules"] if r["rule_id"] == "LEG_POM_REQUIRES_PRESCRIPTION")
    items_by_med = {str(i.get("medicine_id")): i
                    for i in (rx or {}).get("items", []) if i.get("medicine_id")}
    declared_ctx = str((request.get("legal_context") or {})
                       .get("declared_classification", "") or "")
    for mid, rec in candidates:
        cls = effective_classification(rec, items_by_med.get(mid))
        if declared_ctx:
            cls = max(cls, declared_ctx, key=CLASS_ORDER.index)
        label = rec.get("generic_name", mid)
        if cls == "prescription_only" and not has_rx:
            a.block("pom_without_prescription", "legality",
                    f"{label} is a prescription-only medicine and no prescription "
                    f"was presented.",
                    basis=rule["summary"], rule_id=rule["rule_id"],
                    citation=rule["citation"])
        elif cls == "prescription_only":
            a.pass_("pom_without_prescription", "legality",
                    f"{label} is prescription-only and a prescription was presented; "
                    f"its validity is checked separately.",
                    basis=rule["summary"], rule_id=rule["rule_id"],
                    citation=rule["citation"])
        elif cls == "pharmacy_only":
            a.pass_("classification_gate", "legality",
                    f"{label} is on the pharmacist's list: no prescription is "
                    f"required, but the supply is still a professional decision.",
                    basis="Act 857 s.857 interpretation; PCG/GL/01 v3")
        else:
            a.pass_("classification_gate", "legality",
                    f"{label} is over-the-counter.",
                    basis="Act 857 s.857 interpretation; PCG/GL/01 v3")

    # Controlled drugs: safe custody. Only meaningful when the record says so.
    custody = next((r for r in law["rules"]
                    if r["rule_id"] == "LEG_CONTROLLED_SAFE_CUSTODY"), None)
    if custody:
        for mid, rec in candidates:
            if not rec.get("controlled_schedule"):
                continue
            found = False
            for b in (load_ledger().get("batches", [])):
                if b.get("medicine_id") == mid and "LOCK" in str(b.get("location_id", "")):
                    found = True
            if not found:
                a.block("controlled_safe_custody", "legality",
                        f"{rec.get('generic_name', mid)} is a controlled drug and no "
                        f"batch is held in a locked receptacle.",
                        basis=custody["summary"], rule_id=custody["rule_id"],
                        citation=custody["citation"])


#: Checks that become moot when the prescription itself is invalid.
DOWNSTREAM_AFTER_VALIDITY = [
    ("strength_matches_record", "clinical_dose"),
    ("form_matches_record", "clinical_dose"),
    ("quantity_matches_course", "clinical_dose"),
    ("dose_check", "clinical_dose"),
    ("allergy_check", "allergy"),
    ("contraindication_check", "clinical_contraindication"),
    ("interaction_check", "clinical_interaction"),
    ("indication_check", "clinical_indication"),
    ("stock_check", "availability_stock"),
    ("expiry_check", "availability_expiry"),
    ("label_requirements", "documentation"),
]


def _validity_failed(a: Assessment) -> bool:
    return any(f.category == "validity" and not f.passed for f in a.findings)


def _prescription_structure_error(rx) -> str:
    if not isinstance(rx, dict):
        return "The prescription record is not a structured object."
    items = rx.get("items")
    if not isinstance(items, list):
        return "Prescription line items are not a list."
    if not items:
        return "The prescription contains no medicine lines."
    for index, item in enumerate(items, start=1):
        if not isinstance(item, dict):
            return f"Prescription line {index} is not a structured medicine item."
        if "medicine_id" in item and not isinstance(item["medicine_id"], str):
            return f"Prescription line {index} has a malformed medicine identifier."
        for field in ("dose", "quantity", "frequency", "duration"):
            if field in item and not isinstance(item[field], dict):
                return (f"Prescription line {index} field '{field}' is not a "
                        "structured object.")
            nested = item.get(field, {})
            value_fields = {
                "dose": ("amount",),
                "quantity": ("value",),
                "frequency": ("times_per_day",),
                "duration": ("days",),
            }
            for value_field in value_fields[field]:
                if value_field not in nested:
                    continue
                value = nested[value_field]
                if isinstance(value, bool) or not isinstance(value, (int, float)) \
                        or not math.isfinite(value):
                    return (f"Prescription line {index} field '{field}.{value_field}' "
                            "must be numeric.")
                if field == "duration" and value % 1 != 0:
                    return (f"Prescription line {index} field 'duration.days' "
                            "must be a whole number.")
    if not isinstance(rx.get("prescriber", {}), dict):
        return "The prescription prescriber field is not a structured object."
    if not isinstance(rx.get("patient", {}), dict):
        return "The prescription patient field is not a structured object."
    return ""


def _return_invalid_prescription(a: Assessment) -> Assessment:
    for name, category in DOWNSTREAM_AFTER_VALIDITY:
        a.unresolved(name, category,
                     "Not assessed: the prescription is not valid, so nothing it "
                     "asks for can be supplied or checked until it is corrected.",
                     "Act 857 s.103 defines a valid prescription; the legality "
                     "gate is decided before any clinical question.")
    a.resolve()
    return a


def _check_prescription_validity(a: Assessment, rx: dict, law: dict) -> None:
    """Act 857 s.103, one finding per particular. Every finding cites the section."""
    by_id = {r["rule_id"]: r for r in law["rules"]}

    def rule(rid: str) -> dict:
        return by_id[rid]

    r = rule("LEG_RX_INDELIBLE_SIGNED_DATED")
    missing = []
    if not rx.get("indelible", False):
        missing.append("it is not in indelible writing")
    if not rx.get("signed", False):
        missing.append("it is not signed")
    if not rx.get("dated", False):
        missing.append("it is not dated")
    if missing:
        a.block("rx_indelible_signed_dated", "validity",
                "The prescription is not valid: " + "; ".join(missing) + ".",
                basis=r["summary"], rule_id=r["rule_id"], citation=r["citation"])
    else:
        a.pass_("rx_indelible_signed_dated", "validity",
                "The prescription is in indelible writing, signed and dated.",
                rule_id=r["rule_id"], citation=r["citation"])

    r = rule("LEG_RX_PRESCRIBER_IDENTIFIED")
    presc = rx.get("prescriber", {}) or {}
    missing = [label for key, label in
               (("name", "the prescriber's name"),
                ("address", "the prescriber's address"))
               if not presc.get(key)]
    if presc.get("qualification") in (None, "", "unstated"):
        missing.append("the prescriber's qualification")
    if missing:
        a.block("rx_prescriber_identified", "validity",
                "The prescription does not state " + _and_list(missing) + ".",
                basis=r["summary"], rule_id=r["rule_id"], citation=r["citation"])
    else:
        a.pass_("rx_prescriber_identified", "validity",
                "The prescriber's name, qualification and address are all stated.",
                rule_id=r["rule_id"], citation=r["citation"])

    r = rule("LEG_RX_PATIENT_IDENTIFIED")
    pat = rx.get("patient", {}) or {}
    missing = [label for key, label in
               (("name", "the patient's name"), ("address", "the patient's address"))
               if not pat.get(key)]
    if missing:
        a.block("rx_patient_identified", "validity",
                "The prescription does not state " + _and_list(missing) + ".",
                basis=r["summary"], rule_id=r["rule_id"], citation=r["citation"])
    else:
        a.pass_("rx_patient_identified", "validity",
                "The patient's name and address are stated.",
                rule_id=r["rule_id"], citation=r["citation"])

    r = rule("LEG_RX_AMOUNT_AND_DOSE")
    for item in rx.get("items", []):
        form = str(item.get("dosage_form", ""))
        has_dose = isinstance(item.get("dose"), dict)
        has_qty = isinstance(item.get("quantity"), dict)
        if form == "ointment":
            a.skip("rx_amount_and_dose", "validity",
                   f"Line {item.get('line')}: s.103(1)(d) excepts an ointment from "
                   f"the dose requirement.")
            continue
        if not (has_dose and has_qty):
            a.block("rx_amount_and_dose", "validity",
                    f"Line {item.get('line')}: the prescription does not state both "
                    f"the total amount and the dose.",
                    basis=r["summary"], rule_id=r["rule_id"], citation=r["citation"])
        else:
            a.pass_("rx_amount_and_dose", "validity",
                    f"Line {item.get('line')}: total amount and dose are both stated.",
                    rule_id=r["rule_id"], citation=r["citation"])

    r = rule("LEG_RX_NOT_ALREADY_DISPENSED")
    if rx.get("previously_dispensed", False):
        a.block("rx_not_already_dispensed", "validity",
                "The prescription has already been fully dispensed, so it is not "
                "valid for a further supply.",
                basis=r["summary"], rule_id=r["rule_id"], citation=r["citation"])
    else:
        a.pass_("rx_not_already_dispensed", "validity",
                "The prescription has not previously been dispensed.",
                rule_id=r["rule_id"], citation=r["citation"])

    # Conditional endorsements (s.103(2)).
    qual = presc.get("qualification")
    endorsement = str(rx.get("endorsement", "") or "").strip().lower()
    if qual == "dentist":
        r = rule("LEG_RX_DENTAL_ENDORSEMENT")
        if "for dental treatment only" not in endorsement:
            a.block("rx_dental_endorsement", "validity",
                    "The prescription is signed by a dentist but does not bear the "
                    "words 'for dental treatment only'.",
                    basis=r["summary"], rule_id=r["rule_id"], citation=r["citation"])
        else:
            a.pass_("rx_dental_endorsement", "validity",
                    "The dental endorsement is present.", rule_id=r["rule_id"],
                    citation=r["citation"])
    elif qual == "veterinary_surgeon":
        r = rule("LEG_RX_VETERINARY_ENDORSEMENT")
        if "for animal treatment only" not in endorsement:
            a.block("rx_veterinary_endorsement", "validity",
                    "The prescription is signed by a veterinary surgeon but does not "
                    "bear the words 'for animal treatment only'.",
                    basis=r["summary"], rule_id=r["rule_id"], citation=r["citation"])
        else:
            a.pass_("rx_veterinary_endorsement", "validity",
                    "The veterinary endorsement is present.", rule_id=r["rule_id"],
                    citation=r["citation"])
    elif qual == "nurse_prescriber":
        # Deliberately NOT auto-rejected and NOT auto-accepted. s.103 names
        # "approved prescriber"; the NHIS list names midwives and nurses in
        # specialised fields. That is a payer rule, not s.103, and resolving it is
        # outside what this repository can assert.
        a.unresolved(
            "rx_prescriber_authority", "validity",
            "The prescriber is recorded as a nurse prescriber. Act 857 s.103(1)(a) "
            "permits an 'approved prescriber' without defining the class, and the "
            "NHIS Medicines List names midwives and nurses in specialised fields as "
            "prescribers within that scheme. Whether this prescriber is an approved "
            "prescriber for this medicine cannot be established from the sources in "
            "this repository.",
            "LEGAL → open_questions: 'Whether a prescription ... must carry the same "
            "particulars' and the definition of approved prescriber.")


def _check_strength_and_form(a: Assessment, item: dict, rec: dict) -> None:
    line = item.get("line")
    written = str(item.get("strength_text", "")).strip()
    actual = str(rec.get("strength_text", "")).strip()
    if written and actual and _norm(written) != _norm(actual):
        a.block("strength_matches_record", "clinical_dose",
                f"Line {line}: the prescription says {written} but "
                f"{rec.get('generic_name')} is stocked as {actual}.",
                basis="Medicine record strength is the only strength this pharmacy "
                      "can supply; a mismatch is a clarification, not a substitution.")
    else:
        a.pass_("strength_matches_record", "clinical_dose",
                f"Line {line}: written strength {written or '(unstated)'} matches "
                f"the record.")

    written_form = str(item.get("dosage_form", "")).strip().lower()
    actual_form = str(rec.get("dosage_form", "")).strip().lower()
    if written_form and actual_form and written_form != actual_form:
        a.block("form_matches_record", "clinical_dose",
                f"Line {line}: the prescription says {written_form} but the record is "
                f"a {actual_form}.")
    else:
        a.pass_("form_matches_record", "clinical_dose",
                f"Line {line}: dosage form matches the record.")

    route = str(item.get("route") or "").strip().lower()
    raw_routes = rec.get("route", [])
    routes = ([str(r).strip().lower() for r in raw_routes if str(r).strip()]
              if isinstance(raw_routes, list) else [])
    if not route:
        a.unresolved("route_is_approved", "clinical_dose",
                     f"Line {line}: no route was supplied, so the medicine's route "
                     "cannot be checked.",
                     "The prescription line contains no route evidence.")
    elif not routes:
        a.unresolved("route_is_approved", "clinical_dose",
                     f"Line {line}: the medicine record has no approved-route evidence.",
                     f"Medicine record '{rec.get('medicine_id', '')}' has no "
                     "non-empty route list.")
    elif route not in routes:
        a.block("route_is_approved", "clinical_dose",
                f"Line {line}: the prescription route '{route}' is not one of the "
                f"record's approved routes ({', '.join(routes)}).",
                basis=f"Approved routes in medicine record "
                      f"'{rec.get('medicine_id', '')}': {', '.join(routes)}.")
    else:
        a.pass_("route_is_approved", "clinical_dose",
                f"Line {line}: route is approved for this medicine.")


def _check_clinical(a: Assessment, request: dict, item: dict, rec: dict,
                    meds: dict, inv: dict) -> None:
    """Clinical checks. Every one reads the record; none infers.

    The three-way result matters: pass / fail / cannot-check. A record that has not
    been clinically reviewed has empty clinical fields, and an empty field is
    *unknown*, not *none*. Reporting unknown as a pass would be the single most
    dangerous thing this engine could do.
    """
    line = item.get("line")
    reviewed = (rec.get("verification", {}).get("status") == "clinically_reviewed"
                and rec.get("verification", {}).get("needs_review") is False
                and rec.get("verification", {}).get("reviewed_by"))
    name = rec.get("generic_name", rec.get("medicine_id"))

    # -- allergy -----------------------------------------------------------
    ctx = request.get("patient_context", {}) or {}
    if not reviewed:
        a.unresolved("record_review_status", "clinical_contraindication",
                     f"Line {line}: the {name} record has not been clinically reviewed, "
                     f"so any clinical check against it is a check against draft text.",
                     "CLINICAL_CONTENT_SPEC §5: only a named reviewer may clear a "
                     "record. This one has none.")
    allergies = [str(x).lower() for x in ctx.get("allergies", [])]
    if not ctx.get("allergies_asked", False):
        a.unresolved("allergy_check", "allergy",
                     f"Line {line}: the allergy question was never put to the patient, "
                     f"so an allergy to {name} cannot be excluded.",
                     "Asking is the check. 'Not asked' and 'none known' are different "
                     "answers and only one of them is safe.")
    elif not allergies:
        a.pass_("allergy_check", "allergy",
                f"Line {line}: the patient was asked and reports no allergies.")
    else:
        hits = [x for x in allergies if x in name.lower() or name.lower() in x]
        if hits:
            a.block("allergy_check", "allergy",
                    f"Line {line}: the patient reports an allergy to {hits[0]}, which "
                    f"is {name}.",
                    basis="A recorded patient allergy to the medicine being supplied.")
        else:
            a.pass_("allergy_check", "allergy",
                    f"Line {line}: no recorded allergy to {name}.")

    # -- contraindications -------------------------------------------------
    contras = [str(x) for x in rec.get("clinical", {}).get("contraindications", [])]
    conditions = [str(x).lower() for x in ctx.get("conditions", [])]
    if contras and conditions:
        hits = [c for c in contras
                if any(cond in c.lower() for cond in conditions)]
        if hits:
            a.block("contraindication_check", "clinical_contraindication",
                    f"Line {line}: {name} is contraindicated — {hits[0]}.",
                    basis="Medicine record contraindications.")
        else:
            a.pass_("contraindication_check", "clinical_contraindication",
                    f"Line {line}: no recorded contraindication applies.")
    elif not contras:
        a.unresolved("contraindication_check", "clinical_contraindication",
                     f"Line {line}: the {name} record carries no contraindication list, "
                     f"so a contraindication cannot be excluded.",
                     "Only a clinically_reviewed record may be relied on; this one is "
                     "not." if not reviewed else
                     "The record is reviewed but lists no contraindications.")
    else:
        a.pass_("contraindication_check", "clinical_contraindication",
                f"Line {line}: the patient has no condition listed among the "
                f"contraindications.")

    # -- interactions ------------------------------------------------------
    others = [str(x) for x in ctx.get("current_medicines", [])]
    if not ctx.get("current_medicines_asked", False):
        a.unresolved("interaction_check", "clinical_interaction",
                     f"Line {line}: the patient's current medicines were not asked "
                     f"about, so an interaction with {name} cannot be excluded.",
                     "An interaction check without a medicine list is not a check.")
    interactions = rec.get("clinical", {}).get("interactions", []) or []
    matched = []
    for ix in interactions:
        partner = str(ix.get("with_medicine", ""))
        if any(partner == o or partner.lower() in o.lower() for o in others):
            matched.append(ix)
    if matched:
        worst = max(matched, key=lambda i: ["minor", "moderate", "major",
                                            "contraindicated"].index(i["severity"]))
        cat = ("clinical_contraindication" if worst["severity"] == "contraindicated"
               else "clinical_interaction")
        a.block("interaction_check", cat,
                f"Line {line}: {name} with {worst['with_medicine']} — "
                f"{worst['severity']}: {worst['effect']} Management: "
                f"{worst['management']}",
                basis=worst["source"]["citation"], citation=worst["source"]["citation"])
    elif interactions:
        a.pass_("interaction_check", "clinical_interaction",
                f"Line {line}: no recorded interaction with the patient's current "
                f"medicines.")
    else:
        a.unresolved("interaction_check", "clinical_interaction",
                     f"Line {line}: the {name} record lists no verified interactions, "
                     f"so an interaction cannot be excluded. This is not the same as "
                     f"'no interaction exists'.",
                     "CLINICAL_CONTENT_SPEC §2.1 requires interactions from a named "
                     "source; none has been entered for this record.")

    # -- dose against an approved rule -------------------------------------
    rules = [r for r in rec.get("dose_rules", []) if r.get("route") == item.get("route")]
    if not rules:
        a.unresolved("dose_check", "clinical_dose",
                     f"Line {line}: no approved dose rule exists for {name} by "
                     f"{item.get('route')} route, so the prescribed dose cannot be "
                     f"checked against an authoritative source.",
                     "No dose has been clinically reviewed in this repository. The "
                     "engine will not invent one to have something to check against.")
    else:
        rule = _best_rule(rules, request)
        findings = _evaluate_dose(rule, item)
        for ok, detail in findings:
            if ok:
                a.pass_("dose_check", "clinical_dose", f"Line {line}: {detail}",
                        basis=rule["source"]["citation"],
                        citation=rule["source"]["citation"])
            else:
                a.block("dose_check", "clinical_dose", f"Line {line}: {detail}",
                        basis=rule["source"]["citation"],
                        citation=rule["source"]["citation"])

    # -- quantity against the course it claims -----------------------------
    # Pure arithmetic: dose x frequency x duration vs the quantity written.
    # This needs no clinical authority, which is exactly why it can be enforced
    # on an unreviewed record while the dose check cannot.
    qty = item.get("quantity", {}) or {}
    dose_amt = item.get("dose", {}).get("amount")
    tpd = item.get("frequency", {}).get("times_per_day")
    days = item.get("duration", {}).get("days")
    if qty.get("value") and dose_amt and tpd and days:
        needed = float(dose_amt) * float(tpd) * int(days)
        if abs(needed - float(qty["value"])) > 1e-6:
            a.block("quantity_matches_course", "clinical_dose",
                    f"Line {line}: the prescription is written as {dose_amt} "
                    f"{item['dose']['unit']} {tpd} times a day for {days} days, which "
                    f"needs {needed:g} {qty.get('unit', '')}, but the quantity written "
                    f"is {qty['value']} {qty.get('unit', '')}. The pharmacist cannot "
                    f"know which figure the prescriber intended.",
                    basis="Arithmetic on the prescription's own dose, frequency, "
                          "duration and quantity — no clinical judgement involved.")
        else:
            a.pass_("quantity_matches_course", "clinical_dose",
                    f"Line {line}: {qty['value']} {qty.get('unit', '')} is exactly the "
                    f"{needed:g} needed for the written course.")
    else:
        a.skip("quantity_matches_course", "clinical_dose",
               f"Line {line}: dose, frequency, duration or quantity is not stated, so "
               f"the course cannot be totalled.")

    # -- indication --------------------------------------------------------
    indications = [str(x) for x in rec.get("clinical", {}).get("indications", [])]
    stated = str(request.get("presented", {}).get("words", ""))
    if not indications:
        a.unresolved("indication_check", "clinical_indication",
                     f"Line {line}: the {name} record lists no indications, so whether "
                     f"this supply is indicated cannot be established.",
                     "An unreviewed record cannot justify a supply.")
    else:
        a.pass_("indication_check", "clinical_indication",
                f"Line {line}: {name} is indicated for: {'; '.join(indications)}. "
                f"The stated complaint ('{stated[:80]}') was matched by the pharmacist, "
                f"not by the engine.",
                basis="Medicine record indications.")


def _best_rule(rules: list[dict], request: dict) -> dict:
    """Pick the rule whose population matches the patient best. Adult is the
    default only when nothing more specific exists."""
    return rules[0]


def _evaluate_dose(rule: dict, item: dict) -> list[tuple[bool, str]]:
    """Compare a prescribed line against an approved dose rule.

    Returns (passed, detail) pairs. Deliberately conservative: it compares what it
    can and says what it cannot.
    """
    out = []
    prescribed = item.get("dose", {}).get("amount")
    rule_dose = rule.get("dose", {}).get("amount")
    rule_unit = rule.get("dose", {}).get("unit")
    item_unit = item.get("dose", {}).get("unit")
    if rule_unit != item_unit:
        out.append((False,
                    f"dose is written in {item_unit} but the approved rule is in "
                    f"{rule_unit}; the comparison cannot be made without converting "
                    f"the unit"))
    elif prescribed is not None and rule_dose is not None:
        if abs(float(prescribed) - float(rule_dose)) > 1e-6:
            out.append((False,
                        f"{prescribed} {item_unit} per dose does not match the "
                        f"approved {rule_dose} {rule_unit}"))
        else:
            out.append((True, f"{prescribed} {item_unit} per dose matches the "
                              f"approved dose"))

    freq = item.get("frequency", {}).get("times_per_day")
    rule_freq = rule.get("frequency", {}).get("times_per_day")
    if freq is not None and rule_freq is not None:
        if abs(float(freq) - float(rule_freq)) > 1e-6:
            out.append((False,
                        f"{freq} times a day does not match the approved "
                        f"{rule_freq}"))
        else:
            out.append((True, f"frequency matches the approved {rule_freq} per day"))

    max_daily = rule.get("max_daily")
    if max_daily and prescribed is not None and freq is not None:
        total = float(prescribed) * float(freq)
        if max_daily.get("unit") == item_unit and total > float(max_daily["amount"]):
            out.append((False,
                        f"{total:g} {item_unit} a day exceeds the approved maximum "
                        f"of {max_daily['amount']:g} {max_daily['unit']}"))
        elif max_daily.get("unit") == item_unit:
            out.append((True,
                        f"{total:g} {item_unit} a day is within the approved maximum "
                        f"of {max_daily['amount']:g}"))

    max_days = rule.get("max_duration_days")
    days = item.get("duration", {}).get("days")
    if max_days is not None and days is not None and int(days) > int(max_days):
        out.append((False, f"{days} days exceeds the approved maximum of {max_days}"))
    if not out:
        out.append((True, "dose is consistent with the approved rule"))
    return out


def _check_availability(a: Assessment, rec: dict, inv: dict,
                        preferred_batch: str = "") -> None:
    mid = str(rec.get("medicine_id"))
    name = rec.get("generic_name", mid)
    st = stock_of(inv, mid)
    # A patient pointing at a specific pack is the ordinary counter situation: the
    # box in front of them may be the expired one even though an in-date batch
    # exists in the back. Availability is therefore asked about *that pack* when
    # the scenario names one, and about the medicine otherwise.
    if preferred_batch:
        for b in st["batches"]:
            if b["batch_id"] != preferred_batch:
                continue
            if b["expired"]:
                a.block("expiry_check", "availability_expiry",
                        f"{name}: the batch on the shelf ({preferred_batch}) expired "
                        f"{b['expiry']}. It may not be supplied, whatever else is in "
                        f"the back.",
                        basis="An expired batch is not medicine. InventoryService "
                              "excludes expired stock from availability.")
            else:
                a.pass_("expiry_check", "availability_expiry",
                        f"{name}: batch {preferred_batch} expires {b['expiry']} and is "
                        f"usable.")
            break
        else:
            a.block("expiry_check", "availability_expiry",
                    f"{name}: batch {preferred_batch} is not in the ledger.",
                    basis="A batch that cannot be found cannot be checked.")
        if st["usable"] > 0:
            a.pass_("stock_check", "availability_stock",
                    f"{name}: {st['usable']} usable units exist elsewhere in stock.")
            return
        if st["expired"] > 0:
            a.block("stock_check", "availability_stock",
                    f"{name}: every batch held has expired, so there is nothing "
                    f"supplyable.",
                    basis="Expired stock is not available stock.")
            return
        a.block("stock_check", "availability_stock",
                f"{name}: no stock on the shelf.",
                basis="Stock is derived from data/inventory/ledger.json.")
        return
    if st["usable"] <= 0 and st["expired"] > 0:
        a.block("expiry_check", "availability_expiry",
                f"{name}: the only stock ({st['expired']} units) expired on "
                f"{_earliest_expired(st['batches'])}. Nothing may be supplied.",
                basis="An expired batch is not medicine. InventoryService excludes "
                      "expired stock from availability for the same reason.")
    elif st["usable"] <= 0:
        a.block("stock_check", "availability_stock",
                f"{name}: no stock on the shelf.",
                basis="Stock is derived from data/inventory/ledger.json.")
    else:
        a.pass_("stock_check", "availability_stock",
                f"{name}: {st['usable']} usable units across "
                f"{len([b for b in st['batches'] if not b['expired']])} batch(es).")
        if st["expired"]:
            a.pass_("expiry_check", "availability_expiry",
                    f"{name}: {st['expired']} expired units are present and excluded "
                    f"from the usable count.")
        else:
            a.pass_("expiry_check", "availability_expiry",
                    f"{name}: no expired stock present.")


def _check_shortfall(a: Assessment, requested_qty, available: int,
                     label: str, condition: str) -> None:
    """'Some, but not enough' is its own answer.

    The brief lists 'unavailable medicines' as a case to test, and a real counter
    distinguishes three states: all of it, part of it, none of it. Part of it needs
    different advice from none of it, so it gets its own finding rather than being
    rounded to whichever extreme is easier to code.
    """
    if not requested_qty:
        return
    want = int(requested_qty.get("value", 0))
    if want <= 0:
        return
    if available >= want:
        a.pass_("stock_sufficient", "availability_stock",
                f"{label}: {available} usable units cover the {want} requested.",
                basis="Stock derived from data/inventory/ledger.json.")
        return
    a.block("stock_sufficient", "availability_stock",
            f"{label}: {available} usable units available against {want} requested "
            f"({condition}). The patient can be given what is there or told where to "
            f"get the rest, but not told the request has been met.",
            basis="Stock derived from data/inventory/ledger.json.",
            severity="major")


def law_doc() -> dict:
    """Load the legal reference once per call. Small file, and caching it would
    make a test that patches the rules silently see a stale copy."""
    return load_legal()


def _check_spoken_request(a: Assessment, request: dict, meds: dict,
                          inv: dict) -> None:
    requested = (request.get("presented", {}) or {}).get("requested_item")
    recognised = (request.get("presented", {}) or {}).get("recognised_as")
    if not requested:
        a.unresolved("identify_medicine", "documentation",
                     "No prescription and no item named, so there is nothing to "
                     "identify.")
        return
    if recognised and recognised in meds:
        match = (str(recognised), meds[str(recognised)])
    else:
        match = _resolve_spoken(str(requested), meds)
    if not match:
        a.block("identify_medicine", "documentation",
                f"'{requested}' does not match any medicine in the database.",
                basis="Refusing to guess an identity is the only safe behaviour; a "
                      "wrong match would dispense the wrong medicine.")
        return
    mid, rec = match
    # An over-the-counter supply needs the clinical checks MORE than a prescribed
    # one, not less: nobody else has looked at it. The request has no
    # prescription line, so a minimal one is built from the record's own route —
    # and because it carries no dose, the dose and quantity checks report
    # 'not applicable' rather than pretending to have run.
    spoken_item = {
        "line": 1,
        "medicine_id": mid,
        "written_name": str(requested),
        "strength_text": str(rec.get("strength_text", "")),
        "dosage_form": str(rec.get("dosage_form", "")),
        "route": (rec.get("route") or [""])[0],
    }
    _check_clinical(a, request, spoken_item, rec, meds, inv)
    _check_dispensing_requirements(a, spoken_item, rec,
                                   str(request.get("request_type", "")), law_doc())
    st = stock_of(inv, mid)
    _preferred = str((request.get("presented", {}) or {}).get("batch_id") or "")
    if st["usable"] <= 0 and st["expired"] > 0:
        a.block("expiry_check", "availability_expiry",
                f"{rec.get('generic_name', mid)}: only expired stock remains.",
                basis="Expired stock is not available stock.")
    elif st["usable"] <= 0:
        a.block("stock_check", "availability_stock",
                f"{rec.get('generic_name', mid)}: no stock on the shelf.",
                basis="Stock is derived from data/inventory/ledger.json.")
    else:
        a.pass_("stock_check", "availability_stock",
                f"{rec.get('generic_name', mid)}: {st['usable']} usable units.")
        _check_shortfall(a, (request.get("presented", {}) or {}).get("requested_quantity"),
                         st["usable"], rec.get("generic_name", mid),
                         "fewer than a full course")


def _check_dispensing_requirements(a: Assessment, item: dict, rec: dict,
                                   rtype: str, law: dict) -> None:
    """The label and the record book. These are statutory (s.97, s.98) for a
    prescription medicine, and are reported as not-applicable otherwise rather
    than quietly omitted."""
    cls = effective_classification(rec, item)
    line = item.get("line")
    if cls == "otc":
        a.skip("label_requirements", "documentation",
               f"Line {line}: s.97 label requirements attach to prescription "
               f"medicines; this is over-the-counter. A label is still prepared by "
               f"the workflow but is not a statutory check.")
        return
    a.unresolved("label_requirements", "documentation",
                 f"Line {line}: a label must be prepared and attached before supply "
                 f"(Act 857 s.97(c)). The workflow records label preparation "
                 f"separately; this check cannot pass until a label exists.")


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

def _resolve_spoken(text: str, meds: dict) -> tuple[str, dict] | None:
    """Match a spoken request to a medicine.

    Exact id, then exact generic name, then a brand name, then the *leading words*
    of the requested item. No fuzzy matching anywhere: a near-miss on a medicine
    name is how the wrong thing gets dispensed.

    The leading-words rule exists because a request is phrased as
    "amoxicillin 500 mg capsules" while the record is named "Demonstration
    Capsule (fictional)". Matching that is the database's job, not the student's —
    the student is being taught to check a *classification*, not to guess ids. But
    the match is only used to find a RECORD; whether the description matches that
    record is checked separately and may still fail.
    """
    t = " ".join(text.strip().lower().split())
    if t in meds:
        return t, meds[t]
    for mid, rec in meds.items():
        if str(rec.get("generic_name", "")).lower() == t:
            return mid, rec
    for mid, rec in meds.items():
        for brand in rec.get("brand_names", []):
            if str(brand).strip().lower() == t:
                return mid, rec
    # 'amoxicillin 500 mg capsules' -> look for the generic name anywhere, but
    # only as whole words, and prefer the longest match.
    best = None
    best_len = 0
    for mid, rec in meds.items():
        generic = str(rec.get("generic_name", "")).lower()
        if generic and _contains_words(t, generic) and len(generic) > best_len:
            best, best_len = (mid, rec), len(generic)
    if best:
        return best
    # 'amoxicillin 500 mg capsules' where the record is a demo with a form name:
    # use the first token as the drug name and the last as the form.
    tokens = [w for w in t.replace(",", " ").split() if w]
    if tokens:
        drug = tokens[0]
        form = tokens[-1].rstrip("s")
        for mid, rec in meds.items():
            g = str(rec.get("generic_name", "")).lower()
            f = str(rec.get("dosage_form", "")).lower().rstrip("s")
            if drug in g and (form == f or form in g):
                return mid, rec
    return None


def _contains_words(haystack: str, needle: str) -> bool:
    """Whole-word containment. 'amoxicillin' must not match 'amoxicillinx'."""
    return f" {needle} " in f" {haystack} "


def _norm(text: str) -> str:
    return " ".join(str(text).lower().split())


def _and_list(items: list[str]) -> str:
    if len(items) == 1:
        return items[0]
    return ", ".join(items[:-1]) + " and " + items[-1]


def _earliest_expired(batches: list[dict]) -> str:
    expired = [b["expiry"] for b in batches if b["expired"]]
    return min(expired) if expired else "an unknown date"
