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
signal opened()
signal closed()

const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")
const UiSettings := preload("res://scripts/ui/ui_settings.gd")
const SpeechScript := preload("res://scripts/audio/speech.gd")
## One ink, one gold, one paper — the same three the menus are built from, so the
## panel reads as part of the game rather than as a debug overlay.
const INK := Color(0.020, 0.048, 0.043, 0.94)
const GOLD := Color(0.94, 0.76, 0.30, 1.0)
const PAPER := Color(0.94, 0.95, 0.91, 1.0)
const MUTED := Color(0.70, 0.77, 0.72, 1.0)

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

## Maximum width of the bottom consultation panel. The panel stays centred and
## leaves the patient and the room visible above it.
@export var card_width: float = 1120.0
## Distance from the side and bottom edges of the viewport.
@export var edge_margin: float = 24.0
## Height of the bottom panel at the normal 1280×720 game resolution.
@export var panel_height: float = 370.0
## Seconds a newly spoken line stays tinted. A tint, not a flash.
@export var highlight_seconds: float = 0.6

var _spawner: Node = null
var _session: Node = null
## Set when a patient is ready but the player has not opened the card yet.
var _pending_session: Node = null
## Created only when the autoload is missing; see `_speech()`.
var _speech_fallback: Node
var _input_router: Node = null
var _modal_input_locked := false
var _restore_move_enabled := true
var _restore_look_enabled := true
var _restore_gameplay_actions_enabled := true
var _restore_mouse_captured := true

