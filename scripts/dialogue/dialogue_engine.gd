extends Node
## DialogueEngine — decides what a patient says, and nothing else.
##
## The rule this file exists to enforce
## ------------------------------------
## A patient may only say things that are **in the scenario data**. There is no
## generation step, no model call, and no fallback text that invents a symptom.
## When the student asks something the scenario has no fact for, the patient says
## a *deflection* from the scenario's own vocabulary — "I'm not sure what you
## mean" — rather than improvising. That is the difference between a teaching case
## and a chatbot, and it is why the assessment phase can trust the transcript.
##
## How disclosure works
## --------------------
## Every fact has `triggers`: the question intents that unlock it. Asking with an
## intent that is not a trigger yields nothing for that fact, however many times
## it is asked. So:
##
##   * the patient does not volunteer the history (facts only appear when asked);
##   * asking the *right kind* of question is the skill being taught — a closed
##     question about fever does not elicit the burning-on-urination fact;
##   * `willingness < 1` models a patient who deflects once and answers later,
##     which is what a rushed student should experience.
##
## Repeats are handled explicitly. Asking the same intent twice returns the fact's
## `follow_up` line if it has one, then a neutral "I already told you" — never the
## same sentence forever, which reads as a bug rather than as a patient.

## Emitted for every turn: the patient's utterance plus the bookkeeping the UI,
## the log and the (later) assessor need.
signal patient_spoke(turn: Dictionary)
## Emitted when a fact is disclosed for the first time.
signal fact_disclosed(fact_id: String)
## Emitted when the scenario reaches its completion conditions.
signal scenario_completed(summary: Dictionary)

## Lines used when no fact matches. Deliberately bland: they carry no clinical
## content, so an unmatched question can never teach anything false.
@export var unknown_lines: PackedStringArray = PackedStringArray([
	"I'm not sure what you mean — can you ask me another way?",
	"Sorry, I don't quite follow.",
])
## Used when a fact's willingness check fails the first time.
@export var deflect_lines: PackedStringArray = PackedStringArray([
	"I'd rather not go into that just yet.",
])
## Used when the same intent has been asked twice with nothing new to add.
@export var repeat_lines: PackedStringArray = PackedStringArray([
	"That's all I can tell you about it.",
	"I've told you what I know.",
])
@export var per_turn_deterministic: bool = true
## Seed for line selection. Deterministic by default so a test can assert exact
## text; a live game sets `per_turn_deterministic = false`.
@export var rng_seed: int = 20261206

## The loaded scenario dictionary. Set by `load_scenario()`.
var scenario: Dictionary = {}
## Full transcript. This is the record the assessment phase would read; it is also
## what makes "dialogue history" a real claim rather than a scrolling text box.
var transcript: Array[Dictionary] = []
## Rapport 0..1. Starts neutral; rises with greeting and empathic questions, falls
## with repeated or blunt interrogation. Only ever multiplies a fact's willingness,
## never overrides a scenario's hard refusal.
var rapport: float = 0.5
var is_complete: bool = false

## fact ids already spoken, in order
var _disclosed: Array[String] = []
## facts by id, for O(1) lookup
var _facts: Dictionary = {}
## intents by id
var _intents: Dictionary = {}
## intent id -> times asked
var _asked: Dictionary = {}
## intent id -> follow-up lines already spoken for that intent
var _follow_up_lines_used: Dictionary = {}

var _rng := RandomNumberGenerator.new()
var _line_cursor: int = 0


func _ready() -> void:
	_rng.seed = rng_seed


## Load a scenario dictionary (already parsed from JSON). Returns an error string
## or "". A malformed scenario is refused outright rather than half-loaded: a
## patient with a partial history is worse than no patient.
func load_scenario(doc: Dictionary) -> String:
	if not doc.has("scenario_id"):
		return "scenario has no scenario_id"
	scenario = doc
	_facts.clear()
	_intents.clear()
	_disclosed.clear()
	_asked.clear()
	_follow_up_lines_used.clear()
	transcript.clear()
	is_complete = false
	rapport = 0.5

	var err := _load_intents(doc)
	if err != "":
		return err
	if _intents.is_empty():
		return "scenario has no question intents"
	return _load_facts(doc)


