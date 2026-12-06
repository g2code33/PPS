extends Node
## DispensingWorkflow — the sixteen-step encounter, as a phase machine.
##
## Why a state machine and not a menu
## ----------------------------------
## The thing being taught is *sequence*. A label prepared before the medicine is
## selected, or a handover before a final check, is the same class of error as
## dispensing the wrong drug. A workflow that lets the student do the steps in any
## order cannot teach order, so each step refuses to run out of turn and says which
## step it expected.
##
## What it does not do
## -------------------
##   * It does not score. The final assessment is excluded from this phase.
##   * It does not deduct stock. `InventoryService` is the only thing that may,
##     because stock is a ledger and a second writer is a second truth.
##   * It does not decide. `DispensingRules` assesses; the student decides; this
##     records both so the debrief can compare them.
##
## The audit trail
## ---------------
## Every entry is append-only and has a kind: step, decision, stock, error, label,
## counselling. A correction is a further entry, never an edit. That is what makes
## the record usable for assessment: "what was done, in what order, and by whom" is
## answerable without reconstructing it from a score.

signal step_completed(step_id: String, next_step: String)
signal decision_made(decision: String, engine_recommendation: String)
signal problem_raised(kind: String, detail: String)

## The sixteen steps, with the GDD WF- id each maps to. Data, not code, so a step
## can be re-pointed without touching the machine.
const STEPS := [
	{"id": "DS-01", "wf": "WF-01", "label": "Patient approaches the counter"},
	{"id": "DS-02", "wf": "WF-02", "label": "Receive the request or prescription"},
	{"id": "DS-03", "wf": "WF-03", "label": "Identify the medicine or requested service"},
	{"id": "DS-04", "wf": "WF-04", "label": "Gather relevant patient information"},
	{"id": "DS-05", "wf": "WF-05", "label": "Assess the prescription or request"},
	{"id": "DS-06", "wf": "WF-10", "label": "Check medicine availability"},
	{"id": "DS-07", "wf": "WF-06", "label": "Perform clinical and legal checks"},
	{"id": "DS-08", "wf": "WF-07", "label": "Make the decision"},
	{"id": "DS-09", "wf": "WF-08", "label": "Select the medicine"},
	{"id": "DS-10", "wf": "WF-09", "label": "Confirm quantity and directions"},
	{"id": "DS-11", "wf": "WF-10", "label": "Prepare the label or dispensing information"},
	{"id": "DS-12", "wf": "WF-10", "label": "Final check"},
	{"id": "DS-13", "wf": "WF-11", "label": "Provide counselling"},
	{"id": "DS-14", "wf": "WF-10", "label": "Hand over the medicine"},
	{"id": "DS-15", "wf": "WF-12", "label": "Update inventory"},
	{"id": "DS-16", "wf": "WF-12", "label": "Record the transaction"},
]

## Steps a 'proceed' encounter must actually complete before it can be closed.
const REQUIRED_FOR_PROCEED := ["DS-02", "DS-03", "DS-04", "DS-05", "DS-06",
	"DS-07", "DS-08", "DS-09", "DS-10", "DS-11", "DS-12", "DS-13", "DS-14",
	"DS-15", "DS-16"]

## What each outcome means for the pathway.
const OUTCOME_PATH := {
	"proceed": "dispense",
	"request_clarification": "query",
	"contact_prescriber": "query",
	"alternative_pathway": "alternative",
	"refer": "refer",
	"decline": "decline",
}

## The brief's §10 restriction, carried in the record itself rather than relied on
## from a document nobody reads.
const DISCLAIMER := ("This is an educational simulation. It is not a pharmacy "
	+ "system, it does not replace professional supervision, and passing a case in "
	+ "it is not evidence of competence or of legal compliance. Every patient, "
	+ "prescriber and prescription in it is fictional. Legal content is quoted from "
	+ "named Ghanaian sources and recorded with its citations; it has not been "
	+ "reviewed by a lawyer.")

## The request being dispensed (parsed JSON).
var request: Dictionary = {}
## The assessment from DispensingRules.assess().
var assessment: Dictionary = {}
## Which step the workflow expects next.
var current: String = "DS-02"
var completed: Array[String] = []
var decision: String = ""
var finished: bool = false

## The label, once prepared. A Dictionary rather than a class so it serialises
## straight into the audit record.
var label: Dictionary = {}
var counselled: Array[String] = []
var dispensed: Array[Dictionary] = []
var entries: Array[Dictionary] = []
var now: String = ""

var _seq: int = 0


func begin(req: Dictionary, assessed: Dictionary, at: String = "") -> void:
	request = req
	assessment = assessed
	now = at if at != "" else Time.get_datetime_string_from_system()
	current = "DS-02"
	completed.clear()
	entries.clear()
	counselled.clear()
	dispensed.clear()
	label = {}
	decision = ""
	finished = false
	_seq = 0