var _root: Control
var _panel: Panel
var _choices: Control
var _eyebrow: Label
var _patient_name: Label
var _close_icon: Button
var _complaint: Label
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
var _reception: Control
var _reception_count: Label
var _reception_caption: Label
var _reception_label: Label
var _call_button: Button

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

	# The reference layout keeps the room visible above a dark, bottom-anchored
	# dialogue surface. The gradient is only a contrast aid; it does not capture
	# mouse input or hide the player character.
	var scrim := TextureRect.new()
	scrim.name = "Scrim"
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scrim.anchor_left = 0.0
	scrim.anchor_right = 1.0
	scrim.anchor_top = 0.48
	scrim.anchor_bottom = 1.0
	scrim.offset_left = 0.0
	scrim.offset_right = 0.0
	scrim.offset_top = 0.0
	scrim.offset_bottom = 0.0
	scrim.stretch_mode = TextureRect.STRETCH_SCALE
	scrim.texture = _edge_gradient()
	_root.add_child(scrim)

	_panel = Panel.new()
	_panel.name = "Panel"
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.custom_minimum_size = Vector2.ZERO
	_style_card()
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_layout_panel()
	_root.add_child(_panel)

	var margin := Control.new()
	margin.name = "Margin"
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.offset_left = 18.0
	margin.offset_right = -18.0
	margin.offset_top = 12.0
	margin.offset_bottom = -10.0

	var col := Control.new()
	col.name = "Column"
	margin.add_child(col)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var header := _build_header()
	col.add_child(header)
	header.anchor_right = 1.0
	header.anchor_bottom = 0.0
	header.offset_left = 0.0
	header.offset_right = 0.0
	header.offset_top = 0.0
	header.offset_bottom = 45.0
	var rule := _hairline()
	col.add_child(rule)
	rule.anchor_right = 1.0
	rule.anchor_bottom = 0.0
	rule.offset_left = 0.0
	rule.offset_right = 0.0
	rule.offset_top = 51.0
	rule.offset_bottom = 52.0

	# The wide reference panel uses two columns: the conversation on the left and
	# the available questions on the right. Both remain scrollable, so adding a
	# long transcript never pushes the free-text controls off the panel.
	var body := Control.new()
	body.name = "Body"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(body)
	body.anchor_left = 0.0
	body.anchor_right = 1.0
	body.anchor_top = 0.0
	body.anchor_bottom = 1.0
	body.offset_left = 0.0
	body.offset_right = 0.0
	body.offset_top = 58.0
	body.offset_bottom = -58.0

	var dialogue := Control.new()
	dialogue.name = "Dialogue"
	dialogue.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dialogue.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(dialogue)

	_choices = Control.new()
	_choices.name = "Choices"
	_choices.custom_minimum_size = Vector2.ZERO
	_choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choices.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_choices)

	# --- the consultation ---------------------------------------------------
	_complaint = Label.new()
	_complaint.name = "Complaint"
	_complaint.add_theme_font_size_override("font_size", 13)
	_complaint.add_theme_color_override("font_color", Color(0.93, 0.88, 0.72, 0.92))
	_complaint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue.add_child(_complaint)

	_scroll = ScrollContainer.new()
	_scroll.name = "Transcript"
	_scroll.custom_minimum_size = Vector2(0.0, 88.0)
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dialogue.add_child(_scroll)

	_transcript = VBoxContainer.new()
	_transcript.name = "Lines"
	_transcript.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_transcript.add_theme_constant_override("separation", 6)
	_scroll.add_child(_transcript)

	_status = Label.new()
	_status.name = "Status"
	_status.add_theme_font_size_override("font_size", 11)
	_status.add_theme_color_override("font_color", Color(0.70, 0.77, 0.72, 0.78))
	_status.autowrap_mode = TextServer.AUTOWRAP_OFF
	_status.clip_text = true
	dialogue.add_child(_status)

	_questions_scroll = ScrollContainer.new()
	_questions_scroll.name = "Questions"
	_questions_scroll.custom_minimum_size = Vector2(0.0, 104.0)
	_questions_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_questions_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_choices.add_child(_questions_scroll)

	_questions = VBoxContainer.new()
	_questions.name = "Intents"
	_questions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_questions.add_theme_constant_override("separation", 4)
	_questions_scroll.add_child(_questions)

	_free_row = HBoxContainer.new()
	_free_row.name = "FreeText"
	_free_row.add_theme_constant_override("separation", 6)
	_choices.add_child(_free_row)

	_free_edit = LineEdit.new()
	_free_edit.placeholder_text = "Type a question (optional)"
	_free_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_free_edit.custom_minimum_size = Vector2(0.0, 38.0)
	_free_edit.text_submitted.connect(_on_free_submitted)
	_style_field(_free_edit)
	_free_row.add_child(_free_edit)

	_free_send = Button.new()
	_free_send.name = "Ask"
	_free_send.text = "Ask"
	_free_send.pressed.connect(_on_free_pressed)
	MenuStyle.style_button(_free_send)
	_free_send.custom_minimum_size = Vector2(68.0, 40.0)
	_free_row.add_child(_free_send)

	_hint = Label.new()
	_hint.text = "Question buttons finish the case. Typing is optional."
	_hint.add_theme_font_size_override("font_size", 10)
	_hint.autowrap_mode = TextServer.AUTOWRAP_OFF
	_hint.clip_text = true
	_hint.add_theme_color_override("font_color", Color(0.70, 0.77, 0.72, 0.55))
	_choices.add_child(_hint)

	# --- the reception ------------------------------------------------------
	_reception = Control.new()
	_reception.name = "Reception"
	dialogue.add_child(_reception)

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
	_reception_label.custom_minimum_size = Vector2.ZERO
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
	_close_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_close_button.pressed.connect(func() -> void: close_requested.emit())
	MenuStyle.style_button(_close_button)
	col.add_child(_close_button)
	_close_button.anchor_left = 0.0
	_close_button.anchor_right = 1.0
	_close_button.anchor_top = 1.0
	_close_button.anchor_bottom = 1.0
	_close_button.offset_left = 0.0
	_close_button.offset_right = 0.0
	_close_button.offset_top = -48.0
	_close_button.offset_bottom = -24.0

	_footer_hint = Label.new()
	_footer_hint.name = "FooterHint"
	_footer_hint.add_theme_font_size_override("font_size", 10)
	_footer_hint.add_theme_color_override("font_color", Color(0.70, 0.77, 0.72, 0.5))
	_footer_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_footer_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(_footer_hint)
	_footer_hint.anchor_left = 0.0
	_footer_hint.anchor_right = 1.0
	_footer_hint.anchor_top = 1.0
	_footer_hint.anchor_bottom = 1.0
	_footer_hint.offset_left = 0.0
	_footer_hint.offset_right = 0.0
	_footer_hint.offset_top = -20.0
	_footer_hint.offset_bottom = -4.0
	_layout_content()


