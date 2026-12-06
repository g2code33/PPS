extends Node
## Runtime tests for MedicineDatabase and InventoryService.
##
## Run:  godot --headless scenes/tests/medicine_test_room.tscn
##
## **This file has never been executed.** No Godot binary is reachable from the
## build environment. `tools/medicine/test_medicine_data.py` covers the same
## ground against the data and *has* been run (66 checks, passing) — but it tests
## the files and the rules, not these classes. Where the two overlap (the ledger
## day arithmetic, stock totals), both assert the same literal numbers so a
## divergence shows up on the first engine run rather than never.
##
## The cases map to the brief's §7 list: lookup, duplicates, invalid strengths,
## missing fields, stock updates, batches, expiry, loading.

const LEDGER_PATH := "res://data/inventory/ledger.json"

var _passes := 0
var _failures: Array[String] = []

var _db: Node
var _inv: Node


func _ready() -> void:
	await get_tree().process_frame
	_test_database()
	await _test_inventory()
	_report()


# --- §7 lookup and loading -------------------------------------------------

func _test_database() -> void:
	_db = load("res://scripts/medicine/medicine_database.gd").new()
	add_child(_db)

	_check("load: no problems reported", (_db.get("problems") as Array).is_empty(),
		str(_db.get("problems")))
	_check("load: records were found", int(_db.call("count")) >= 4,
		"count is %d" % int(_db.call("count")))

	_check("lookup: a known id resolves",
		bool(_db.call("has", "paracetamol_500_tablet")))
	_check("lookup: an unknown id does not",
		not bool(_db.call("has", "definitely_not_a_medicine")))
	_check("lookup: unknown returns null",
		_db.call("get_record", "definitely_not_a_medicine") == null)

	var rec: Resource = _db.call("get_record", "paracetamol_500_tablet")
	_check("field: generic name loaded",
		str(rec.get("generic_name")) == "Paracetamol", str(rec.get("generic_name")))
	_check("field: structured strength composed",
		str(rec.get("strength_text")) == "500 mg", str(rec.get("strength_text")))
	_check("field: pack size composed from parts",
		int(rec.get("pack_count")) == 20 and str(rec.get("pack_unit")) == "tablets",
		"%d %s" % [int(rec.get("pack_count")), str(rec.get("pack_unit"))])

	# Search must not invent matches.
	_check("search: generic name finds the record",
		not (_db.call("search", "paracet") as Array).is_empty())
	_check("search: nonsense finds nothing",
		(_db.call("search", "zzzqqq") as Array).is_empty())
	_check("search: an empty query returns nothing rather than everything",
		(_db.call("search", "") as Array).is_empty())

	# The verification gate: nothing in this build may pass it.
	_check("gate: no record is teachable",
		(_db.call("teachable") as Array).is_empty(),
		"%d records claim teachable" % (_db.call("teachable") as Array).size())
	_check("gate: paracetamol is not teachable",
		not bool(rec.call("is_teachable")))
	_check("gate: paracetamol keeps needs_review",
		bool(rec.get("needs_review")))
	_check("gate: paracetamol has a provenance line",
		str(rec.call("provenance_line")) != "")

	# Demonstration records must carry no clinical text at all.
	var demo: Resource = _db.call("get_record", "demo_placeholder_tablet")
	_check("gate: demonstration record has no clinical content",
		not bool(demo.call("has_clinical_content")))
	_check("gate: demonstration record is labelled as such",
		str(demo.get("record_type")) == "demonstration")

	# Records without packaging are reportable, not silently fine.
	_check("assets: the without_assets report is computable",
		_db.call("without_assets") is Array)


# --- §7 stock, batches, expiry --------------------------------------------

