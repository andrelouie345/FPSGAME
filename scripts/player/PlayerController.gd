extends CharacterBody3D

@export var move_speed := 4.5
@export var gravity := 9.8
@export var look_sensitivity := 0.0025
@export var touch_look_sensitivity := 0.0044
@export var touch_ads_sensitivity_ratio := 0.90
@export var ads_camera_recoil_ratio := 0.45
@export var player_id := 1
@export var is_local_player := true

@onready var camera: Camera3D = $Camera3D
@onready var weapon_manager = $Camera3D/WeaponManager

var _mobile_movement := Vector2.ZERO
var _look_touch_index := -1
var _right_mouse_look := false
var _network_position := Vector3.ZERO
var _network_yaw := 0.0
var _network_pitch := 0.0
var _network_sync_elapsed := 0.0
var _last_network_state_msec := 0
var _shot_audio: AudioStreamPlayer3D = null
var _impact_audio: AudioStreamPlayer3D = null

signal weapon_state_changed(display_name: String, magazine_ammo: int, reserve_ammo: int, magazine_size: int)

func _ready() -> void:
	if _has_active_multiplayer_peer():
		is_local_player = player_id == multiplayer.get_unique_id()
	if not is_local_player:
		_build_remote_avatar()
	camera.current = is_local_player
	if is_local_player:
		_prepare_audio()
		_register_default_input()
		weapon_manager.weapon_state_changed.connect(_on_weapon_state_changed)
		weapon_manager.shot_requested.connect(_perform_weapon_shot)
		weapon_manager.recoil_requested.connect(_apply_recoil)
		weapon_manager.publish_state()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if OS.has_feature("mobile") else Input.MOUSE_MODE_CAPTURED
	else:
		set_process_input(false)
		set_physics_process(true)
		_network_position = global_position
		_network_yaw = rotation.y
		_network_pitch = camera.rotation.x
		camera.current = false
		_last_network_state_msec = Time.get_ticks_msec()

func _prepare_audio() -> void:
	if _shot_audio == null:
		_shot_audio = AudioStreamPlayer3D.new()
		_shot_audio.name = "ShotAudio"
		_shot_audio.bus = "SFX"
		_shot_audio.unit_size = 1.0
		_shot_audio.stream = AudioStreamGenerator.new()
		_shot_audio.stream.mix_rate = 44100.0
		_shot_audio.stream.buffer_length = 0.08
		add_child(_shot_audio)
	if _impact_audio == null:
		_impact_audio = AudioStreamPlayer3D.new()
		_impact_audio.name = "ImpactAudio"
		_impact_audio.bus = "SFX"
		_impact_audio.unit_size = 1.0
		_impact_audio.stream = AudioStreamGenerator.new()
		_impact_audio.stream.mix_rate = 44100.0
		_impact_audio.stream.buffer_length = 0.12
		add_child(_impact_audio)

func _build_remote_avatar() -> void:
	var avatar := MeshInstance3D.new()
	avatar.name = "RemoteAvatar"
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	avatar.mesh = capsule
	avatar.position.y = 0.9
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.24, 0.56, 0.72, 1.0)
	material.roughness = 0.82
	avatar.material_override = material
	add_child(avatar)

func _play_generated_tone(audio_player: AudioStreamPlayer3D, frequency: float, duration: float, amplitude: float) -> void:
	if audio_player == null or audio_player.stream == null:
		return
	var stream := audio_player.stream as AudioStreamGenerator
	if stream == null:
		return
	stream.mix_rate = 44100.0
	if not audio_player.is_playing():
		audio_player.play()
	var playback := audio_player.get_stream_playback()
	if playback == null:
		return
	var sample_count := int(duration * stream.mix_rate)
	for index in range(sample_count):
		var time: float = float(index) / stream.mix_rate
		var envelope: float = 1.0 - min(1.0, float(index) / max(1.0, float(sample_count)))
		var sample: float = sin(TAU * frequency * time) * amplitude * envelope
		playback.push_frame(Vector2(sample, sample))
	if not audio_player.is_playing():
		audio_player.play()

func _register_default_input() -> void:
	var bindings := {
		"move_forward": [KEY_W, KEY_UP],
		"move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT]
	}
	for action_name in bindings:
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		for keycode in bindings[action_name]:
			var key_event := InputEventKey.new()
			key_event.physical_keycode = keycode
			if not InputMap.action_has_event(action_name, key_event):
				InputMap.action_add_event(action_name, key_event)

func _input(event: InputEvent) -> void:
	if not is_local_player:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
		elif event.keycode == KEY_R:
			reload_weapon()
		elif event.keycode == KEY_Q:
			switch_weapon()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			set_aiming(event.pressed)
		else:
			_right_mouse_look = event.pressed
	elif event is InputEventMouseMotion and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or _right_mouse_look):
		_rotate_look(event.relative, false)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not OS.has_feature("mobile") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			set_trigger_held(event.pressed)

