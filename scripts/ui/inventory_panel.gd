extends CanvasLayer
## Inventory — a read-only window onto the ledger.
##
## Rows arrive as plain dicts via set_items():
##   {medicine_id, total, unit, expiry_label, reorder (bool)}
## The panel never mutates stock; movements belong to the dispensing workflow.

signal closed()

const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")
const ThemeFactory := preload("res://scripts/ui/pps_ui_theme.gd")

@onready var _rows: VBoxContainer = $Panel/Margin/VBox/Scroll/Rows
@onready var _empty: Label = $Panel/Margin/VBox/Empty
@onready var _panel: PanelContainer = $Panel
@onready var _scrim: ColorRect = $Scrim


func _ready() -> void:
	MenuStyle.apply(self)
	MenuStyle.style_scrim(_scrim, 0.82)
	$Panel/Margin/VBox/TitleRow/Legend.add_theme_color_override("font_color", MenuStyle.MUTED)
	$Panel/Margin/VBox/Empty.add_theme_color_override("font_color", MenuStyle.MUTED)
	$Panel/Margin/VBox/Footnote.add_theme_color_override("font_color", MenuStyle.MUTED)
	_panel.visible = false
	_scrim.visible = false
	$Panel/Margin/VBox/Close.grab_focus()


func set_items(items: Array) -> void:
	for child in _rows.get_children():
		child.queue_free()
	_empty.visible = items.is_empty()
	for item in items:
		_rows.add_child(_row(item))
	_panel.visible = true
	_scrim.visible = true


func _row(item: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	MenuStyle.style_panel(card)
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 14)
	card.add_child(hbox)

	var name := Label.new()
	name.text = str(item.get("medicine_id", "unknown"))
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.add_theme_font_size_override("font_size", 15)
	name.add_theme_color_override("font_color", MenuStyle.PAPER)
	hbox.add_child(name)

	var expiry := Label.new()
	expiry.text = str(item.get("expiry_label", ""))
	expiry.custom_minimum_size = Vector2(150, 0)
	expiry.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	expiry.add_theme_font_size_override("font_size", 12)
	expiry.add_theme_color_override("font_color", MenuStyle.MUTED)
	hbox.add_child(expiry)

	var total := Label.new()
	var count := int(item.get("total", 0))
	var unit := str(item.get("unit", "units"))
	total.text = "%d %s" % [count, unit]
	total.custom_minimum_size = Vector2(110, 0)
	total.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	total.add_theme_font_size_override("font_size", 15)
	total.add_theme_color_override("font_color", ThemeFactory.COL_EMERALD)
	hbox.add_child(total)

	if bool(item.get("reorder", false)):
		var flag := Label.new()
		flag.text = "REORDER"
		flag.custom_minimum_size = Vector2(80, 0)
		flag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		flag.add_theme_font_size_override("font_size", 11)
		flag.add_theme_color_override("font_color", ThemeFactory.COL_GOLD)
		hbox.add_child(flag)
	return card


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
