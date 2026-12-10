extends CanvasLayer
## PatientConsole — the conversation panel: what was said, what can be asked.
##
## Why it looks like this
## ----------------------
## Two halves, because a consultation has two halves. The top is the transcript —
## what the patient has actually said, in order, because a student cannot reason
## about a history they have to remember from a scrolling wall of text. The bottom
## is the questions available, grouped by *kind of question* (greeting, symptom,
## history, medication, allergy, counselling, referral, closing), because the skill
## being taught is choosing the kind of question, not finding a keyword.
##
## Free text
## ---------
## The brief says free text is allowed "where feasible", and the GDD (§6) says it
## must never be the only way to progress. So:
##   * every question reachable by typing is also a button;
##   * typed text is *keyword matched* by the engine and cannot invent a fact;
##   * the box is never required — a student who never types can finish the case.
## A hint line says so, so the student does not sit in front of an empty box
## wondering whether they must type.
##
## When nobody is at the counter
## ----------------------------
## The panel shows the reception state instead of hiding: who is waiting, and a
## button to call the next patient. That is deliberate — the alternative is a
## student standing at an empty counter with no idea how to begin, and the loop
## "call → consult → they leave → call the next" has to be reachable without
## guessing an unlisted key. Input handling for that lives here rather than on the
## patient object, so the patient keeps no knowledge of the player at all.
##
## Mouse capture
## -------------
## The panel releases the mouse when it opens and does not re-capture it on close:
## view recovery belongs to the player's own input router, and two scripts fighting
## over the pointer is how a first-person game ends up with a dead camera.

signal question_asked(intent_id: String, free_text: String)
signal close_requested()

## Human headings for the engine's category ids. A table rather than a match, so
## adding a category is one line of data.
const CATEGORY_TITLES := {
	"greeting": "GREETING",
	"open_question": "OPENING",
	"symptom": "SYMPTOMS",
	"history": "HISTORY",
	"medication": "MEDICINES",
	"allergy": "ALLERGIES",
	"social": "LIFESTYLE",
	"explanation": "NEXT STEPS",
	"counselling": "COUNSELLING",
	"referral": "REFERRAL",
	"closing": "CLOSING",
}

## Width of the panel as a fraction of the viewport. Wide enough for a fact-sized
## sentence to wrap twice, narrow enough to leave the patient visible.
@export var panel_width_fraction: float = 0.44
## Seconds a newly spoken line stays tinted. A tint, not a flash.
@export var highlight_seconds: float = 0.6

var _spawner: Node = null
var _session: Node = null
var _input_router: Node = null

var _root: Control
var _panel: PanelContainer
var _patient_name: Label
var _complaint: Label
var _transcript: VBoxContainer
var _scroll: ScrollContainer
var _questions: VBoxContainer
var _free_edit: LineEdit
var _free_send: Button
var _hint: Label
var _status: Label
var _close_button: Button
var _reception: VBoxContainer
var _reception_label: Label
var _call_button: Button

var _buttons: Array[Button] = []
var _blocked: Array[String] = []


func _ready() -> void:
	layer = 6
	_build()
	close_requested.connect(_request_close)
	visible = true
	_show_reception()
	visible = false


