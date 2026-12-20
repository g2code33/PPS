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
## Raised when the student presses "Dispense & Counsel" with a medicine selected
## and at least one counselling point ticked. The drawer does not move stock: the
## inventory owns its own ledger, and a UI panel that edits stock directly is how a
## ledger and a shelf stop agreeing.
signal dispense_requested(medicine_id: String)

const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")
const UiSettings := preload("res://scripts/ui/ui_settings.gd")
const SpeechScript := preload("res://scripts/audio/speech.gd")
## Palette, matched to the Select Pharmacist screen: #0D1117 glass at 85 %, a thin
## warm keyline, #F5B841 for headings and #2DD4BF for the state that is live. Two
## accents, one job each — gold says "this is a label", teal says "this is what you
## are looking at" — so a student can tell a heading from a selection at a glance.
const INK := Color(0.051, 0.067, 0.090, 0.85)
const GOLD := Color(0.961, 0.722, 0.255, 1.0)
const TEAL := Color(0.176, 0.831, 0.749, 1.0)
const PAPER := Color(0.937, 0.953, 0.949, 1.0)
const MUTED := Color(0.639, 0.702, 0.729, 1.0)
const WARN := Color(0.965, 0.620, 0.337, 1.0)
const HAIRLINE := Color(0.961, 0.722, 0.255, 0.22)

## The counselling points the dispense step checks itself against. Four claims a
## pharmacist has to make out loud before a packet leaves the counter; the score on
## the button is how many of them the student actually ticked.
const COUNSELLING_POINTS := [
	"Dose and frequency stated",
	"Maximum daily dose stated",
	"A side effect or warning mentioned",
	"When to come back stated",
]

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

## Card width in pixels. A card, not a wall: the patient has to stay visible while
## the student reads the history.
@export var card_width: float = 384.0
## Distance from the right edge, and the breathing room above and below the card.
@export var edge_margin: float = 24.0
## Seconds a newly spoken line stays tinted. A tint, not a flash.
@export var highlight_seconds: float = 0.6

var _spawner: Node = null
var _session: Node = null
## Created only when the autoload is missing; see `_speech()`.
var _speech_fallback: Node
var _input_router: Node = null
var _modal_input_locked := false
var _restore_move_enabled := true
var _restore_look_enabled := true
var _restore_gameplay_actions_enabled := true
var _restore_mouse_captured := true

var _root: Control
var _panel: PanelContainer
var _eyebrow: Label
var _patient_name: Label
var _close_icon: Button
var _complaint: Label
var _meta: Label
var _transcript: VBoxContainer
var _scroll: ScrollContainer
var _questions: VBoxContainer
var _questions_scroll: ScrollContainer
var _free_row: HBoxContainer
var _free_edit: LineEdit
var _free_send: Button
var _hint: Label
var _status: Label
var _close_button: Button
var _footer_hint: Label
var _reception: VBoxContainer
var _reception_count: Label
var _reception_caption: Label
var _reception_label: Label
var _call_button: Button

var _tabs: HBoxContainer
var _tab_buttons: Array[Button] = []
var _page_complaint: VBoxContainer
var _page_history: VBoxContainer
var _page_dispense: ScrollContainer
var _rx_body: Label
var _medicine_list: VBoxContainer
var _medicine_rows: Array[CheckBox] = []
var _counsel_checks: Array[CheckBox] = []
var _dispense_button: Button
var _score: Label
var _selected_medicine := ""
## Bound by PlaySession; either may be null in a scene that has no stock.
var _inventory: Node
var _database: Node
var _tab_index := 0

var _buttons: Array[Button] = []
var _blocked: Array[String] = []


func _exit_tree() -> void:
	# The scene is being replaced (menu, results, quit). Speech is an autoload and
	# would otherwise finish the line into the next screen.
	_silence()


func _ready() -> void:
	layer = 6
	_build()
	close_requested.connect(_request_close)
	# Painted while hidden: the state is prepared, but the panel does not cover
	# the room until somebody asks for it.
	_show_reception()
	visible = false


