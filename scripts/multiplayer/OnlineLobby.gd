extends Control

@onready var address_edit: LineEdit = $CenterContainer/Panel/VBoxContainer/AddressEdit
@onready var port_edit: LineEdit = $CenterContainer/Panel/VBoxContainer/PortEdit
@onready var player_name_edit: LineEdit = $CenterContainer/Panel/VBoxContainer/PlayerNameEdit
@onready var host_button: Button = $CenterContainer/Panel/VBoxContainer/HostButton
@onready var join_button: Button = $CenterContainer/Panel/VBoxContainer/JoinButton
@onready var start_button: Button = $CenterContainer/Panel/VBoxContainer/StartButton
@onready var back_button: Button = $CenterContainer/Panel/VBoxContainer/BackButton
@onready var status_label: Label = $CenterContainer/Panel/VBoxContainer/StatusLabel
@onready var player_list: Label = $CenterContainer/Panel/VBoxContainer/PlayerList

var _peer: ENetMultiplayerPeer = null
var _match_started := false
var _player_names: Dictionary = {}
var _registered_peers: Dictionary = {}
var _connection_timer: Timer
var _keypad_panel: PanelContainer
var _keypad_title: Label
var _keypad_grid: GridContainer
var _active_edit: LineEdit
var _replace_keypad_text := true

func _ready() -> void:
	host_button.pressed.connect(_on_host_pressed)
	join_button.pressed.connect(_on_join_pressed)
	start_button.pressed.connect(_on_start_pressed)
	back_button.pressed.connect(_on_back_pressed)
	_connection_timer = Timer.new()
	_connection_timer.one_shot = true
	_connection_timer.wait_time = 12.0
	_connection_timer.timeout.connect(_on_connection_timeout)
	add_child(_connection_timer)
	address_edit.virtual_keyboard_enabled = false
	address_edit.virtual_keyboard_show_on_focus = false
	address_edit.select_all_on_focus = true
	address_edit.gui_input.connect(_on_address_edit_gui_input)
	port_edit.virtual_keyboard_enabled = false
	port_edit.virtual_keyboard_show_on_focus = false
	port_edit.select_all_on_focus = true
	port_edit.gui_input.connect(_on_port_edit_gui_input)
	_build_touch_keypad()
	status_label.text = "Ready to host or join."
	if _has_active_peer():
		if multiplayer.is_server():
			_player_names[1] = "Host"
			_registered_peers[1] = true
			for peer_id in multiplayer.get_peers():
				_player_names[peer_id] = "Player %d" % peer_id
				_registered_peers[peer_id] = true
			_broadcast_player_list()
		else:
			_player_names[multiplayer.get_unique_id()] = _get_local_player_name("Player")
	_update_player_list()
	_refresh_controls()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

func _input(event: InputEvent) -> void:
	if not (event is InputEventScreenTouch and event.pressed):
		return
	if address_edit.get_global_rect().has_point(event.position):
		_open_keypad(address_edit)
		get_viewport().set_input_as_handled()
	elif port_edit.get_global_rect().has_point(event.position):
		_open_keypad(port_edit)
		get_viewport().set_input_as_handled()
	elif _keypad_panel.visible and _keypad_panel.get_global_rect().has_point(event.position):
		return
	elif host_button.get_global_rect().has_point(event.position):
		_on_host_pressed()
		get_viewport().set_input_as_handled()
	elif join_button.get_global_rect().has_point(event.position):
		_on_join_pressed()
		get_viewport().set_input_as_handled()
	elif start_button.get_global_rect().has_point(event.position):
		_on_start_pressed()
		get_viewport().set_input_as_handled()
	elif back_button.get_global_rect().has_point(event.position):
		_on_back_pressed()
		get_viewport().set_input_as_handled()