func _build() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_panel = PanelContainer.new()
	_panel.name = "Panel"
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	_panel.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	margin.add_child(col)

	# Header: who is standing there. Name and their own words, nothing clinical.
	_patient_name = Label.new()
	_patient_name.add_theme_font_size_override("font_size", 20)
	col.add_child(_patient_name)

	_complaint = Label.new()
	_complaint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_complaint.modulate = Color(1.0, 1.0, 1.0, 0.82)
	col.add_child(_complaint)

	col.add_child(HSeparator.new())

	# Transcript: the record. Grows, scrolls, never truncates.
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(0.0, 220.0)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)

	_transcript = VBoxContainer.new()
	_transcript.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_transcript.add_theme_constant_override("separation", 6)
	_scroll.add_child(_transcript)

	col.add_child(HSeparator.new())

	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 12)
	_status.modulate = Color(1.0, 1.0, 1.0, 0.68)
	col.add_child(_status)

	# The question list. One scroll region, grouped by category heading.
	var q_scroll := ScrollContainer.new()
	q_scroll.custom_minimum_size = Vector2(0.0, 240.0)
	q_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(q_scroll)

	_questions = VBoxContainer.new()
	_questions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_questions.add_theme_constant_override("separation", 3)
	q_scroll.add_child(_questions)

	# Free text, clearly optional.
	var free_row := HBoxContainer.new()
	free_row.add_theme_constant_override("separation", 6)
	col.add_child(free_row)

	_free_edit = LineEdit.new()
	_free_edit.placeholder_text = "Type a question (optional)"
	_free_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_free_edit.text_submitted.connect(_on_free_submitted)
	free_row.add_child(_free_edit)

	_free_send = Button.new()
	_free_send.text = "Ask"
	_free_send.pressed.connect(_on_free_pressed)
	free_row.add_child(_free_send)

	_hint = Label.new()
	_hint.text = "Every question below is enough to finish the consultation. " \
		+ "Typing is optional and only matches the questions listed."
	_hint.add_theme_font_size_override("font_size", 11)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.modulate = Color(1.0, 1.0, 1.0, 0.6)
	col.add_child(_hint)

	# Reception: shown when no patient is at the counter.
	_reception = VBoxContainer.new()
	_reception.add_theme_constant_override("separation", 6)
	col.add_child(_reception)

	_reception_label = Label.new()
	_reception_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reception.add_child(_reception_label)

	_call_button = Button.new()
	_call_button.text = "Call the next patient"
	_call_button.pressed.connect(_on_call_pressed)
	_reception.add_child(_call_button)

	_close_button = Button.new()
	_close_button.text = "End the consultation"
	_close_button.disabled = true
	_close_button.pressed.connect(func() -> void: close_requested.emit())
	col.add_child(_close_button)

	_panel.anchor_left = 1.0 - panel_width_fraction
	_panel.anchor_right = 1.0
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = 0.0
	_panel.offset_right = -16.0
	_panel.offset_top = 16.0
	_panel.offset_bottom = -16.0


# --- wiring -----------------------------------------------------------------

## Attach to a spawner and open the console for whoever is at the counter.
func bind(spawner: Node) -> void:
	_spawner = spawner
	if _spawner != null:
		if not _spawner.is_connected("ready_to_serve", _on_ready_to_serve):
			_spawner.connect("ready_to_serve", _on_ready_to_serve)
		if not _spawner.is_connected("patient_blocked", _on_patient_blocked):
			_spawner.connect("patient_blocked", _on_patient_blocked)
		if not _spawner.is_connected("queue_finished", _on_queue_finished):
			_spawner.connect("queue_finished", _on_queue_finished)
	_show_reception()


func bind_input_router(router: Node) -> void:
	_input_router = router


func open_reception() -> void:
	if _session != null:
		visible = true
		_release_mouse()
		return
	_show_reception()
	visible = true
	_release_mouse()


func dismiss() -> void:
	visible = false
	if _input_router != null and _input_router.has_method("capture_mouse"):
		_input_router.call("capture_mouse")


func _on_patient_blocked(_slot: String, character_id: String, reason: String) -> void:
	# Surfaced in the panel rather than only in the log: a missing export is a
	# content bug that a student should not have to read a console to discover.
	_blocked.append("%s: %s" % [character_id, reason])
	_show_reception()


func _on_queue_finished() -> void:
	_show_reception()


func _on_ready_to_serve(session: Node) -> void:
	open(session)


func _request_close() -> void:
	if _session == null:
		dismiss()
		return
	if not bool(_session.call("request_close")):
		_status.text = "Complete the required questions first."
		return
	_refresh_status()


func _on_session_phase_changed(phase: String) -> void:
	if phase == "DONE":
		_session = null
		dismiss()
		return
	_refresh_status()


