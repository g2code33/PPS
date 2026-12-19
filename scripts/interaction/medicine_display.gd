extends "res://scripts/interaction/interactable.gd"
## MedicineDisplay — a shelf or drawer whose contents are real inventory.
##
## This is the join between the interaction framework and the medicine data, and
## it is deliberately thin: the object offers *verbs*, the data answers them.
## Nothing about a medicine is duplicated here.
##
## What the student can do, and why it is shaped this way
## -----------------------------------------------------
##   Browse      → lists what this location actually holds, by medicine
##   Select      → picks one, showing its definition
##   Read label  → generic name, form, strength, pack size (the carton text)
##   Read leaflet→ clinical fields, **gated on verification**
##   Check stock → quantity and batches at this location
##   Check expiry→ batches expired or expiring, from the ledger
##
## The gate matters. `Read leaflet` refuses on any record that is not
## `is_teachable()`, and says why. In this build that is every record — so a
## student using it sees "not clinically reviewed" rather than a draft being
## presented as fact. A teaching tool that quietly shows unreviewed text is worse
## than one with no leaflets at all.

## Restrict this display to a storage location id. Empty means "all stock".
@export var location_id: String = ""
## A physical shelf may cover both faces of one gondola.
@export var location_ids: PackedStringArray = PackedStringArray()
## Restrict to a category ("rehydration", …). Empty means any.
@export var category_filter: String = ""
## Behind the counter. The *prompt* says so; role enforcement is not this phase.
@export var staff_only: bool = false

## InventoryService node. Injected by the director when it exists.
var inventory: Node = null
## MedicineDatabase node. Injected by the director when it exists.
var database: Node = null

## The medicine currently selected, as a MedicineRecord. Null until the student
## selects one.
var selected: Resource = null
## Medicine ids browsable here, refreshed on demand.
var listed: PackedStringArray = PackedStringArray()


func _ready() -> void:
	super._ready()
	# A shelf with no data is a shelf whose verbs cannot be honoured. Refuse to
	# offer them rather than offering a button that does nothing.
	if inventory == null or database == null:
		enabled = false
		push_warning("MedicineDisplay '%s' has no inventory/database injected" % name)


func actions() -> Array[Dictionary]:
	if not enabled:
		return [make_action("inspect", "Inspect", {
			"prompt": "Inspect the " + display_name,
			"enabled": false,
			"reason": "stock records unavailable",
		})]
	var out: Array[Dictionary] = [
		make_action("browse", "Browse", {"prompt": "Browse the " + display_name}),
		make_action("check_stock", "Check stock",
			{"prompt": "Check stock for the " + display_name}),
		make_action("check_expiry", "Check expiry dates"),
	]
	if selected != null:
		out.append(make_action("read_label", "Read the label",
			{"prompt": "Read the label of " + str(selected.get("generic_name"))}))
		var gate := _teachability_gate()
		out.append(make_action("read_leaflet", "Read the leaflet", {
			"prompt": "Read the patient leaflet",
			"enabled": gate == "",
			"reason": gate,
		}))
		out.append(make_action("deselect", "Put it back"))
	return out


func perform(_player: Node, action_id: String) -> Dictionary:
	# A dispatch table rather than a match: the verb set is data, and adding a
	# verb should be one line here and one in actions(), not a new branch chain.
	var handlers := {
		"browse": _browse,
		"select": _browse,
		"deselect": _deselect,
		"read_label": _read_label,
		"read_leaflet": _read_leaflet,
		"check_stock": _check_stock,
		"check_expiry": _check_expiry,
		"inspect": _inspect,
	}
	if not handlers.has(action_id):
		return {"ok": false, "reason": "unknown action"}
	var handler: Callable = handlers[action_id]
	return handler.call()


func _deselect() -> Dictionary:
	selected = null
	return {"ok": true, "selected": ""}


## Pick a specific medicine by id. Exposed for tests and for a future UI list;
## the interaction verbs above cycle rather than demanding a second input device.
func select_medicine(medicine_id: String) -> Dictionary:
	if database == null or not bool(database.call("has", medicine_id)):
		return {"ok": false, "reason": "no such medicine"}
	if not listed.has(medicine_id):
		return {"ok": false, "reason": "medicine is not stocked on this shelf"}
	selected = database.call("get_record", medicine_id)
	actions_changed.emit()
	return {"ok": true, "selected": medicine_id}


func _browse() -> Dictionary:
	if database == null or inventory == null:
		return {"ok": false, "reason": "stock records unavailable"}
	var ids := PackedStringArray()
	var locations := _allowed_locations()
	if locations.is_empty():
		locations.append_array(inventory.call("stocked_medicine_ids", ""))
	else:
		for shelf_location in locations:
			for mid in inventory.call("stocked_medicine_ids", str(shelf_location)):
				if not ids.has(str(mid)):
					ids.append(str(mid))
	for mid in ids.duplicate():
		var rec: Resource = database.call("get_record", str(mid))
		if rec == null:
			ids.erase(str(mid))
			continue
		if category_filter != "" and str(rec.get("category")) != category_filter:
			ids.erase(str(mid))
			continue
	listed = ids
	if ids.is_empty():
		# Empty is a real answer. Say which shelf is empty rather than a blank.
		return {"ok": false, "reason": "nothing stocked here", "items": []}
	# Selecting the first item makes the verbs available immediately; a browse
	# that requires a second identical action to get anywhere reads as broken.
	if selected == null or not ids.has(str(selected.get("medicine_id"))):
		selected = database.call("get_record", ids[0])
	return {"ok": true, "items": Array(ids), "selected": str(selected.get("medicine_id"))}


