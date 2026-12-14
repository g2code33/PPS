extends SceneTree
## GDScript-side tests for the dispensing engine and workflow.
##
## The setup is deferred until the SceneTree is ready so the medicine and inventory
## services load their JSON data before the rules are exercised.
## Run with: godot --headless --path . --script res://tests/dispensing_test.gd

const RULES := "res://scripts/dispensing/dispensing_rules.gd"
const WORKFLOW := "res://scripts/dispensing/dispensing_workflow.gd"
const MEDICINE_DB := "res://scripts/medicine/medicine_database.gd"
const INVENTORY := "res://scripts/medicine/inventory_service.gd"
const REQ_DIR := "res://data/dispensing/records"
const LEGAL := "res://data/legal/ghana/pharmacy_practice.json"

var _checks := 0
var _failures: Array[String] = []

var _db: Node
var _inv: Node
var _rules: Node


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	_db = load(MEDICINE_DB).new()
	root.add_child(_db)
	_inv = load(INVENTORY).new()
	root.add_child(_inv)
	_rules = load(RULES).new()
	root.add_child(_rules)
	_rules.set("database", _db)
	_rules.set("inventory", _inv)

	_check(_db.get("records").size() > 0, "medicine database loaded no records")
	_check(_inv.get("batches").size() > 0, "no inventory batches loaded")

	_test_every_request()
	_test_prescription_shape_and_route_evidence()
	_test_legal_rules_have_quotes()
	_test_workflow_order()
	_test_workflow_refuses_non_proceed()
	_test_label_rules()
	_test_no_duplicate_services()
	_finish()


func _request_paths() -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(REQ_DIR)
	if dir == null:
		return out
	for f in dir.get_files():
		if f.ends_with(".json"):
			out.append(REQ_DIR + "/" + f)
	out.sort()
	return out