func _build() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# A soft ink vignette down the right edge. The card has to sit *on* something:
	# against the bare room, pale shelving shows through the margin and the text
	# loses contrast exactly where the shop is brightest.
	var scrim := TextureRect.new()
	scrim.name = "Scrim"
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scrim.anchor_left = 0.52
	scrim.anchor_right = 1.0
	scrim.anchor_top = 0.0
	scrim.anchor_bottom = 1.0
	scrim.offset_left = 0.0
	scrim.offset_right = 0.0
	scrim.offset_top = 0.0
	scrim.offset_bottom = 0.0
	scrim.stretch_mode = TextureRect.STRETCH_SCALE
	scrim.texture = _edge_gradient()
	_root.add_child(scrim)

	_panel = PanelContainer.new()
	_panel.name = "Panel"
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.custom_minimum_size = Vector2(card_width, 0.0)
	_style_card()
	# Content-sized and centred on the right edge: as tall as it needs to be and
	# no taller. The old panel was anchored top-to-bottom, so two lines of
	# reception copy came with 600 px of empty white above and below them.
	_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_panel.offset_left = -card_width - edge_margin
	_panel.offset_right = -edge_margin
	_panel.offset_top = -220.0
	_panel.offset_bottom = 220.0
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.grow_vertical = Control.GROW_DIRECTION_END
	_root.add_child(_panel)

	var margin := MarginContainer.new()
	margin.name = "Margin"
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 14)
	_panel.add_child(margin)

	var col := VBoxContainer.new()
	col.name = "Column"
	col.add_theme_constant_override("separation", 10)
	margin.add_child(col)

	col.add_child(_build_header())
	col.add_child(_hairline())
	_build_tabs(col)
	_page_complaint = _make_page(col, "PageComplaint")
	_page_history = _make_page(col, "PageHistory")
	_page_dispense = _make_dispense_page(col)

	# --- the consultation ---------------------------------------------------
	_complaint = Label.new()
	_complaint.name = "Complaint"
	_complaint.add_theme_font_size_override("font_size", 13)
	_complaint.add_theme_color_override("font_color", Color(0.93, 0.88, 0.72, 0.92))
	_complaint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_meta = Label.new()
	_meta.name = "Meta"
	_meta.add_theme_font_size_override("font_size", 11)
	_meta.add_theme_color_override("font_color", TEAL)
	_meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_page_complaint.add_child(_meta)
	_page_complaint.add_child(_complaint)

	_scroll = ScrollContainer.new()
	_scroll.name = "Transcript"
	_scroll.custom_minimum_size = Vector2(0.0, 132.0)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_page_history.add_child(_scroll)

	_transcript = VBoxContainer.new()
	_transcript.name = "Lines"
	_transcript.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_transcript.add_theme_constant_override("separation", 6)
	_scroll.add_child(_transcript)

	_status = Label.new()
	_status.name = "Status"
	_status.add_theme_font_size_override("font_size", 11)
	_status.add_theme_color_override("font_color", Color(0.70, 0.77, 0.72, 0.78))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_page_history.add_child(_status)

	_questions_scroll = ScrollContainer.new()
	_questions_scroll.name = "Questions"
	_questions_scroll.custom_minimum_size = Vector2(0.0, 168.0)
	_questions_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_page_history.add_child(_questions_scroll)

	_questions = VBoxContainer.new()
	_questions.name = "Intents"
	_questions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_questions.add_theme_constant_override("separation", 4)
	_questions_scroll.add_child(_questions)

	_free_row = HBoxContainer.new()
	_free_row.name = "FreeText"
	_free_row.add_theme_constant_override("separation", 6)
	_page_history.add_child(_free_row)

	_free_edit = LineEdit.new()
	_free_edit.placeholder_text = "Type a question (optional)"
	_free_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_free_edit.custom_minimum_size = Vector2(0.0, 42.0)
	_free_edit.text_submitted.connect(_on_free_submitted)
	_style_field(_free_edit)
	_free_row.add_child(_free_edit)

	_free_send = Button.new()
	_free_send.name = "Ask"
	_free_send.text = "Ask"
	_free_send.pressed.connect(_on_free_pressed)
	MenuStyle.style_button(_free_send)
	_free_send.custom_minimum_size = Vector2(68.0, 44.0)
	_free_row.add_child(_free_send)

	_hint = Label.new()
	_hint.text = "Every question below finishes the case. Typing is optional and only matches the listed questions."
	_hint.add_theme_font_size_override("font_size", 10)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.add_theme_color_override("font_color", Color(0.70, 0.77, 0.72, 0.55))
	_page_history.add_child(_hint)

	# --- the reception ------------------------------------------------------
	_reception = VBoxContainer.new()
	_reception.name = "Reception"
	_reception.add_theme_constant_override("separation", 8)
	col.add_child(_reception)

	_reception_count = Label.new()
	_reception_count.name = "Count"
	_reception_count.add_theme_font_size_override("font_size", 40)
	_reception_count.add_theme_color_override("font_color", GOLD)
	_reception.add_child(_reception_count)

	_reception_caption = Label.new()
	_reception_caption.name = "Caption"
	_reception_caption.add_theme_font_size_override("font_size", 13)
	_reception_caption.add_theme_color_override("font_color", MUTED)
	_reception.add_child(_reception_caption)

	_reception_label = Label.new()
	_reception_label.name = "Detail"
	_reception_label.custom_minimum_size = Vector2(card_width - 40.0, 0.0)
	_reception_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reception_label.add_theme_font_size_override("font_size", 11)
	_reception_label.add_theme_color_override("font_color", Color(0.70, 0.77, 0.72, 0.62))
	_reception_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reception.add_child(_reception_label)

	_call_button = Button.new()
	_call_button.name = "Call"
	_call_button.text = "Call the next patient"
	_call_button.pressed.connect(_on_call_pressed)
	MenuStyle.style_button(_call_button)
	_reception.add_child(_call_button)

	# --- footer -------------------------------------------------------------
	_close_button = Button.new()
	_close_button.name = "End"
	_close_button.text = "End the consultation"
	_close_button.disabled = true
	_close_button.pressed.connect(func() -> void: close_requested.emit())
	MenuStyle.style_button(_close_button)
	col.add_child(_close_button)

	_footer_hint = Label.new()
	_footer_hint.name = "FooterHint"
	_footer_hint.add_theme_font_size_override("font_size", 10)
	_footer_hint.add_theme_color_override("font_color", Color(0.70, 0.77, 0.72, 0.5))
	_footer_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_footer_hint)


