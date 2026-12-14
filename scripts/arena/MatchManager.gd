extends Node3D

@onready var status_label: Label = $HUD/Panel/StatusLabel
@onready var timer_label: Label = $HUD/Panel/TimerLabel
@onready var score_label: Label = $HUD/Panel/ScoreLabel

const ROUND_TIME := 30.0
const PLAYER_SPAWNS := [Vector3(-4.0, 0.0, 0.0), Vector3(4.0, 0.0, 0.0)]
const PLAYER_DAMAGE := 20
const COMBAT_HUD_SCENE: PackedScene = preload("res://scenes/ui/Phase1HUD.tscn")

var arena_clock := ROUND_TIME
var round_active := false
var local_player_id := 1
var remote_player_id := 2
var player_health := 100
var opponent_health := 100
var player_score := 0
var opponent_score := 0
var player_shots := 0
var opponent_shots := 0
var local_player: CharacterBody3D = null
var remote_player: CharacterBody3D = null
var combat_hud: CanvasLayer
var _clock_sync_elapsed := 0.0
var _shot_ready_at: Dictionary = {}

func _ready() -> void:
	add_to_group("arena_manager")
	_configure_players()
	_build_arena()
	_spawn_players()
	_connect_combat_hud()
	_start_round()
	if not multiplayer.peer_disconnected.is_connected(_on_peer_disconnected):
		multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	if not multiplayer.server_disconnected.is_connected(_on_server_disconnected):
		multiplayer.server_disconnected.connect(_on_server_disconnected)
	if not multiplayer.connection_failed.is_connected(_on_server_disconnected):
		multiplayer.connection_failed.connect(_on_server_disconnected)

func _configure_players() -> void:
	if _has_active_multiplayer_peer():
		local_player_id = multiplayer.get_unique_id()
		if multiplayer.is_server():
			var connected_peers := multiplayer.get_peers()
			remote_player_id = connected_peers[0] if not connected_peers.is_empty() else 2
		else:
			remote_player_id = 1
	else:
		local_player_id = 1
		remote_player_id = 2

func _build_arena() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.055, 0.11, 0.14)
	sky_material.sky_horizon_color = Color(0.56, 0.50, 0.38)
	sky_material.ground_bottom_color = Color(0.035, 0.045, 0.040)
	sky_material.ground_horizon_color = Color(0.16, 0.18, 0.15)
	environment.sky.sky_material = sky_material
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.46, 0.50, 0.47)
	environment.ambient_light_energy = 0.58
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment = environment
	add_child(world)

	var ground := MeshInstance3D.new()
	var ground_mesh := BoxMesh.new()
	ground_mesh.size = Vector3(26.0, 0.5, 26.0)
	ground.mesh = ground_mesh
	ground.position = Vector3(0.0, -0.35, 0.0)
	var ground_material := StandardMaterial3D.new()
	ground_material.albedo_color = Color(0.19, 0.21, 0.18, 1.0)
	ground_material.roughness = 0.92
	ground_material.metallic = 0.08
	ground.material_override = ground_material
	add_child(ground)
	var ground_body := StaticBody3D.new()
	ground_body.name = "GroundCollision"
	var ground_collision := CollisionShape3D.new()
	var ground_shape := BoxShape3D.new()
	ground_shape.size = ground_mesh.size
	ground_collision.shape = ground_shape
	ground_collision.position = ground.position
	ground_body.add_child(ground_collision)
	add_child(ground_body)

	for x in [-8.0, 8.0]:
		var cover := MeshInstance3D.new()
		var cover_mesh := BoxMesh.new()
		cover_mesh.size = Vector3(4.0, 2.0, 3.0)
		cover.mesh = cover_mesh
		cover.position = Vector3(x, 1.0, 0.0)
		var cover_material := StandardMaterial3D.new()
		cover_material.albedo_color = Color(0.12, 0.16, 0.15, 1.0)
		cover_material.roughness = 0.68
		cover_material.metallic = 0.32
		cover.material_override = cover_material
		add_child(cover)

	for boundary_x in [-13.0, 13.0]:
		var wall := MeshInstance3D.new()
		var wall_mesh := BoxMesh.new()
		wall_mesh.size = Vector3(0.5, 4.0, 26.0)
		wall.mesh = wall_mesh
		wall.position = Vector3(boundary_x, 1.75, 0.0)
		var wall_material := StandardMaterial3D.new()
		wall_material.albedo_color = Color(0.24, 0.27, 0.24, 1.0)
		wall_material.roughness = 0.82
		wall.material_override = wall_material
		add_child(wall)

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35.0, 35.0, 0.0)
	light.shadow_enabled = true
	add_child(light)

