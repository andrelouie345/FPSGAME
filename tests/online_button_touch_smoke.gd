extends Node

const MAIN_MENU_SCENE := preload("res://scenes/MainMenu.tscn")

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	var main_menu := MAIN_MENU_SCENE.instantiate()
	get_tree().root.add_child(main_menu)
	get_tree().current_scene = main_menu
	await get_tree().process_frame

	var online_button := main_menu.get_node("CenterContainer/VBoxContainer/OnlineButton") as Button
	if online_button.disabled:
		_fail("Online 1v1 button is disabled.")
		return
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = online_button.get_global_rect().get_center()
	main_menu.call("_input", touch)

	for _frame in range(3):
		await get_tree().process_frame
	var current_scene := get_tree().current_scene
	if current_scene == null or current_scene.scene_file_path != "res://scenes/multiplayer/OnlineLobby.tscn":
		_fail("Touching Online 1v1 did not open the lobby.")
		return
	var address_edit := current_scene.get_node("CenterContainer/Panel/VBoxContainer/AddressEdit") as LineEdit
	var port_edit := current_scene.get_node("CenterContainer/Panel/VBoxContainer/PortEdit") as LineEdit
	var host_button := current_scene.get_node("CenterContainer/Panel/VBoxContainer/HostButton") as Button
	var join_button := current_scene.get_node("CenterContainer/Panel/VBoxContainer/JoinButton") as Button
	var status_label := current_scene.get_node("CenterContainer/Panel/VBoxContainer/StatusLabel") as Label
	if host_button.disabled or join_button.disabled:
		_fail("The lobby disabled Host or Join before a connection was started (peer status: %s)." % [
			str(multiplayer.multiplayer_peer.get_connection_status())
		])
		return
	var field_touch := InputEventScreenTouch.new()
	field_touch.pressed = true
	field_touch.position = address_edit.get_global_rect().get_center()
	current_scene.call("_input", field_touch)
	var keypad := current_scene.get_node("TouchKeypad") as PanelContainer
	if not keypad.visible:
		_fail("Touching the address field did not open the in-game keypad.")
		return
	var first_digit := keypad.find_child("Key_1", true, false) as Button
	if first_digit == null:
		_fail("The in-game keypad is missing its digit buttons.")
		return
	first_digit.pressed.emit()
	if address_edit.text != "1":
		_fail("The in-game keypad did not enter text into the address field.")
		return

	field_touch.position = port_edit.get_global_rect().get_center()
	current_scene.call("_input", field_touch)
	var second_digit := keypad.find_child("Key_2", true, false) as Button
	if not keypad.visible or second_digit == null:
		_fail("Touching the port field did not open its in-game keypad.")
		return
	second_digit.pressed.emit()
	if port_edit.text != "2":
		_fail("The in-game keypad did not enter text into the port field.")
		return

	var done_button := keypad.find_child("Key_DONE", true, false) as Button
	if done_button == null:
		_fail("The in-game keypad is missing its Done button.")
		return
	done_button.pressed.emit()
	if keypad.visible:
		_fail("The Done button did not close the in-game keypad.")
		return

	address_edit.text = "not-an-ip"
	port_edit.text = "27016"
	current_scene.call("_on_join_pressed")
	if current_scene.get("_peer") != null or not status_label.text.contains("valid IPv4"):
		_fail("An invalid server address was not rejected before connecting (status: %s; peer: %s)." % [
			status_label.text,
			str(current_scene.get("_peer"))
		])
		return

	address_edit.text = "127.0.0.1"
	port_edit.text = "27717"
	current_scene.get("_connection_timer").wait_time = 0.1
	current_scene.call("_on_join_pressed")
	await get_tree().create_timer(0.25).timeout
	if current_scene.get("_peer") != null or (
		not status_label.text.contains("timed out")
		and not status_label.text.contains("Connection failed")
	):
		_fail("An unavailable host did not report failure and clean up its peer.")
		return

	port_edit.text = "0"
	var action_touch := InputEventScreenTouch.new()
	action_touch.pressed = true
	action_touch.position = join_button.get_global_rect().get_center()
	current_scene.call("_input", action_touch)
	if not status_label.text.contains("Port must be between"):
		_fail("Touching JOIN MATCH did not activate its validation.")
		return
	action_touch.position = host_button.get_global_rect().get_center()
	current_scene.call("_input", action_touch)
	if not status_label.text.contains("Port must be between"):
		_fail("Touching HOST MATCH did not activate its validation.")
		return

	print("Online touch smoke test passed: the keypad edits both fields and host/join buttons respond to touches.")
	get_tree().quit()

func _fail(message: String) -> void:
	push_error(message)
	get_tree().quit(1)