func _load_intents(doc: Dictionary) -> String:
	for intent in doc.get("question_intents", []):
		if not intent is Dictionary or not intent.has("intent_id"):
			return "a question intent has no intent_id"
		_intents[str(intent["intent_id"])] = intent
	return ""


## Every fact must be reachable: no triggers means nobody can ever ask for it,
## and an unknown trigger means the question that would reveal it cannot be asked.
func _load_facts(doc: Dictionary) -> String:
	for fact in doc.get("facts", []):
		if not fact is Dictionary or not fact.has("fact_id"):
			return "a fact has no fact_id"
		var fid := str(fact["fact_id"])
		if _facts.has(fid):
			return "duplicate fact_id '%s'" % fid
		var triggers: Array = fact.get("triggers", [])
		if triggers.is_empty():
			return "fact '%s' has no triggers, so nobody can ever ask for it" % fid
		for t in triggers:
			if not _intents.has(str(t)):
				return "fact '%s' triggers unknown intent '%s'" % [fid, str(t)]
		_facts[fid] = fact
	return ""


# --- the main entry point --------------------------------------------------

## Ask something. `intent_id` is the structured question; `free_text` is what the
## student typed, if anything.
##
## Intent wins when both are supplied: a free-text box that silently overrode the
## selected question would make the structured UI a lie.
func ask(intent_id: String, free_text: String = "") -> Dictionary:
	if scenario.is_empty():
		return _turn("", "", "This patient has nothing to say.", false)
	var resolved: String = intent_id
	if resolved == "" and free_text != "":
		resolved = match_free_text(free_text)
	if resolved == "" or not _intents.has(resolved):
		return _turn(resolved, "", _pick(unknown_lines), false)

	var intent: Dictionary = _intents[resolved]
	var asked_count: int = int(_asked.get(resolved, 0)) + 1
	_asked[resolved] = asked_count
	_apply_rapport(str(intent.get("category", "")))

	# Collect facts this intent unlocks that have not been said yet.
	var newly: Array[String] = []
	for fid in _facts.keys():
		if _disclosed.has(fid):
			continue
		var fact: Dictionary = _facts[fid]
		if not (fact.get("triggers", []) as Array).has(resolved):
			continue
		if not _willing(fact, asked_count):
			continue
		newly.append(fid)

	if not newly.is_empty():
		var lines: Array[String] = []
		for fid in newly:
			lines.append(str(_facts[fid].get("content", "")))
			_disclosed.append(fid)
			fact_disclosed.emit(fid)
		# Several facts may share a trigger. Joining them is how a patient answers
		# a broad question ("tell me about the pain") with a couple of details
		# rather than one clipped sentence.
		var text := " ".join(lines)
		return _turn(resolved, text, text, true)

	# Nothing new. Either this intent has already given everything it has, or the
	# patient deflected. Distinguish them, because "I already told you" after a
	# *first* ask of a new topic is confusing.
	var previously := _facts_for_intent(resolved, true)
	if not previously.is_empty():
		var follow := _follow_up_for(resolved, previously)
		if follow != "":
			return _turn(resolved, follow, follow, false)
		return _turn(resolved, "", _pick(repeat_lines), false)

	# Willingness blocked it on this attempt: deflect, and the patient may answer
	# on a later attempt once rapport has moved.
	return _turn(resolved, "", _pick(deflect_lines), false)


