#!/usr/bin/env python3
"""Reference implementation of the PPS dispensing workflow.

The brief lists sixteen steps. They are implemented as an explicit phase machine
rather than a menu of actions, because the thing being taught is *sequence*: a
label prepared before the medicine is selected, or a handover before a final
check, is the same error as dispensing the wrong drug. A workflow that lets a
student do the steps in any order cannot teach order.

    DS-01  patient approaches                (owned by the P13 patient session)
    DS-02  pharmacist receives the request
    DS-03  identify the medicine or service
    DS-04  gather relevant patient information
    DS-05  assess the prescription or request
    DS-06  check medicine availability
    DS-07  clinical and legal checks
    DS-08  decision
    DS-09  select the medicine
    DS-10  confirm quantity and directions
    DS-11  prepare the label
    DS-12  final check
    DS-13  counselling
    DS-14  hand over
    DS-15  update inventory
    DS-16  record the transaction

DS-01 is not re-implemented here: the patient arriving at the counter is the P13
session's job, and duplicating it would give the project two answers to "is the
patient here". The workflow starts when a request exists.

Pathways
--------
Not every case runs all sixteen steps, and the differences are the point:

  proceed              DS-02 .. DS-16
  request_clarification  stops after DS-08; nothing is selected or dispensed
  contact_prescriber   stops after DS-08, with the query recorded
  alternative_pathway  stops after DS-08; the alternative is recorded instead
  refer                stops after DS-08
  decline              stops after DS-08, with the reason recorded

The stopping is enforced, not advised: `hand_over()` refuses when the decision was
not 'proceed', and `finish()` refuses while a required step is outstanding. A
student can therefore see exactly how far the encounter got.

Nothing here is a legal certification. §10 of the brief forbids presenting the
simulation as compliant, and `disclaimer()` exists so every export carries that
statement rather than relying on a document nobody reads.
"""

from __future__ import annotations

import json
from dataclasses import dataclass, field
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
DISPENSING_DIR = ROOT / "data" / "dispensing" / "records"
LEGAL = ROOT / "data" / "legal" / "ghana" / "pharmacy_practice.json"

#: The sixteen steps, with the GDD WF- id each maps to. Mapping is data, not code,
#: so a step can be re-pointed without touching the state machine.
STEPS = [
    ("DS-01", "WF-01", "Patient approaches the counter"),
    ("DS-02", "WF-02", "Receive the request or prescription"),
    ("DS-03", "WF-03", "Identify the medicine or requested service"),
    ("DS-04", "WF-04", "Gather relevant patient information"),
    ("DS-05", "WF-05", "Assess the prescription or request"),
    ("DS-06", "WF-10", "Check medicine availability"),
    ("DS-07", "WF-06", "Perform clinical and legal checks"),
    ("DS-08", "WF-07", "Make the decision"),
    ("DS-09", "WF-08", "Select the medicine"),
    ("DS-10", "WF-09", "Confirm quantity and directions"),
    ("DS-11", "WF-10", "Prepare the label or dispensing information"),
    ("DS-12", "WF-10", "Final check"),
    ("DS-13", "WF-11", "Provide counselling"),
    ("DS-14", "WF-10", "Hand over the medicine"),
    ("DS-15", "WF-12", "Update inventory"),
    ("DS-16", "WF-12", "Record the transaction"),
]

STEP_IDS = [s[0] for s in STEPS]

#: Steps that only happen when the decision is to proceed.
DISPENSING_STEPS = ["DS-09", "DS-10", "DS-11", "DS-12", "DS-13", "DS-14",
                    "DS-15", "DS-16"]

#: What each outcome means for the pathway. `needs_clarification` and friends are
#: terminal: the workflow stops and the *reason* is what gets recorded.
OUTCOME_PATH = {
    "proceed": "dispense",
    "request_clarification": "query",
    "contact_prescriber": "query",
    "alternative_pathway": "alternative",
    "refer": "refer",
    "decline": "decline",
}

#: Steps a 'proceed' encounter must actually complete before it can be closed.
REQUIRED_FOR_PROCEED = ["DS-02", "DS-03", "DS-04", "DS-05", "DS-06", "DS-07",
                        "DS-08", "DS-09", "DS-10", "DS-11", "DS-12", "DS-13",
                        "DS-14", "DS-15", "DS-16"]

DISCLAIMER = (
    "This is an educational simulation. It is not a pharmacy system, it does not "
    "replace professional supervision, and passing a case in it is not evidence of "
    "competence or of legal compliance. Every patient, prescriber and prescription "
    "in it is fictional. Legal content is quoted from named Ghanaian sources and is "
    "recorded with its citations; it has not been reviewed by a lawyer."
)


