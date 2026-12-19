extends Node
## DispensingRules — assesses a dispensing request against data, and decides.
##
## What this file is allowed to know
## ---------------------------------
##   * the medicine records (`data/medicines/records`), via MedicineDatabase;
##   * the stock ledger, via InventoryService;
##   * the Ghanaian legal reference (`data/legal/ghana/pharmacy_practice.json`).
##
## It invents nothing. Every legal finding carries the `rule_id` and `citation` of
## the rule it came from, and every clinical finding names the record field it
## read. A check with no data behind it returns `not_checked`, never a pass — the
## difference between "there is no interaction" and "we have no verified
## interaction data" is the difference between a pharmacy and a lookup table.
##
## Order is part of the specification
## ----------------------------------
##   legality -> validity -> clinical -> availability -> decision
##
## A legally invalid prescription is never "clinically reviewed" into an approval.
## When the prescription is invalid, everything downstream is reported as not
## checked: nothing it asks for can be supplied, so nothing it asks for is checked.
##
## Parity
## ------
## `tools/dispensing/dispensing_rules.py` is an independent reference implementation.
## Both implementations have behavioral tests; the constants and category-to-outcome
## table are also checked by `tools/dispensing/test_dispensing.py::check_parity`.

## Emitted after an assessment, so a UI can show the reasoning without polling.
signal assessed(result: Dictionary)

const LEGAL_PATH := "res://data/legal/ghana/pharmacy_practice.json"
const PRESCRIPTION_SHAPE := preload("res://scripts/dispensing/prescription_shape.gd")

## The six outcomes. Ordered least to most severe; the worst category present
## decides, which is why the order is declared here rather than implied.
const OUTCOMES := ["proceed", "alternative_pathway", "request_clarification",
	"contact_prescriber", "refer", "decline"]