# --- plumbing ---------------------------------------------------------------

func _record(kind: String, action: String, detail: String = "",
		medicine_id: String = "", quantity: int = 0, delta: int = 0,
		rule_id: String = "", citation: String = "") -> void:
	_seq += 1
	var entry := {
		"seq": _seq,
		"at": now,
		"kind": kind,
		"action": action,
		"actor": "student",
		"step": current,
	}
	if detail != "":
		entry["detail"] = detail
	if medicine_id != "":
		entry["medicine_id"] = medicine_id
	if quantity != 0:
		entry["quantity"] = quantity
	if delta != 0:
		entry["amount"] = delta
	if rule_id != "":
		entry["rule_id"] = rule_id
	if citation != "":
		entry["citation"] = citation
	entries.append(entry)


func _expect(step: String) -> String:
	if current != step:
		return "expected %s, not %s" % [current, step]
	return ""


func _complete(step: String) -> void:
	if not completed.has(step):
		completed.append(step)
	var index := _step_index(step)
	current = "DONE" if index < 0 or index + 1 >= STEPS.size() \
		else str(STEPS[index + 1]["id"])
	step_completed.emit(step, current)


func _step_index(step_id: String) -> int:
	for i in STEPS.size():
		if str(STEPS[i]["id"]) == step_id:
			return i
	return -1


func step_label(step_id: String) -> String:
	for s in STEPS:
		if str(s["id"]) == step_id:
			return str(s["label"])
	return ""


# --- the steps --------------------------------------------------------------

## DS-02. Take the request. Nothing is assessed yet.
func receive(words: String = "") -> String:
	var err := _expect("DS-02")
	if err != "":
		return err
	_record("step", "request_received",
		words if words != "" else str(request.get("presented", {}).get("words", "")))
	_complete("DS-02")
	return ""


## DS-03. Identify the medicine or the service being asked for.
##
## Identification is not selection: naming what the patient asked for is not the
## same as deciding it is right for them.
func identify(service: String = "") -> String:
	var err := _expect("DS-03")
	if err != "":
		return err
	if service != "":
		_record("step", "service_identified", service)
	else:
		var rx: Variant = request.get("prescription")
		if rx is Dictionary:
			var names := PackedStringArray()
			for item in rx.get("items", []):
				names.append(str(item.get("written_name", "")))
			_record("step", "medicine_identified", "; ".join(names))
		else:
			_record("step", "medicine_identified",
				str(request.get("presented", {}).get("requested_item", "")))
	_complete("DS-03")
	return ""


## DS-04. Record what was gathered from the consultation. A list, not a summary:
## "the pharmacist gathered information" is not an auditable statement.
func gather(facts: PackedStringArray) -> String:
	var err := _expect("DS-04")
	if err != "":
		return err
	_record("step", "patient_information_gathered",
		", ".join(facts) if facts.size() > 0 else "nothing recorded")
	_complete("DS-04")
	return ""


## DS-05. Record every finding the assessment produced, one entry each.
func assess_request() -> String:
	var err := _expect("DS-05")
	if err != "":
		return err
	for f in assessment.get("findings", []):
		if bool(f.get("passed", false)):
			continue
		var severity := str(f.get("severity", ""))
		var action := "check_not_passed"
		if severity == "not_checked":
			action = "check_not_run"
		_record("error", action, str(f.get("detail", "")),
			"", 0, 0, str(f.get("rule_id", "")), str(f.get("citation", "")))
	_complete("DS-05")
	return ""


func check_availability() -> String:
	var err := _expect("DS-06")
	if err != "":
		return err
	_record("step", "availability_checked",
		"%d findings considered" % (assessment.get("findings", []) as Array).size())
	_complete("DS-06")
	return ""


func run_checks() -> String:
	var err := _expect("DS-07")
	if err != "":
		return err
	_record("step", "clinical_and_legal_checks",
		"evidence: %s" % str(assessment.get("evidence", "")))
	_complete("DS-07")
	return ""


## DS-08. The student decides; the engine's own recommendation is recorded beside
## it so a debrief can compare the two.
##
## The student is not prevented from choosing wrongly. A simulation that refuses a
## wrong answer teaches nothing about what happens when someone gets it wrong, and
## the assessment phase — which is excluded from this work — is where that is
## judged.
func decide(outcome: String, reason: String = "") -> String:
	var err := _expect("DS-08")
	if err != "":
		return err
	decision = outcome
	_record("decision", "decision_made",
		"%s: %s" % [outcome, reason if reason != "" else "no reason recorded"])
	_record("decision", "engine_recommendation", str(assessment.get("outcome", "")))
	_complete("DS-08")
	decision_made.emit(decision, str(assessment.get("outcome", "")))
	if outcome != "proceed":
		current = "STOPPED"
	return ""


