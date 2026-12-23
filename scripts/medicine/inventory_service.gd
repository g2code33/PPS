extends Node
## InventoryService — stock, batches, expiry and movement history.
##
## Stock is a ledger, not a counter
## --------------------------------
## A batch's quantity is **derived** from its movements, never stored. That one
## decision buys three things:
##
##   1. "How did we get to 12?" is always answerable, because every receipt and
##      deduction is still there.
##   2. A bug that sets a quantity to a wrong number cannot happen — there is no
##      quantity to set. Only movements exist.
##   3. Corrections are new movements with reason "correction", never edits. An
##      edited ledger cannot be audited, and an auditable ledger is the point of
##      having one in a teaching pharmacy.
##
## What this deliberately does not do
## ----------------------------------
## No dispensing rules, no clinical checks, no "can this be sold to this patient".
## `deduct()` takes an amount and a reason; it does not know or care whether the
## reason is clinically appropriate. That separation is what lets the dispensing
## phase add rules without touching stock arithmetic, and it is why nothing here
## can accidentally become a clinical decision.

## Emitted after any change that alters derived quantities.
signal stock_changed(medicine_id: String)
## Emitted when a movement is rejected. The reason is the message.
signal movement_rejected(reason: String)

const LEDGER_PATH := "res://data/inventory/ledger.json"

## batch_id -> batch dictionary (as loaded). Quantities are NOT stored here.
var batches: Dictionary = {}
## Ordered list of movements, oldest first. Append-only at runtime too.
var movements: Array[Dictionary] = []
## location_id -> location dictionary
var locations: Dictionary = {}
## Problems found while loading. Non-empty is not fatal.
var problems: Array[String] = []
## The date expiry is judged against. Taken from the ledger when it specifies one,
## so a test that expects a batch to be expired does not start failing next month.
var today: String = ""

var _next_movement: int = 1


func _ready() -> void:
	load_ledger()


func load_ledger() -> bool:
	batches.clear()
	movements.clear()
	locations.clear()
	problems.clear()

	var text := FileAccess.get_file_as_string(LEDGER_PATH)
	if text == "":
		_report("cannot read %s" % LEDGER_PATH)
		return false
	var doc = JSON.parse_string(text)
	if not (doc is Dictionary):
		_report("%s is not a JSON object" % LEDGER_PATH)
		return false

	var ledger_date = doc.get("today", null)
	today = str(ledger_date) if ledger_date != null else Time.get_date_string_from_system()

	for loc in doc.get("storage_locations", []):
		if loc is Dictionary and loc.has("location_id"):
			locations[str(loc["location_id"])] = loc

	for b in doc.get("batches", []):
		if not (b is Dictionary):
			continue
		var bid := str(b.get("batch_id", ""))
		if bid == "":
			_report("a batch has no batch_id")
			continue
		if batches.has(bid):
			_report("duplicate batch_id '%s'" % bid)
			continue
		batches[bid] = b

	for m in doc.get("movements", []):
		if not (m is Dictionary):
			continue
		var mid := str(m.get("movement_id", ""))
		if mid == "":
			_report("a movement has no movement_id")
			continue
		movements.append(m)
		_next_movement = maxi(_next_movement, _numeric_suffix(mid) + 1)

	_validate()
	return problems.is_empty()


func _validate() -> void:
	# The ledger is validated on load, not trusted. A hand-edited ledger is the
	# most likely source of a negative quantity, and a pharmacy that can go
	# negative is a pharmacy whose numbers mean nothing.
	var totals := {}
	for m in movements:
		var bid := str(m.get("batch_id", ""))
		if not batches.has(bid):
			_report("movement %s references unknown batch '%s'"
				% [str(m.get("movement_id")), bid])
			continue
		totals[bid] = int(totals.get(bid, 0)) + int(m.get("delta", 0))
	for bid in totals.keys():
		if int(totals[bid]) < 0:
			_report("batch %s has negative stock (%d)" % [bid, int(totals[bid])])


# --- queries ---------------------------------------------------------------

