extends CanvasLayer
## Compact stock browser for a focused medicine shelf.

var _display: Node3D
var _database: Node
var _inventory: Node
var _interaction: Node
var _router: Node
var _selected_id := ""
var _modal_input_locked := false
var _restore_move_enabled := true
var _restore_look_enabled := true
var _restore_gameplay_actions_enabled := true
var _restore_mouse_captured := true
var _title: Label
var _cards: GridContainer
var _details: Label
var _status: Label
var _take_button: Button


func _ready() -> void:
	layer = 7
	_build()
	visible = false


func bind(database: Node, inventory: Node, interaction: Node, router: Node) -> void:
	_database = database
	_inventory = inventory
	_interaction = interaction
	_router = router


func open(display: Node3D, items: Array) -> void:
	_display = display
	_selected_id = ""
	_title.text = str(display.get("display_name")).to_upper()
	_build_cards(items)
	_details.text = "SELECT A MEDICINE"
	_status.text = ""
	_take_button.disabled = true
	visible = true
	_set_modal_input_locked(true)


func close() -> void:
	visible = false
	_selected_id = ""
	_set_modal_input_locked(false)


func _set_modal_input_locked(locked: bool) -> void:
	if _router == null or not _router.has_method("set_gameplay_actions_enabled"):
		return
	if locked == _modal_input_locked:
		return
	_modal_input_locked = locked
	if locked:
		_restore_move_enabled = bool(_router.get("move_enabled"))
		_restore_look_enabled = bool(_router.get("look_enabled"))
		_restore_gameplay_actions_enabled = bool(_router.get("gameplay_actions_enabled"))
		_restore_mouse_captured = bool(_router.get("mouse_captured"))
		_router.set("move_enabled", false)
		_router.set("look_enabled", false)
		_router.call("set_gameplay_actions_enabled", false)
		_router.call("release_mouse")
	else:
		_router.set("move_enabled", _restore_move_enabled)
		_router.set("look_enabled", _restore_look_enabled)
		_router.call("set_gameplay_actions_enabled", _restore_gameplay_actions_enabled)
		if _restore_mouse_captured:
			_router.call("capture_mouse")
		else:
			_router.call("release_mouse")


func _build() -> void:
	var theme_resource := load("res://theme/tokens.tres") as Theme
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	var scrim := ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.01, 0.02, 0.018, 0.78)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(scrim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -470.0
	panel.offset_top = -320.0
	panel.offset_right = 470.0
	panel.offset_bottom = 320.0
	if theme_resource != null:
		panel.theme = theme_resource
	root.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	panel.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)

	var header := HBoxContainer.new()
	column.add_child(header)
	_title = Label.new()
	_title.text = "SHELF STOCK"
	_title.add_theme_font_size_override("font_size", 22)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title)
	var close_button := Button.new()
	close_button.text = "CLOSE"
	close_button.pressed.connect(close)
	header.add_child(close_button)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0, 2)
	divider.color = Color(0.949, 0.788, 0.298, 1)
	column.add_child(divider)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_cards = GridContainer.new()
	_cards.columns = 3
	_cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards.add_theme_constant_override("h_separation", 12)
	_cards.add_theme_constant_override("v_separation", 12)
	scroll.add_child(_cards)

	_details = Label.new()
	_details.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details.add_theme_font_size_override("font_size", 15)
	column.add_child(_details)

	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_font_size_override("font_size", 12)
	column.add_child(_status)

	_take_button = Button.new()
	_take_button.text = "TAKE TO HAND"
	_take_button.custom_minimum_size = Vector2(0, 48)
	_take_button.disabled = true
	_take_button.pressed.connect(_take_selected)
	column.add_child(_take_button)