## Show the console for one consultation.
func open(session: Node) -> void:
	_session = session
	if _session.has_signal("phase_changed") \
			and not _session.is_connected("phase_changed", _on_session_phase_changed):
		_session.connect("phase_changed", _on_session_phase_changed)
	var engine: Node = session.get("engine") as Node
	var doc: Dictionary = engine.get("scenario") as Dictionary
	var patient: Dictionary = doc.get("patient", {})
	_patient_name.text = str(patient.get("display_name", "Patient"))
	_complaint.text = "“%s”" % str(doc.get("opening_line",
		doc.get("presenting_complaint", "")))
	_clear_transcript()
	_rebuild_questions()
	_free_edit.text = ""
	visible = true
	_reception.visible = false
	_release_mouse()
	_refresh_status()


## Close the console without affecting the session.
func close() -> void:
	_session = null
	_clear_transcript()
	_show_reception()


## The reception state: nobody is being served.
func _show_reception() -> void:
	# The spawner binds before this console is ready (children ready before
	# parents, sibling order permitting), so every node here can still be null
	# on an early bind() call. _ready() paints the reception unconditionally
	# once built; an early call before that must do nothing, not crash.
	if _reception == null:
		return
	visible = true
	_reception.visible = true
	_close_button.visible = false
	_free_edit.visible = false
	_free_send.visible = false
	_hint.visible = false
	_patient_name.text = "Reception"
	_complaint.text = ""
	_status.text = ""
	_clear_transcript()
	_refresh_reception()


func _refresh_reception() -> void:
	if _spawner == null:
		_reception_label.text = "No patient system in this scene."
		_call_button.disabled = true
		return
	var q: Dictionary = _spawner.call("queue_status")
	var remaining := int(q.get("remaining", 0))
	var current := str(q.get("current", ""))
	if current != "":
		_reception_label.text = "A patient is at the counter."
		_call_button.disabled = true
		return
	if remaining <= 0 and int(q.get("index", -1)) >= int(q.get("registered", 0)) - 1:
		_reception_label.text = "Every patient in the queue has been served."
		_call_button.disabled = true
		return
	var text := "Waiting to be seen: %d patient(s)." % (remaining + 1)
	if not _blocked.is_empty():
		text += "\nNot staged (no exported model): " + ", ".join(_blocked)
	_reception_label.text = text
	_call_button.disabled = false


func _on_call_pressed() -> void:
	if _spawner == null:
		return
	_call_button.disabled = true
	var ok: bool = _spawner.call("call_next")
	if not ok:
		_refresh_reception()


## True while a consultation is on screen.
func is_open() -> bool:
	return visible and _session != null


## Route a chosen question.
func ask(intent_id: String, free_text: String = "") -> void:
	if _session == null:
		return
	if free_text != "":
		_free_edit.text = ""
	question_asked.emit(intent_id, free_text)
	var turn: Dictionary = _session.call("ask", intent_id, free_text)
	if not bool(turn.get("spoken", false)):
		return
	_append_student_line(intent_id, free_text)
	_append_patient_line(str(turn.get("text", "")), bool(turn.get("disclosed_new", false)))
	_rebuild_questions()
	_refresh_status()


# --- transcript -------------------------------------------------------------

func _append_student_line(intent_id: String, free_text: String) -> void:
	var said := free_text.strip_edges()
	if said == "":
		said = _utterance_for(intent_id)
	var label := Label.new()
	label.text = "You: " + said
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.modulate = Color(0.78, 0.86, 0.95, 0.95)
	_transcript.add_child(label)
	_scroll_to_end()


func _append_patient_line(text: String, newly_disclosed: bool) -> void:
	if text.strip_edges() == "":
		return
	var label := Label.new()
	label.text = "%s: %s" % [_patient_name.text, text]
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Newly disclosed facts are tinted briefly so the student can see that the
	# question they just chose produced something. Nothing is hidden or scored.
	label.modulate = Color(1.0, 0.95, 0.72) if newly_disclosed else Color(1, 1, 1)
	_transcript.add_child(label)
	_scroll_to_end()
	if newly_disclosed:
		var timer := get_tree().create_timer(highlight_seconds)
		timer.timeout.connect(func() -> void:
			if is_instance_valid(label):
				label.modulate = Color(1, 1, 1))


func _clear_transcript() -> void:
	for child in _transcript.get_children():
		child.queue_free()


func _scroll_to_end() -> void:
	await get_tree().process_frame
	if is_instance_valid(_scroll):
		_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)


# --- question list ----------------------------------------------------------