func _on_host_pressed() -> void:
	_hide_virtual_keyboard()
	var port := _parse_port()
	if port == -1:
		return

	_clear_peer()
	_peer = ENetMultiplayerPeer.new()
	var error := _peer.create_server(port, 1)
	if error != OK:
		status_label.text = "Could not host UDP port %d: %s." % [port, error_string(error)]
		push_error("ENet server creation failed on UDP port %d: %s" % [port, error_string(error)])
		_peer = null
		_refresh_controls()
		return

	multiplayer.multiplayer_peer = _peer
	_player_names.clear()
	var local_peer_id := multiplayer.get_unique_id()
	_player_names[local_peer_id] = _get_local_player_name("Host")
	_registered_peers.clear()
	_registered_peers[local_peer_id] = true
	status_label.text = "Hosting on UDP port %d. Use 127.0.0.1 on this PC or its LAN IPv4 address to join." % port
	print("[Multiplayer] Hosting UDP port %d as peer %d." % [port, multiplayer.get_unique_id()])
	_update_player_list()
	_refresh_controls()

func _on_join_pressed() -> void:
	_hide_virtual_keyboard()
	var address := address_edit.text.strip_edges()
	var port := _parse_port()
	if port == -1:
		return
	if address.is_empty():
		status_label.text = "Enter the host's IPv4 address."
		_refresh_controls()
		return
	if not address.is_valid_ip_address() or address.contains(":"):
		status_label.text = "Enter a valid IPv4 address, such as 192.168.1.20."
		_refresh_controls()
		return

	_clear_peer()
	_peer = ENetMultiplayerPeer.new()
	var error := _peer.create_client(address, port)
	if error != OK:
		status_label.text = "Could not connect to %s:%d: %s." % [address, port, error_string(error)]
		push_error("ENet client creation failed for %s:%d: %s" % [address, port, error_string(error)])
		_peer = null
		_refresh_controls()
		return

	multiplayer.multiplayer_peer = _peer
	status_label.text = "Connecting to %s:%d..." % [address, port]
	print("[Multiplayer] Connecting to %s:%d." % [address, port])
	_connection_timer.start()
	_refresh_controls()

func _on_start_pressed() -> void:
	if not _has_active_peer() or not multiplayer.is_server():
		return
	if _match_started:
		return
	if not _can_start_match():
		status_label.text = "Wait for the connected player to finish joining."
		return
	_match_started = true
	var error := rpc("begin_match")
	if error != OK:
		_match_started = false
		status_label.text = "Could not start the match: %s." % error_string(error)
		push_error("Failed to send the match-start RPC: %s" % error_string(error))

@rpc("authority", "call_local", "reliable")
func begin_match() -> void:
	_match_started = true
	_refresh_controls()
	var error := get_tree().change_scene_to_file("res://scenes/ArenaMode.tscn")
	if error != OK:
		push_error("Could not open the online arena (error %d)." % error)
		status_label.text = "Match start failed to load the arena."

func _on_peer_connected(peer_id: int) -> void:
	_player_names[peer_id] = "Joining..."
	_registered_peers.erase(peer_id)
	status_label.text = "Peer %d connected. Waiting for player details." % peer_id
	print("[Multiplayer] Peer %d connected to lobby." % peer_id)
	_broadcast_player_list()
	_refresh_controls()

func _on_peer_disconnected(peer_id: int) -> void:
	_player_names.erase(peer_id)
	_registered_peers.erase(peer_id)
	status_label.text = "Peer %d disconnected. Waiting for a new opponent." % peer_id
	print("[Multiplayer] Peer %d disconnected from lobby." % peer_id)
	_match_started = false
	_broadcast_player_list()
	_refresh_controls()

func _on_connected_to_server() -> void:
	_connection_timer.stop()
	_player_names.clear()
	_player_names[multiplayer.get_unique_id()] = _get_local_player_name("Player")
	status_label.text = "Connected to the host. Waiting for the match to begin."
	print("[Multiplayer] Connected to server as peer %d." % multiplayer.get_unique_id())
	var error := rpc_id(1, "register_player", _player_names[multiplayer.get_unique_id()])
	if error != OK:
		status_label.text = "Connected, but player registration failed: %s." % error_string(error)
		push_error("Failed to register player with the host: %s" % error_string(error))
	_refresh_controls()

