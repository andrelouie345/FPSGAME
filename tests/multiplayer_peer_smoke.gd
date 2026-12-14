extends Node

const LOBBY_SCENE := preload("res://scenes/multiplayer/OnlineLobby.tscn")

var _role := ""
var _lobby: Control

func _ready() -> void:
	var arguments := OS.get_cmdline_user_args()
	if not arguments.is_empty():
		_role = arguments[0]
	call_deferred("_run")

func _run() -> void:
	if _role != "host" and _role != "client":
		_fail("Run this smoke test with the host or client argument.")
		return

	_lobby = LOBBY_SCENE.instantiate()
	get_tree().root.add_child(_lobby)
	get_tree().current_scene = _lobby
	_lobby.get_node("CenterContainer/Panel/VBoxContainer/PortEdit").text = "27716"
	if _role == "host":
		_lobby.call("_on_host_pressed")
	else:
		_lobby.get_node("CenterContainer/Panel/VBoxContainer/AddressEdit").text = "127.0.0.1"
		_lobby.call("_on_join_pressed")

	var deadline := Time.get_ticks_msec() + 15000
	if _role == "host":
		while Time.get_ticks_msec() < deadline and get_tree().current_scene == _lobby:
			var connected_peers := multiplayer.get_peers()
			var registered_peers: Dictionary = _lobby.get("_registered_peers")
			if connected_peers.size() == 1 and registered_peers.has(connected_peers[0]):
				var lobby_player_list := _lobby.get_node("CenterContainer/Panel/VBoxContainer/PlayerList") as Label
				var host_start_button := _lobby.get_node("CenterContainer/Panel/VBoxContainer/StartButton") as Button
				if not lobby_player_list.text.contains("[ID %d]" % connected_peers[0]) or host_start_button.disabled:
					_fail("Host lobby did not update the registered player list and start control.")
					return
				_lobby.call("_on_start_pressed")
				break
			await get_tree().process_frame
	while Time.get_ticks_msec() < deadline:
		var active_scene := get_tree().current_scene
		if active_scene != null and active_scene != _lobby:
			break
		await get_tree().process_frame
	if get_tree().current_scene == null or get_tree().current_scene == _lobby:
		var status_label := _lobby.get_node("CenterContainer/Panel/VBoxContainer/StatusLabel") as Label
		var peer_status := "no peer"
		if multiplayer.has_multiplayer_peer():
			peer_status = str(multiplayer.multiplayer_peer.get_connection_status())
		_fail("%s did not enter the arena before timeout. Status: %s; peer: %s; connected IDs: %s" % [
			_role,
			status_label.text,
			peer_status,
			str(multiplayer.get_peers())
		])
		return

	var match_manager := get_tree().current_scene
	var local_player := match_manager.get("local_player") as Node3D
	var remote_player := match_manager.get("remote_player") as Node3D
	if local_player == null or remote_player == null:
		_fail("%s arena did not create both player replicas." % _role)
		return
	if int(local_player.get("player_id")) == int(remote_player.get("player_id")):
		_fail("%s arena assigned duplicate player IDs." % _role)
		return
	if (
		local_player.get_multiplayer_authority() != int(local_player.get("player_id"))
		or remote_player.get_multiplayer_authority() != int(remote_player.get("player_id"))
	):
		_fail("%s player nodes do not have their owners' network authority." % _role)
		return
	if not local_player.get_node("Camera3D").current or remote_player.get_node("Camera3D").current:
		_fail("%s camera ownership is not local-only." % _role)
		return
	var remote_weapon_manager := remote_player.get_node("Camera3D/WeaponManager")
	var remote_weapon: Node = remote_weapon_manager.get("_active_weapon")
	var local_visual_manager := local_player.get_node("Camera3D/WeaponManager")
	var local_initial_weapon: Node = local_visual_manager.get("_active_weapon")
	if not bool(local_initial_weapon.get("visuals_enabled")):
		_fail("%s local player did not build its first-person weapon." % _role)
		return
	if bool(remote_weapon.get("visuals_enabled")) or remote_player.find_child("ProceduralViewModel", true, false) != null:
		_fail("%s remote player unnecessarily built first-person weapon models." % _role)
		return
	var combat_hud := match_manager.get_node_or_null("CombatHUD")
	if combat_hud == null:
		_fail("%s arena did not create the multiplayer combat HUD." % _role)
		return
	if not combat_hud.movement_changed.is_connected(Callable(local_player, "set_mobile_movement")):
		_fail("%s combat HUD movement is not connected to its local player." % _role)
		return

	if _role == "host":
		combat_hud.movement_changed.emit(Vector2(0.0, -1.0))
		await get_tree().create_timer(0.4).timeout
		combat_hud.movement_changed.emit(Vector2.ZERO)
		await get_tree().create_timer(0.2).timeout
	if _role == "client":
		combat_hud.movement_changed.emit(Vector2(0.0, -1.0))
		await get_tree().create_timer(0.4).timeout
		combat_hud.movement_changed.emit(Vector2.ZERO)
		if local_player.global_position.distance_to(Vector3(4.0, 0.0, 0.0)) < 0.3:
			_fail("Client movement input did not move its local player.")
			return
		await get_tree().create_timer(0.2).timeout
		local_player.call("switch_weapon")
		await get_tree().create_timer(0.2).timeout
		var local_weapon_manager := local_player.get_node("Camera3D/WeaponManager")
		var local_weapon: Node = local_weapon_manager.get("_active_weapon")
		var local_weapon_data := local_weapon.get("data") as Resource
		if str(local_weapon_data.get("weapon_id")) != "m4a1":
			_fail("Client weapon switch did not change the active weapon.")
			return
		local_player.call("request_single_shot")
	await get_tree().create_timer(1.0).timeout
	if _role == "host" and remote_player.global_position.x < 4.25:
		_fail("Host did not receive client movement; remote x was %.2f." % remote_player.global_position.x)
		return
	if _role == "client" and remote_player.global_position.x > -4.25:
		_fail("Client did not receive host movement; remote x was %.2f." % remote_player.global_position.x)
		return
	if _role == "host" and int(match_manager.get("player_health")) != 80:
		_fail("Host player health was %d after client hit." % int(match_manager.get("player_health")))
		return
	if _role == "host":
		var current_remote_weapon: Node = remote_weapon_manager.get("_active_weapon")
		var remote_weapon_data := current_remote_weapon.get("data") as Resource
		if str(remote_weapon_data.get("weapon_id")) != "m4a1" or int(current_remote_weapon.get("magazine_ammo")) != 29:
			_fail("Server did not synchronize the remote player's weapon switch and ammunition.")
			return
	if _role == "client" and int(match_manager.get("opponent_health")) != 80:
		_fail("Client did not apply the local hit update.")
		return
	if _role == "client":
		local_player.call("reload_weapon")
		await get_tree().create_timer(1.8).timeout
		var reload_weapon_manager := local_player.get_node("Camera3D/WeaponManager")
		var reloaded_local_weapon: Node = reload_weapon_manager.get("_active_weapon")
		if int(reloaded_local_weapon.get("magazine_ammo")) != 30 or int(reloaded_local_weapon.get("reserve_ammo")) != 89:
			_fail("Client reload did not restore its magazine and reserve ammo.")
			return
		await get_tree().create_timer(1.0).timeout
	if _role == "host":
		await get_tree().create_timer(2.5).timeout
		var reloaded_remote_weapon: Node = remote_weapon_manager.get("_active_weapon")
		if int(reloaded_remote_weapon.get("magazine_ammo")) != 30 or int(reloaded_remote_weapon.get("reserve_ammo")) != 89:
			_fail("Server did not synchronize the remote player's reload state.")
			return

	print("Multiplayer %s smoke test passed: connection, player sync, authoritative hit, ammo, and reload." % _role)
	if _role == "host":
		await get_tree().create_timer(0.5).timeout
	get_tree().quit()

func _fail(message: String) -> void:
	push_error(message)
	get_tree().quit(1)