## Units currently in a batch, derived from its movements.
func quantity_of(batch_id: String) -> int:
	var total := 0
	for m in movements:
		if str(m.get("batch_id", "")) == batch_id:
			total += int(m.get("delta", 0))
	return total


## Units of a medicine across every batch. This is the number a shelf shows.
func total_for(medicine_id: String) -> int:
	var total := 0
	for bid in batches.keys():
		if str(batches[bid].get("medicine_id", "")) == medicine_id:
			total += quantity_of(str(bid))
	return total


func batches_of(medicine_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for bid in batches.keys():
		if str(batches[bid].get("medicine_id", "")) == medicine_id:
			out.append(batches[bid])
	# First-expiry-first-out ordering, which is how a real shelf should be worked.
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("expiry")) < str(b.get("expiry")))
	return out


func movements_of(batch_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m in movements:
		if str(m.get("batch_id", "")) == batch_id:
			out.append(m)
	return out


func history_of(medicine_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m in movements:
		var b = batches.get(str(m.get("batch_id", "")))
		if b != null and str(b.get("medicine_id", "")) == medicine_id:
			out.append(m)
	return out


## Medicine ids with stock at a location (or anywhere, when location_id is "").
##
## Returns ids, not records: the inventory has no business knowing what a medicine
## is called, and the display joins the two. Keeping this boundary means a future
## dispensing system can ask "what is here" without loading clinical data at all.
func stocked_medicine_ids(location_id: String = "") -> PackedStringArray:
	var out := PackedStringArray()
	for bid in batches.keys():
		var b: Dictionary = batches[bid]
		if quantity_of(str(bid)) <= 0:
			continue
		if location_id != "" and str(b.get("location_id", "")) != location_id:
			continue
		var mid := str(b.get("medicine_id", ""))
		if not out.has(mid):
			out.append(mid)
	out.sort()
	return out


## Where a medicine's stock physically is, for the interaction layer.
func locations_of(medicine_id: String) -> Array[String]:
	var out: Array[String] = []
	for b in batches_of(medicine_id):
		var lid := str(b.get("location_id", ""))
		if quantity_of(str(b.get("batch_id"))) > 0 and not out.has(lid):
			out.append(lid)
	return out


## Batches at or below their reorder threshold, with the shortfall.
## Derived, never stored: a stored "needs reorder" flag goes stale the moment
## anything is dispensed.
func reorder_flags(today: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for bid in batches.keys():
		var b: Dictionary = batches[bid]
		var qty := quantity_of(str(bid))
		var threshold := int(b.get("reorder_threshold", 0))
		var expired := expiry_passed(str(b.get("expiry", "")), today) if today != "" else false
		# Expired stock does not count toward availability: it is on the shelf but
		# it is not medicine any more.
		var usable := 0 if expired else qty
		if usable <= threshold:
			out.append({
				"batch_id": str(bid),
				"medicine_id": str(b.get("medicine_id", "")),
				"quantity": qty,
				"threshold": threshold,
				"expired": expired,
				"suggested_order": int(b.get("reorder_quantity", 0)),
			})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["quantity"]) < float(b["quantity"]))
	return out


## Batches whose expiry has passed, optionally within `window_days` of expiring.
## An expiry of YYYY-MM is valid through the last day of that month; treating it as
## the first would pull stock a month early and is a real-world classification
## error, not a rounding detail.
func expiry_report(today: String, window_days: int = 90) -> Dictionary:
	var expired: Array[Dictionary] = []
	var expiring: Array[Dictionary] = []
	var t := _to_days(today)
	for bid in batches.keys():
		var b: Dictionary = batches[bid]
		var exp := str(b.get("expiry", ""))
		var end := _expiry_end_days(exp)
		if end < 0:
			continue
		var entry := {
			"batch_id": str(bid),
			"medicine_id": str(b.get("medicine_id", "")),
			"expiry": exp,
			"quantity": quantity_of(str(bid)),
			"days_remaining": end - t,
		}
		if quantity_of(str(bid)) <= 0:
			continue                      # an empty batch cannot expire at you
		if end < t:
			expired.append(entry)
		elif end - t <= window_days:
			expiring.append(entry)
	expired.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["days_remaining"]) < int(b["days_remaining"]))
	expiring.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["days_remaining"]) < int(b["days_remaining"]))
	return {"expired": expired, "expiring": expiring}