## The header: mode eyebrow, who is on the other side of the counter, and a close
## control that a mouse can reach without discovering a key first.
func _build_header() -> Control:
	var row := HBoxContainer.new()
	row.name = "Header"
	row.add_theme_constant_override("separation", 10)

	var titles := VBoxContainer.new()
	titles.name = "Titles"
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", 0)
	row.add_child(titles)

	_eyebrow = Label.new()
	_eyebrow.name = "Eyebrow"
	_eyebrow.add_theme_font_size_override("font_size", 10)
	_eyebrow.add_theme_color_override("font_color", GOLD)
	titles.add_child(_eyebrow)

	_patient_name = Label.new()
	_patient_name.name = "Title"
	_patient_name.add_theme_font_size_override("font_size", 22)
	_patient_name.add_theme_color_override("font_color", PAPER)
	titles.add_child(_patient_name)

	_close_icon = Button.new()
	_close_icon.name = "Close"
	_close_icon.text = "×"
	_close_icon.tooltip_text = "Close the panel (P)"
	_close_icon.custom_minimum_size = Vector2(44.0, 44.0)
	_close_icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_close_icon.pressed.connect(func() -> void: dismiss())
	_style_close_button(_close_icon)
	row.add_child(_close_icon)
	return row




## "34 years · male", skipping whatever the record does not carry. An line that
## says "0 years · " is worse than no line at all.
func _patient_meta(patient: Dictionary) -> String:
	var parts := PackedStringArray()
	var age := int(patient.get("age", 0))
	if age > 0:
		parts.append("%d %s" % [age, str(patient.get("age_unit", "years"))])
	var sex := str(patient.get("sex", ""))
	if sex != "" and sex != "unspecified":
		parts.append(sex)
	var weight := patient.get("weight_kg", null)
	if weight != null and float(weight) > 0.0:
		parts.append("%.0f kg" % float(weight))
	return "  ·  ".join(parts)


## What the prescription panel says. A case with a dispensing request prints its
## lines; an over-the-counter case says so in words rather than showing an empty
## box, because an empty box reads as a missing record.
func _prescription_text(doc: Dictionary) -> String:
	for key in ["prescription_lines", "prescription", "dispensing_lines"]:
		if not doc.has(key):
			continue
		var value = doc.get(key)
		if value is Array or value is PackedStringArray:
			var lines := PackedStringArray()
			for item in value:
				lines.append("• " + str(item))
			if not lines.is_empty():
				return "\n".join(lines)
		elif str(value).strip_edges() != "":
			return str(value)
	return "Over-the-counter consultation — no prescription on file. Select what you would dispense from the shelf."

# --- tabs --------------------------------------------------------------------

## Three pills, not three pages of buttons: the consultation is one drawer with
## three things in it, and the strip says which one you are reading. The active
## pill is teal and the rest are dim, so "where am I" is answered by colour before
## it is read.
func _build_tabs(parent: VBoxContainer) -> void:
	_tabs = HBoxContainer.new()
	_tabs.name = "Tabs"
	_tabs.add_theme_constant_override("separation", 6)
	parent.add_child(_tabs)
	var specs := [["Complaint", "COMPLAINT"], ["History", "HISTORY"],
		["Dispense", "DISPENSE"]]
	for spec in specs:
		var tab := Button.new()
		tab.name = "Tab%s" % spec[0]
		tab.text = str(spec[1])
		tab.toggle_mode = true
		# 44 px, compact horizontally: the floor is a target size, not a width.
		tab.custom_minimum_size = Vector2(0.0, 44.0)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tab.pressed.connect(_select_tab.bind(_tab_buttons.size()))
		_style_tab(tab, false)
		_tabs.add_child(tab)
		_tab_buttons.append(tab)