func _read_label() -> Dictionary:
	if selected == null:
		return {"ok": false, "reason": "nothing selected"}
	# The label is the carton text only: no clinical claims, exactly as printed.
	return {
		"ok": true,
		"generic_name": str(selected.get("generic_name")),
		"strength": str(selected.get("strength_text")),
		"form": str(selected.get("dosage_form")),
		"pack": "%d %s" % [int(selected.get("pack_count")), str(selected.get("pack_unit"))],
		"storage": str(selected.get("storage_description")),
		"classification": str(selected.get("prescription_classification")),
	}


func _read_leaflet() -> Dictionary:
	if selected == null:
		return {"ok": false, "reason": "nothing selected"}
	var gate := _teachability_gate()
	if gate != "":
		# Refused, not hidden. A student who cannot read the leaflet should know
		# that is a property of the content, not of their input.
		return {"ok": false, "reason": gate}
	var r := selected
	return {
		"ok": true,
		"indications": Array(r.get("indications")),
		"contraindications": Array(r.get("contraindications")),
		"warnings": Array(r.get("warnings")),
		"adverse_effects": Array(r.get("adverse_effects")),
		"counselling": Array(r.get("counselling")),
		"provenance": str(r.call("provenance_line")),
		"reviewed_by": str(r.get("reviewed_by")),
	}


func _check_stock() -> Dictionary:
	if selected == null or inventory == null:
		return {"ok": false, "reason": "nothing selected"}
	var mid := str(selected.get("medicine_id"))
	var total := 0
	var available_batches: Array[Dictionary] = []
	for batch in inventory.call("batches_of", mid):
		var batch_id := str(batch.get("batch_id", ""))
		if not _batch_is_here(batch_id):
			continue
		var quantity := int(inventory.call("quantity_of", batch_id))
		if quantity <= 0:
			continue
		total += quantity
		available_batches.append(batch)
	return {
		"ok": true,
		"medicine_id": mid,
		"total": total,
		"locations": Array(_allowed_locations()),
		"batches": available_batches,
	}


func _check_expiry() -> Dictionary:
	if inventory == null:
		return {"ok": false, "reason": "stock records unavailable"}
	var today := str(inventory.get("today"))
	var report: Dictionary = inventory.call("expiry_report", today, 90)
	# Filter to this shelf when the display is bound to one.
	var out := {"expired": [], "expiring": []}
	for bucket in ["expired", "expiring"]:
		for entry in report.get(bucket, []):
			if _batch_is_here(str(entry.get("batch_id"))):
				out[bucket].append(entry)
	var found: int = out["expired"].size() + out["expiring"].size()
	return {"ok": true, "expired": out["expired"], "expiring": out["expiring"],
		"count": found}


func _unknown() -> Dictionary:
	return {"ok": false, "reason": "unknown action"}


func _inspect() -> Dictionary:
	return {
		"ok": true,
		"location": location_id,
		"listed": Array(listed),
		"selected": str(selected.get("medicine_id")) if selected != null else "",
	}


func _batch_is_here(batch_id: String) -> bool:
	if inventory == null:
		return false
	# `batches` is a property, not a method: call() would fail at runtime.
	var all: Dictionary = inventory.get("batches")
	var b = all.get(batch_id, null)
	return b != null and _location_is_here(str(b.get("location_id", "")))


func batch_for(medicine_id: String) -> String:
	if inventory == null or not listed.has(medicine_id):
		return ""
	for batch in inventory.call("batches_of", medicine_id):
		var batch_id := str(batch.get("batch_id", ""))
		if _batch_is_here(batch_id) and int(inventory.call("quantity_of", batch_id)) > 0:
			return batch_id
	return ""


func stock_count_for(medicine_id: String) -> int:
	if inventory == null:
		return 0
	var count := 0
	for batch in inventory.call("batches_of", medicine_id):
		var batch_id := str(batch.get("batch_id", ""))
		if _batch_is_here(batch_id):
			count += int(inventory.call("quantity_of", batch_id))
	return count


func check_stock() -> Dictionary:
	return _check_stock()


func _allowed_locations() -> PackedStringArray:
	if not location_ids.is_empty():
		return location_ids
	if location_id != "":
		return PackedStringArray([location_id])
	return PackedStringArray()


func _location_is_here(candidate: String) -> bool:
	var allowed := _allowed_locations()
	return allowed.is_empty() or allowed.has(candidate)


## "" when the selected record may be shown clinically, otherwise the refusal.
func _teachability_gate() -> String:
	if selected == null:
		return "nothing selected"
	if bool(selected.call("is_teachable")):
		return ""
	# The three ways a record can fail, named separately. "Not verified" alone
	# does not tell a content author what to fix.
	if str(selected.get("record_type")) == "demonstration":
		return "demonstration record — no clinical content"
	if str(selected.get("verification_status")) == "draft":
		return "draft record — not source-checked"
	return "awaiting pharmacist review"