func _unhandled_input(event: InputEvent) -> void:
	if not is_local_player:
		return
	if event is InputEventScreenTouch:
		var viewport_size := get_viewport().get_visible_rect().size
		# Capture any touch in the right ~65% of the screen not consumed by UI controls
		if event.pressed and _look_touch_index == -1 and event.position.x >= (viewport_size.x * 0.35):
			_look_touch_index = event.index
		elif not event.pressed and event.index == _look_touch_index:
			_look_touch_index = -1
	elif event is InputEventScreenDrag and event.index == _look_touch_index:
		_rotate_look(event.relative, true)

func _rotate_look(relative: Vector2, is_touch: bool = false) -> void:
	var sens := touch_look_sensitivity if is_touch else look_sensitivity
	if weapon_manager != null and weapon_manager.is_aiming():
		sens *= touch_ads_sensitivity_ratio
	rotation.y -= relative.x * sens
	camera.rotation.x = clampf(camera.rotation.x - relative.y * sens, -1.4, 1.4)

func rotate_look_touch(relative: Vector2) -> void:
	_rotate_look(relative, true)

func set_mobile_movement(direction: Vector2) -> void:
	_mobile_movement = direction.limit_length(1.0)

func set_trigger_held(held: bool) -> void:
	weapon_manager.set_trigger_held(held)

func request_single_shot() -> void:
	weapon_manager.fire_once()

func reload_weapon() -> void:
	_request_authoritative_weapon_action("submit_reload")
	weapon_manager.reload()

func switch_weapon() -> void:
	_request_authoritative_weapon_action("submit_weapon_switch")
	weapon_manager.switch_next()

func set_aiming(enabled: bool) -> void:
	weapon_manager.set_aiming(enabled)

func publish_weapon_state() -> void:
	weapon_manager.publish_state()

func set_campaign_ammunition(total_rounds: int) -> void:
	weapon_manager.set_total_ammunition(total_rounds)

func set_weapon_switch_enabled(enabled: bool) -> void:
	weapon_manager.set_weapon_switch_enabled(enabled)

func get_total_ammunition() -> int:
	return weapon_manager.get_total_ammunition()

func get_player_id() -> int:
	return player_id

func _has_active_multiplayer_peer() -> bool:
	return multiplayer.has_multiplayer_peer() and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)

func set_combat_enabled(enabled: bool) -> void:
	set_process_input(enabled)
	set_physics_process(enabled)
	weapon_manager.set_combat_enabled(enabled)

func _request_authoritative_weapon_action(method_name: String) -> void:
	if not _has_active_multiplayer_peer() or multiplayer.is_server():
		return
	var arena := get_tree().current_scene
	if arena != null and arena.has_method(method_name):
		arena.call(method_name, player_id)

@rpc("any_peer", "call_remote", "unreliable_ordered")
func sync_state(position: Vector3, yaw: float, pitch: float) -> void:
	if is_local_player:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != player_id:
		push_warning("[Multiplayer] Ignored player state from peer %d for player %d." % [sender_id, player_id])
		return
	var now := Time.get_ticks_msec()
	if multiplayer.is_server() and player_id != 1:
		var elapsed := maxf(float(now - _last_network_state_msec) / 1000.0, 0.01)
		var max_distance := move_speed * elapsed * 1.8 + 0.25
		if position.distance_to(_network_position) > max_distance:
			push_warning("[Multiplayer] Rejected excessive movement from peer %d." % player_id)
			return
	_network_position = position
	_network_yaw = yaw
	_network_pitch = pitch
	_last_network_state_msec = now

func _physics_process(delta: float) -> void:
	if not is_local_player:
		var interpolation := 1.0 - exp(-delta * 14.0)
		global_position = global_position.lerp(_network_position, interpolation)
		rotation.y = lerp_angle(rotation.y, _network_yaw, interpolation)
		camera.rotation.x = lerp(camera.rotation.x, _network_pitch, interpolation)
		return

	var movement := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if _mobile_movement.length_squared() > 0.001:
		movement = _mobile_movement

	var move_input_3d := Vector3(movement.x, 0.0, -movement.y)
	var move_length := move_input_3d.length()
	if move_length > 1.0:
		move_input_3d /= move_length
		move_length = 1.0

	var direction := global_transform.basis * move_input_3d
	if move_length > 0.0:
		velocity.x = direction.x * move_speed
		velocity.z = direction.z * move_speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, move_speed * 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, move_speed * 8.0 * delta)

	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= gravity * delta
	move_and_slide()

	if _has_active_multiplayer_peer():
		_network_sync_elapsed += delta
		if _network_sync_elapsed < 0.05:
			return
		_network_sync_elapsed = 0.0
		var arena := get_tree().get_first_node_in_group("arena_manager")
		if arena != null:
			var remote_replica := arena.get("remote_player") as Node
			if remote_replica != null:
				var error := remote_replica.rpc("sync_state", global_position, rotation.y, camera.rotation.x)
				if error != OK:
					push_error("Failed to synchronize player %d state: %s" % [player_id, error_string(error)])