func _load_request(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		_fail("%s did not parse" % path)
		return {}
	return parsed


## Every shipped request must reach the outcome its own record expects, and every
## blocking finding must carry a basis or a citation.
func _test_every_request() -> void:
	var paths := _request_paths()
	_check(paths.size() >= 6, "expected at least six dispensing requests, found %d"
		% paths.size())
	for path in paths:
		var doc := _load_request(path)
		if doc.is_empty():
			continue
		var result: Dictionary = _rules.call("assess", doc)
		var expected := str(doc.get("expected", {}).get("correct_outcome", ""))
		_check(str(result.get("outcome", "")) == expected,
			"%s: engine says '%s', record expects '%s'"
			% [doc.get("request_id", path), result.get("outcome", ""), expected])
		_check(result.has("evidence"), "%s: no evidence label" % path)
		for f in result.get("findings", []):
			if bool(f.get("passed", true)):
				continue
			var severity := str(f.get("severity", ""))
			if severity == "not_checked" or severity == "not_applicable":
				continue
			# A blocking finding must be traceable: a demonstrated basis, or a
			# rule id with a citation, or the documentation category (whose basis
			# is the request itself).
			var traceable := str(f.get("basis", "")) != "" \
				or (str(f.get("rule_id", "")) != "" and str(f.get("citation", "")) != "") \
				or str(f.get("category", "")) == "documentation"
			_check(traceable, "%s: finding '%s' has no basis"
				% [path, str(f.get("check_id", ""))])


func _test_prescription_shape_and_route_evidence() -> void:
	var source_records: Dictionary = _db.get("source_records")
	var records: Dictionary = _db.get("records")
	_check(source_records.size() == records.size() and not source_records.is_empty(),
		"medicine database retains one source record per normalized medicine")
	var source_medicine: Dictionary = source_records.get("paracetamol_500_tablet", {})
	_check(source_medicine.get("route", []) is Array,
		"source record preserves its original route evidence")
	var approved_routes: Array = source_medicine.get("route", [])
	if approved_routes.is_empty():
		_fail("paracetamol source record has no route evidence for route tests")
		return

	var fixture_record := {
		"medicine_id": "route_fixture",
		"strength_text": "",
		"dosage_form": "",
		"route": approved_routes,
	}
	var matching := {"findings": []}
	_rules.call("_check_strength_and_form", matching,
		{"line": 1, "route": str(approved_routes[0])}, fixture_record)
	var matched_route := _route_finding(matching["findings"])
	_check(matched_route.get("severity") == "ok" and bool(matched_route.get("passed", false)),
		"a route listed in the source record passes")

	var mismatched := {"findings": []}
	_rules.call("_check_strength_and_form", mismatched,
		{"line": 1, "route": "route-not-approved"}, fixture_record)
	var mismatched_route := _route_finding(mismatched["findings"])
	_check(mismatched_route.get("severity") == "blocking"
		and not bool(mismatched_route.get("passed", true)),
		"a route absent from the source record is blocked")

	var omitted := {"findings": []}
	_rules.call("_check_strength_and_form", omitted, {"line": 1}, fixture_record)
	var omitted_route := _route_finding(omitted["findings"])
	_check(omitted_route.get("severity") == "not_checked"
		and not bool(omitted_route.get("passed", true)),
		"a missing prescription route is unresolved")

	var no_evidence_record := {"medicine_id": "route_fixture", "route": []}
	var no_evidence := {"findings": []}
	_rules.call("_check_strength_and_form", no_evidence,
		{"line": 1, "route": str(approved_routes[0])}, no_evidence_record)
	var no_evidence_route := _route_finding(no_evidence["findings"])
	_check(no_evidence_route.get("severity") == "not_checked"
		and not bool(no_evidence_route.get("passed", true)),
		"a missing approved-route list is unresolved")

	var malformed := {
		"request_id": "malformed-line-regression",
		"request_type": "prescription",
		"prescription": {"items": ["not a medicine object"]},
	}
	var malformed_result: Dictionary = _rules.call("assess", malformed)
	_check(str(malformed_result.get("outcome", "")) == "request_clarification",
		"malformed prescription structure returns for clarification")
	var structure_found := false
	var legality_found := false
	var downstream_unresolved := false
	for finding in malformed_result.get("findings", []):
		if str(finding.get("check_id", "")) == "rx_structure" and not bool(finding.get("passed", true)):
			structure_found = true
		if str(finding.get("category", "")) == "legality":
			legality_found = true
		if (str(finding.get("check_id", "")) == "dose_check"
				and str(finding.get("severity", "")) == "not_checked"):
			downstream_unresolved = true
	_check(structure_found, "malformed line produces a structural finding")
	_check(not legality_found, "malformed prescription does not reach legality dereferences")
	_check(downstream_unresolved, "malformed prescription leaves dose check unresolved")
	var malformed_nested := {
		"request_id": "malformed-nested-line-regression",
		"request_type": "prescription",
		"prescription": {"items": [{
			"medicine_id": "paracetamol_500_tablet",
			"dose": "not a dose object",
		}]},
	}
	var nested_result: Dictionary = _rules.call("assess", malformed_nested)
	var nested_structure_found := false
	var nested_legality_found := false
	for finding in nested_result.get("findings", []):
		if str(finding.get("check_id", "")) == "rx_structure":
			nested_structure_found = true
		if str(finding.get("category", "")) == "legality":
			nested_legality_found = true
	_check(nested_structure_found,
		"malformed nested dose field produces a structural finding")
	_check(not nested_legality_found,
		"nested malformed prescription does not reach legality checks")
	var malformed_numeric := {
		"request_id": "malformed-numeric-regression",
		"request_type": "prescription",
		"prescription": {"items": [{
			"medicine_id": "paracetamol_500_tablet",
			"dose": {"amount": "not-a-number", "unit": "tablets"},
			"quantity": {"value": 20, "unit": "tablets"},
			"frequency": {"times_per_day": 1},
			"duration": {"days": 20},
		}]},
	}
	var numeric_result: Dictionary = _rules.call("assess", malformed_numeric)
	var numeric_structure_found := false
	var numeric_legality_found := false
	for finding in numeric_result.get("findings", []):
		if str(finding.get("check_id", "")) == "rx_structure":
			numeric_structure_found = true
		if str(finding.get("category", "")) == "legality":
			numeric_legality_found = true
	_check(numeric_structure_found, "nonnumeric dose amount is rejected in preflight")
	_check(not numeric_legality_found,
		"nonnumeric nested dose does not reach legality checks")

	var incomplete := _load_request(REQ_DIR + "/req_rx_incomplete_amoxicillin.json")
	var invalid_rx: Dictionary = incomplete.get("prescription", {})
	invalid_rx["signed"] = false
	incomplete["prescription"] = invalid_rx
	var invalid_result: Dictionary = _rules.call("assess", incomplete)
	var legality_index := -1
	var validity_index := -1
	var invalid_dose_unresolved := false
	var invalid_findings: Array = invalid_result.get("findings", [])
	for i in invalid_findings.size():
		var finding: Dictionary = invalid_findings[i]
		if str(finding.get("category", "")) == "legality" and legality_index < 0:
			legality_index = i
		if str(finding.get("category", "")) == "validity" and validity_index < 0:
			validity_index = i
		if (str(finding.get("check_id", "")) == "dose_check"
				and str(finding.get("severity", "")) == "not_checked"):
			invalid_dose_unresolved = true
	_check(legality_index >= 0 and validity_index > legality_index,
		"well-shaped prescription still checks legality before validity")
	_check(invalid_dose_unresolved,
		"well-shaped but invalid prescription does not reach dose checks")


func _route_finding(findings: Array) -> Dictionary:
	for finding in findings:
		if finding is Dictionary and str(finding.get("check_id", "")) == "route_is_approved":
			return finding
	return {}


## Every legal rule must carry a verbatim quote and a source that exists.
func _test_legal_rules_have_quotes() -> void:
	var legal: Variant = JSON.parse_string(FileAccess.get_file_as_string(LEGAL))
	if not legal is Dictionary:
		_fail("legal reference did not parse")
		return
	var sources := {}
	for s in legal.get("sources", []):
		sources[str(s.get("source_id", ""))] = true
		_check((s.get("urls", []) as Array).size() > 0,
			"source '%s' has no URL" % str(s.get("source_id", "")))
	_check((legal.get("rules", []) as Array).size() >= 10,
		"fewer than ten legal rules; the Act 857 s.103 particulars are missing")
	for r in legal.get("rules", []):
		var rid := str(r.get("rule_id", "?"))
		_check(str(r.get("quote", "")).length() >= 20,
			"rule '%s' has no verbatim quote" % rid)
		_check(sources.has(str(r.get("quote_source", ""))),
			"rule '%s' cites a source that is not listed" % rid)
		_check(str(r.get("citation", "")) != "", "rule '%s' has no citation" % rid)
		_check((r.get("evaluates", []) as Array).size() > 0,
			"rule '%s' is not wired to any check" % rid)


func _test_workflow_order() -> void:
	var paths := _request_paths()
	if paths.is_empty():
		return
	var doc := _load_request(paths[0])
	var result: Dictionary = _rules.call("assess", doc)
	var wf: Variant = load(WORKFLOW).new()
	root.add_child(wf)
	wf.call("begin", doc, result, "2026-12-06T10:00:00")
	# Later steps must refuse before their turn.
	_check(str(wf.call("identify", "")) != "", "identify ran before receive")
	_check(str(wf.call("decide", "proceed", "")) != "", "decide ran out of order")
	_check(str(wf.call("hand_over", 1, "x")) != "", "hand_over ran out of order")
	_check(str(wf.call("receive", "")) == "", "receive was refused")
	_check(str(wf.get("current")) == "DS-03", "receive did not advance to DS-03")
	# The audit must be append-only with no gaps.
	var entries: Array = wf.get("entries")
	for i in entries.size():
		_check(int(entries[i].get("seq", 0)) == i + 1,
			"audit sequence has a gap at %d" % i)
	wf.queue_free()


func _test_workflow_refuses_non_proceed() -> void:
	var paths := _request_paths()
	if paths.is_empty():
		return
	var doc := _load_request(paths[0])
	var result: Dictionary = _rules.call("assess", doc)
	var wf: Variant = load(WORKFLOW).new()
	root.add_child(wf)
	wf.call("begin", doc, result, "2026-12-06T10:00:00")
	wf.call("receive", "")
	wf.call("identify", "")
	wf.call("gather", PackedStringArray())
	wf.call("assess_request")
	wf.call("check_availability")
	wf.call("run_checks")
	wf.call("decide", "decline", "test decision")
	_check(str(wf.get("current")) == "STOPPED", "a decline did not stop the workflow")
	_check(str(wf.call("select", "paracetamol_500_tablet", "")) != "",
		"a medicine could be selected after declining")
	_check(str(wf.call("hand_over", 1, "paracetamol_500_tablet")) != "",
		"something could be handed over after declining")
	var out: Dictionary = wf.call("finish")
	_check(str(out.get("pathway", "")) == "decline", "pathway was not recorded")
	_check((out.get("dispensed", []) as Array).is_empty(),
		"something was dispensed on a decline")
	_check(str(out.get("disclaimer", "")) != "", "record carries no disclaimer")
	wf.queue_free()


func _test_label_rules() -> void:
	var wf: Variant = load(WORKFLOW).new()
	root.add_child(wf)
	var good := {
		"patient_name": "Kwame", "medicine_name": "Paracetamol",
		"strength": "500 mg", "dosage_form": "tablet",
		"directions": "One or two tablets up to four times a day",
		"quantity": "20 tablets", "date_supplied": "2026-12-06",
		"supplier_name": "PPS Community Pharmacy",
		"supplier_address": "Accra",
	}
	var lines: PackedStringArray = wf.call("render_label", good)
	_check(lines.size() > 8, "rendered label is too short")
	_check(" ".join(lines).to_lower().findn("not a prescription") >= 0,
		"the label does not say it is not a prescription")
	_check(" ".join(lines).findn("Educational simulation") >= 0,
		"the label does not carry the simulation notice")
	wf.queue_free()


## The brief forbids duplicate systems. A second medicine database or a second
## inventory in this project would eventually disagree with the first, so the
## requirement is checked rather than assumed.
func _test_no_duplicate_services() -> void:
	var offenders := PackedStringArray()
	var stack := ["res://scripts"]
	while not stack.is_empty():
		var dir_path: String = stack.pop_back()
		var dir := DirAccess.open(dir_path)
		if dir == null:
			continue
		for name in dir.get_directories():
			stack.append(dir_path + "/" + name)
		for file in dir.get_files():
			if not file.ends_with(".gd"):
				continue
			var text := FileAccess.get_file_as_string(dir_path + "/" + file)
			if text.findn("var records: Dictionary = {}") >= 0 \
					and text.findn("MedicineRecord") >= 0 \
					and file != "medicine_database.gd":
				offenders.append(dir_path + "/" + file)
			if text.findn("var batches: Dictionary = {}") >= 0 \
					and file != "inventory_service.gd" \
					and text.findn("dispensing_workflow") < 0:
				offenders.append(dir_path + "/" + file)
	_check(offenders.is_empty(), "duplicate service state found in: %s"
		% ", ".join(offenders))


func _check(cond: bool, what: String) -> void:
	_checks += 1
	if not cond:
		_fail(what)


func _fail(what: String) -> void:
	_failures.append(what)
	print("  FAIL ", what)


func _finish() -> void:
	if _failures.is_empty():
		print("DISPENSING TESTS: PASS (%d checks)" % _checks)
	else:
		print("DISPENSING TESTS: FAIL (%d checks, %d failures)"
			% [_checks, _failures.size()])
	quit(0 if _failures.is_empty() else 1)