func _spawn_players() -> void:
	var player_scene := preload("res://scenes/player/Player.tscn")
	var local_spawn_index := 1 if _has_active_multiplayer_peer() and not multiplayer.is_server() else 0
	var remote_spawn_index := 1 - local_spawn_index
	local_player = player_scene.instantiate()
	local_player.name = "LocalPlayer"
	local_player.player_id = local_player_id
	local_player.is_local_player = true
	local_player.set_multiplayer_authority(local_player_id, true)
	local_player.position = PLAYER_SPAWNS[local_spawn_index]
	local_player.rotation.y = -PI * 0.5 if local_spawn_index == 0 else PI * 0.5
	add_child(local_player)

	remote_player = player_scene.instantiate()
	remote_player.name = "RemotePlayer"
	remote_player.player_id = remote_player_id
	remote_player.is_local_player = false
	remote_player.set_multiplayer_authority(remote_player_id, true)
	remote_player.position = PLAYER_SPAWNS[remote_spawn_index]
	remote_player.rotation.y = -PI * 0.5 if remote_spawn_index == 0 else PI * 0.5
	add_child(remote_player)
	print("[Multiplayer] Spawned peer %d as %s and peer %d as %s." % [
		local_player_id,
		local_player.name,
		remote_player_id,
		remote_player.name
	])

func _connect_combat_hud() -> void:
	combat_hud = COMBAT_HUD_SCENE.instantiate()
	combat_hud.name = "CombatHUD"
	add_child(combat_hud)
	combat_hud.movement_changed.connect(Callable(local_player, "set_mobile_movement"))
	combat_hud.aim_dragged.connect(Callable(local_player, "rotate_look_touch"))
	combat_hud.fire_pressed.connect(_on_fire_pressed)
	combat_hud.fire_released.connect(_on_fire_released)
	combat_hud.reload_requested.connect(Callable(local_player, "reload_weapon"))
	combat_hud.aim_pressed.connect(_on_aim_pressed)
	combat_hud.aim_released.connect(_on_aim_released)
	combat_hud.switch_requested.connect(Callable(local_player, "switch_weapon"))
	combat_hud.menu_requested.connect(_return_to_menu)
	combat_hud.set_target_status("ONLINE 1v1  //  LIVE")
	local_player.weapon_state_changed.connect(combat_hud.set_weapon_state)
	local_player.get_node("Camera3D/WeaponManager").reload_state_changed.connect(combat_hud.set_reload_state)
	local_player.call("publish_weapon_state")
	print("[Multiplayer] Combat HUD connected to local peer %d." % local_player_id)

func _has_active_multiplayer_peer() -> bool:
	return multiplayer.has_multiplayer_peer() and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)

func _on_fire_pressed() -> void:
	local_player.call("set_trigger_held", true)

func _on_fire_released() -> void:
	local_player.call("set_trigger_held", false)

func _on_aim_pressed() -> void:
	local_player.call("set_aiming", true)

func _on_aim_released() -> void:
	local_player.call("set_aiming", false)

func _start_round() -> void:
	round_active = true
	arena_clock = ROUND_TIME
	player_health = 100
	opponent_health = 100
	player_score = 0
	opponent_score = 0
	player_shots = 0
	opponent_shots = 0
	status_label.text = "1v1 LIVE"
	_update_hud()
	print("[Multiplayer] Match initialized for peers %d and %d." % [local_player_id, remote_player_id])

func _process(delta: float) -> void:
	if not round_active or not _has_active_multiplayer_peer() or not multiplayer.is_server():
		return
	arena_clock = max(arena_clock - delta, 0.0)
	if arena_clock <= 0.0:
		_end_round()
		return
	_clock_sync_elapsed += delta
	if _clock_sync_elapsed >= 0.25:
		_clock_sync_elapsed = 0.0
		var error := rpc("sync_round_clock", arena_clock)
		if error != OK:
			push_error("Failed to synchronize the match clock: %s" % error_string(error))
	_update_hud()

@rpc("authority", "call_local", "unreliable")
func sync_round_clock(server_clock: float) -> void:
	arena_clock = clampf(server_clock, 0.0, ROUND_TIME)
	_update_hud()