func _build_cards(items: Array) -> void:
	for child in _cards.get_children():
		child.queue_free()
	for value in items:
		var medicine_id := str(value)
		var record: Resource = _database.call("get_record", medicine_id)
		if record == null:
			continue
		var button := Button.new()
		button.custom_minimum_size = Vector2(260, 100)
		var count := int(_display.call("stock_count_for", medicine_id))
		button.text = "%s\n%s · %s\n%s" % [
			str(record.get("generic_name")),
			str(record.get("strength_text")),
			str(record.get("dosage_form")).to_upper(),
			_classification(str(record.get("prescription_classification")), count),
		]
		button.pressed.connect(_select.bind(medicine_id))
		_cards.add_child(button)
	if _cards.get_child_count() == 0:
		_status.text = "NO STOCK HERE"


func _select(medicine_id: String) -> void:
	var result: Dictionary = _display.call("select_medicine", medicine_id)
	if not bool(result.get("ok", false)):
		_status.text = str(result.get("reason", "Medicine unavailable"))
		_take_button.disabled = true
		return
	_selected_id = medicine_id
	var record: Resource = _database.call("get_record", medicine_id)
	var stock: Dictionary = _display.call("check_stock")
	var count := int(stock.get("total", 0))
	var review := "REVIEW REQUIRED" if not bool(record.call("is_teachable")) else "REVIEWED"
	_details.text = "%s  ·  %s  ·  %s" % [
		str(record.get("generic_name")),
		str(record.get("strength_text")),
		str(record.get("dosage_form")).to_upper(),
	]
	_status.text = _classification(
		str(record.get("prescription_classification")), count, review)
	_take_button.disabled = str(_display.call("batch_for", medicine_id)) == ""


func _take_selected() -> void:
	if _selected_id == "" or _display == null:
		return
	var record: Resource = _database.call("get_record", _selected_id)
	var batch_id := str(_display.call("batch_for", _selected_id))
	if batch_id == "":
		_status.text = "NO STOCK AVAILABLE"
		_take_button.disabled = true
		return

	var forms: PackedStringArray = record.get("asset_forms")
	var packed: PackedScene
	for asset_id in forms:
		var path := "res://assets/pack/%s.glb" % str(asset_id)
		if ResourceLoader.exists(path):
			packed = load(path) as PackedScene
			if packed != null:
				break
	if packed == null:
		_status.text = "3D PACKAGE ASSET UNAVAILABLE"
		push_warning("MedicineShelfPanel: no package asset for %s" % _selected_id)
		return

	var package := packed.instantiate() as Node3D
	if package == null:
		_status.text = "PACKAGE COULD NOT BE CREATED"
		push_error("MedicineShelfPanel: package asset root is not Node3D")
		return
	package.set_script(load("res://scripts/interaction/medicine_carry_item.gd"))
	package.set("interaction_id", "IX_MEDICINE_" + _selected_id)
	package.set("display_name", str(record.get("generic_name")))
	package.set("inventory", _inventory)
	package.set("batch_id", batch_id)
	package.set("medicine_id", _selected_id)
	var world := get_tree().current_scene
	if world == null:
		package.queue_free()
		_status.text = "WORLD SCENE UNAVAILABLE"
		push_error("MedicineShelfPanel: current scene is unavailable")
		return
	var spawn_transform := _display.global_transform
	spawn_transform.origin += spawn_transform.basis.y * 1.25 \
		- spawn_transform.basis.z * 0.28
	world.add_child(package)
	package.global_transform = spawn_transform
	package.call("set_home_transform")
	var result: Dictionary = _interaction.call("pick_up_specific", package)
	if not bool(result.get("ok", false)):
		package.queue_free()
		_status.text = str(result.get("reason", "PICKUP FAILED")).to_upper()
		return
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.call("play_world", "pill_bottle_clink", package.global_position)
	close()


func _classification(value: String, count: int = -1, review: String = "") -> String:
	var label: String = str({
		"otc": "OTC",
		"pharmacy_only": "PHARMACY ONLY",
		"prescription": "PRESCRIPTION",
	}.get(value, value.to_upper()))
	if count >= 0:
		label += "  ·  %d IN STOCK" % count
	if review != "":
		label += "  ·  " + review
	return label


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