# --- mutations -------------------------------------------------------------

## Add an in-memory batch definition before receiving a new delivery.
## Batch definitions and movements stay separate: callers cannot create stock by
## registering a batch; `receive()` must append the positive ledger movement.
## Returns the batch id, or an empty string on refusal.
func register_batch(batch: Dictionary) -> String:
	var batch_id := str(batch.get("batch_id", "")).strip_edges()
	var medicine_id := str(batch.get("medicine_id", "")).strip_edges()
	var batch_number := str(batch.get("batch_number", "")).strip_edges()
	var expiry := str(batch.get("expiry", "")).strip_edges()
	var location_id := str(batch.get("location_id", "")).strip_edges()
	var prefix := "BAT_%s_" % medicine_id
	var suffix := batch_id.substr(prefix.length()) if batch_id.begins_with(prefix) else ""
	var suffix_is_numeric := suffix.length() == 3
	for index in suffix.length():
		var digit := suffix.substr(index, 1)
		if digit < "0" or digit > "9":
			suffix_is_numeric = false
	if not _is_valid_medicine_id(medicine_id) or batch_id in batches \
			or not suffix_is_numeric or int(suffix) <= 0:
		return _reject_batch("register_batch() needs a unique BAT_<medicine>_<sequence> id")
	if batch_number.length() < 3 or batch_number.length() > 20:
		return _reject_batch("register_batch() needs a printed batch number of 3–20 characters")
	for index in batch_number.length():
		var character := batch_number.substr(index, 1)
		if not (character >= "A" and character <= "Z") \
				and not (character >= "0" and character <= "9") \
				and character not in ["-", "/"]:
			return _reject_batch("register_batch() batch number contains an unsupported character")
	if not _has_valid_expiry_shape(expiry) or _expiry_end_days(expiry) < 0:
		return _reject_batch("register_batch() needs a YYYY-MM or YYYY-MM-DD expiry")
	if not locations.has(location_id):
		return _reject_batch("register_batch() needs an existing storage location")
	var threshold := int(batch.get("reorder_threshold", 20))
	var order_quantity := int(batch.get("reorder_quantity", 100))
	if threshold < 0 or order_quantity < 0:
		return _reject_batch("register_batch() reorder values cannot be negative")
	batches[batch_id] = {
		"batch_id": batch_id,
		"medicine_id": medicine_id,
		"batch_number": batch_number,
		"expiry": expiry,
		"received": str(batch.get("received", Time.get_date_string_from_system())),
		"location_id": location_id,
		"reorder_threshold": threshold,
		"reorder_quantity": order_quantity,
	}
	return batch_id


## Add stock to a batch. Returns the movement dictionary, or {} on refusal.
func receive(batch_id: String, amount: int, note: String = "",
		at: String = "") -> Dictionary:
	if amount <= 0:
		return _reject("receive() needs a positive amount")
	return _append(batch_id, amount, "received", note, at)


## Remove stock from a batch. Refuses to go negative — a pharmacy that can go
## negative teaches nothing except that the numbers are decorative.
func deduct(batch_id: String, amount: int, reason: String = "dispensed",
		note: String = "", at: String = "") -> Dictionary:
	if amount <= 0:
		return _reject("deduct() needs a positive amount")
	if reason not in ["dispensed", "damaged", "expired_removed", "quarantined",
			"stocktake", "correction", "returned", "picked_for_dispensing"]:
		return _reject("unknown deduction reason '%s'" % reason)
	if quantity_of(batch_id) - amount < 0:
		return _reject("batch %s has %d, cannot remove %d"
			% [batch_id, quantity_of(batch_id), amount])
	return _append(batch_id, -amount, reason, note, at)