func _make_page(parent: VBoxContainer, page_name: String) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.name = page_name
	page.add_theme_constant_override("separation", 10)
	parent.add_child(page)
	return page


## The dispensing page scrolls: a catalogue of medicines plus four counselling
## rows can be taller than the card, and a card that grows past the window is a
## card whose button cannot be reached.
func _make_dispense_page(parent: VBoxContainer) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.name = "PageDispense"
	scroll.custom_minimum_size = Vector2(0.0, 300.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)

	var stack := VBoxContainer.new()
	stack.name = "Stack"
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation", 10)
	scroll.add_child(stack)

	stack.add_child(_section("PRESCRIPTION"))
	_rx_body = Label.new()
	_rx_body.name = "Prescription"
	_rx_body.add_theme_font_size_override("font_size", 12)
	_rx_body.add_theme_color_override("font_color", Color(0.93, 0.88, 0.72, 0.92))
	_rx_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(_rx_body)

	stack.add_child(_section("MEDICINE"))
	var medicine_scroll := ScrollContainer.new()
	medicine_scroll.name = "MedicineScroll"
	medicine_scroll.custom_minimum_size = Vector2(0.0, 132.0)
	medicine_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	stack.add_child(medicine_scroll)

	_medicine_list = VBoxContainer.new()
	_medicine_list.name = "Medicines"
	_medicine_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_medicine_list.add_theme_constant_override("separation", 2)
	medicine_scroll.add_child(_medicine_list)

	stack.add_child(_section("COUNSELLING"))
	for point in COUNSELLING_POINTS:
		var check := CheckBox.new()
		check.text = str(point)
		check.custom_minimum_size = Vector2(0.0, 40.0)
		check.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		check.add_theme_font_size_override("font_size", 12)
		check.add_theme_color_override("font_color", PAPER)
		check.add_theme_color_override("font_pressed_color", TEAL)
		check.add_theme_color_override("font_hover_color", TEAL)
		check.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		stack.add_child(check)
		_counsel_checks.append(check)

	_score = Label.new()
	_score.name = "Score"
	_score.add_theme_font_size_override("font_size", 11)
	_score.add_theme_color_override("font_color", MUTED)
	_score.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(_score)

	_dispense_button = Button.new()
	_dispense_button.name = "DispenseAndCounsel"
	_dispense_button.text = "Dispense & Counsel"
	_dispense_button.custom_minimum_size = Vector2(0.0, 48.0)
	_dispense_button.pressed.connect(_on_dispense_pressed)
	MenuStyle.style_button(_dispense_button)
	_dispense_button.add_theme_font_size_override("font_size", 15)
	_dispense_button.disabled = true
	stack.add_child(_dispense_button)
	return scroll


## A gold, letter-spaced section marker. The same three words appear on the card
## once each, so they are worth a helper.
func _section(text: String) -> Label:
	var label := Label.new()
	label.text = _spaced(text)
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color", Color(GOLD.r, GOLD.g, GOLD.b, 0.85))
	return label


func _select_tab(index: int) -> void:
	_tab_index = clampi(index, 0, _tab_buttons.size() - 1)
	for i in _tab_buttons.size():
		var tab := _tab_buttons[i]
		tab.button_pressed = i == _tab_index
		_style_tab(tab, i == _tab_index)
	if _page_complaint != null:
		_page_complaint.visible = _tab_index == 0
	if _page_history != null:
		_page_history.visible = _tab_index == 1
	if _page_dispense != null:
		_page_dispense.visible = _tab_index == 2


func _style_tab(button: Button, active: bool) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(TEAL.r, TEAL.g, TEAL.b, 0.14) if active \
		else Color(1.0, 1.0, 1.0, 0.04)
	style.border_color = Color(TEAL.r, TEAL.g, TEAL.b, 0.92) if active \
		else Color(1.0, 1.0, 1.0, 0.12)
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.anti_aliasing = true
	style.content_margin_left = 10
	style.content_margin_right = 10
	button.add_theme_stylebox_override("normal", style)
	button.add_theme_stylebox_override("hover", style)
	button.add_theme_stylebox_override("focus", style)
	button.add_theme_stylebox_override("pressed", style)
	button.add_theme_color_override("font_color",
		TEAL if active else Color(MUTED.r, MUTED.g, MUTED.b, 0.92))
	button.add_theme_color_override("font_hover_color", TEAL)
	button.add_theme_color_override("font_focus_color", TEAL)
	button.add_theme_color_override("font_pressed_color", TEAL)
	button.add_theme_font_size_override("font_size", 11)


# --- dispensing ---------------------------------------------------------------