## Match typed text to an intent by keyword. Deliberately keyword matching, not
## semantic matching: the brief says free-text is "where feasible", and a matcher
## that guesses at meaning can answer a question the scenario did not anticipate
## with a fact that does not fit it.
func match_free_text(text: String) -> String:
	var q := text.strip_edges().to_lower()
	if q == "":
		return ""
	var best := ""
	var best_hits := 0
	for iid in _intents.keys():
		var intent: Dictionary = _intents[iid]
		var hits := 0
		for kw in intent.get("keywords", []):
			if _text_has(q, str(kw).to_lower()):
				hits += 1
		# The intent's own words count too, so "how long have you had it" matches
		# a duration question without the author listing every phrasing.
		if _text_has(q, str(intent.get("label", "")).to_lower()):
			hits += 1
		if hits > best_hits:
			best_hits = hits
			best = str(iid)
	return best


## Does `haystack` contain `needle` as a word?
##
## Short keywords must be matched on word boundaries. A plain substring test made
## "hi" match "are you allergic to any**thi**ng" and stole the question from the
## allergy intent — the student asked about allergies and the patient said hello.
## Multi-word phrases and long words keep the cheap substring test.
func _text_has(haystack: String, needle: String) -> bool:
	if needle == "":
		return false
	if needle.length() > 4 or needle.contains(" "):
		return haystack.contains(needle)
	for ch in needle:
		if not _is_ascii_lower(ch):
			return haystack.contains(needle)
	# Match the old regular expression without depending on RegEx, which is not
	# available in every exported Web runtime. Check each occurrence's boundaries
	# directly so short keywords still cannot match inside a longer word.
	var offset := 0
	while offset < haystack.length():
		var index := haystack.find(needle, offset)
		if index < 0:
			return false
		var before_ok := index == 0 or not _is_ascii_lower(haystack[index - 1])
		var after := index + needle.length()
		var after_ok := after >= haystack.length() or not _is_ascii_lower(haystack[after])
		if before_ok and after_ok:
			return true
		offset = index + 1
	return false


func _is_ascii_lower(character: String) -> bool:
	return character >= "a" and character <= "z"


## The questions currently on offer, grouped by category, for a dialogue UI.
## Everything in the scenario is available: this is a conversation, not a skill
## tree, and hiding the option to ask about allergies would hide the lesson.
func available_intents() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for iid in _intents.keys():
		var intent: Dictionary = _intents[iid]
		var asked: int = int(_asked.get(iid, 0))
		out.append({
			"intent_id": str(iid),
			"category": str(intent.get("category", "")),
			"label": str(intent.get("label", "")),
			"utterance": str(intent.get("utterance", intent.get("label", ""))),
			"workflow_step": str(intent.get("workflow_step", "")),
			"asked": asked,
			"has_more": _has_undisclosed(str(iid)),
		})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ca := str(a["category"])
		var cb := str(b["category"])
		if ca == cb:
			return str(a["label"]) < str(b["label"])
		return ca < cb)
	return out


## What the encounter summary should say. Not a score: the assessment phase owns
## scoring, and inventing a mark here would be exactly the final assessment the
## brief excludes.
func summary() -> Dictionary:
	var required: Array[String] = []
	var req: Dictionary = scenario.get("completion", {})
	for fid in req.get("required_facts", []):
		required.append(str(fid))
	var missing: Array[String] = []
	for fid in required:
		if not _disclosed.has(fid):
			missing.append(fid)
	var danger_total := 0
	var danger_found := 0
	for fid in _facts.keys():
		if bool(_facts[fid].get("is_danger_sign", false)):
			danger_total += 1
			if _disclosed.has(fid):
				danger_found += 1
	return {
		"scenario_id": str(scenario.get("scenario_id", "")),
		"facts_disclosed": _disclosed.size(),
		"facts_total": _facts.size(),
		"required_missing": missing,
		"danger_signs_found": danger_found,
		"danger_signs_total": danger_total,
		"rapport": rapport,
		"turns": transcript.size(),
		"greeted": _asked.has("q_greet"),
		"counselled": _counselled(),
		"complete": is_complete,
	}