## Deduct from the soonest-expiring batch of a medicine with enough stock.
## First-expiry-first-out is the honest default; a caller that needs a specific
## batch (a recall, say) uses `deduct()` directly.
func deduct_from_medicine(medicine_id: String, amount: int,
		reason: String = "dispensed") -> Dictionary:
	var remaining := amount
	var taken: Array[Dictionary] = []
	for b in batches_of(medicine_id):
		if remaining <= 0:
			break
		var bid := str(b.get("batch_id"))
		var have := quantity_of(bid)
		if have <= 0:
			continue
		var take: int = mini(have, remaining)
		var mv := deduct(bid, take, reason)
		if mv.is_empty():
			continue
		taken.append(mv)
		remaining -= take
	if remaining > 0:
		# Put nothing back: partial fulfilment of a dispense is a real state and
		# silently rolling back the part that succeeded would hide it.
		_reject("only %d of %d units of %s were available"
			% [amount - remaining, amount, medicine_id])
	if taken.is_empty():
		return {}
	return {"movements": taken, "shortfall": remaining}


func _append(batch_id: String, delta: int, reason: String, note: String,
		at: String) -> Dictionary:
	if not batches.has(batch_id):
		return _reject("unknown batch '%s'" % batch_id)
	var movement := {
		"movement_id": "MOV_%05d" % _next_movement,
		"batch_id": batch_id,
		"delta": delta,
		"reason": reason,
		"at": at if at != "" else Time.get_date_string_from_system(),
		"note": note,
	}
	_next_movement += 1
	movements.append(movement)
	var mid := str(batches[batch_id].get("medicine_id", ""))
	stock_changed.emit(mid)
	return movement


func _reject(reason: String) -> Dictionary:
	problems.append(reason)
	movement_rejected.emit(reason)
	return {}


func _reject_batch(reason: String) -> String:
	problems.append(reason)
	movement_rejected.emit(reason)
	return ""


# --- helpers ---------------------------------------------------------------

func _report(message: String) -> void:
	problems.append(message)


func _is_valid_medicine_id(medicine_id: String) -> bool:
	if medicine_id.length() < 3 or medicine_id.length() > 49:
		return false
	var first := medicine_id.substr(0, 1)
	if first < "a" or first > "z":
		return false
	for index in range(1, medicine_id.length()):
		var character := medicine_id.substr(index, 1)
		if character < "a" or character > "z":
			if character < "0" or character > "9":
				if character != "_":
					return false
	return true


func _has_valid_expiry_shape(expiry: String) -> bool:
	var parts := expiry.split("-")
	if parts.size() not in [2, 3] or parts[0].length() != 4 or parts[1].length() != 2:
		return false
	for part in parts:
		if part.is_empty():
			return false
		for index in part.length():
			var digit := part.substr(index, 1)
			if digit < "0" or digit > "9":
				return false
	return parts.size() == 2 or parts[2].length() == 2


func _numeric_suffix(id: String) -> int:
	var digits := ""
	for i in range(id.length() - 1, -1, -1):
		var ch := id[i]
		if ch >= "0" and ch <= "9":
			digits = ch + digits
		else:
			break
	return int(digits) if digits != "" else 0


## Days since epoch for a YYYY-MM-DD date. Simple and dependency-free, but it
## only needs to be consistent, not calendrically perfect: it is used to order and
## to compute day differences within a ledger, never to print a date.
func _to_days(date_text: String) -> int:
	var parts := date_text.split("-")
	if parts.size() < 3:
		return 0
	var y := int(parts[0])
	var m := int(parts[1])
	var d := int(parts[2])
	return y * 365 + (m - 1) * 31 + d


## The last day a YYYY-MM or YYYY-MM-DD expiry is still valid.
func _expiry_end_days(expiry: String) -> int:
	var parts := expiry.split("-")
	if parts.size() < 2:
		return -1
	var y := int(parts[0])
	var m := int(parts[1])
	if m < 1 or m > 12:
		return -1
	if parts.size() >= 3:
		return _to_days(expiry)
	# Month-only: valid through the end of that month.
	return y * 365 + m * 31


func expiry_passed(expiry: String, today: String) -> bool:
	var end := _expiry_end_days(expiry)
	if end < 0:
		return false
	return end < _to_days(today)