func _test_inventory() -> void:
	_inv = load("res://scripts/medicine/inventory_service.gd").new()
	add_child(_inv)
	await get_tree().process_frame

	_check("ledger: loads without problems", (_inv.get("problems") as Array).is_empty(),
		str(_inv.get("problems")))
	_check("ledger: has a reading date", str(_inv.get("today")) != "")

	# The seeded totals. These literals must match
	# tools/medicine/test_medicine_data.py; if they do not, one of the two is wrong.
	_check("stock: paracetamol total is 166",
		int(_inv.call("total_for", "paracetamol_500_tablet")) == 166,
		"got %d" % int(_inv.call("total_for", "paracetamol_500_tablet")))

	var batches: Array = _inv.call("batches_of", "paracetamol_500_tablet")
	_check("batches: two batches of paracetamol", batches.size() == 2,
		"got %d" % batches.size())
	if batches.size() == 2:
		_check("batches: soonest expiry first",
			str(batches[0].get("expiry")) <= str(batches[1].get("expiry")),
			"%s then %s" % [batches[0].get("expiry"), batches[1].get("expiry")])

	# A deduction changes the derived quantity and appends a movement.
	var bid: String = str(batches[0].get("batch_id"))
	var before_total := int(_inv.call("total_for", "paracetamol_500_tablet"))
	var before_moves := (_inv.get("movements") as Array).size()
	var mv: Dictionary = _inv.call("deduct", bid, 10)
	_check("stock: deduction returns a movement", not mv.is_empty(), str(mv))
	_check("stock: deduction lowers the total by exactly 10",
		int(_inv.call("total_for", "paracetamol_500_tablet")) == before_total - 10)
	_check("stock: the movement is appended",
		(_inv.get("movements") as Array).size() == before_moves + 1)

	# Over-deduction is refused and changes nothing.
	var have := int(_inv.call("quantity_of", bid))
	_check("stock: over-deduction is refused",
		(_inv.call("deduct", bid, have + 1) as Dictionary).is_empty())
	_check("stock: the refusal changed nothing",
		int(_inv.call("quantity_of", bid)) == have)

	# Receipts add.
	_inv.call("receive", bid, 30)
	_check("stock: a receipt adds to the same batch",
		int(_inv.call("quantity_of", bid)) == have + 30)

	# Deducting from a medicine walks its batches in expiry order.
	var taken: Dictionary = _inv.call("deduct_from_medicine", "paracetamol_500_tablet", 5)
	_check("stock: medicine-level deduction succeeds", not taken.is_empty(), str(taken))
	_check("stock: it reports no shortfall", int(taken.get("shortfall", -1)) == 0)

	# Expiry classification, against the ledger's own date.
	var report: Dictionary = _inv.call("expiry_report", str(_inv.get("today")), 90)
	var expired: Array = report.get("expired", [])
	var ids: Array[String] = []
	for e in expired:
		ids.append(str(e.get("batch_id")))
	_check("expiry: the seeded expired batch is found",
		ids.has("BAT_demo_placeholder_syrup_001"), str(ids))
	_check("expiry: an in-date batch is not flagged",
		not ids.has("BAT_paracetamol_500_tablet_001"), str(ids))

	# Month-only expiry must be judged at the end of the month.
	_check("expiry: a YYYY-MM expiry ends at month end",
		bool(_inv.call("expiry_passed", "2026-03", "2026-04-01"))
		and not bool(_inv.call("expiry_passed", "2026-03", "2026-03-31")),
		"classification is off by a month")

	# Reorder flags are derived, and respond to stock leaving.
	var flags: Array = _inv.call("reorder_flags", str(_inv.get("today")))
	var flagged := {}
	for f in flags:
		flagged[str(f.get("batch_id"))] = true
	_check("reorder: the seeded low batch is flagged",
		flagged.has("BAT_oral_rehydration_salts_sachet_001"), str(flagged.keys()))
	_check("reorder: a stocked batch is not flagged",
		not flagged.has("BAT_paracetamol_500_tablet_002"), str(flagged.keys()))

	# Locations resolve to anchors the player can walk to.
	var ids2: PackedStringArray = _inv.call("stocked_medicine_ids", "LOC_GONDOLA_A")
	_check("location: the gondola shelf holds stock", ids2.size() > 0, str(ids2))


# --- harness ---------------------------------------------------------------

func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passes += 1
	else:
		_failures.append("%s — %s" % [label, detail])


func _report() -> void:
	print("\nMedicine database / inventory runtime tests")
	print("  passed: %d" % _passes)
	for f in _failures:
		print("  FAILED %s" % f)
	print("Result: %s (%d failure(s))"
		% ["PASS" if _failures.is_empty() else "FAIL", _failures.size()])