@dataclass
class AuditEntry:
    """One recorded action. Append-only: a correction is a further entry.

    The brief asks for actions, decisions, stock changes and errors. All four are
    the same record shape with a different `kind`, so an auditor reads one list.
    """
    seq: int
    kind: str            # step | decision | stock | error | label | counselling
    action: str
    detail: str = ""
    actor: str = "student"
    step: str = ""
    medicine_id: str = ""
    quantity: int = 0
    amount: int = 0
    rule_id: str = ""
    citation: str = ""
    at: str = ""

    def as_dict(self) -> dict:
        d = {
            "seq": self.seq,
            "at": self.at,
            "kind": self.kind,
            "action": self.action,
            "actor": self.actor,
            "step": self.step,
        }
        for key in ("detail", "medicine_id", "rule_id", "citation"):
            if getattr(self, key):
                d[key] = getattr(self, key)
        for key in ("quantity", "amount"):
            if getattr(self, key):
                d[key] = getattr(self, key)
        return d


@dataclass
class Label:
    """A dispensing label. Deliberately distinct from a prescription.

    The fields come from `data/legal/ghana/pharmacy_practice.json` -> label_fields,
    which records that the statutory list is delegated by Act 857 s.97 and that the
    fields used here are an educational subset taken from the NHIS Medicines List.
    That distinction is printed on the label itself, not just in the docs.
    """
    patient_name: str = ""
    medicine_name: str = ""
    strength: str = ""
    dosage_form: str = ""
    directions: str = ""
    quantity: str = ""
    date_supplied: str = ""
    supplier_name: str = ""
    supplier_address: str = ""
    prescriber_name: str = ""
    warnings: list[str] = field(default_factory=list)
    counselling_line: str = ""
    batch_number: str = ""
    expiry: str = ""

    REQUIRED = ["patient_name", "medicine_name", "strength", "dosage_form",
                "directions", "quantity", "date_supplied", "supplier_name",
                "supplier_address"]
    #: Never printed. A label that carries a prescriber's signature or a
    #: prescription number looks like a legal instrument, which it is not.
    PROHIBITED = ["prescriber_signature", "prescription_number", "diagnosis"]

    def missing(self) -> list[str]:
        return [f for f in self.REQUIRED if not str(getattr(self, f, "")).strip()]

    def as_lines(self) -> list[str]:
        """The printed label, in the order a person reads it."""
        lines = [
            "PPS COMMUNITY PHARMACY (educational simulation)",
            "=" * 46,
            f"Patient:     {self.patient_name}",
        ]
        if self.prescriber_name:
            lines.append(f"Prescriber:  {self.prescriber_name}")
        lines += [
            f"Medicine:    {self.medicine_name} {self.strength} {self.dosage_form}",
            f"Directions:  {self.directions}",
            f"Quantity:    {self.quantity}",
        ]
        if self.batch_number:
            lines.append(f"Batch:       {self.batch_number}")
        if self.expiry:
            lines.append(f"Expiry:      {self.expiry}")
        for w in self.warnings:
            lines.append(f"Warning:     {w}")
        if self.counselling_line:
            lines.append(f"Advice:      {self.counselling_line}")
        lines += [
            f"Supplied:    {self.date_supplied}",
            f"By:          {self.supplier_name}, {self.supplier_address}",
            "-" * 46,
            "Not a prescription. Educational use only.",
        ]
        return lines

    def as_dict(self) -> dict:
        d = {k: getattr(self, k) for k in self.REQUIRED}
        d.update({
            "prescriber_name": self.prescriber_name,
            "warnings": self.warnings,
            "counselling_line": self.counselling_line,
            "batch_number": self.batch_number,
            "expiry": self.expiry,
            "disclaimer": "Educational dispensing label, not a legal prescription.",
        })
        return d

    def problems(self) -> list[str]:
        out = [f"missing required field '{f}'" for f in self.missing()]
        for bad in self.PROHIBITED:
            if getattr(self, bad, ""):
                out.append(f"label carries prohibited field '{bad}'")
        if "diagnosis" in self.directions.lower():
            out.append("directions contain a diagnosis; a label states what to do, "
                       "not what is wrong")
        return out