func _rebuild_questions() -> void:
	for b in _buttons:
		if is_instance_valid(b):
			b.queue_free()
	_buttons.clear()
	for child in _questions.get_children():
		child.queue_free()
	if _session == null:
		return
	var engine: Node = _session.get("engine") as Node
	var intents: Array = engine.call("available_intents")
	var last_category := ""
	for item in intents:
		var intent: Dictionary = item
		var category := str(intent.get("category", ""))
		if category != last_category:
			last_category = category
			_questions.add_child(_category_heading(category))
		var button := Button.new()
		var asked := int(intent.get("asked", 0))
		button.text = str(intent.get("label", intent.get("intent_id", "")))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		# Asked-before questions stay available and stay readable: repeating a
		# question is a legitimate thing to do, and the vague patient *requires* it.
		if asked > 0:
			button.text += "  (asked)"
			button.modulate = Color(1, 1, 1, 0.75)
		if not bool(intent.get("has_more", true)) and asked > 0:
			button.tooltip_text = "The patient has nothing further on this."
		var iid := str(intent.get("intent_id", ""))
		button.pressed.connect(func() -> void: ask(iid))
		_questions.add_child(button)
		_buttons.append(button)


func _category_heading(category: String) -> Control:
	var label := Label.new()
	label.text = _category_title(category)
	label.add_theme_font_size_override("font_size", 12)
	label.modulate = Color(1.0, 1.0, 1.0, 0.55)
	return label


func _category_title(category: String) -> String:
	return str(CATEGORY_TITLES.get(category, category.to_upper()))


func _utterance_for(intent_id: String) -> String:
	if _session == null:
		return intent_id
	var engine: Node = _session.get("engine") as Node
	for item in engine.call("available_intents"):
		var intent: Dictionary = item
		if str(intent.get("intent_id", "")) == intent_id:
			return str(intent.get("utterance", intent.get("label", intent_id)))
	return intent_id


# --- status -----------------------------------------------------------------

func _refresh_status() -> void:
	if _session == null:
		return
	var status: Dictionary = _session.call("status")
	var summary: Dictionary = status.get("summary", {})
	var lines := PackedStringArray()
	lines.append("Phase: %s" % str(status.get("phase", "")))
	if not summary.is_empty():
		lines.append("Disclosed %d of %d facts." % [
			int(summary.get("facts_disclosed", 0)), int(summary.get("facts_total", 0))])
		var missing: Array = summary.get("required_missing", [])
		if missing.is_empty():
			lines.append("All required information has been covered.")
		else:
			# A count, not the ids: naming the fact ids would be handing over the
			# answer key; a bare "3 remaining" still tells the student they are not
			# finished without telling them what to ask next.
			lines.append("Still to cover: %d question(s) they have not answered."
				% missing.size())
		if int(summary.get("danger_signs_total", 0)) > 0:
			lines.append("Danger signs screened: %d of %d." % [
				int(summary.get("danger_signs_found", 0)),
				int(summary.get("danger_signs_total", 0))])
	_status.text = "  ".join(lines)
	var complete := bool(summary.get("complete", false))
	var phase := str(status.get("phase", ""))
	_close_button.disabled = not complete or phase != "CONSULTING"
	if phase in ["CLOSING", "LEAVING"]:
		_close_button.text = "Patient is leaving"
	elif complete:
		_close_button.text = "End the consultation"
	else:
		_close_button.text = "End the consultation (requirements not yet met)"


# --- free text --------------------------------------------------------------

func _on_free_submitted(text: String) -> void:
	_ask_free(text)


func _on_free_pressed() -> void:
	_ask_free(_free_edit.text)


func _ask_free(text: String) -> void:
	if text.strip_edges() == "":
		return
	# Intent is empty: the engine matches the words. If nothing matches it, the
	# patient deflects — no fact is invented for an unrecognised question.
	ask("", text)


# --- input ------------------------------------------------------------------

func _release_mouse() -> void:
	if _input_router != null and _input_router.has_method("release_mouse"):
		_input_router.call("release_mouse")
	else:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		# The patient session remains active; hiding the panel never discards it.
		dismiss()
		get_viewport().set_input_as_handled()