func select(medicine_id: String, reason: String = "") -> String:
	var err := _expect("DS-09")
	if err != "":
		return err
	if decision != "proceed":
		return "cannot select a medicine when the decision was not to proceed"
	_record("step", "medicine_selected", reason, medicine_id)
	_complete("DS-09")
	return ""


func confirm(quantity: int, unit: String, directions: String) -> String:
	var err := _expect("DS-10")
	if err != "":
		return err
	if quantity <= 0:
		return "quantity must be positive"
	_record("step", "quantity_and_directions_confirmed",
		"%d %s; %s" % [quantity, unit, directions], "", quantity)
	_complete("DS-10")
	return ""


## DS-11. A label is checked before it can be used. `label_fields` comes from the
## legal reference, so the required set is data rather than a list in this file.
func prepare_label(candidate: Dictionary, required_fields: PackedStringArray) -> String:
	var err := _expect("DS-11")
	if err != "":
		return err
	var missing := PackedStringArray()
	for field in required_fields:
		if str(candidate.get(field, "")).strip_edges() == "":
			missing.append(str(field))
	if missing.size() > 0:
		for m in missing:
			_record("error", "label_invalid", "missing required field '%s'" % m)
		problem_raised.emit("label_invalid", "missing: %s" % ", ".join(missing))
		return "missing required fields: %s" % ", ".join(missing)
	label = candidate.duplicate(true)
	_record("label", "label_prepared", " | ".join(render_label(label).slice(0, 6)))
	_complete("DS-11")
	return ""


## DS-12. The four things a final check exists to catch. A double-check that
## permits blanks is a formality, so a missing field is a failure, not a skip.
func final_check(confirmed: Dictionary) -> String:
	var err := _expect("DS-12")
	if err != "":
		return err
	if label.is_empty():
		return "cannot run a final check without a label"
	var missing := PackedStringArray()
	for key in ["medicine", "strength", "quantity", "patient"]:
		if str(confirmed.get(key, "")).strip_edges() == "":
			missing.append(key)
	if missing.size() > 0:
		for m in missing:
			_record("error", "final_check_incomplete", "'%s' was not checked" % m)
		problem_raised.emit("final_check_incomplete", ", ".join(missing))
		return "final check missing: %s" % ", ".join(missing)
	var mismatches := PackedStringArray()
	if str(confirmed.get("strength", "")).strip_edges() \
			!= str(label.get("strength", "")).strip_edges():
		mismatches.append("strength on the pack does not match the label")
	if str(confirmed.get("quantity", "")).strip_edges() \
			!= str(label.get("quantity", "")).strip_edges():
		mismatches.append("quantity on the pack does not match the label")
	if str(confirmed.get("patient", "")).strip_edges() \
			!= str(label.get("patient_name", "")).strip_edges():
		mismatches.append("the pack is not for the patient in front of you")
	if mismatches.size() > 0:
		for m in mismatches:
			_record("error", "final_check_failed", m)
		problem_raised.emit("final_check_failed", "; ".join(mismatches))
		return "; ".join(mismatches)
	_record("step", "final_check_passed",
		"medicine, strength, quantity and patient all confirmed")
	_complete("DS-12")
	return ""


## DS-13. Counselling, point by point. Anything the case requires and the student
## did not say is recorded as a miss.
func counsel(points: PackedStringArray) -> String:
	var err := _expect("DS-13")
	if err != "":
		return err
	var required: Array = request.get("expected", {}).get("counselling_points", [])
	var missed := PackedStringArray()
	for r in required:
		if not points.has(str(r)):
			missed.append(str(r))
	counselled = Array(points)
	for p in points:
		_record("counselling", "counselling_given", str(p))
	for m in missed:
		_record("error", "counselling_missed", str(m))
	_complete("DS-13")
	return "" if missed.is_empty() else "counselling did not cover: %s" % ", ".join(missed)


## DS-14. Refuses anything but a lawful 'proceed'.
func hand_over(quantity: int, medicine_id: String) -> String:
	var err := _expect("DS-14")
	if err != "":
		return err
	if decision != "proceed":
		return "the decision was not to proceed, so nothing may be handed over"
	if label.is_empty():
		return "no label was prepared"
	_record("step", "medicine_handed_over", "", medicine_id, quantity)
	dispensed.append({"medicine_id": medicine_id, "quantity": quantity})
	_complete("DS-14")
	return ""


## DS-15. Records the movement the caller actually made. The workflow does not
## move stock; it records that the inventory service did.
func update_inventory(movement: Dictionary) -> String:
	var err := _expect("DS-15")
	if err != "":
		return err
	if movement.is_empty() or str(movement.get("movement_id", "")) == "":
		_record("error", "inventory_not_updated",
			"no movement was recorded by the inventory service")
		return "no stock movement was recorded"
	_record("stock", "stock_deducted",
		"%s: %s" % [str(movement.get("movement_id", "")),
			str(movement.get("reason", ""))],
		str(movement.get("batch_id", "")), 0, int(movement.get("delta", 0)))
	_complete("DS-15")
	return ""