## Assign the content rectangles explicitly. A plain Control has no child-driven
## minimum size, so a long transcript or reception message cannot push the whole
## bottom panel beyond the viewport.
func _layout_content() -> void:
	var dialogue := _complaint.get_parent() as Control
	_region(dialogue, 0.0, 0.62, 0.0, 1.0, 0.0, -9.0, 0.0, 0.0)
	_region(_choices, 0.62, 1.0, 0.0, 1.0, 9.0, 0.0, 0.0, 0.0)
	_region(_complaint, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 36.0)
	_region(_scroll, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0, 42.0, -38.0)
	_region(_status, 0.0, 1.0, 1.0, 1.0, 0.0, 0.0, -34.0, 0.0)
	_region(_reception, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0)
	_region(_reception_count, 0.0, 0.22, 0.0, 0.0, 0.0, 0.0, 0.0, 55.0)
	_region(_reception_caption, 0.22, 1.0, 0.0, 0.0, 8.0, 0.0, 0.0, 24.0)
	_region(_reception_label, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0, 60.0, -52.0)
	_region(_call_button, 0.0, 1.0, 1.0, 1.0, 0.0, 0.0, -48.0, -4.0)
	_region(_questions_scroll, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0, 0.0, -72.0)
	_region(_free_row, 0.0, 1.0, 1.0, 1.0, 0.0, 0.0, -66.0, -22.0)
	_region(_hint, 0.0, 1.0, 1.0, 1.0, 0.0, 0.0, -22.0, 0.0)
	_call_button.custom_minimum_size = Vector2(0.0, 44.0)


func _region(control: Control, left: float, right: float, top: float, bottom: float,
		left_offset: float, right_offset: float, top_offset: float, bottom_offset: float) -> void:
	control.anchor_left = left
	control.anchor_right = right
	control.anchor_top = top
	control.anchor_bottom = bottom
	control.offset_left = left_offset
	control.offset_right = right_offset
	control.offset_top = top_offset
	control.offset_bottom = bottom_offset


## Keep the panel centred on the bottom edge and capped at its authored width.
## Anchors, rather than a one-time pixel position, keep it correct after a window
## resize or a UI-scale change.
func _layout_panel() -> void:
	if _root == null or _panel == null:
		return
	var viewport_width := maxf(_root.size.x, 1.0)
	var viewport_height := maxf(_root.size.y, 1.0)
	var width := minf(card_width, maxf(1.0, viewport_width - 2.0 * edge_margin))
	var height := minf(panel_height, maxf(1.0, viewport_height - 2.0 * edge_margin))
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -width * 0.5
	_panel.offset_right = width * 0.5
	_panel.offset_top = -height - edge_margin
	_panel.offset_bottom = -edge_margin


## The header: mode eyebrow, who is on the other side of the counter, and a close
## control that a mouse can reach without discovering a key first.
func _build_header() -> Control:
	var row := HBoxContainer.new()
	row.name = "Header"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	style.border_width_top = 3
	style.set_corner_radius_all(14)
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
	texture.fill_to = Vector2(0.0, 1.0)
	texture.width = 4
	texture.height = 128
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
	var was_visible := visible
	_set_modal_input_locked(true)
	if _session != null:
		visible = true
		_pop_in()
		_release_mouse()
		if not was_visible:
			opened.emit()
		return
	_show_reception()
	visible = true
	_pop_in()
	_release_mouse()
	if not was_visible:
		opened.emit()


## Open the patient currently at the counter, or show reception when nobody is
## ready. Returns true only when a live consultation was opened. `P` uses this
## explicit patient-menu entry point; the world E/HUD route in PlaySession uses
## InteractionSystem instead, so that route cannot bypass range and aim checks.
func open_current() -> bool:
	var session: Node = null
	# The spawner is authoritative when it has a current patient. In particular,
	# a dismissed consultation must not win over the next patient in the queue.
	if _spawner != null and _spawner.has_method("current_session"):
		session = _spawner.call("current_session") as Node
	if session == null:
		session = _session if is_instance_valid(_session) else null
	if session == null:
		session = _pending_session if is_instance_valid(_pending_session) else null
	if session != null and is_instance_valid(session) and session.has_method("is_live") \
			and bool(session.call("is_live")):
		open(session)
		return true
	# A session that has left the live phase is not a consultation to reopen.
	_disconnect_session()
	_session = null
	_pending_session = null
	if visible:
		_show_reception()
	else:
		open_reception()
	return false