## Called by PlaySession once the room's services exist. Either argument may be
## null: the drawer is also instanced in scenes that have no stock.
func bind_services(inventory: Node, database: Node) -> void:
	_inventory = inventory
	_database = database
	_rebuild_medicine_list()


## The picker is built from the medicine catalogue, not from a list typed into the
## UI: a name that is not in `data/medicines/records` cannot be dispensed, so it
## must not be offered.
func _rebuild_medicine_list() -> void:
	if _medicine_list == null:
		return
	for child in _medicine_list.get_children():
		child.queue_free()
	_medicine_rows.clear()
	if _dispense_button != null:
		_dispense_button.disabled = true
	_selected_medicine = ""
	var entries: Array[Dictionary] = []
	if _database != null and _database.has_method("teachable"):
		for item in _database.call("teachable"):
			var record := item as Resource
			if record == null:
				continue
			var id := str(record.get("medicine_id"))
			var name := str(record.get("generic_name"))
			if name == "":
				name = id
			var strength := str(record.get("strength_text"))
			if strength != "":
				name = "%s · %s" % [name, strength]
			entries.append({"id": id, "label": name})
	elif _inventory != null and _inventory.has_method("stocked_medicine_ids"):
		for id in _inventory.call("stocked_medicine_ids"):
			entries.append({"id": str(id), "label": str(id)})
	if entries.is_empty():
		var empty := Label.new()
		empty.text = "No medicine catalogue in this scene."
		empty.add_theme_font_size_override("font_size", 11)
		empty.add_theme_color_override("font_color", Color(MUTED.r, MUTED.g, MUTED.b, 0.8))
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_medicine_list.add_child(empty)
		return
	for entry in entries:
		var check := CheckBox.new()
		check.text = str(entry.get("label", ""))
		check.custom_minimum_size = Vector2(0.0, 44.0)
		check.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		check.add_theme_font_size_override("font_size", 13)
		check.add_theme_color_override("font_color", PAPER)
		check.add_theme_color_override("font_pressed_color", TEAL)
		check.add_theme_color_override("font_hover_color", TEAL)
		check.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		check.toggled.connect(_on_medicine_toggled.bind(str(entry.get("id", "")), check))
		_medicine_list.add_child(check)
		_medicine_rows.append(check)


## One medicine at a time. Two ticked boxes would mean "dispense both", which is
## a different clinical act and not what this button says.
func _on_medicine_toggled(toggled_on: bool, medicine_id: String, source: CheckBox) -> void:
	if toggled_on:
		_selected_medicine = medicine_id
		for row in _medicine_rows:
			if row != source and row.button_pressed:
				row.set_pressed_no_signal(false)
	else:
		if _selected_medicine == medicine_id:
			_selected_medicine = ""
	if _dispense_button != null:
		_dispense_button.disabled = _selected_medicine == ""
	if _score != null and _selected_medicine != "":
		_score.text = _stock_line(medicine_id)
		_score.add_theme_color_override("font_color", MUTED)


## What the shelf says about this medicine, in one line. Stock is read, never
## written: dispensing is the inventory's job.
func _stock_line(medicine_id: String) -> String:
	if _inventory == null or not _inventory.has_method("total_for"):
		return "Stock is not tracked in this scene."
	var total := int(_inventory.call("total_for", medicine_id))
	if total <= 0:
		return "Out of stock — the shelf cannot supply this."
	return "%d in stock." % total


func _on_dispense_pressed() -> void:
	if _selected_medicine == "":
		return
	var name := _selected_medicine
	for row in _medicine_rows:
		if row.button_pressed:
			name = row.text
			break
	if _inventory != null and _inventory.has_method("total_for"):
		if int(_inventory.call("total_for", _selected_medicine)) <= 0:
			_score.text = "Out of stock — nothing to dispense. Check the shelf."
			_score.add_theme_color_override("font_color", WARN)
			return
	var ticked := 0
	for check in _counsel_checks:
		if check.button_pressed:
			ticked += 1
	var total := maxi(_counsel_checks.size(), 1)
	var percent := int(round(100.0 * float(ticked) / float(total)))
	# The score is the counselling checklist, and it says so: it is not the case
	# assessment, which lives in the results screen and is scored from the record.
	_score.text = "Dispensed %s  ·  counselling %d of %d (%d%%)" % [name, ticked, total, percent]
	if ticked == 0:
		_score.text += "  ·  Nothing was said about how to take it."
		_score.add_theme_color_override("font_color", WARN)
	elif percent >= 75:
		_score.text += "  ·  Ready to hand over."
		_score.add_theme_color_override("font_color", TEAL)
	else:
		_score.text += "  ·  Say the rest before it leaves the counter."
		_score.add_theme_color_override("font_color", GOLD)
	dispense_requested.emit(_selected_medicine)

# --- styling ----------------------------------------------------------------

