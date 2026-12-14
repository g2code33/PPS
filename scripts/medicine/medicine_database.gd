extends Node
## MedicineDatabase — loads and indexes `data/medicines/records/*.json`.
##
## Not an autoload (ADR-004: autoloads are for genuine global services, and this
## is a service with a lifetime somebody should choose). The play scene instances
## it; a test can too.
##
## The directory scan is deliberate. A hard-coded list of records would be one
## more thing to forget when a pharmacist adds a medicine, and the failure mode —
## a medicine that exists on disk and silently is not in the game — is invisible.
## Scanning means adding a file is the whole job.
##
## What it refuses to do: invent anything. A record missing `medicine_id` is
## skipped with a recorded error rather than being filed under its filename, and a
## duplicate id fails the load loudly, because silently keeping the last one is how
## two reviewers end up disagreeing about which record shipped.

## Emitted once after loading, with the number of records accepted.
signal loaded(count: int)
## Emitted with a human-readable problem. The caller decides whether to shout.
signal load_error(message: String)

const RECORD_DIR := "res://data/medicines/records"
## Sandboxed builds may strip the source .json; this is where an exported build
## would read a preloaded bundle instead. Unused today, kept so the fallback path
## is a constant rather than a redesign.
const BUNDLE_PATH := "res://data/medicines/bundle.json"

@export var directory: String = RECORD_DIR

## medicine_id -> MedicineRecord
var records: Dictionary = {}
## medicine_id -> validated source JSON, retained for rules that read nested fields.
var source_records: Dictionary = {}
## Every problem found while loading. Non-empty is not fatal: one bad file must
## not take the pharmacy down, but it must not be invisible either.
var problems: Array[String] = []

var _script: Script = preload("res://scripts/medicine/medicine_record.gd")


func _ready() -> void:
	load_all()


func load_all() -> int:
	records.clear()
	source_records.clear()
	problems.clear()
	for path in _list_records():
		_load_one(path)
	loaded.emit(records.size())
	return records.size()


func _list_records() -> PackedStringArray:
	var out := PackedStringArray()
	var dir := DirAccess.open(directory)
	if dir == null:
		_report("cannot open %s" % directory)
		return out
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if not dir.current_is_dir() and name.ends_with(".json"):
			out.append(directory.path_join(name))
		name = dir.get_next()
	dir.list_dir_end()
	out.sort()
	return out


func _load_one(path: String) -> void:
	var text := FileAccess.get_file_as_string(path)
	if text == "":
		_report("%s: unreadable or empty" % path)
		return
	var parsed = JSON.parse_string(text)
	if not (parsed is Dictionary):
		_report("%s: not a JSON object" % path)
		return
	var record: Resource = _script.new()
	var err: String = record.call("from_dict", parsed)
	if err != "":
		_report("%s: %s" % [path, err])
		return
	var id: String = str(record.get("medicine_id"))
	# Filename must match the id. Two records can then never collide, and a
	# reviewer opening the folder sees exactly what the game will index.
	var stem := path.get_file().get_basename()
	if stem != id:
		_report("%s: filename does not match medicine_id '%s'" % [path, id])
	if records.has(id):
		_report("%s: duplicate medicine_id '%s' (already loaded)" % [path, id])
		return
	records[id] = record
	source_records[id] = parsed.duplicate(true)


func _report(message: String) -> void:
	problems.append(message)
	load_error.emit(message)


# --- lookups ---------------------------------------------------------------

func get_record(medicine_id: String) -> Resource:
	return records.get(medicine_id, null)


func has(medicine_id: String) -> bool:
	return records.has(medicine_id)


func count() -> int:
	return records.size()


## Free-text search over generic name and brand names, case-insensitive.
## Deliberately simple substring matching: a fuzzy match that returns a medicine
## the student did not ask for is worse than no match at all in a teaching tool.
func search(query: String) -> Array[Resource]:
	var out: Array[Resource] = []
	var q := query.strip_edges().to_lower()
	if q == "":
		return out
	for id in records.keys():
		var r: Resource = records[id]
		if str(r.get("generic_name")).to_lower().contains(q) \
				or str(r.get("medicine_id")).to_lower().contains(q):
			out.append(r)
			continue
		for brand in r.get("brand_names"):
			if str(brand).to_lower().contains(q):
				out.append(r)
				break
	out.sort_custom(func(a: Resource, b: Resource) -> bool:
		return str(a.get("generic_name")) < str(b.get("generic_name")))
	return out


## Only the records a UI may show clinical text for. Empty in this build.
func teachable() -> Array[Resource]:
	var out: Array[Resource] = []
	for id in records.keys():
		var r: Resource = records[id]
		if bool(r.call("is_teachable")):
			out.append(r)
	return out


func by_category(category: String) -> Array[Resource]:
	var out: Array[Resource] = []
	for id in records.keys():
		var r: Resource = records[id]
		if str(r.get("category")) == category:
			out.append(r)
	return out


## Records that exist in data but have no physical packaging in the room. Useful
## to a content author: a medicine a student can read about but never see is a
## gap worth knowing about rather than discovering during a playtest.
func without_assets() -> Array[String]:
	var out: Array[String] = []
	for id in records.keys():
		var r: Resource = records[id]
		if (r.get("asset_forms") as PackedStringArray).is_empty():
			out.append(id)
	return out