## The card arrives with a short opacity fade. Its geometry never scales or
## moves, so opening a consultation cannot shake the surrounding gameplay UI.
func _pop_in() -> void:
	if _panel == null or _panel.size.x <= 0.0:
		return
	_panel.pivot_offset = Vector2.ZERO
	_panel.scale = Vector2.ONE
	if UiSettings.reduced_motion():
		_panel.modulate.a = 1.0
		return
	_panel.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_panel, "modulate:a", 1.0, 0.16)


func dismiss() -> void:
	var was_visible := visible
	visible = false
	_silence()
	_set_modal_input_locked(false)
	if was_visible:
		closed.emit()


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
		_pending_session = null
		_refresh_reception()


func _on_ready_to_serve(session: Node) -> void:
	# Arrival arms the patient action; it does not steal control from the player.
	_pending_session = session
	if _session == null:
		_show_reception()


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
		_disconnect_session()
		_session = null
		_pending_session = null
		dismiss()
		return
	_refresh_status()


## Show the console for one consultation.
func open(session: Node) -> void:
	var was_visible := visible
	if _session != session:
		_disconnect_session()
	_session = session
	_pending_session = null
	if _session.has_signal("phase_changed") \
			and not _session.is_connected("phase_changed", _on_session_phase_changed):
		_session.connect("phase_changed", _on_session_phase_changed)
	var engine: Node = session.get("engine") as Node
	var doc: Dictionary = engine.get("scenario") as Dictionary
	var patient: Dictionary = doc.get("patient", {})
	_patient_name.text = str(patient.get("display_name", "Patient"))
	var opening := str(doc.get("opening_line", doc.get("presenting_complaint", "")))
	_complaint.text = "“%s”" % opening
	# The patient is heard before they are read: the first line of every case is
	# spoken as the card arrives.
	var speech := _speech()
	if speech != null:
		var patient_identity := str(patient.get("patient_id", patient.get("display_name", "patient")))
		var gender := str(patient.get("gender", patient.get("sex", "")))
		speech.call("patient_says", opening, true, patient_identity, gender)
	_clear_transcript()
	_rebuild_questions()
	_free_edit.text = ""
	_eyebrow.text = _spaced("CONSULTATION")
	_complaint.visible = true
	_scroll.visible = true
	_status.visible = true
	_choices.visible = true
	_questions_scroll.visible = true
	_free_row.visible = true
	_hint.visible = true
	_close_button.visible = true
	_footer_hint.text = "P to close  ·  the consultation keeps running"
	visible = true
	_set_modal_input_locked(true)
	_pop_in()
	_reception.visible = false
	_release_mouse()
	_refresh_status()
	if not was_visible:
		opened.emit()


## Close the console without affecting the session.
func close() -> void:
	var was_visible := visible
	_disconnect_session()
	_session = null
	_pending_session = null
	# A closed card that keeps talking is the exact complaint this feature is
	# meant to answer, so the voice stops with the panel.
	_silence()
	_clear_transcript()
	_set_modal_input_locked(false)
	_show_reception()
	if was_visible:
		closed.emit()


func _disconnect_session() -> void:
	if _session == null or not is_instance_valid(_session):
		return
	if _session.has_signal("phase_changed") \
			and _session.is_connected("phase_changed", _on_session_phase_changed):
		_session.disconnect("phase_changed", _on_session_phase_changed)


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
	_disconnect_session()
	_session = null
	_eyebrow.text = _spaced("RECEPTION")
	_patient_name.text = "Waiting room"
	_reception.visible = true
	_choices.visible = false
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
		var identity := "patient"
		var engine: Node = null
		if _session != null:
			engine = _session.get("engine") as Node
		if engine != null:
			var scenario: Dictionary = engine.get("scenario") as Dictionary
			var patient: Dictionary = scenario.get("patient", {})
			identity = str(patient.get("patient_id", patient.get("display_name", "patient")))
			var gender := str(patient.get("gender", patient.get("sex", "")))
			voice.call("patient_says", answer, false, identity, gender)
		else:
			voice.call("patient_says", answer, false, identity)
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
	label.custom_minimum_size = Vector2(240.0, 0.0)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	label.custom_minimum_size = Vector2(240.0, 0.0)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	_status.tooltip_text = _status.text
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