## Ink glass, one gold hairline, a heavier gold spine on the leading edge, 18 px
## corners and a soft shadow, so the card lifts off the room instead of sitting
## flat on top of it.
func _style_card() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = INK
	style.border_color = Color(0.94, 0.76, 0.30, 0.34)
	style.set_border_width_all(1)
	style.border_width_left = 3
	style.set_corner_radius_all(18)
	style.anti_aliasing = true
	style.shadow_size = 26
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.44)
	style.shadow_offset = Vector2(-6.0, 8.0)
	_panel.add_theme_stylebox_override("panel", style)


func _style_close_button(button: Button) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(1.0, 1.0, 1.0, 0.05)
	normal.border_color = Color(0.94, 0.76, 0.30, 0.18)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(12)
	normal.anti_aliasing = true
	var hot := normal.duplicate() as StyleBoxFlat
	hot.bg_color = Color(1.0, 1.0, 1.0, 0.10)
	hot.border_color = Color(0.94, 0.76, 0.30, 0.85)
	hot.set_border_width_all(2)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hot)
	button.add_theme_stylebox_override("focus", hot)
	button.add_theme_stylebox_override("pressed", hot)
	button.add_theme_color_override("font_color", Color(0.94, 0.95, 0.91, 0.72))
	button.add_theme_color_override("font_hover_color", GOLD)
	button.add_theme_color_override("font_focus_color", GOLD)
	button.add_theme_color_override("font_pressed_color", GOLD)
	button.add_theme_font_size_override("font_size", 18)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _style_field(field: LineEdit) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(1.0, 1.0, 1.0, 0.04)
	normal.border_color = Color(0.70, 0.77, 0.72, 0.22)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(10)
	normal.content_margin_left = 12
	normal.content_margin_right = 12
	var hot := normal.duplicate() as StyleBoxFlat
	hot.border_color = Color(0.94, 0.76, 0.30, 0.75)
	hot.set_border_width_all(2)
	field.add_theme_stylebox_override("normal", normal)
	field.add_theme_stylebox_override("focus", hot)
	field.add_theme_color_override("font_color", PAPER)
	field.add_theme_color_override("font_placeholder_color",
		Color(0.70, 0.77, 0.72, 0.55))
	field.add_theme_font_size_override("font_size", 13)


func _hairline() -> ColorRect:
	var rule := ColorRect.new()
	rule.name = "Rule"
	rule.color = Color(0.94, 0.76, 0.30, 0.26)
	rule.custom_minimum_size = Vector2(0.0, 1.0)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rule


func _edge_gradient() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.012, 0.025, 0.023, 0.0))
	gradient.set_color(1, Color(0.012, 0.025, 0.023, 0.62))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0.0, 0.0)
	texture.fill_to = Vector2(1.0, 0.0)
	texture.width = 128
	texture.height = 4
	return texture


## Letter-spaced small caps, done by hand: a 10 px eyebrow with normal tracking
## reads as a caption, and this one is a section marker.
func _spaced(text: String) -> String:
	var out := ""
	for i in text.length():
		if i > 0:
			out += " "
		out += text[i]
	return out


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
	_set_modal_input_locked(true)
	if _session != null:
		visible = true
		_pop_in()
		_release_mouse()
		return
	_show_reception()
	visible = true
	_pop_in()
	_release_mouse()


## The card arrives rather than appearing: a 0.18 s fade and a hair of scale from
## the edge it is anchored to. Reduced motion turns it into a cut, because a moving
## panel is exactly what that setting exists to remove.
func _pop_in() -> void:
	if _panel == null or _panel.size.x <= 0.0:
		return
	_panel.pivot_offset = Vector2(_panel.size.x, _panel.size.y * 0.5)
	if UiSettings.reduced_motion():
		_panel.modulate.a = 1.0
		_panel.scale = Vector2.ONE
		return
	_panel.modulate.a = 0.0
	_panel.scale = Vector2(0.985, 0.985)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(_panel, "modulate:a", 1.0, 0.16)
	tween.tween_property(_panel, "scale", Vector2.ONE, 0.18) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func dismiss() -> void:
	visible = false
	_silence()
	_set_modal_input_locked(false)


func _on_patient_blocked(_slot: String, character_id: String, reason: String) -> void:
	# Surfaced in the panel rather than only in the log: a missing export is a
	# content bug that a student should not have to read a console to discover.
	# Repainting while a consultation is on screen would wipe the transcript it is
	# being read from, so the note waits for the next reception paint.
	_blocked.append("%s: %s" % [character_id, reason])
	if _session == null:
		_refresh_reception()


