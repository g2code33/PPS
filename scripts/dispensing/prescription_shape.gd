extends RefCounted
## Shape checks for prescription data before legality or clinical rules read it.

const NUMERIC_FIELDS := {
	"dose": ["amount"],
	"quantity": ["value"],
	"frequency": ["times_per_day"],
	"duration": ["days"],
}


static func error_for(rx: Dictionary) -> String:
	var error := ""
	var items: Variant = rx.get("items", null)
	if not items is Array:
		error = "Prescription line items are not a list."
	elif items.is_empty():
		error = "The prescription contains no medicine lines."
	if error == "" and not rx.get("prescriber", {}) is Dictionary:
		error = "The prescription prescriber field is not a structured object."
	if error == "" and not rx.get("patient", {}) is Dictionary:
		error = "The prescription patient field is not a structured object."

	if error == "":
		for index in items.size():
			if not items[index] is Dictionary:
				error = "Prescription line %d is not a structured medicine item." % (index + 1)
			else:
				var item: Dictionary = items[index]
				if item.has("medicine_id") and not item.get("medicine_id") is String:
					error = "Prescription line %d has a malformed medicine identifier." % (index + 1)
				for field in NUMERIC_FIELDS:
					if error != "":
						break
					if item.has(field) and not item.get(field) is Dictionary:
						error = "Prescription line %d field '%s' is not a structured object." \
							% [index + 1, field]
						break
					var values: Dictionary = item.get(field, {})
					for value_name in NUMERIC_FIELDS[field]:
						if not values.has(value_name):
							continue
						var value: Variant = values[value_name]
						if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
							error = "Prescription line %d field '%s.%s' must be numeric." \
								% [index + 1, field, value_name]
						elif field == "duration" and not is_equal_approx(
							float(value), roundf(float(value))):
							error = "Prescription line %d duration.days must be a whole number." \
							% (index + 1)
							break
					if error != "":
						break
				if error != "":
					break
			if error != "":
				break
	return error