func submit_shot(shooter_id: int, origin: Vector3, direction: Vector3) -> void:
	if not _has_active_multiplayer_peer() or not round_active:
		return
	if shooter_id != multiplayer.get_unique_id():
		return
	if multiplayer.is_server():
		_validate_shot(multiplayer.get_unique_id(), origin, direction)
	else:
		var error := rpc_id(1, "request_shot", origin, direction)
		if error != OK:
			push_error("Failed to send the shot request: %s" % error_string(error))

@rpc("any_peer", "call_remote", "reliable")
func request_shot(origin: Vector3, direction: Vector3) -> void:
	if not _has_active_multiplayer_peer() or not multiplayer.is_server():
		return
	_validate_shot(multiplayer.get_remote_sender_id(), origin, direction)

func submit_reload(player_id: int) -> void:
	if not _has_active_multiplayer_peer() or multiplayer.is_server() or player_id != multiplayer.get_unique_id():
		return
	var error := rpc_id(1, "request_reload")
	if error != OK:
		push_error("Failed to send the reload request: %s" % error_string(error))

@rpc("any_peer", "call_remote", "reliable")
func request_reload() -> void:
	if not round_active or not _has_active_multiplayer_peer() or not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	var player := _get_player_by_id(sender_id)
	if sender_id == 1 or player == null:
		return
	var weapon_manager := player.get_node("Camera3D/WeaponManager")
	if not weapon_manager.reload():
		push_warning("[Multiplayer] Rejected reload request from peer %d." % sender_id)

func submit_weapon_switch(player_id: int) -> void:
	if not _has_active_multiplayer_peer() or multiplayer.is_server() or player_id != multiplayer.get_unique_id():
		return
	var error := rpc_id(1, "request_weapon_switch")
	if error != OK:
		push_error("Failed to send the weapon-switch request: %s" % error_string(error))

@rpc("any_peer", "call_remote", "reliable")
func request_weapon_switch() -> void:
	if not round_active or not _has_active_multiplayer_peer() or not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	var player := _get_player_by_id(sender_id)
	if sender_id == 1 or player == null:
		return
	player.get_node("Camera3D/WeaponManager").switch_next()

func _validate_shot(shooter_id: int, origin: Vector3, direction: Vector3) -> void:
	if not round_active or (shooter_id != local_player_id and shooter_id != remote_player_id):
		return
	if shooter_id != 1 and not multiplayer.get_peers().has(shooter_id):
		return

	var shooter := _get_player_by_id(shooter_id)
	if shooter == null:
		return
	var camera := shooter.get_node("Camera3D") as Camera3D
	var weapon_manager := shooter.get_node("Camera3D/WeaponManager")
	var active_weapon := weapon_manager.get("_active_weapon") as Node
	if active_weapon == null:
		return
	if shooter_id != 1 and (bool(active_weapon.get("is_reloading")) or int(active_weapon.get("magazine_ammo")) <= 0):
		push_warning("[Multiplayer] Rejected shot from peer %d: weapon is reloading or empty." % shooter_id)
		return
	var origin_error := origin.distance_to(camera.global_position)
	if origin_error > 1.5 or direction.length_squared() < 0.9:
		push_warning("[Multiplayer] Rejected shot from peer %d: invalid origin or direction (origin error %.2f)." % [shooter_id, origin_error])
		return
	var normalized_direction := direction.normalized()
	var expected_direction := -camera.global_transform.basis.z
	if expected_direction.dot(normalized_direction) < 0.78:
		push_warning("[Multiplayer] Rejected shot from peer %d: aim did not match synchronized view." % shooter_id)
		return

	var now := float(Time.get_ticks_msec()) / 1000.0
	if now < float(_shot_ready_at.get(shooter_id, 0.0)):
		push_warning("[Multiplayer] Rejected shot from peer %d: fire rate exceeded." % shooter_id)
		return
	var weapon_data := active_weapon.get("data") as Resource
	if weapon_data == null:
		return
	_shot_ready_at[shooter_id] = now + 1.0 / maxf(float(weapon_data.get("rate_of_fire")), 1.0)
	if shooter_id != 1 and not bool(active_weapon.call("consume_authoritative_round")):
		return

	var query := PhysicsRayQueryParameters3D.create(origin, origin + normalized_direction * 80.0)
	query.exclude = [shooter]
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	if result.is_empty():
		return
	var collider: Object = result.get("collider")
	if collider == null or not collider.has_method("get_player_id"):
		push_warning("[Multiplayer] Shot from peer %d did not hit a player." % shooter_id)
		return
	var defender_id := int(collider.get_player_id())
	if defender_id == shooter_id:
		return
	print("[Multiplayer] Peer %d hit peer %d." % [shooter_id, defender_id])
	var error := rpc("receive_hit", shooter_id, defender_id)
	if error != OK:
		push_error("Failed to broadcast validated hit: %s" % error_string(error))