func _on_connection_failed() -> void:
	status_label.text = "Connection failed. Confirm the address and port, then try again."
	print("[Multiplayer] Connection to server failed.")
	_clear_peer()
	_refresh_controls()

func _on_server_disconnected() -> void:
	status_label.text = "The host disconnected. Returning to the main menu."
	print("[Multiplayer] Server disconnected while in lobby.")
	_clear_peer()
	_match_started = false
	_refresh_controls()
	var error := get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
	if error != OK:
		push_error("Could not return to the main menu after server disconnect: %s" % error_string(error))

func _on_connection_timeout() -> void:
	if not _has_active_peer() or multiplayer.is_server():
		return
	status_label.text = "Connection timed out. Check the host address, port, and firewall."
	print("[Multiplayer] Connection attempt timed out.")
	_clear_peer()
	_refresh_controls()

@rpc("any_peer", "call_remote", "reliable")
func register_player(display_name: String) -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if not multiplayer.get_peers().has(peer_id):
		push_warning("[Multiplayer] Ignored lobby registration from unknown peer %d." % peer_id)
		return
	_player_names[peer_id] = _sanitize_player_name(display_name, "Player %d" % peer_id)
	_registered_peers[peer_id] = true
	status_label.text = "%s joined as peer %d. The host can start the match." % [_player_names[peer_id], peer_id]
	print("[Multiplayer] Registered %s as peer %d." % [_player_names[peer_id], peer_id])
	_broadcast_player_list()
	_refresh_controls()

@rpc("authority", "call_remote", "reliable")
func sync_player_list(player_names: Dictionary) -> void:
	_player_names = player_names.duplicate()
	_update_player_list()
	_refresh_controls()

func _broadcast_player_list() -> void:
	_update_player_list()
	if _has_active_peer() and multiplayer.is_server():
		var error := rpc("sync_player_list", _player_names)
		if error != OK:
			push_error("Failed to broadcast lobby player list: %s" % error_string(error))

func _update_player_list() -> void:
	var peer_ids: Array = _player_names.keys()
	peer_ids.sort()
	var entries: Array[String] = []
	for peer_id in peer_ids:
		entries.append("%s  [ID %d]" % [str(_player_names[peer_id]), int(peer_id)])
	player_list.text = "PLAYERS\n" + ("\n".join(entries) if not entries.is_empty() else "Waiting for host...")

func _get_local_player_name(fallback: String) -> String:
	return _sanitize_player_name(player_name_edit.text, fallback)

func _sanitize_player_name(value: String, fallback: String) -> String:
	var name := value.strip_edges().left(20)
	return fallback if name.is_empty() else name

func _on_back_pressed() -> void:
	_hide_virtual_keyboard()
	_clear_peer()
	if get_tree().change_scene_to_file("res://scenes/MainMenu.tscn") != OK:
		push_error("Could not return to the main menu.")

func _parse_port() -> int:
	var text := port_edit.text.strip_edges()
	if text.is_empty() or not text.is_valid_int():
		status_label.text = "Please enter a valid port before hosting or joining."
		_refresh_controls()
		return -1

	var port := int(text)
	if port < 1 or port > 65535:
		status_label.text = "Port must be between 1 and 65535."
		_refresh_controls()
		return -1
	return port

func _on_address_edit_gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		_open_keypad(address_edit)
	elif OS.has_feature("mobile") and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_open_keypad(address_edit)

func _on_port_edit_gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		_open_keypad(port_edit)
	elif OS.has_feature("mobile") and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_open_keypad(port_edit)

