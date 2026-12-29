extends CanvasLayer
## Medicine information — what the database actually knows.
##
## Shows the record verbatim, including its verification status. If the record
## is a draft (everything in the shipped database is), the card says so, loudly.
## Never fills gaps: absent warnings show as "No warnings recorded — not the
## same as 'no warnings exist'."

signal closed()

const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")
const ThemeFactory := preload("res://scripts/ui/pps_ui_theme.gd")

@onready var _name: Label = $Panel/Margin/VBox/Name
@onready var _brands: Label = $Panel/Margin/VBox/Brands
@onready var _chips: Label = $Panel/Margin/VBox/Chips
@onready var _indications: Label = $Panel/Margin/VBox/Indications
@onready var _warnings: Label = $Panel/Margin/VBox/Warnings
@onready var _status: Label = $Panel/Margin/VBox/StatusLine
@onready var _panel: PanelContainer = $Panel
@onready var _scrim: ColorRect = $Scrim


func _ready() -> void:
	MenuStyle.apply(self)
	MenuStyle.style_scrim(_scrim, 0.82)
	_brands.add_theme_color_override("font_color", MenuStyle.MUTED)
	$Panel/Margin/VBox/Close.grab_focus()
	_panel.visible = false
	_scrim.visible = false


## d is a medicine record dictionary as stored in data/medicines/records/*.json.
func set_medicine(d: Dictionary) -> void:
	_name.text = str(d.get("generic_name", d.get("medicine_id", "Medicine")))
	var brands := PackedStringArray()
	for b in d.get("brand_names", []):
		brands.append(str(b))
	var brand_text := ", ".join(brands)
	_brands.text = ("Brands: %s" % brand_text) if brands.size() > 0 else "Demo / practice record"

	var strength: Dictionary = d.get("strength", {})
	var strength_text := "strength unknown"
	if not strength.is_empty():
		var value_text := "%s %s" % [str(strength.get("value", "?")), str(strength.get("unit", ""))]
		strength_text = value_text.strip_edges()

	var routes := PackedStringArray()
	for r in d.get("route", d.get("routes", [])):
		routes.append(str(r))

	var pack := ""
	var pack_size: Dictionary = d.get("pack_size", {})
	if not pack_size.is_empty():
		pack = " · pack of %s %s" % [str(pack_size.get("count", "?")), str(pack_size.get("unit", ""))]

	_chips.text = "%s · %s · %s%s" % [
		str(d.get("dosage_form", "form unknown")),
		strength_text,
		", ".join(routes) if routes.size() > 0 else "route unknown",
		pack,
	]

	var clinical: Dictionary = d.get("clinical", {})

	var indications := PackedStringArray()
	for i in clinical.get("indications", d.get("indications", [])):
		indications.append(str(i))
	if indications.size() > 0:
		_indications.text = "Indications: %s" % "; ".join(indications)
	else:
		_indications.text = "No indications recorded."

	var warnings := PackedStringArray()
	for w in clinical.get("warnings", d.get("warnings", [])):
		warnings.append(str(w))
	if warnings.size() > 0:
		_warnings.text = "\n".join(warnings)
	else:
		_warnings.text = "No warnings recorded — not the same as 'no warnings exist'."

	var verification: Dictionary = d.get("verification", {})
	var status := str(verification.get("status", d.get("verification_status", "draft")))
	var reviewed_by = verification.get("reviewed_by", d.get("reviewed_by", null))
	if status == "clinically_reviewed" and reviewed_by != null and str(reviewed_by) != "":
		_status.text = "Record status: clinically reviewed by %s." % str(reviewed_by)
		_status.add_theme_color_override("font_color", ThemeFactory.COL_EMERALD)
	else:
		_status.text = ("Record status: %s%s — no named pharmacist has reviewed"
			+ " this record. Shown for practice only.") % [
			status,
			" (needs review)" if bool(verification.get("needs_review", true)) else "",
		]
		_status.add_theme_color_override("font_color", ThemeFactory.COL_GOLD)

	_panel.visible = true
	_scrim.visible = true


func open() -> void:
	_panel.visible = true
	_scrim.visible = true


func close() -> void:
	_panel.visible = false
	_scrim.visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	# Only while this card is on screen. Ungated, this handler read Escape
	# everywhere in the pharmacy and marked it handled before PlaySession could
	# route it to the pause menu, so Escape looked dead — and it "closed" a card
	# that was already closed.
	if _panel.visible and event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()
