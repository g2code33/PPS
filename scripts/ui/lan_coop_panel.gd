extends Control
## LAN Co-op test panel — Host / Join Localhost for the 2-player shift co-op.
##
## Opened from the pause menu's "LAN co-op (test)" row; closed with Back (or
## Escape, which steps back to the pause menu exactly like the settings
## overlay does). This is deliberately a *test* panel: it exposes the session
## manager's raw entry points so a developer can verify the ENet contract on
## two machines before any gameplay UI is built on top of it.
##
## Layering rule (mirrors player_settings.gd): while this panel is open the
## pause menu's own panel is hidden but the input parking done by
## pause_menu.open() stays in force — opening a second layer must not
## re-snapshot or restore the camera state underneath it.

## The panel wants to go back to the pause menu. The host (pause menu)
## reconnects its panel; nothing here knows where it lives.
signal closed()

var _last_error := ""

@onready var _status: Label = $Center/Panel/Margin/Column/Status
@onready var _host: Button = $Center/Panel/Margin/Column/Host
@onready var _join: Button = $Center/Panel/Margin/Column/Join
@onready var _disconnect: Button = $Center/Panel/Margin/Column/Disconnect
@onready var _back: Button = $Center/Panel/Margin/Column/Back
@onready var _coop: Node = $CoopSession


func _ready() -> void:
	visible = false
	_coop.connect("session_state_changed", _on_session_state_changed)
	_coop.connect("session_error", _on_session_error)
	_coop.connect("peer_joined", _on_peer_joined)
	_coop.connect("peer_left", _on_peer_left)
	_refresh_status()


func open() -> void:
	visible = true
	_refresh_status()
	_host.grab_focus()


## Normal exit: hide, then tell the host to show the pause menu again.
func close() -> void:
	visible = false
	closed.emit()


## Exit used by pause_menu.close() when the whole pause layer is dismissed —
## the menu is already going away, so no round trip back through `closed`.
func force_close() -> void:
	visible = false


func is_open() -> bool:
	return visible


func _unhandled_input(event: InputEvent) -> void:
	# One Escape per layer: the panel consumes the key and returns to the
	# pause menu, so the play scene never sees it and cannot double-route.
	if visible and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		close()


func _on_host_pressed() -> void:
	var result: Dictionary = _coop.call("host_game")
	if bool(result.get("ok", false)):
		_last_error = ""
	else:
		_last_error = str(result.get("reason", "host_failed"))
	_refresh_status()


func _on_join_pressed() -> void:
	var result: Dictionary = _coop.call("join_game", "127.0.0.1")
	if bool(result.get("ok", false)):
		_last_error = ""
	else:
		_last_error = str(result.get("reason", "join_failed"))
	_refresh_status()


func _on_disconnect_pressed() -> void:
	_coop.call("close_session")
	_last_error = ""
	_refresh_status()


func _on_back_pressed() -> void:
	close()


func _on_session_state_changed(_previous: String, _current: String) -> void:
	_refresh_status()


func _on_session_error(reason: String) -> void:
	_last_error = reason
	_refresh_status()


func _on_peer_joined(peer_id: int) -> void:
	_last_error = ""
	_refresh_status("peer %d joined" % peer_id)


func _on_peer_left(peer_id: int) -> void:
	_refresh_status("peer %d left" % peer_id)


func _refresh_status(note: String = "") -> void:
	var state := str(_coop.call("get_state_name"))
	var text := "SESSION: %s" % state
	if state == "HOSTING":
		text += "  ·  port %d  ·  waiting for intern" % int(_coop.get("port"))
	elif state == "CONNECTING":
		text += "  ·  connecting to 127.0.0.1:%d" % int(_coop.get("port"))
	elif state == "CONNECTED":
		text += "  ·  2/2 players on 127.0.0.1:%d" % int(_coop.get("port"))
	if note != "":
		text += "\n%s" % note
	if _last_error != "":
		text += "\nLast error: %s" % _last_error
	_status.text = text
