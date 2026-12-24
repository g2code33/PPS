extends CanvasLayer
## InteractionPrompt — the on-screen feedback for the interaction system.
##
## Feedback policy (this is a teaching tool, not an action game)
## ------------------------------------------------------------
##   * **No glow, no blink, no pulsing.** The prompt is a static panel. Motion
##     draws the eye away from the object the student is meant to be looking at,
##     and a blinking outline is a thing to be switched off in an options menu
##     rather than a feature.
##   * **A single thin outline** on the addressed object, drawn by a
##     `MeshInstance3D` with a plain unshaded material — no post-process, no
##     outline shader, no per-frame allocation.
##   * **Words, not icons.** The panel names the object and lists its verbs, so a
##     student learns the vocabulary ("Inspect", "Browse", "Take a reading")
##     rather than memorising glyphs.
##   * **Disabled actions are shown with their reason.** "Locked" tells the
##     student what the world is like; hiding the button tells them nothing and
##     invites them to press it repeatedly.
##
## Both perspectives use the same panel. It is anchored to the screen, not to the
## object, precisely so that it cannot end up behind the character in third person.

## Outline colour. Chosen to read against the room's pale interiors without
## becoming a highlight effect.
@export var outline_color: Color = Color(0.42, 0.68, 0.86, 0.85)
## Crosshair size in pixels. Small: it marks the centre, it does not frame it.
@export var crosshair_size: float = 6.0
## Seconds the result flash stays on screen. A flash, here, is a single change of
## a text line's colour, not an animation.
@export var result_display_seconds: float = 1.6

var _system: Variant = null
var _panel: PanelContainer
var _title: Label
var _body: VBoxContainer
var _result: Label
var _crosshair: Control
var _result_timer: float = 0.0

var _outline: MeshInstance3D = null
var _outline_parent: Node3D = null


func _ready() -> void:
	layer = 5
	_build()
	set_system(null)


func _build() -> void:
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_crosshair = Control.new()
	_crosshair.name = "Crosshair"
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# A tiny four-arm cross rather than a dot: a dot disappears against the pale
	# shelf fronts, which is most of what the player looks at.
	var h := ColorRect.new()
	h.color = outline_color
	# Decorative crosshair arms must not consume the center click that captures
	# the Web pointer or interacts with the world.
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.size = Vector2(crosshair_size * 3.0, 1.0)
	h.position = Vector2(-crosshair_size * 1.5, 0.0)
	_crosshair.add_child(h)
	var v := ColorRect.new()
	v.color = outline_color
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.size = Vector2(1.0, crosshair_size * 3.0)
	v.position = Vector2(0.0, -crosshair_size * 1.5)
	_crosshair.add_child(v)
	root.add_child(_crosshair)

	_panel = PanelContainer.new()
	_panel.name = "Panel"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_panel.position = Vector2(-140.0, -190.0)
	_panel.custom_minimum_size = Vector2(280.0, 0.0)
	root.add_child(_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 9)
	margin.add_theme_constant_override("margin_bottom", 9)
	_panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	margin.add_child(box)

	_title = Label.new()
	_title.name = "Title"
	_title.add_theme_font_size_override("font_size", 16)
	box.add_child(_title)

	_body = VBoxContainer.new()
	_body.name = "Body"
	_body.add_theme_constant_override("separation", 2)
	box.add_child(_body)

	_result = Label.new()
	_result.name = "Result"
	_result.add_theme_font_size_override("font_size", 13)
	_result.modulate = Color(1, 1, 1, 0)
	box.add_child(_result)


func set_system(system: Node) -> void:
	if _system != null:
		_system.target_changed.disconnect(_on_target_changed)
		_system.prompt_changed.disconnect(_on_prompt_changed)
		_system.action_completed.disconnect(_on_action_completed)
		_system.carrying_changed.disconnect(_on_carrying_changed)
	_system = system
	if _system == null:
		_panel.visible = false
		return
	_system.target_changed.connect(_on_target_changed)
	_system.prompt_changed.connect(_on_prompt_changed)
	_system.action_completed.connect(_on_action_completed)
	_system.carrying_changed.connect(_on_carrying_changed)


func _process(delta: float) -> void:
	if _result_timer > 0.0:
		_result_timer -= delta
		# Linear fade over the last third only. An always-fading line is motion.
		_result.modulate.a = 1.0 if _result_timer > result_display_seconds / 3.0 \
			else _result_timer / (result_display_seconds / 3.0)
		if _result_timer <= 0.0:
			_result.modulate.a = 0.0