func _perform_weapon_shot(spread_radians: float, damage: float) -> void:
	# Shot audio now handled by WeaponBase — suppress the duplicate generator tone
	# (keep the method call to avoid breaking external callers, but use volume 0)
	var session := get_tree().get_first_node_in_group("range_session")
	if session == null:
		session = get_tree().get_first_node_in_group("phase1_test_range")
	if session != null and session.has_method("report_shot"):
		session.report_shot()

	var origin := camera.global_position
	var basis := camera.global_transform.basis
	var spread := Vector2(
		randf_range(-spread_radians, spread_radians),
		randf_range(-spread_radians, spread_radians)
	)
	var direction := (-basis.z + basis.x * spread.x + basis.y * spread.y).normalized()
	if _has_active_multiplayer_peer():
		var arena := get_tree().current_scene
		if arena != null and arena.has_method("submit_shot"):
			arena.call("submit_shot", player_id, origin, direction)
			return
	var end := origin + direction * 80.0
	var query := PhysicsRayQueryParameters3D.create(origin, end)
	query.exclude = [self]
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	if result.is_empty():
		return

	var collider: Object = result.get("collider")
	if collider != null:
		if collider.has_method("take_damage"):
			collider.take_damage(damage)
		elif collider.has_method("hit"):
			collider.hit()
		if collider.has_method("get_player_id"):
			var target_player_id: int = int(collider.get_player_id())
			if target_player_id != player_id and get_tree().current_scene != null:
				if get_tree().current_scene.has_method("process_hit"):
					get_tree().current_scene.process_hit(player_id, target_player_id)
		_spawn_impact(result.get("position"), result.get("normal"))

func _apply_recoil(pitch: float, yaw: float) -> void:
	var recoil_scale := ads_camera_recoil_ratio if weapon_manager.is_aiming() else 1.0
	camera.rotation.x = clampf(camera.rotation.x + pitch * recoil_scale, -1.4, 1.4)
	rotation.y += yaw * recoil_scale

func _on_weapon_state_changed(display_name: String, magazine_ammo: int, reserve_ammo: int, magazine_size: int) -> void:
	weapon_state_changed.emit(display_name, magazine_ammo, reserve_ammo, magazine_size)

func _spawn_impact(hit_position: Vector3, hit_normal: Vector3) -> void:
	# Impact audio — brief metallic tick
	_play_generated_tone(_impact_audio, 320.0, 0.04, 0.09)

	var parent := get_tree().current_scene
	if parent == null:
		parent = get_tree().root

	# --- Scorch decal (flat quad aligned to surface) ---
	var decal := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.072, 0.072)
	decal.mesh = quad
	var decal_mat := StandardMaterial3D.new()
	decal_mat.albedo_color = Color(0.08, 0.07, 0.06, 1.0)
	decal_mat.roughness = 0.95
	decal_mat.metallic = 0.0
	decal.material_override = decal_mat
	parent.add_child(decal)
	decal.global_position = hit_position + hit_normal * 0.008
	# Orient quad to face along the hit normal
	if hit_normal.length_squared() > 0.01:
		decal.global_transform = decal.global_transform.looking_at(hit_position - hit_normal, Vector3.UP)
	get_tree().create_timer(4.0).timeout.connect(decal.queue_free)

	# --- Brief flash light at impact ---
	var flash_light := OmniLight3D.new()
	flash_light.light_color = Color(1.0, 0.72, 0.42, 1.0)
	flash_light.light_energy = 2.2
	flash_light.omni_range = 1.4
	flash_light.shadow_enabled = false
	parent.add_child(flash_light)
	flash_light.global_position = hit_position + hit_normal * 0.05
	get_tree().create_timer(0.055).timeout.connect(flash_light.queue_free)

	# --- Small debris particle burst (3 tiny sparks) ---
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var quality := SettingsManager.get_graphics_quality()
	var spark_count := 1 if quality == "low" else (2 if quality == "medium" else 3)
	for _i in range(spark_count):
		var spark := MeshInstance3D.new()
		var sp_mesh := SphereMesh.new()
		sp_mesh.radius = 0.007
		sp_mesh.height = 0.014
		spark.mesh = sp_mesh
		var sp_mat := StandardMaterial3D.new()
		sp_mat.albedo_color = Color(1.0, 0.65, 0.22, 1.0)
		sp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sp_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		spark.material_override = sp_mat
		parent.add_child(spark)
		spark.global_position = hit_position + hit_normal * 0.012
		var spread_dir := (hit_normal + Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * 0.8).normalized()
		var target_pos := spark.global_position + spread_dir * rng.randf_range(0.04, 0.10)
		var sp_tween := create_tween().set_parallel(true)
		sp_tween.tween_property(spark, "global_position", target_pos, 0.14).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		sp_tween.tween_property(sp_mat, "albedo_color:a", 0.0, 0.14)
		sp_tween.finished.connect(spark.queue_free)