class Workflow:
    """The dispensing encounter. One instance per patient."""

    def __init__(self, request: dict, assessment, *, now: str = "",
                 pharmacist: str = "PPS Community Pharmacy, Accra"):
        self.request = request
        self.assessment = assessment
        self.now = now or datetime(2026, 12, 6, 10, 0, tzinfo=timezone.utc).isoformat()
        self.pharmacist = pharmacist
        self.entries: list[AuditEntry] = []
        self.completed: list[str] = []
        self.current = "DS-02"
        self.decision = ""
        self.label: Label | None = None
        self.counselled_points: list[str] = []
        self.dispensed: list[dict] = []
        self.stock_movements: list[dict] = []
        self.finished = False
        self._seq = 0

    # -- plumbing ---------------------------------------------------------
    def _record(self, kind: str, action: str, **kw) -> AuditEntry:
        self._seq += 1
        entry = AuditEntry(seq=self._seq, kind=kind, action=action,
                           at=self.now, step=self.current, **kw)
        self.entries.append(entry)
        return entry

    def _complete(self, step: str) -> None:
        if step not in self.completed:
            self.completed.append(step)
        nxt = self._next_step(step)
        self.current = nxt or "DONE"

    def _next_step(self, step: str) -> str:
        try:
            i = STEP_IDS.index(step)
        except ValueError:
            return ""
        return STEP_IDS[i + 1] if i + 1 < len(STEP_IDS) else ""

    def expect(self, step: str) -> bool:
        return self.current == step

    # -- the steps --------------------------------------------------------
    def receive(self, words: str = "") -> str:
        """DS-02. The request is taken. Nothing is assessed yet."""
        if not self.expect("DS-02"):
            return f"expected {self.current}, not DS-02"
        self._record("step", "request_received",
                     detail=words or self.request.get("presented", {}).get("words", ""))
        self._complete("DS-02")
        return ""

    def identify(self, service: str = "") -> str:
        """DS-03. The medicine (or the service) is identified as a candidate.

        Identification is not selection: naming what the patient asked for is not
        the same as deciding it is right for them, and conflating the two is how a
        workflow ends up rubber-stamping a request.
        """
        if not self.expect("DS-03"):
            return f"expected {self.current}, not DS-03"
        if service:
            self._record("step", "service_identified", detail=service)
        else:
            items = self.request.get("prescription")
            if items:
                names = [i.get("written_name", "") for i in items["items"]]
                self._record("step", "medicine_identified",
                             detail="; ".join(names))
            else:
                item = self.request.get("presented", {}).get("requested_item", "")
                self._record("step", "medicine_identified", detail=str(item))
        self._complete("DS-03")
        return ""

    def gather(self, facts: list[str]) -> str:
        """DS-04. Patient information is gathered from the consultation.

        Recorded as a list so the debrief can show what was and was not asked;
        'the pharmacist gathered information' is not an auditable statement.
        """
        if not self.expect("DS-04"):
            return f"expected {self.current}, not DS-04"
        self._record("step", "patient_information_gathered",
                     detail=", ".join(facts) if facts else "nothing recorded")
        self._complete("DS-04")
        return ""

    def assess(self) -> str:
        """DS-05. Run the assessment. Findings are recorded individually."""
        if not self.expect("DS-05"):
            return f"expected {self.current}, not DS-05"
        for f in self.assessment.findings:
            if f.passed:
                continue
            self._record("error" if f.severity not in ("not_checked",
                                                       "not_applicable") else "error",
                         "check_not_passed" if f.severity not in ("not_checked",
                                                                 "not_applicable")
                         else "check_not_run",
                         detail=f.detail, rule_id=f.rule_id, citation=f.citation)
        self._complete("DS-05")
        return ""

    def check_availability(self) -> str:
        if not self.expect("DS-06"):
            return f"expected {self.current}, not DS-06"
        self._record("step", "availability_checked",
                     detail=f"{len(self.assessment.findings)} findings considered")
        self._complete("DS-06")
        return ""

    def run_checks(self) -> str:
        if not self.expect("DS-07"):
            return f"expected {self.current}, not DS-07"
        self._record("step", "clinical_and_legal_checks",
                     detail=f"evidence: {self.assessment.evidence()}")
        self._complete("DS-07")
        return ""

    def decide(self, outcome: str, reason: str = "") -> str:
        """DS-08. The decision is made and recorded.

        The engine's own recommendation is recorded alongside the student's choice,
        because the point of a debrief is to compare them. The student is not
        prevented from choosing wrongly — the brief excludes the final assessment,
        and a simulation that refuses the wrong answer teaches nothing about what
        happens when someone gets it wrong.
        """
        if not self.expect("DS-08"):
            return f"expected {self.current}, not DS-08"
        self.decision = outcome
        self._record("decision", "decision_made",
                     detail=f"{outcome}: {reason or 'no reason recorded'}")
        self._record("decision", "engine_recommendation",
                     detail=self.assessment.outcome)
        self._complete("DS-08")
        if outcome != "proceed":
            self.current = "STOPPED"
        return ""

    def select(self, medicine_id: str, reason: str = "") -> str:
        if not self.expect("DS-09"):
            return f"expected {self.current}, not DS-09"
        if self.decision != "proceed":
            return "cannot select a medicine when the decision was not to proceed"
        self._record("step", "medicine_selected", medicine_id=medicine_id,
                     detail=reason)
        self._complete("DS-09")
        return ""

    def confirm(self, quantity: int, unit: str, directions: str) -> str:
        if not self.expect("DS-10"):
            return f"expected {self.current}, not DS-10"
        if quantity <= 0:
            return "quantity must be positive"
        self._record("step", "quantity_and_directions_confirmed",
                     quantity=quantity, detail=f"{quantity} {unit}; {directions}")
        self._complete("DS-10")
        return ""

    def prepare_label(self, label: Label) -> str:
        """DS-11. A label is built and validated before it can be used."""
        if not self.expect("DS-11"):
            return f"expected {self.current}, not DS-11"
        problems = label.problems()
        self.label = label
        if problems:
            for p in problems:
                self._record("error", "label_invalid", detail=p)
            return "; ".join(problems)
        self._record("label", "label_prepared",
                     detail=" | ".join(label.as_lines()[:6]))
        self._complete("DS-11")
        return ""

    def final_check(self, confirmed: dict) -> str:
        """DS-12. The four things a final check exists to catch.

        `confirmed` must contain medicine, strength, quantity and patient. Anything
        missing is a failed final check, not an optional field, because a
        double-check that permits blanks is a formality.
        """
        if not self.expect("DS-12"):
            return f"expected {self.current}, not DS-12"
        required = ["medicine", "strength", "quantity", "patient"]
        missing = [k for k in required if not str(confirmed.get(k, "")).strip()]
        if self.label is None:
            return "cannot run a final check without a label"
        if missing:
            for m in missing:
                self._record("error", "final_check_incomplete",
                             detail=f"'{m}' was not checked")
            return f"final check missing: {', '.join(missing)}"
        mismatch = []
        if str(confirmed["strength"]).strip() != self.label.strength.strip():
            mismatch.append("strength on the pack does not match the label")
        if str(confirmed["quantity"]).strip() != self.label.quantity.strip():
            mismatch.append("quantity on the pack does not match the label")
        if str(confirmed["patient"]).strip() != self.label.patient_name.strip():
            mismatch.append("the pack is not for the patient in front of you")
        if mismatch:
            for m in mismatch:
                self._record("error", "final_check_failed", detail=m)
            return "; ".join(mismatch)
        self._record("step", "final_check_passed",
                     detail="medicine, strength, quantity and patient all confirmed")
        self._complete("DS-12")
        return ""

    def counsel(self, points: list[str]) -> str:
        """DS-13. Counselling is recorded point by point."""
        if not self.expect("DS-13"):
            return f"expected {self.current}, not DS-13"
        expected = self.request.get("expected", {}).get("counselling_points", [])
        missed = [p for p in expected if p not in points]
        self.counselled_points = list(points)
        for p in points:
            self._record("counselling", "counselling_given", detail=p)
        if missed:
            for m in missed:
                self._record("error", "counselling_missed", detail=m)
        self._complete("DS-13")
        return "" if not missed else f"counselling did not cover: {missed}"

    def hand_over(self, quantity: int, medicine_id: str) -> str:
        """DS-14. Refuses anything but a lawful 'proceed'."""
        if not self.expect("DS-14"):
            return f"expected {self.current}, not DS-14"
        if self.decision != "proceed":
            return "the decision was not to proceed, so nothing may be handed over"
        if self.label is None:
            return "no label was prepared"
        self._record("step", "medicine_handed_over",
                     medicine_id=medicine_id, quantity=quantity)
        self.dispensed.append({"medicine_id": medicine_id, "quantity": quantity})
        self._complete("DS-14")
        return ""

    def update_inventory(self, movement: dict) -> str:
        """DS-15. Records the stock movement the caller actually made.

        The workflow does not deduct stock itself: InventoryService is the only
        thing that may, and duplicating its arithmetic here would be a second
        source of truth for a number that is supposed to be derived.
        """
        if not self.expect("DS-15"):
            return f"expected {self.current}, not DS-15"
        if not movement or not movement.get("movement_id"):
            self._record("error", "inventory_not_updated",
                         detail="no movement was recorded by the inventory service")
            return "no stock movement was recorded"
        self.stock_movements.append(movement)
        self._record("stock", "stock_deducted",
                     medicine_id=str(movement.get("batch_id", "")),
                     amount=int(movement.get("delta", 0)),
                     detail=f"{movement.get('movement_id')}: {movement.get('reason')}")
        self._complete("DS-15")
        return ""

    def record_transaction(self, reference: str = "") -> str:
        """DS-16. The encounter is closed and stamped."""
        if not self.expect("DS-16"):
            return f"expected {self.current}, not DS-16"
        self._record("step", "transaction_recorded",
                     detail=reference or "no external reference")
        self._complete("DS-16")
        self.finished = True
        return ""

    # -- closing ----------------------------------------------------------
    def finish(self) -> dict:
        """Close the encounter and produce the audit record.

        `complete` means the pathway reached its end, not that it was correct. The
        two are separate on purpose: a student who correctly declined has a
        complete encounter, and a student who dispensed the wrong medicine also has
        a complete one.
        """
        problems = []
        if self.current not in ("DONE", "STOPPED"):
            problems.append(f"workflow stopped mid-step at {self.current}")
        if self.decision == "proceed":
            missing = [s for s in REQUIRED_FOR_PROCEED if s not in self.completed]
            if missing:
                problems.append(f"proceed pathway did not complete: {missing}")
        if self.decision and self.decision != "proceed" and self.dispensed:
            problems.append("something was dispensed on a non-proceed decision")
        return {
            "request_id": self.request.get("request_id", ""),
            "decision": self.decision,
            "engine_recommendation": self.assessment.outcome,
            "agreement": self.decision == self.assessment.outcome,
            "pathway": OUTCOME_PATH.get(self.decision, "unknown"),
            "evidence": self.assessment.evidence(),
            "steps_completed": list(self.completed),
            "steps_missing": [s for s in REQUIRED_FOR_PROCEED
                              if s not in self.completed],
            "label": self.label.as_dict() if self.label else None,
            "dispensed": list(self.dispensed),
            "counselling": list(self.counselled_points),
            "audit": [e.as_dict() for e in self.entries],
            "errors": [e.as_dict() for e in self.entries if e.kind == "error"],
            "complete": not problems,
            "problems": problems,
            "disclaimer": DISCLAIMER,
        }