func _on_target_changed(target: Node3D) -> void:
	_set_outline(target)
	_panel.visible = target != null


func _on_prompt_changed(target: Node3D, actions: Array) -> void:
	_render(target, actions)


func _render(target: Node3D, actions: Array) -> void:
	for child in _body.get_children():
		child.queue_free()
	if target == null:
		_panel.visible = false
		return
	_panel.visible = true
	_title.text = str(target.get("display_name"))
	var description := str(target.get("description"))
	if description != "":
		var note := Label.new()
		note.text = description
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.add_theme_font_size_override("font_size", 12)
		note.modulate = Color(0.82, 0.85, 0.88)
		_body.add_child(note)
	var key := _interact_key()
	var lines: Array = _system.call("prompt_lines")
	# The one line pressing [E] performs is the object's first ENABLED action.
	# Only that row names the key; the rest are alternate verbs (and disabled
	# actions), shown so the student knows the object's whole vocabulary.
	var default_index := -1
	for i in actions.size():
		if bool(actions[i].get("enabled", true)):
			default_index = i
			break
	for i in lines.size():
		var row := Label.new()
		var prefix := "      " if i != default_index else "[%s] " % key
		row.text = prefix + str(lines[i])
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_theme_font_size_override("font_size", 13)
		_body.add_child(row)


func _on_action_completed(_target: Node3D, action_id: String, result: Dictionary) -> void:
	var ok := bool(result.get("ok", false))
	var message: String
	if ok:
		message = action_id.capitalize()
		if result.has("state"):
			message += " — " + str(result["state"])
	else:
		message = str(result.get("reason", "not possible")).capitalize()
	_result.text = message
	_result.modulate = Color(0.68, 0.86, 0.68) if ok else Color(0.90, 0.72, 0.58)
	_result.modulate.a = 1.0
	_result_timer = result_display_seconds
	_play_ui("ui_confirm" if ok else "ui_error")


func _on_carrying_changed(obj: Node3D) -> void:
	if obj == null:
		return
	_result.text = "Carrying " + str(obj.get("display_name"))
	_result.modulate = Color(0.82, 0.85, 0.88)
	_result.modulate.a = 1.0
	_result_timer = result_display_seconds
	_play_ui("ui_click")


# --- the outline ------------------------------------------------------------

## One shared unshaded wireframe box, re-used for every target. Building a new
## mesh per highlight would allocate on every step; leaking one would be worse.
func _set_outline(target: Node3D) -> void:
	if _outline != null and is_instance_valid(_outline):
		_outline.queue_free()
		_outline = null
	if target == null:
		return
	var aabb := _bounds_of(target)
	if aabb.size == Vector3.ZERO:
		return
	var mesh := BoxMesh.new()
	mesh.size = aabb.size * 1.06
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = outline_color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	mat.no_depth_test = false
	mesh.material = mat
	_outline = MeshInstance3D.new()
	_outline.name = "InteractionOutline"
	_outline.mesh = mesh
	_outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var scene := target.get_tree().current_scene
	if scene == null:
		scene = target.get_parent()
	if scene == null:
		scene = target
	scene.add_child(_outline)
	_outline.global_position = aabb.get_center()


## Union of the visible meshes under the target, in world space. A furniture
## instance's visual is one mesh per node, so this is cheap and exact.
func _bounds_of(target: Node3D) -> AABB:
	var found := false
	var out := AABB()
	var bounds_root := target
	if target.has_method("interaction_bounds_root"):
		bounds_root = target.call("interaction_bounds_root") as Node3D
	if bounds_root == null:
		bounds_root = target
	for child in bounds_root.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi.mesh == null:
			continue
		var box := mi.global_transform * mi.get_aabb()
		out = box if not found else out.merge(box)
		found = true
	if found:
		return out
	# Fall back to the object's own position so the outline still says "here".
	return AABB(target.global_position - Vector3(0.15, 0.15, 0.15), Vector3(0.3, 0.3, 0.3))


## The key that triggers the default interaction, rendered as the student would
## press it (rebinds in Settings show up without a restart).
func _interact_key() -> String:
	for ev in InputMap.action_get_events("interact"):
		if ev is InputEventKey:
			var code: int = ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode
			return OS.get_keycode_string(code)
	return "E"


## One-line passthrough to the project's audio router (PR #17). Optional: a missing
## router is a warning-free no-op, never an error.
func _play_ui(event_id: String) -> void:
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.call("play_ui", event_id)