## True when everything the scenario requires has happened. The UI uses this to
## offer "finish the consultation"; nothing here ends the conversation by itself,
## because a student may want to keep asking after the requirements are met.
func check_completion() -> bool:
	if is_complete:
		return true
	var req: Dictionary = scenario.get("completion", {})
	for fid in req.get("required_facts", []):
		if not _disclosed.has(str(fid)):
			return false
	if bool(req.get("requires_greeting", true)) and not _asked.has("q_greet"):
		return false
	if bool(req.get("requires_counselling", true)) and not _counselled():
		return false
	is_complete = true
	scenario_completed.emit(summary())
	return true


## Facts the student has not heard yet. Exposed for the debug overlay and tests —
## never for gameplay, since showing the player this would be the answer key.
func undisclosed_facts() -> Array[String]:
	var out: Array[String] = []
	for fid in _facts.keys():
		if not _disclosed.has(fid):
			out.append(str(fid))
	return out


func disclosed_facts() -> Array[String]:
	return _disclosed.duplicate()


# --- internals -------------------------------------------------------------

func _turn(intent_id: String, fact_text: String, shown: String,
		disclosed_new: bool) -> Dictionary:
	var turn := {
		"intent_id": intent_id,
		"fact_text": fact_text,
		"text": shown,
		"disclosed_new": disclosed_new,
		"rapport": rapport,
		"index": transcript.size(),
	}
	transcript.append(turn)
	patient_spoke.emit(turn)
	check_completion()
	return turn


func _facts_for_intent(intent_id: String, disclosed_only: bool) -> Array[String]:
	var out: Array[String] = []
	for fid in _facts.keys():
		var fact: Dictionary = _facts[fid]
		if not (fact.get("triggers", []) as Array).has(intent_id):
			continue
		if disclosed_only and not _disclosed.has(fid):
			continue
		out.append(str(fid))
	return out


func _has_undisclosed(intent_id: String) -> bool:
	for fid in _facts.keys():
		if _disclosed.has(fid):
			continue
		if (_facts[fid].get("triggers", []) as Array).has(intent_id):
			return true
	return false


func _follow_up_for(intent_id: String, fids: Array[String]) -> String:
	# A follow-up is a second answer, not a permanent loop. Track the actual
	# lines per intent so two facts sharing a trigger cannot make the same reply
	# repeat forever, while a different question can still use its own follow-up.
	var used: Array = _follow_up_lines_used.get(intent_id, [])
	for fid in fids:
		var f: Dictionary = _facts[fid]
		var follow := str(f.get("follow_up", ""))
		if follow == "" or used.has(follow):
			continue
		used.append(follow)
		_follow_up_lines_used[intent_id] = used
		return follow
	return ""


## Willingness gate.
##
## A fact with willingness 1.0 is always available. Below that, the first ask is
## deflected and rapport plus the number of attempts decide. Deterministic when
## `per_turn_deterministic` is set, so a test can assert the deflection happens
## rather than hoping it does.
func _willing(fact: Dictionary, asked_count: int) -> bool:
	var w := float(fact.get("willingness", 1.0))
	if w >= 1.0:
		return true
	var effective := clampf(w + (rapport - 0.5) * 0.4 + float(asked_count - 1) * 0.25,
		0.0, 1.0)
	if per_turn_deterministic:
		return asked_count > 1 or effective >= 0.75
	return _rng.randf() <= effective


func _apply_rapport(category: String) -> void:
	match category:
		"greeting":
			rapport = minf(1.0, rapport + 0.15)
		"open_question":
			rapport = minf(1.0, rapport + 0.05)
		"symptom", "history", "medication", "allergy", "social":
			rapport = minf(1.0, rapport + 0.02)
		_:
			pass


func _counselled() -> bool:
	return _asked.has("q_explain_next_steps") or _asked.has("q_counsel_medicine")


func _pick(lines: PackedStringArray) -> String:
	if lines.is_empty():
		return ""
	if per_turn_deterministic:
		var line := lines[_line_cursor % lines.size()]
		_line_cursor += 1
		return line
	return lines[_rng.randi_range(0, lines.size() - 1)]