func _on_queue_finished() -> void:
	if _session == null:
		_refresh_reception()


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
	var opening := str(doc.get("opening_line", doc.get("presenting_complaint", "")))
	_complaint.text = "“%s”" % opening
	_meta.text = _patient_meta(patient)
	# The patient is heard before they are read: the first line of every case is
	# spoken as the card arrives.
	var speech := _speech()
	if speech != null:
		speech.call("patient_says", opening, true)
	_clear_transcript()
	_rebuild_questions()
	_free_edit.text = ""
	_eyebrow.text = _spaced("CONSULTATION")
	_complaint.visible = true
	_scroll.visible = true
	_status.visible = true
	_questions_scroll.visible = true
	_free_row.visible = true
	_hint.visible = true
	_close_button.visible = true
	_footer_hint.text = "P to close  ·  the consultation keeps running"
	# The drawer opens on the complaint, because that is what the patient said
	# first. History is one tap away, dispensing two.
	_tabs.visible = true
	_select_tab(0)
	_rx_body.text = _prescription_text(doc)
	_score.text = ""
	for check in _counsel_checks:
		check.set_pressed_no_signal(false)
	_rebuild_medicine_list()
	visible = true
	_set_modal_input_locked(true)
	_pop_in()
	_reception.visible = false
	_release_mouse()
	_refresh_status()


## Close the console without affecting the session.
func close() -> void:
	_session = null
	# A closed card that keeps talking is the exact complaint this feature is
	# meant to answer, so the voice stops with the panel.
	_silence()
	_clear_transcript()
	_set_modal_input_locked(false)
	_show_reception()


## The reception state: nobody is being served.
func _show_reception() -> void:
	# The spawner binds before this console is ready (children ready before
	# parents, sibling order permitting), so every node here can still be null
	# on an early bind() call. _ready() paints the reception unconditionally
	# once built; an early call before that must do nothing, not crash.
	if _reception == null:
		return
	# Paint, do not summon. A queue event must never throw the card open over a
	# student who did not ask for it; whatever opened the panel owns `visible`.
	_session = null
	_eyebrow.text = _spaced("RECEPTION")
	_patient_name.text = "Waiting room"
	# Tabs and pages belong to a consultation. Leaving them up over the reception
	# would offer a Dispense button with no patient behind it.
	if _tabs != null:
		_tabs.visible = false
	for page in [_page_complaint, _page_history, _page_dispense]:
		if page != null:
			page.visible = false
	_reception.visible = true
	_complaint.visible = false
	_complaint.text = ""
	_scroll.visible = false
	_status.visible = false
	_status.text = ""
	_questions_scroll.visible = false
	_free_row.visible = false
	_hint.visible = false
	_close_button.visible = false
	_footer_hint.text = "P to close"
	_clear_transcript()
	_refresh_reception()


func _refresh_reception() -> void:
	if _reception_count == null:
		return
	# The big numeral is only a count of people; every other state says itself in
	# words, because "0" in gold would read as a bug rather than as "all done".
	_reception_count.text = ""
	_reception_caption.text = ""
	if _spawner == null:
		_reception_label.text = "No patient system in this scene."
		_call_button.disabled = true
		_call_button.text = "Call the next patient"
		return
	var q: Dictionary = _spawner.call("queue_status")
	var remaining := int(q.get("remaining", 0))
	var current := str(q.get("current", ""))
	if current != "":
		_reception_label.text = "A patient is at the counter."
		_call_button.disabled = true
		_call_button.text = "Someone is being served"
		return
	if remaining <= 0 and int(q.get("index", -1)) >= int(q.get("registered", 0)) - 1:
		_reception_label.text = "Every patient in the queue has been served."
		_call_button.disabled = true
		_call_button.text = "Queue finished"
		return
	var waiting := remaining + 1
	_reception_count.text = str(waiting)
	_reception_caption.text = "patient waiting" if waiting == 1 else "patients waiting"
	var text := "Waiting to be seen: %d patient(s)." % waiting
	if not _blocked.is_empty():
		text += "\nNot staged: " + ", ".join(_blocked)
	_reception_label.text = text
	_call_button.text = "Call the next patient"
	_call_button.disabled = false


func _on_call_pressed() -> void:
	if _spawner == null:
		return
	_call_button.disabled = true
	var ok: bool = _spawner.call("call_next")
	if not ok:
		_refresh_reception()
		return
	var speech := _speech()
	if speech != null:
		speech.call("pharmacist_says", "Next patient, please.", true)