func record_transaction(reference: String = "") -> String:
	var err := _expect("DS-16")
	if err != "":
		return err
	_record("step", "transaction_recorded",
		reference if reference != "" else "no external reference")
	_complete("DS-16")
	finished = true
	return ""


# --- closing ----------------------------------------------------------------

## Close the encounter and produce the audit record.
##
## `complete` means the pathway reached its end, not that it was correct. A student
## who correctly declined has a complete encounter; a student who dispensed the
## wrong medicine also has one. Judging the second is the assessment phase's job,
## which is excluded here.
func finish() -> Dictionary:
	var problems := PackedStringArray()
	if current != "DONE" and current != "STOPPED":
		problems.append("workflow stopped mid-step at %s" % current)
	if decision == "proceed":
		var missing := PackedStringArray()
		for s in REQUIRED_FOR_PROCEED:
			if not completed.has(s):
				missing.append(s)
		if missing.size() > 0:
			problems.append("proceed pathway did not complete: %s"
				% ", ".join(missing))
	if decision != "" and decision != "proceed" and dispensed.size() > 0:
		problems.append("something was dispensed on a non-proceed decision")
	var errors: Array[Dictionary] = []
	for e in entries:
		if str(e.get("kind", "")) == "error":
			errors.append(e)
	return {
		"request_id": str(request.get("request_id", "")),
		"decision": decision,
		"engine_recommendation": str(assessment.get("outcome", "")),
		"agreement": decision == str(assessment.get("outcome", "")),
		"pathway": str(OUTCOME_PATH.get(decision, "unknown")),
		"evidence": str(assessment.get("evidence", "")),
		"steps_completed": completed.duplicate(),
		"steps_missing": _missing_for_proceed(),
		"label": label.duplicate(true),
		"label_lines": render_label(label) if not label.is_empty() else [],
		"dispensed": dispensed.duplicate(true),
		"counselling": counselled.duplicate(),
		"audit": entries.duplicate(true),
		"errors": errors,
		"complete": problems.is_empty(),
		"problems": problems,
		"disclaimer": DISCLAIMER,
	}


func _missing_for_proceed() -> Array[String]:
	var out: Array[String] = []
	for s in REQUIRED_FOR_PROCEED:
		if not completed.has(s):
			out.append(s)
	return out


## The printed label, in the order a person reads it. A label is not a
## prescription, and says so on its face.
func render_label(lab: Dictionary) -> PackedStringArray:
	var lines := PackedStringArray()
	lines.append("PPS COMMUNITY PHARMACY (educational simulation)")
	lines.append("==============================================")
	lines.append("Patient:     %s" % str(lab.get("patient_name", "")))
	if str(lab.get("prescriber_name", "")) != "":
		lines.append("Prescriber:  %s" % str(lab.get("prescriber_name", "")))
	lines.append("Medicine:    %s %s %s" % [str(lab.get("medicine_name", "")),
		str(lab.get("strength", "")), str(lab.get("dosage_form", ""))])
	lines.append("Directions:  %s" % str(lab.get("directions", "")))
	lines.append("Quantity:    %s" % str(lab.get("quantity", "")))
	if str(lab.get("batch_number", "")) != "":
		lines.append("Batch:       %s" % str(lab.get("batch_number", "")))
	if str(lab.get("expiry", "")) != "":
		lines.append("Expiry:      %s" % str(lab.get("expiry", "")))
	for w in lab.get("warnings", []):
		lines.append("Warning:     %s" % str(w))
	if str(lab.get("counselling_line", "")) != "":
		lines.append("Advice:      %s" % str(lab.get("counselling_line", "")))
	lines.append("Supplied:    %s" % str(lab.get("date_supplied", "")))
	lines.append("By:          %s, %s" % [str(lab.get("supplier_name", "")),
		str(lab.get("supplier_address", ""))])
	lines.append("----------------------------------------------")
	lines.append("Not a prescription. Educational use only.")
	return lines


## What the student should do next, for a UI panel. Never a score.
func guidance() -> Dictionary:
	if current == "STOPPED":
		return {
			"step": "STOPPED",
			"label": "The encounter is closed at the decision.",
			"pathway": str(OUTCOME_PATH.get(decision, "unknown")),
			"next": "Record the transaction and finish.",
		}
	if current == "DONE":
		return {"step": "DONE", "label": "All steps complete.", "next": "Finish."}
	return {"step": current, "label": step_label(current),
		"next": "Complete %s before continuing." % current}