def build_label(request: dict, item: dict, medicine: dict, *,
                quantity: int, directions: str, date_supplied: str,
                supplier_name: str, supplier_address: str) -> Label:
    """Build a label from the prescription line and the medicine record.

    Every field is copied from data, never composed from a model. The directions
    string is passed in because it is the pharmacist's own phrasing; the rest is
    transcription, which is exactly what a label is.
    """
    rx = request.get("prescription") or {}
    # An over-the-counter supply has no prescription to take the patient's name
    # from, so the name comes from the patient record gathered at the counter. Both
    # paths are the same field on the label; only their source differs.
    ctx = request.get("patient_context") or {}
    patient = rx.get("patient") or {}
    patient_name = str(patient.get("name") or ctx.get("name") or "")
    prescriber = rx.get("prescriber") or {}
    warnings = []
    warnings += [str(w) for w in medicine.get("clinical", {}).get("warnings", [])]
    counselling = medicine.get("clinical", {}).get("counselling", [])
    return Label(
        patient_name=patient_name,
        medicine_name=str(medicine.get("generic_name", item.get("written_name", ""))),
        strength=str(medicine.get("strength_text", item.get("strength_text", ""))),
        dosage_form=str(medicine.get("dosage_form", item.get("dosage_form", ""))),
        directions=directions,
        quantity=f"{quantity} {item.get('quantity', {}).get('unit', '')}".strip(),
        date_supplied=date_supplied,
        supplier_name=supplier_name,
        supplier_address=supplier_address,
        prescriber_name=str(prescriber.get("name", "") or ""),
        warnings=warnings,
        counselling_line=str(counselling[0]) if counselling else "",
    )


# ---------------------------------------------------------------------------
# Validation-side helpers used by validate_dispensing.py
# ---------------------------------------------------------------------------

def load_requests() -> dict[str, dict]:
    out = {}
    for p in sorted(DISPENSING_DIR.glob("*.json")):
        doc = json.loads(p.read_text())
        out[str(doc["request_id"])] = doc
    return out