func _build_touch_keypad() -> void:
	_keypad_panel = PanelContainer.new()
	_keypad_panel.name = "TouchKeypad"
	_keypad_panel.visible = false
	_keypad_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_keypad_panel.anchor_left = 0.5
	_keypad_panel.anchor_right = 0.5
	_keypad_panel.anchor_top = 1.0
	_keypad_panel.anchor_bottom = 1.0
	_keypad_panel.offset_left = -210.0
	_keypad_panel.offset_right = 210.0
	_keypad_panel.offset_top = -346.0
	_keypad_panel.offset_bottom = -18.0
	add_child(_keypad_panel)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	_keypad_panel.add_child(layout)
	_keypad_title = Label.new()
	_keypad_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_keypad_title.add_theme_font_size_override("font_size", 20)
	layout.add_child(_keypad_title)
	_keypad_grid = GridContainer.new()
	_keypad_grid.columns = 4
	_keypad_grid.add_theme_constant_override("h_separation", 8)
	_keypad_grid.add_theme_constant_override("v_separation", 8)
	layout.add_child(_keypad_grid)

func _open_keypad(edit: LineEdit) -> void:
	if _active_edit == edit and _keypad_panel.visible:
		return
	_active_edit = edit
	_replace_keypad_text = true
	_keypad_title.text = "ENTER IP ADDRESS" if edit == address_edit else "ENTER PORT"
	for child in _keypad_grid.get_children():
		_keypad_grid.remove_child(child)
		child.queue_free()

	var keys := ["1", "2", "3", "⌫", "4", "5", "6", ".",
		"7", "8", "9", "CLEAR", "0", "DONE"]
	if edit == port_edit:
		keys = ["1", "2", "3", "⌫", "4", "5", "6", "CLEAR",
			"7", "8", "9", "DONE", "0"]
	for key in keys:
		var key_button := Button.new()
		key_button.name = "Key_" + key.replace(".", "Dot").replace("⌫", "Backspace")
		key_button.text = key
		key_button.custom_minimum_size = Vector2(76.0, 54.0)
		key_button.focus_mode = Control.FOCUS_NONE
		key_button.pressed.connect(_on_keypad_key_pressed.bind(key))
		_keypad_grid.add_child(key_button)
	_keypad_panel.visible = true

func _on_keypad_key_pressed(key: String) -> void:
	if _active_edit == null:
		return
	if key == "DONE":
		_keypad_panel.visible = false
		_active_edit.release_focus()
		_active_edit = null
		return
	if key == "CLEAR":
		_active_edit.text = ""
		_replace_keypad_text = false
		return
	if key == "⌫":
		if _replace_keypad_text:
			_active_edit.text = ""
			_replace_keypad_text = false
		elif not _active_edit.text.is_empty():
			_active_edit.text = _active_edit.text.left(_active_edit.text.length() - 1)
		return

	if _replace_keypad_text:
		_active_edit.text = key
		_replace_keypad_text = false
	else:
		_active_edit.text += key

func _hide_virtual_keyboard() -> void:
	_keypad_panel.visible = false
	_active_edit = null
	if OS.has_feature("mobile"):
		DisplayServer.virtual_keyboard_hide()

func _clear_peer() -> void:
	_connection_timer.stop()
	var peer_to_close: MultiplayerPeer = _peer
	if _has_active_peer():
		peer_to_close = multiplayer.multiplayer_peer
	if multiplayer.has_multiplayer_peer():
		multiplayer.multiplayer_peer = null
	if peer_to_close != null:
		peer_to_close.close()
	_peer = null
	_player_names.clear()
	_registered_peers.clear()
	_update_player_list()

func _refresh_controls() -> void:
	var has_peer := _has_active_peer()
	start_button.disabled = _match_started or not _can_start_match()
	address_edit.editable = not has_peer
	port_edit.editable = not has_peer
	player_name_edit.editable = not has_peer
	host_button.disabled = has_peer
	join_button.disabled = has_peer

func _can_start_match() -> bool:
	if not _has_active_peer() or not multiplayer.is_server():
		return false
	var connected_peers := multiplayer.get_peers()
	return connected_peers.size() == 1 and _registered_peers.has(connected_peers[0])

func _has_active_peer() -> bool:
	if not multiplayer.has_multiplayer_peer():
		return false
	return not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)