## Check category -> outcome when it fails. This table IS the decision policy.
const CATEGORY_OUTCOME := {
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

## Legal classes, least to most restrictive. When a record and a scenario
## declaration disagree, the stricter wins: an unreviewed record must never be
## able to loosen a restriction the scenario author asserted.
const CLASS_ORDER := ["otc", "pharmacy_only", "prescription_only"]

## Checks that become moot when the prescription itself is invalid.
const DOWNSTREAM_AFTER_VALIDITY := [
	["strength_matches_record", "clinical_dose"],
	["form_matches_record", "clinical_dose"],
	["quantity_matches_course", "clinical_dose"],
	["dose_check", "clinical_dose"],
	["allergy_check", "allergy"],
	["contraindication_check", "clinical_contraindication"],
	["interaction_check", "clinical_interaction"],
	["indication_check", "clinical_indication"],
	["stock_check", "availability_stock"],
	["expiry_check", "availability_expiry"],
	["label_requirements", "documentation"],
]

## Assigned by the caller. Neither is created here: a service with a lifetime
## somebody chooses (ADR-004), not an autoload.
var database: Variant = null
var inventory: Variant = null

## Parsed legal reference. Loaded on demand.
var legal: Dictionary = {}
var legal_loaded: bool = false


# --- entry point ------------------------------------------------------------

## Assess one request dictionary (already parsed from JSON).
##
## Returns:
##   outcome    one of OUTCOMES
##   findings   every check, passed or not, with its basis
##   evidence   "complete" | "partial" | "insufficient"
##   supply     medicine_id -> supplyable quantity, or {} when nothing may go out
func assess(request: Dictionary) -> Dictionary:
	var result := {
		"request_id": str(request.get("request_id", "")),
		"findings": [],
		"outcome": "proceed",
		"evidence": "insufficient",
		"supply": {},
	}
	if database == null or inventory == null:
		# A missing service is a scene bug, not a clinical finding. Say so loudly
		# rather than returning an empty assessment that looks like a clean pass.
		push_error("DispensingRules: database/inventory not assigned")
		result["errors"] = ["services not assigned"]
		return result

	var rx: Variant = request.get("prescription")
	var has_rx := rx is Dictionary
	if request.has("prescription") and rx != null and not has_rx:
		_block(result, "rx_structure", "validity",
			"The prescription record is not a structured object.",
			"The request's prescription field must contain a prescription object.")
		return _return_invalid_prescription(result)
	if has_rx and not _prescription_structure_valid(result, rx):
		return _return_invalid_prescription(result)

	_check_legality(result, request, rx if has_rx else {}, has_rx)
	if has_rx:
		_check_prescription_validity(result, rx)
	if has_rx and _validity_failed(result["findings"]):
		return _return_invalid_prescription(result)

	if has_rx:
		for item in rx.get("items", []):
			_check_line(result, request, item)
	else:
		_check_spoken(result, request)

	_resolve(result)
	assessed.emit(result)
	return result


# --- findings ---------------------------------------------------------------

func _add(result: Dictionary, check_id: String, category: String,
		severity: String, passed: bool, detail: String,
		basis: String = "", rule_id: String = "", citation: String = "") -> void:
	(result["findings"] as Array).append({
		"check_id": check_id,
		"category": category,
		"severity": severity,
		"passed": passed,
		"detail": detail,
		"basis": basis,
		"rule_id": rule_id,
		"citation": citation,
	})


func _block(result: Dictionary, check_id: String, category: String,
		detail: String, basis: String = "", rule_id: String = "",
		citation: String = "", severity: String = "blocking") -> void:
	_add(result, check_id, category, severity, false, detail, basis, rule_id,
		citation)


func _pass(result: Dictionary, check_id: String, category: String,
		detail: String, rule_id: String = "", citation: String = "") -> void:
	_add(result, check_id, category, "ok", true, detail, "", rule_id, citation)


func _skip(result: Dictionary, check_id: String, category: String,
		detail: String) -> void:
	_add(result, check_id, category, "not_applicable", true, detail)


## A check with no data behind it. Reported, and deliberately NOT a pass.
func _unresolved(result: Dictionary, check_id: String, category: String,
		detail: String, basis: String = "") -> void:
	_add(result, check_id, category, "not_checked", false, detail, basis)


# --- decision ---------------------------------------------------------------

func _resolve(result: Dictionary) -> void:
	var worst := "proceed"
	for f in result["findings"]:
		if bool(f["passed"]):
			continue
		var sev := str(f["severity"])
		if sev == "not_checked" or sev == "not_applicable":
			continue
		var outcome := str(CATEGORY_OUTCOME.get(str(f["category"]), "decline"))
		if OUTCOMES.find(outcome) > OUTCOMES.find(worst):
			worst = outcome
	result["outcome"] = worst
	result["evidence"] = _evidence(result["findings"])


## How much of the assessment rests on reviewed data. A statement about the
## evidence, not about the decision: declining expired stock is correct on both
## counts even when no clinical text exists to check.
func _evidence(findings: Array) -> String:
	var ran := 0
	var gaps := 0
	for f in findings:
		var sev := str(f["severity"])
		if sev == "not_checked":
			gaps += 1
		elif sev != "not_applicable":
			ran += 1
	if gaps == 0:
		return "complete"
	return "insufficient" if ran == 0 else "partial"


func _validity_failed(findings: Array) -> bool:
	for f in findings:
		if str(f["category"]) == "validity" and not bool(f["passed"]):
			return true
	return false


func _prescription_structure_valid(result: Dictionary, rx: Dictionary) -> bool:
	var error: String = PRESCRIPTION_SHAPE.error_for(rx)
	if error != "":
		_block(result, "rx_structure", "validity", error,
			"Prescription structure must be valid before legality or clinical checks.")
	return error == ""


func _return_invalid_prescription(result: Dictionary) -> Dictionary:
	for pair in DOWNSTREAM_AFTER_VALIDITY:
		_unresolved(result, str(pair[0]), str(pair[1]),
			"Not assessed: the prescription is not valid, so nothing it asks "
			+ "for can be supplied or checked until it is corrected.")
	_resolve(result)
	assessed.emit(result)
	return result


# --- legality ---------------------------------------------------------------

func effective_classification(record: Dictionary, item: Dictionary) -> String:
	var record_class := str(record.get("prescription_classification", "otc"))
	var declared := str(item.get("declared_classification", ""))
	if declared == "" or not CLASS_ORDER.has(declared):
		return record_class
	return declared if CLASS_ORDER.find(declared) > CLASS_ORDER.find(record_class) \
		else record_class


func _check_legality(result: Dictionary, request: Dictionary, rx: Dictionary,
		has_rx: bool) -> void:
	var presented: Dictionary = request.get("presented", {})
	var candidates: Array = []
	if has_rx:
		for item in rx.get("items", []):
			if not item is Dictionary:
				continue
			var line: Dictionary = item
			var mid := str(line.get("medicine_id", ""))
			if mid != "" and database.source_records.has(mid):
				candidates.append([mid, database.source_records[mid], line])
	else:
		var mid := str(presented.get("recognised_as", ""))
		if mid == "":
			var match: Array = resolve_spoken(str(presented.get("requested_item", "")))
			if not match.is_empty():
				mid = str(match[0])
		if mid != "" and database.source_records.has(mid):
			candidates.append([mid, database.source_records[mid], {}])

	if candidates.is_empty():
		_skip(result, "classification_gate", "legality",
			"Nothing identifiable was named, so no classification applies yet.")
		return

	var rule := _rule("LEG_POM_REQUIRES_PRESCRIPTION")
	var legal_context: Dictionary = {}
	var context_value: Variant = request.get("legal_context", {})
	if context_value is Dictionary:
		legal_context = context_value
	var ctx_class := str(legal_context.get("declared_classification", ""))
	for entry in candidates:
		var rec: Dictionary = entry[1]
		var line: Dictionary = entry[2]
		var cls := effective_classification(rec, line)
		if ctx_class != "" and CLASS_ORDER.has(ctx_class):
			if CLASS_ORDER.find(ctx_class) > CLASS_ORDER.find(cls):
				cls = ctx_class
		var label := str(rec.get("generic_name", entry[0]))
		if cls == "prescription_only" and not has_rx:
			_block(result, "pom_without_prescription", "legality",
				"%s is a prescription-only medicine and no prescription was "
				% label + "presented.", str(rule.get("summary", "")),
				str(rule.get("rule_id", "")), str(rule.get("citation", "")))
		elif cls == "prescription_only":
			_pass(result, "pom_without_prescription", "legality",
				"%s is prescription-only and a prescription was presented; its "
				% label + "validity is checked separately.",
				str(rule.get("rule_id", "")), str(rule.get("citation", "")))
		elif cls == "pharmacy_only":
			_pass(result, "classification_gate", "legality",
				"%s is on the pharmacist's list: no prescription is required, but "
				% label + "the supply is still a professional decision.")
		else:
			_pass(result, "classification_gate", "legality",
				"%s is over-the-counter." % label)


# --- prescription validity (Act 857 s.103) ----------------------------------

func _check_prescription_validity(result: Dictionary, rx: Dictionary) -> void:
	var r := _rule("LEG_RX_INDELIBLE_SIGNED_DATED")
	var missing: Array[String] = []
	if not bool(rx.get("indelible", false)):
		missing.append("it is not in indelible writing")
	if not bool(rx.get("signed", false)):
		missing.append("it is not signed")
	if not bool(rx.get("dated", false)):
		missing.append("it is not dated")
	if missing.is_empty():
		_pass(result, "rx_indelible_signed_dated", "validity",
			"The prescription is in indelible writing, signed and dated.",
			str(r.get("rule_id", "")), str(r.get("citation", "")))
	else:
		_block(result, "rx_indelible_signed_dated", "validity",
			"The prescription is not valid: " + ", ".join(missing) + ".",
			str(r.get("summary", "")), str(r.get("rule_id", "")),
			str(r.get("citation", "")))

	var prescriber: Dictionary = rx.get("prescriber", {})
	r = _rule("LEG_RX_PRESCRIBER_IDENTIFIED")
	missing = []
	if str(prescriber.get("name", "")) == "":
		missing.append("the prescriber's name")
	if str(prescriber.get("address", "")) == "":
		missing.append("the prescriber's address")
	var qual := str(prescriber.get("qualification", "unstated"))
	if qual == "" or qual == "unstated":
		missing.append("the prescriber's qualification")
	if missing.is_empty():
		_pass(result, "rx_prescriber_identified", "validity",
			"The prescriber's name, qualification and address are all stated.",
			str(r.get("rule_id", "")), str(r.get("citation", "")))
	else:
		_block(result, "rx_prescriber_identified", "validity",
			"The prescription does not state " + _and_list(missing) + ".",
			str(r.get("summary", "")), str(r.get("rule_id", "")),
			str(r.get("citation", "")))

	var patient: Dictionary = rx.get("patient", {})
	r = _rule("LEG_RX_PATIENT_IDENTIFIED")
	missing = []
	if str(patient.get("name", "")) == "":
		missing.append("the patient's name")
	if str(patient.get("address", "")) == "":
		missing.append("the patient's address")
	if missing.is_empty():
		_pass(result, "rx_patient_identified", "validity",
			"The patient's name and address are stated.",
			str(r.get("rule_id", "")), str(r.get("citation", "")))
	else:
		_block(result, "rx_patient_identified", "validity",
			"The prescription does not state " + _and_list(missing) + ".",
			str(r.get("summary", "")), str(r.get("rule_id", "")),
			str(r.get("citation", "")))

	r = _rule("LEG_RX_AMOUNT_AND_DOSE")
	for item in rx.get("items", []):
		var form := str(item.get("dosage_form", ""))
		if form == "ointment":
			_skip(result, "rx_amount_and_dose", "validity",
				"Line %d: s.103(1)(d) excepts an ointment from the dose "
				% int(item.get("line", 0)) + "requirement.")
			continue
		var has_dose := item.get("dose") is Dictionary
		var has_qty := item.get("quantity") is Dictionary
		if has_dose and has_qty:
			_pass(result, "rx_amount_and_dose", "validity",
				"Line %d: total amount and dose are both stated."
				% int(item.get("line", 0)), str(r.get("rule_id", "")),
				str(r.get("citation", "")))
		else:
			_block(result, "rx_amount_and_dose", "validity",
				"Line %d: the prescription does not state both the total amount "
				% int(item.get("line", 0)) + "and the dose.",
				str(r.get("summary", "")), str(r.get("rule_id", "")),
				str(r.get("citation", "")))

	r = _rule("LEG_RX_NOT_ALREADY_DISPENSED")
	if bool(rx.get("previously_dispensed", false)):
		_block(result, "rx_not_already_dispensed", "validity",
			"The prescription has already been fully dispensed, so it is not valid "
			+ "for a further supply.", str(r.get("summary", "")),
			str(r.get("rule_id", "")), str(r.get("citation", "")))
	else:
		_pass(result, "rx_not_already_dispensed", "validity",
			"The prescription has not previously been dispensed.",
			str(r.get("rule_id", "")), str(r.get("citation", "")))

	_check_endorsement(result, qual, str(rx.get("endorsement", "")))


func _check_endorsement(result: Dictionary, qual: String, endorsement: String) -> void:
	var words := endorsement.strip_edges().to_lower()
	if qual == "dentist":
		var r := _rule("LEG_RX_DENTAL_ENDORSEMENT")
		if words.findn("for dental treatment only") >= 0:
			_pass(result, "rx_dental_endorsement", "validity",
				"The dental endorsement is present.", str(r.get("rule_id", "")),
				str(r.get("citation", "")))
		else:
			_block(result, "rx_dental_endorsement", "validity",
				"The prescription is signed by a dentist but does not bear the "
				+ "words 'for dental treatment only'.", str(r.get("summary", "")),
				str(r.get("rule_id", "")), str(r.get("citation", "")))
	elif qual == "veterinary_surgeon":
		var rv := _rule("LEG_RX_VETERINARY_ENDORSEMENT")
		if words.findn("for animal treatment only") >= 0:
			_pass(result, "rx_veterinary_endorsement", "validity",
				"The veterinary endorsement is present.", str(rv.get("rule_id", "")),
				str(rv.get("citation", "")))
		else:
			_block(result, "rx_veterinary_endorsement", "validity",
				"The prescription is signed by a veterinary surgeon but does not "
				+ "bear the words 'for animal treatment only'.",
				str(rv.get("summary", "")), str(rv.get("rule_id", "")),
				str(rv.get("citation", "")))
	elif qual == "nurse_prescriber":
		# Deliberately neither accepted nor rejected. s.103(1)(a) permits an
		# "approved prescriber" without defining the class; the NHIS list names
		# midwives and nurses in specialised fields as prescribers within that
		# scheme, which is a payer rule and not s.103. Resolving it is not this
		# project's call to make.
		_unresolved(result, "rx_prescriber_authority", "validity",
			"The prescriber is recorded as a nurse prescriber. Act 857 s.103(1)(a) "
			+ "permits an 'approved prescriber' without defining the class, and the "
			+ "NHIS Medicines List names midwives and nurses in specialised fields "
			+ "as prescribers within that scheme. Whether this prescriber is an "
			+ "approved prescriber for this medicine cannot be established from the "
			+ "sources held in this repository.",
			"See open_questions in the legal reference.")


# --- one prescription line --------------------------------------------------

func _check_line(result: Dictionary, request: Dictionary, item: Dictionary) -> void:
	var mid := str(item.get("medicine_id", ""))
	if mid == "" or not database.source_records.has(mid):
		_unresolved(result, "identify_medicine", "documentation",
			"Line %d: '%s' does not match a medicine record, so its identity, "
			% [int(item.get("line", 0)), str(item.get("written_name", ""))]
			+ "strength and classification cannot be checked.")
		return
	var rec: Dictionary = database.source_records[mid]
	_check_strength_and_form(result, item, rec)
	_check_clinical(result, request, item, rec)
	_check_availability(result, rec, str((request.get("presented", {}) as Dictionary)
		.get("batch_id", "")))
	_check_dispensing_requirements(result, item, rec)


func _check_strength_and_form(result: Dictionary, item: Dictionary,
		rec: Dictionary) -> void:
	var line := int(item.get("line", 0))
	var written := _norm(str(item.get("strength_text", "")))
	var actual := _norm(str(rec.get("strength_text", "")))
	if written != "" and actual != "" and written != actual:
		_block(result, "strength_matches_record", "clinical_dose",
			("Line %d: the prescription says %s but the record is %s."
			% [line, written, actual]),
			"Medicine record strength is the only strength this pharmacy can "
			+ "supply; a mismatch is a clarification, not a substitution.")
	else:
		_pass(result, "strength_matches_record", "clinical_dose",
			"Line %d: written strength matches the record." % line)

	var written_form := _norm(str(item.get("dosage_form", "")))
	var actual_form := _norm(str(rec.get("dosage_form", "")))
	if written_form != "" and actual_form != "" and written_form != actual_form:
		_block(result, "form_matches_record", "clinical_dose",
			"Line %d: the prescription says %s but the record is a %s."
			% [line, written_form, actual_form])
	else:
		_pass(result, "form_matches_record", "clinical_dose",
			"Line %d: dosage form matches the record." % line)

	var route := _norm(str(item.get("route", "")))
	var route_value: Variant = rec.get("route", [])
	var routes: Array = []
	if route_value is Array:
		for value in route_value:
			var approved_route := _norm(str(value))
			if approved_route != "":
				routes.append(approved_route)
	if route == "":
		_unresolved(result, "route_is_approved", "clinical_dose",
			"Line %d: no route was supplied, so the medicine's route cannot be checked."
			% line, "The prescription line contains no route evidence.")
	elif routes.is_empty():
		_unresolved(result, "route_is_approved", "clinical_dose",
			"Line %d: the medicine record has no approved-route evidence." % line,
			"Medicine record '%s' has no non-empty route list."
			% str(rec.get("medicine_id", "")))
	elif not routes.has(route):
		_block(result, "route_is_approved", "clinical_dose",
			"Line %d: the route '%s' is not approved for this medicine."
			% [line, route],
			"Approved routes in medicine record '%s': %s."
			% [str(rec.get("medicine_id", "")), str(routes)])
	else:
		_pass(result, "route_is_approved", "clinical_dose",
			"Line %d: route is approved for this medicine." % line)


func _check_clinical(result: Dictionary, request: Dictionary, item: Dictionary,
		rec: Dictionary) -> void:
	var line := int(item.get("line", 0))
	var name := str(rec.get("generic_name", rec.get("medicine_id", "")))
	var ctx: Dictionary = request.get("patient_context", {})
	var verified: Dictionary = rec.get("verification", {})
	var reviewed := (str(verified.get("status", "")) == "clinically_reviewed"
		and bool(verified.get("needs_review", true)) == false
		and str(verified.get("reviewed_by", "")) != "")

	if not reviewed:
		_unresolved(result, "record_review_status", "clinical_contraindication",
			"Line %d: the %s record has not been clinically reviewed, so any "
			% [line, name] + "clinical check against it is a check against draft "
			+ "text.",
			"CLINICAL_CONTENT_SPEC section 5: only a named reviewer may clear a "
			+ "record. This one has none.")

	_check_allergy(result, ctx, name, line)
	_check_contraindication(result, rec, ctx, name, line, reviewed)
	_check_interaction(result, rec, ctx, name, line)
	_check_dose(result, rec, item, line)
	_check_quantity_arithmetic(result, item, line)
	_check_indication(result, rec, request, line)


func _check_allergy(result: Dictionary, ctx: Dictionary, name: String,
		line: int) -> void:
	var asked := bool(ctx.get("allergies_asked", false))
	var allergies: Array = ctx.get("allergies", [])
	if not asked:
		_unresolved(result, "allergy_check", "allergy",
			"Line %d: the allergy question was never put to the patient, so an "
			% line + "allergy to " + name + " cannot be excluded.",
			"Asking is the check. 'Not asked' and 'none known' are different "
			+ "answers and only one of them is safe.")
		return
	if allergies.is_empty():
		_pass(result, "allergy_check", "allergy",
			"Line %d: the patient was asked and reports no allergies." % line)
		return
	for a in allergies:
		var allergy := _norm(str(a))
		if allergy != "" and name.to_lower().find(allergy) >= 0:
			_block(result, "allergy_check", "allergy",
				"Line %d: the patient reports an allergy to %s, which is %s."
				% [line, str(a), name],
				"A recorded patient allergy to the medicine being supplied.")
			return
	_pass(result, "allergy_check", "allergy",
		"Line %d: the patient was asked and reports no allergy to %s."
		% [line, name])


func _check_contraindication(result: Dictionary, rec: Dictionary, ctx: Dictionary,
		name: String, line: int, reviewed: bool) -> void:
	var clinical: Dictionary = rec.get("clinical", {})
	var contras: Array = clinical.get("contraindications", [])
	var conditions: Array = ctx.get("conditions", [])
	if contras.is_empty():
		var why := "The record is reviewed but lists no contraindications."
		if not reviewed:
			why = "Only a clinically reviewed record may be relied on; this one is not."
		_unresolved(result, "contraindication_check", "clinical_contraindication",
			"Line %d: the %s record carries no contraindication list, so a "
			% [line, name] + "contraindication cannot be excluded.", why)
		return
	for c in contras:
		for cond in conditions:
			if str(c).to_lower().find(_norm(str(cond))) >= 0:
				_block(result, "contraindication_check",
					"clinical_contraindication",
					"Line %d: %s is contraindicated — %s." % [line, name, str(c)],
					"Medicine record contraindications.")
				return
	_pass(result, "contraindication_check", "clinical_contraindication",
		"Line %d: no recorded contraindication applies." % line)


func _check_interaction(result: Dictionary, rec: Dictionary, ctx: Dictionary,
		name: String, line: int) -> void:
	if not bool(ctx.get("current_medicines_asked", false)):
		_unresolved(result, "interaction_check", "clinical_interaction",
			"Line %d: the patient's current medicines were not asked about, so an "
			% line + "interaction with " + name + " cannot be excluded.",
			"An interaction check without a medicine list is not a check.")
		return
	var others: Array = ctx.get("current_medicines", [])
	var interactions: Array = rec.get("clinical", {}).get("interactions", [])
	var matched: Array = []
	for ix in interactions:
		var partner := _norm(str(ix.get("with_medicine", "")))
		for o in others:
			var other := _norm(str(o))
			if partner == other or other.find(partner) >= 0:
				matched.append(ix)
				break
	if matched.is_empty():
		if interactions.is_empty():
			_unresolved(result, "interaction_check", "clinical_interaction",
				"Line %d: the %s record lists no verified interactions, so an "
				% [line, name] + "interaction cannot be excluded. That is not the "
				+ "same as 'no interaction exists'.",
				"CLINICAL_CONTENT_SPEC section 2.1 requires interactions from a "
				+ "named source; none is entered for this record.")
		else:
			_pass(result, "interaction_check", "clinical_interaction",
				"Line %d: no recorded interaction with the patient's medicines."
				% line)
		return
	var worst: Dictionary = matched[0]
	for ix in matched:
		if _severity_rank(str(ix.get("severity", ""))) > \
				_severity_rank(str(worst.get("severity", ""))):
			worst = ix
	var category := "clinical_contraindication" \
		if str(worst.get("severity", "")) == "contraindicated" \
		else "clinical_interaction"
	var source: Dictionary = worst.get("source", {})
	_block(result, "interaction_check", category,
		("Line %d: %s with %s — %s: %s Management: %s"
		% [line, name, str(worst.get("with_medicine", "")),
			str(worst.get("severity", "")), str(worst.get("effect", "")),
			str(worst.get("management", ""))]),
		str(source.get("citation", "")), "", str(source.get("citation", "")))


func _check_dose(result: Dictionary, rec: Dictionary, item: Dictionary,
		line: int) -> void:
	var rules: Array = []
	for r in rec.get("dose_rules", []):
		if _norm(str(r.get("route", ""))) == _norm(str(item.get("route", ""))):
			rules.append(r)
	if rules.is_empty():
		_unresolved(result, "dose_check", "clinical_dose",
			"Line %d: no approved dose rule exists for %s by %s route, so the "
			% [line, str(rec.get("generic_name", "")), str(item.get("route", ""))]
			+ "prescribed dose cannot be checked against an authoritative source.",
			"No dose has been clinically reviewed in this repository. The engine "
			+ "will not invent one to have something to check against.")
		return
	var rule: Dictionary = rules[0]
	var source: Dictionary = rule.get("source", {})
	for pair in _evaluate_dose(rule, item):
		if bool(pair[0]):
			_pass(result, "dose_check", "clinical_dose",
				"Line %d: %s" % [line, str(pair[1])],
				str(source.get("citation", "")), str(source.get("citation", "")))
		else:
			_block(result, "dose_check", "clinical_dose",
				"Line %d: %s" % [line, str(pair[1])],
				str(source.get("citation", "")), "",
				str(source.get("citation", "")))


func _evaluate_dose(rule: Dictionary, item: Dictionary) -> Array:
	var out: Array = []
	var dose: Dictionary = item.get("dose", {})
	var rule_dose: Dictionary = rule.get("dose", {})
	var prescribed := float(dose.get("amount", 0.0))
	var unit := str(dose.get("unit", ""))
	if str(rule_dose.get("unit", "")) != unit:
		out.append([false, "dose is written in %s but the approved rule is in %s; "
			% [unit, str(rule_dose.get("unit", ""))]
			+ "the comparison cannot be made without converting the unit"])
	elif not is_equal_approx(prescribed, float(rule_dose.get("amount", 0.0))):
		out.append([false, ("%s %s per dose does not match the approved %s %s"
			% [prescribed, unit, str(rule_dose.get("amount", "")),
				str(rule_dose.get("unit", ""))])])
	else:
		out.append([true, "%s %s per dose matches the approved dose"
			% [prescribed, unit]])

	var freq := float(item.get("frequency", {}).get("times_per_day", 0.0))
	var rule_freq := float(rule.get("frequency", {}).get("times_per_day", 0.0))
	if not is_equal_approx(freq, rule_freq):
		out.append([false, ("%s times a day does not match the approved %s"
			% [freq, rule_freq])])
	else:
		out.append([true, "frequency matches the approved %s per day" % rule_freq])

	var max_daily: Variant = rule.get("max_daily")
	if max_daily is Dictionary and str(max_daily.get("unit", "")) == unit:
		var total := prescribed * freq
		if total > float(max_daily.get("amount", 0.0)):
			out.append([false, ("%s %s a day exceeds the approved maximum of %s %s"
				% [total, unit, str(max_daily.get("amount", "")),
					str(max_daily.get("unit", ""))])])
		else:
			out.append([true, "%s %s a day is within the approved maximum"
				% [total, unit]])
	return out


func _check_quantity_arithmetic(result: Dictionary, item: Dictionary,
		line: int) -> void:
	## Pure arithmetic: dose x frequency x duration against the quantity written.
	## This needs no clinical authority, which is why it can be enforced on an
	## unreviewed record while the dose check cannot.
	var qty: Dictionary = item.get("quantity", {})
	var dose: Dictionary = item.get("dose", {})
	var amount := float(dose.get("amount", 0.0))
	var freq := float(item.get("frequency", {}).get("times_per_day", 0.0))
	var days := int(item.get("duration", {}).get("days", 0))
	var written := int(qty.get("value", 0))
	if written <= 0 or amount <= 0.0 or freq <= 0.0 or days <= 0:
		_skip(result, "quantity_matches_course", "clinical_dose",
			"Line %d: dose, frequency, duration or quantity is not stated, so the "
			% line + "course cannot be totalled.")
		return
	var needed := amount * freq * float(days)
	if not is_equal_approx(needed, float(written)):
		_block(result, "quantity_matches_course", "clinical_dose",
			("Line %d: the prescription is written as %s %s %s times a day for %d "
			+ "days, which needs %s %s, but the quantity written is %d %s. The "
			+ "pharmacist cannot know which figure the prescriber intended.")
			% [line, amount, str(dose.get("unit", "")), freq, days, needed,
				str(qty.get("unit", "")), written, str(qty.get("unit", ""))],
			"Arithmetic on the prescription's own dose, frequency, duration and "
			+ "quantity — no clinical judgement involved.")
	else:
		_pass(result, "quantity_matches_course", "clinical_dose",
			"Line %d: %d %s is exactly the %s needed for the written course."
			% [line, written, str(qty.get("unit", "")), needed])


func _check_indication(result: Dictionary, rec: Dictionary, _request: Dictionary,
		line: int) -> void:
	var indications: Array = rec.get("clinical", {}).get("indications", [])
	if indications.is_empty():
		_unresolved(result, "indication_check", "clinical_indication",
			"Line %d: the record lists no indications, so whether this supply is "
			% line + "indicated cannot be established.",
			"An unreviewed record cannot justify a supply.")
		return
	_pass(result, "indication_check", "clinical_indication",
		"Line %d: indicated for: %s. The stated complaint was matched by the "
		% [line, "; ".join(indications)]
		+ "pharmacist, not by the engine.",
		"", "")


# --- availability -----------------------------------------------------------

func _check_availability(result: Dictionary, rec: Dictionary,
		batch_id: String) -> void:
	var mid := str(rec.get("medicine_id", ""))
	var name := str(rec.get("generic_name", mid))
	if batch_id != "":
		_check_named_batch(result, name, mid, batch_id)
		return
	var usable: int = inventory.total_for(mid)
	var report: Dictionary = inventory.expiry_report(inventory.today)
	var expired := _expired_units(report, mid)
	if usable <= 0 and expired > 0:
		_block(result, "expiry_check", "availability_expiry",
			"%s: the only stock (%d units) has expired. Nothing may be supplied."
			% [name, expired],
			"An expired batch is not medicine. InventoryService excludes expired "
			+ "stock from availability.")
	elif usable <= 0:
		_block(result, "stock_check", "availability_stock",
			"%s: no stock on the shelf." % name,
			"Stock is derived from data/inventory/ledger.json.")
	else:
		_pass(result, "stock_check", "availability_stock",
			"%s: %d usable units in stock." % [name, usable])
		if expired > 0:
			_pass(result, "expiry_check", "availability_expiry",
				"%s: %d expired units present and excluded from the usable count."
				% [name, expired])
		else:
			_pass(result, "expiry_check", "availability_expiry",
				"%s: no expired stock present." % name)


## A patient pointing at a specific pack is the ordinary counter situation: the box
## in front of them may be the expired one even though an in-date batch exists in
## the back. Availability is asked about *that pack*.
func _check_named_batch(result: Dictionary, name: String, mid: String,
		batch_id: String) -> void:
	var batch: Variant = inventory.batches.get(batch_id)
	if batch == null:
		_block(result, "expiry_check", "availability_expiry",
			"%s: batch %s is not in the ledger." % [name, batch_id],
			"A batch that cannot be found cannot be checked.")
		return
	var expiry := str(batch.get("expiry", ""))
	if inventory.expiry_passed(expiry, inventory.today):
		_block(result, "expiry_check", "availability_expiry",
			"%s: the batch on the shelf (%s) expired %s. It may not be supplied, "
			% [name, batch_id, expiry] + "whatever else is in the back.",
			"An expired batch is not medicine. InventoryService excludes expired "
			+ "stock from availability.")
	else:
		_pass(result, "expiry_check", "availability_expiry",
			"%s: batch %s expires %s and is usable." % [name, batch_id, expiry])
	var usable: int = inventory.total_for(mid)
	if usable > 0:
		_pass(result, "stock_check", "availability_stock",
			"%s: %d usable units exist elsewhere in stock." % [name, usable])
	else:
		_block(result, "stock_check", "availability_stock",
			"%s: no usable stock remains." % name,
			"Stock is derived from data/inventory/ledger.json.")


# --- spoken (over-the-counter) requests -------------------------------------

func _check_spoken(result: Dictionary, request: Dictionary) -> void:
	var presented: Dictionary = request.get("presented", {})
	var requested := str(presented.get("requested_item", ""))
	var recognised := str(presented.get("recognised_as", ""))
	if requested == "":
		_unresolved(result, "identify_medicine", "documentation",
			"No prescription and no item named, so there is nothing to identify.")
		return
	if recognised == "":
		var match: Array = resolve_spoken(requested)
		if match.is_empty():
			_block(result, "identify_medicine", "documentation",
				"'%s' does not match any medicine in the database." % requested,
				"Refusing to guess an identity is the only safe behaviour; a wrong "
				+ "match would dispense the wrong medicine.")
			return
		recognised = str(match[0])
	var rec: Dictionary = database.source_records[recognised]
	# An over-the-counter supply needs the clinical checks MORE than a prescribed
	# one, not less: nobody else has looked at it.
	var pseudo := {
		"line": 1,
		"medicine_id": recognised,
		"written_name": requested,
		"strength_text": str(rec.get("strength_text", "")),
		"dosage_form": str(rec.get("dosage_form", "")),
		"route": str((rec.get("route", [""]) as Array)[0]),
	}
	_check_clinical(result, request, pseudo, rec)
	_check_dispensing_requirements(result, pseudo, rec)
	_check_availability(result, rec, str(presented.get("batch_id", "")))
	_check_shortfall(result, presented.get("requested_quantity"),
		inventory.total_for(recognised), str(rec.get("generic_name", "")))


## "Some, but not enough" is its own answer. The counter distinguishes three
## states: all of it, part of it, none of it — and part of it needs different
## advice from none of it.
func _check_shortfall(result: Dictionary, requested_qty: Variant,
		available: int, label: String) -> void:
	if not (requested_qty is Dictionary):
		return
	var want := int(requested_qty.get("value", 0))
	if want <= 0:
		return
	if available >= want:
		_pass(result, "stock_sufficient", "availability_stock",
			"%s: %d usable units cover the %d requested." % [label, available, want])
		return
	_block(result, "stock_sufficient", "availability_stock",
		("%s: %d usable units available against %d requested. The patient can be "
		+ "given what is there or told where to get the rest, but not told the "
		+ "request has been met.") % [label, available, want],
		"Stock derived from data/inventory/ledger.json.", "", "",
		"major")


# --- documentation ----------------------------------------------------------

func _check_dispensing_requirements(result: Dictionary, item: Dictionary,
		rec: Dictionary) -> void:
	var cls := effective_classification(rec, item)
	var line := int(item.get("line", 0))
	if cls == "otc":
		_skip(result, "label_requirements", "documentation",
			"Line %d: s.97 label requirements attach to prescription medicines; "
			% line + "this is over-the-counter. A label is still prepared by the "
			+ "workflow, but it is not a statutory check.")
		return
	_unresolved(result, "label_requirements", "documentation",
		"Line %d: a label must be prepared and attached before supply (Act 857 "
		% line + "s.97(c)). The workflow records label preparation separately; this "
		+ "check cannot pass until a label exists.")


# --- helpers ----------------------------------------------------------------

## Match a spoken request to a medicine id. Exact id, then exact generic name,
## then a brand name, then whole-word containment. No fuzzy matching: a near-miss
## on a medicine name is how the wrong thing gets dispensed.
func resolve_spoken(text: String) -> Array:
	var t := _norm(text)
	if t == "":
		return []
	if database.source_records.has(t):
		return [t, database.source_records[t]]
	for mid in database.source_records.keys():
		var rec: Dictionary = database.source_records[mid]
		if _norm(str(rec.get("generic_name", ""))) == t:
			return [mid, rec]
	for mid in database.source_records.keys():
		var rec: Dictionary = database.source_records[mid]
		for brand in rec.get("brand_names", []):
			if _norm(str(brand)) == t:
				return [mid, rec]
	var best: Array = []
	var best_len := 0
	for mid in database.source_records.keys():
		var rec: Dictionary = database.source_records[mid]
		var generic := _norm(str(rec.get("generic_name", "")))
		if generic != "" and (" " + t + " ").find(" " + generic + " ") >= 0:
			if generic.length() > best_len:
				best = [mid, rec]
				best_len = generic.length()
	return best


func _rule(rule_id: String) -> Dictionary:
	_ensure_legal()
	for r in legal.get("rules", []):
		if str(r.get("rule_id", "")) == rule_id:
			return r
	return {}


## The legal reference as parsed, for callers that need the delegated particulars
## (the label field list) rather than the checks. Public because a UI has to ask
## *somewhere*, and a second parse of the same file in a second place is how two
## copies of a legal list start disagreeing.
func legal_document() -> Dictionary:
	_ensure_legal()
	return legal


func _ensure_legal() -> void:
	if legal_loaded:
		return
	legal_loaded = true
	var text := FileAccess.get_file_as_string(LEGAL_PATH)
	if text == "":
		push_error("DispensingRules: cannot read %s" % LEGAL_PATH)
		return
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		legal = parsed
	else:
		push_error("DispensingRules: %s is not a JSON object" % LEGAL_PATH)


func _expired_units(report: Dictionary, medicine_id: String) -> int:
	var total := 0
	for entry in report.get("expired", []):
		if str(entry.get("medicine_id", "")) == medicine_id:
			total += int(entry.get("quantity", 0))
	return total


func _severity_rank(severity: String) -> int:
	var order := ["minor", "moderate", "major", "contraindicated"]
	return order.find(severity)


func _norm(text: String) -> String:
	return " ".join(text.to_lower().split())


func _and_list(items: Array[String]) -> String:
	if items.size() == 1:
		return items[0]
	var head := items.slice(0, items.size() - 1)
	return ", ".join(head) + " and " + items[items.size() - 1]