## The voice, resolved by node path rather than by its global name.
##
## A project that was already open in the editor when the autoload was registered
## does not know the identifier yet and refuses to parse a direct autoload call — the
## whole card fails to load, which is far worse than a missing voice. A path lookup
## parses in both cases and is correct once the project is reloaded.
func _speech() -> Node:
	var registered := get_node_or_null("/root/Speech")
	if registered != null:
		return registered
	# The autoload is the normal home, but it only exists once the project has been
	# loaded with it registered. A card whose voice silently disappears because the
	# editor session predates the autoload is indistinguishable from a broken
	# feature — which is precisely how "the characters do not talk" was reported. So
	# the card stands a speech node up itself and keeps it for its own lifetime.
	if _speech_fallback == null or not is_instance_valid(_speech_fallback):
		push_warning("PatientConsole: the Speech autoload is not registered — the "
			+ "project was open before it was added. Using a local voice node; "
			+ "reload the project to use the shared one.")
		_speech_fallback = SpeechScript.new()
		_speech_fallback.name = "Speech"
		add_child(_speech_fallback)
	return _speech_fallback


## Stop talking, whoever is speaking. Silent no-op when there is no synthesiser,
## and it never *creates* a voice node: this runs from `_exit_tree`, where adding a
## child is the one thing that must not happen.
func _silence() -> void:
	var speech := get_node_or_null("/root/Speech")
	if speech == null and _speech_fallback != null and is_instance_valid(_speech_fallback):
		speech = _speech_fallback
	if speech != null:
		speech.call("stop")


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
	# Two voices, in order: what the pharmacist said, then what the patient
	# answered. The question is spoken with `interrupt` so a new question starts a
	# new exchange instead of queueing behind the answer to the last one.
	var asked := free_text.strip_edges()
	if asked == "":
		asked = _utterance_for(intent_id)
	var voice := _speech()
	if voice != null:
		voice.call("pharmacist_says", asked, true)
	_append_student_line(intent_id, free_text)
	var answer := str(turn.get("text", ""))
	if voice != null:
		voice.call("patient_says", answer, false)
	_append_patient_line(answer, bool(turn.get("disclosed_new", false)))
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
	label.add_theme_font_size_override("font_size", 12)
	# The student's own words are dimmer than the patient's: the thing being read
	# twice is what the patient said.
	label.add_theme_color_override("font_color", Color(0.70, 0.80, 0.90, 0.86))
	_transcript.add_child(label)
	_scroll_to_end()


func _append_patient_line(text: String, newly_disclosed: bool) -> void:
	if text.strip_edges() == "":
		return
	var label := Label.new()
	label.text = "%s: %s" % [_patient_name.text, text]
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 13)
	# Newly disclosed facts are tinted briefly so the student can see that the
	# question they just chose produced something. Nothing is hidden or scored.
	label.modulate = Color(1.0, 0.95, 0.72) if newly_disclosed else PAPER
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
		# Same gold-follows-focus grammar as every other menu row in the game.
		MenuStyle.style_button(button)
		button.add_theme_font_size_override("font_size", 14)
		button.add_theme_constant_override("h_separation", 10)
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
	label.text = _spaced(_category_title(category))
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color", Color(0.94, 0.76, 0.30, 0.85))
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
	_status.text = "  ·  ".join(lines)
	var complete := bool(summary.get("complete", false))
	var phase := str(status.get("phase", ""))
	_close_button.disabled = not complete or phase != "CONSULTING"
	# A button label does not wrap and this card is 384 px wide, so the condition
	# goes in the tooltip and the button keeps one short line.
	_close_button.text = "End the consultation"
	if phase in ["CLOSING", "LEAVING"]:
		_close_button.text = "Patient is leaving"
		_close_button.tooltip_text = ""
	elif complete:
		_close_button.tooltip_text = "Close the consultation and let them go."
	else:
		_close_button.tooltip_text = "Cover the required questions first."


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

func _set_modal_input_locked(locked: bool) -> void:
	if _input_router == null or not _input_router.has_method("set_gameplay_actions_enabled"):
		return
	if locked == _modal_input_locked:
		return
	_modal_input_locked = locked
	if locked:
		_restore_move_enabled = bool(_input_router.get("move_enabled"))
		_restore_look_enabled = bool(_input_router.get("look_enabled"))
		_restore_gameplay_actions_enabled = bool(
			_input_router.get("gameplay_actions_enabled"))
		_restore_mouse_captured = bool(_input_router.get("mouse_captured"))
		_input_router.set("move_enabled", false)
		_input_router.set("look_enabled", false)
		_input_router.call("set_gameplay_actions_enabled", false)
		_release_mouse()
	else:
		_input_router.set("move_enabled", _restore_move_enabled)
		_input_router.set("look_enabled", _restore_look_enabled)
		_input_router.call("set_gameplay_actions_enabled",
			_restore_gameplay_actions_enabled)
		if _restore_mouse_captured:
			_input_router.call("capture_mouse")
		else:
			_input_router.call("release_mouse")


func _release_mouse() -> void:
	if _input_router != null and _input_router.has_method("release_mouse"):
		_input_router.call("release_mouse")
	else:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