func _get_player_by_id(peer_id: int) -> CharacterBody3D:
	if local_player_id == peer_id:
		return local_player
	if remote_player_id == peer_id:
		return remote_player
	return null

@rpc("authority", "call_local", "reliable")
func receive_hit(attacker_id: int, defender_id: int) -> void:
	if not round_active:
		return
	if attacker_id == local_player_id and defender_id == remote_player_id:
		opponent_health = max(opponent_health - PLAYER_DAMAGE, 0)
		player_score += 1
		player_shots += 1
	elif attacker_id == remote_player_id and defender_id == local_player_id:
		player_health = max(player_health - PLAYER_DAMAGE, 0)
		opponent_score += 1
		opponent_shots += 1
	else:
		return

	if player_health <= 0 or opponent_health <= 0:
		if multiplayer.is_server():
			_end_round()
	_update_hud()

func _on_peer_disconnected(peer_id: int) -> void:
	if not multiplayer.is_server():
		return
	print("[Multiplayer] Peer %d disconnected during the match." % peer_id)
	round_active = false
	if remote_player != null:
		remote_player.queue_free()
	if get_tree().current_scene != null and get_tree().current_scene.scene_file_path == "res://scenes/ArenaMode.tscn":
		var error := get_tree().change_scene_to_file("res://scenes/multiplayer/OnlineLobby.tscn")
		if error != OK:
			push_error("Could not return to the lobby after peer disconnect: %s" % error_string(error))
			_return_to_menu()

func _on_server_disconnected() -> void:
	print("[Multiplayer] Server disconnected during the match; returning to the main menu.")
	_close_multiplayer_peer()
	var error := get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
	if error != OK:
		push_error("Could not return to the main menu after server disconnect: %s" % error_string(error))

@rpc("authority", "call_local", "reliable")
func return_to_lobby() -> void:
	if get_tree().current_scene != null and get_tree().current_scene.scene_file_path == "res://scenes/ArenaMode.tscn":
		var error := get_tree().change_scene_to_file("res://scenes/multiplayer/OnlineLobby.tscn")
		if error != OK:
			push_error("Could not return to the online lobby: %s" % error_string(error))
			_return_to_menu()

func _return_to_menu() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_close_multiplayer_peer()
	var error := get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
	if error != OK:
		push_error("Could not return from the multiplayer match: %s" % error_string(error))

func _close_multiplayer_peer() -> void:
	if _has_active_multiplayer_peer():
		var active_peer := multiplayer.multiplayer_peer
		multiplayer.multiplayer_peer = null
		active_peer.close()

func _end_round() -> void:
	if not _has_active_multiplayer_peer() or not multiplayer.is_server():
		return
	round_active = false
	var error := rpc("finish_round")
	if error != OK:
		push_error("Failed to broadcast match completion: %s" % error_string(error))

@rpc("authority", "call_local", "reliable")
func finish_round() -> void:
	round_active = false
	if player_health > opponent_health:
		status_label.text = "You win"
	elif opponent_health > player_health:
		status_label.text = "Opponent wins"
	else:
		status_label.text = "Draw"
	_update_hud()
	if multiplayer.is_server():
		get_tree().create_timer(1.4).timeout.connect(_request_return_to_lobby)

func _request_return_to_lobby() -> void:
	if _has_active_multiplayer_peer() and multiplayer.is_server():
		var error := rpc("return_to_lobby")
		if error != OK:
			push_error("Failed to send return-to-lobby RPC: %s" % error_string(error))
	else:
		return_to_lobby()

func _update_hud() -> void:
	status_label.text = "1v1 LIVE" if round_active else status_label.text
	timer_label.text = "Time: %.1f s" % max(arena_clock, 0.0)
	score_label.text = "Score: %d-%d | HP %d-%d" % [player_score, opponent_score, player_health, opponent_health]
