extends Resource
## MedicineRecord — one medicine *definition*, loaded from data/medicines/records.
##
## Separate from stock on purpose
## ------------------------------
## This resource answers "what is paracetamol". It never answers "how many do we
## have", "which batch", or "where is it". Those live in the inventory ledger and
## are keyed by `medicine_id`. Merging them is the single most common way a
## pharmacy simulation becomes impossible to save, audit or review: the same
## medicine would have to be duplicated per batch, and a pharmacist reviewing
## clinical text would be staring at stock counts.
##
## Untrusted by design
## -------------------
## Every record loaded here is **not** clinically validated. `is_teachable()` is
## the only honest gate, and it is false for everything in this repository until a
## named pharmacist signs a record. Any UI that shows clinical text must consult
## it and must show the provenance, because a student has no way to tell a
## reviewed record from a draft by looking at the screen.

@export var medicine_id: String = ""
## "educational" or "demonstration". Filler is labelled as filler.
@export var record_type: String = "demonstration"
@export var generic_name: String = ""
@export var brand_names: PackedStringArray = PackedStringArray()
@export var dosage_form: String = ""
## Human-readable strength, composed from the structured fields by `from_dict`.
## Kept as a string because that is what a label shows; the structured source of
## truth is preserved separately so it stays comparable.
@export var strength_text: String = ""
@export var strength_value: float = 0.0
@export var strength_unit: String = ""
@export var strength_per: String = ""
@export var routes: PackedStringArray = PackedStringArray()
@export var pack_count: int = 0
@export var pack_unit: String = ""
@export var storage_description: String = ""
@export var cold_chain: bool = false
@export var category: String = ""
## otc / pharmacy_only / prescription. Recorded; enforcement is not this phase.
@export var prescription_classification: String = "otc"

@export_group("Clinical")
## All of these are empty on a demonstration record and are *not* validated
## clinical facts on any record in this build. See `is_teachable()`.
@export var indications: PackedStringArray = PackedStringArray()
@export var contraindications: PackedStringArray = PackedStringArray()
@export var warnings: PackedStringArray = PackedStringArray()
@export var adverse_effects: PackedStringArray = PackedStringArray()
@export var counselling: PackedStringArray = PackedStringArray()
@export var pregnancy_lactation: String = ""

@export_group("Provenance")
## draft / source_checked / clinically_reviewed
@export var verification_status: String = "draft"
@export var needs_review: bool = true
@export var reviewed_by: String = ""
@export var date_checked: String = ""
@export var sources: Array[Dictionary] = []
@export var review_notes: String = ""
@export var asset_forms: PackedStringArray = PackedStringArray()


## Build from the parsed JSON dictionary. Returns an error string, or "".
##
## The loader is strict about shape rather than forgiving: a record that silently
## half-loads is how a blank field ends up on a student's screen with no trace of
## why it is blank.
func from_dict(d: Dictionary) -> String:
	if not d.has("medicine_id") or str(d["medicine_id"]) == "":
		return "record has no medicine_id"
	medicine_id = str(d["medicine_id"])
	record_type = str(d.get("record_type", "demonstration"))
	generic_name = str(d.get("generic_name", ""))
	brand_names = _strings(d.get("brand_names", []))
	dosage_form = str(d.get("dosage_form", ""))

	var st: Dictionary = d.get("strength", {})
	strength_value = float(st.get("value", 0.0))
	strength_unit = str(st.get("unit", ""))
	strength_per = str(st.get("per", ""))
	strength_text = _compose_strength()

	var rt: Array = d.get("route", [])
	routes = _strings(rt)

	var ps: Dictionary = d.get("pack_size", {})
	pack_count = int(ps.get("count", 0))
	pack_unit = str(ps.get("unit", ""))

	var storage: Dictionary = d.get("storage", {})
	storage_description = str(storage.get("description", ""))
	cold_chain = bool(storage.get("cold_chain", false))

	category = str(d.get("category", ""))
	prescription_classification = str(d.get("prescription_classification", "otc"))

	var clinical: Dictionary = d.get("clinical", {})
	indications = _strings(clinical.get("indications", []))
	contraindications = _strings(clinical.get("contraindications", []))
	warnings = _strings(clinical.get("warnings", []))
	adverse_effects = _strings(clinical.get("adverse_effects", []))
	counselling = _strings(clinical.get("counselling", []))
	pregnancy_lactation = str(clinical.get("pregnancy_lactation", ""))

	var v: Dictionary = d.get("verification", {})
	verification_status = str(v.get("status", "draft"))
	needs_review = bool(v.get("needs_review", true))
	reviewed_by = str(v.get("reviewed_by", "") if v.get("reviewed_by") != null else "")
	date_checked = str(v.get("date_checked", "") if v.get("date_checked") != null else "")
	review_notes = str(v.get("notes", ""))
	sources = []
	for s in v.get("sources", []):
		if s is Dictionary:
			sources.append(s)
	asset_forms = _strings(d.get("asset_forms", []))

	# A record claiming review without a reviewer is treated as unreviewed. The
	# validator rejects this at build time; this is the runtime belt to that
	# braces, because the file can be edited between a build and a play session.
	if verification_status == "clinically_reviewed" and reviewed_by == "":
		needs_review = true
		verification_status = "source_checked"
	return ""


## True only for a record a named pharmacist has signed off.
##
## Everything in this repository is `false`. That is not an accident of the
## schedule; it is the boundary the brief sets, and it is deliberately hard to
## satisfy: it needs a human name in `reviewed_by`.
func is_teachable() -> bool:
	return (record_type == "educational"
		and verification_status == "clinically_reviewed"
		and not needs_review
		and reviewed_by != "")


## True when the record carries no clinical text at all. Demonstration records
## must satisfy this; the validator enforces it on disk.
func has_clinical_content() -> bool:
	return (indications.size() > 0 or contraindications.size() > 0
		or warnings.size() > 0 or adverse_effects.size() > 0
		or counselling.size() > 0 or pregnancy_lactation != "")


## A one-line provenance string for the inspection panel. Never empty: a record
## with no source must say so out loud rather than showing nothing.
func provenance_line() -> String:
	if sources.is_empty():
		return "No source recorded"
	var first: Dictionary = sources[0]
	return "%s — %s" % [str(first.get("citation", "")), str(first.get("locator", ""))]


func _compose_strength() -> String:
	if strength_value <= 0.0:
		return ""
	var v := str(strength_value)
	# Trim a trailing ".0" so "500 mg" does not read "500.0 mg".
	if v.ends_with(".0"):
		v = v.substr(0, v.length() - 2)
	var per := ""
	if strength_per in ["ml", "g", "5ml"]:
		per = " / " + strength_per
	elif strength_per == "dose":
		per = " per dose"
	return "%s %s%s" % [v, strength_unit, per]


static func _strings(arr) -> PackedStringArray:
	var out := PackedStringArray()
	if arr is Array or arr is PackedStringArray:
		for item in arr:
			out.append(str(item))
	return out
