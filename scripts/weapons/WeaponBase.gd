extends Node3D

signal shot_requested(spread_radians: float, damage: float)
signal ammunition_changed(magazine_ammo: int, reserve_ammo: int, magazine_size: int)
signal recoil_requested(pitch: float, yaw: float)
signal reload_finished

const AK47_MODEL_PATH := "res://assets/weapons/ak47/ak47_realistic.glb"
const M4A1_MODEL_PATH := "res://assets/weapons/m4a1/m4a1_realistic.glb"
const TACTICAL_ARMS_PATH := "res://assets/characters/first_person_arms/tactical_arms.glb"

var data: Resource
var visuals_enabled := true
var display_name := ""
var magazine_ammo := 0
var reserve_ammo := 0
var is_reloading := false

var _trigger_held := false
var _shot_cooldown := 0.0
var _camera: Camera3D
var _model: Node3D
var _weapon_mesh_instance: Node3D
var _arms_instance: Node3D
var _right_arm: Node3D
var _left_arm: Node3D
var _magazine: Node3D
var _replacement_magazine: Node3D
var _magazine_rest := Vector3.ZERO
var _magazine_low := Vector3.ZERO
var _muzzle_flash: MeshInstance3D
var _muzzle_flash_ring: MeshInstance3D
var _muzzle_light: OmniLight3D
var _muzzle_timer: Timer
var _shot_audio: AudioStreamPlayer3D
var _reload_audio_eject: AudioStreamPlayer3D
var _reload_audio_insert: AudioStreamPlayer3D
var _aim_tween: Tween
var _kick_tween: Tween
var _reload_tween: Tween
var _hip_position := Vector3.ZERO
var _base_camera_fov := 75.0
var _is_aiming := false
var _movement_time := 0.0

var _shot_variations: Array[AudioStreamWAV] = []

func _ready() -> void:
	if data == null:
		push_error("A WeaponData resource must be assigned to WeaponBase.")
		return

	display_name = str(data.get("display_name"))
	magazine_ammo = int(data.get("magazine_size"))
	reserve_ammo = int(data.get("reserve_ammo"))
	var weapon_manager := get_parent()
	if weapon_manager != null:
		_camera = weapon_manager.get_parent() as Camera3D
	if _camera == null and visuals_enabled:
		push_error("WeaponBase must be parented under a WeaponManager attached to a Camera3D.")
	elif _camera != null:
		_base_camera_fov = _camera.fov
	if visuals_enabled:
		_build_view_model()
		_build_audio()
	_emit_ammunition()

func _physics_process(delta: float) -> void:
	_shot_cooldown = maxf(_shot_cooldown - delta, 0.0)
	_movement_time += delta
	var moving := false
	if _camera != null:
		moving = Input.is_action_pressed("move_forward") or Input.is_action_pressed("move_back") or Input.is_action_pressed("move_left") or Input.is_action_pressed("move_right")

	# Natural procedural sway & breathing
	if moving and not _is_aiming and not is_reloading:
		rotation.z = lerpf(rotation.z, sin(_movement_time * 5.2) * 0.009, minf(delta * 9.0, 1.0))
		rotation.x = lerpf(rotation.x, cos(_movement_time * 5.2) * 0.004, minf(delta * 9.0, 1.0))
		if _model != null:
			_model.rotation.z = lerpf(_model.rotation.z, cos(_movement_time * 5.2) * 0.013, minf(delta * 9.0, 1.0))
			_model.position.y = lerpf(_model.position.y, sin(_movement_time * 10.4) * 0.004, minf(delta * 9.0, 1.0))
			_model.position.x = lerpf(_model.position.x, sin(_movement_time * 5.2) * 0.003, minf(delta * 9.0, 1.0))
	elif not is_reloading:
		var breath := sin(_movement_time * 1.8) * 0.0015
		rotation.z = lerpf(rotation.z, 0.0, minf(delta * 7.0, 1.0))
		rotation.x = lerpf(rotation.x, 0.0, minf(delta * 7.0, 1.0))
		if _model != null:
			_model.rotation.z = lerpf(_model.rotation.z, 0.0, minf(delta * 7.0, 1.0))
			_model.position.y = lerpf(_model.position.y, breath, minf(delta * 7.0, 1.0))
			_model.position.x = lerpf(_model.position.x, 0.0, minf(delta * 7.0, 1.0))

	if _trigger_held and _shot_cooldown <= 0.0 and not is_reloading:
		_fire_once()

func set_trigger_held(held: bool) -> void:
	_trigger_held = held

func set_ammunition(magazine_rounds: int, reserve_rounds: int) -> void:
	if data == null:
		push_error("Cannot configure ammo before WeaponData is assigned.")
		return
	if _reload_tween != null and _reload_tween.is_running():
		_reload_tween.kill()
	is_reloading = false
	_trigger_held = false
	_shot_cooldown = 0.0
	magazine_ammo = clampi(magazine_rounds, 0, int(data.get("magazine_size")))
	reserve_ammo = maxi(reserve_rounds, 0)

	# Cleanly restore all transform states
	var is_ak := str(data.get("weapon_id")) == "ak47"
	_apply_arm_rest_transforms(is_ak)
	if _model != null:
		_model.rotation = Vector3.ZERO
		_model.position = Vector3.ZERO
	if _magazine != null:
		_magazine.position = _magazine_rest
		_magazine.rotation = Vector3.ZERO
		_magazine.visible = true
	if _replacement_magazine != null:
		_replacement_magazine.position = _magazine_low
		_replacement_magazine.rotation = Vector3.ZERO
		_replacement_magazine.visible = false
	_emit_ammunition()

func request_single_shot() -> void:
	if _shot_cooldown <= 0.0 and not is_reloading:
		_fire_once()

func consume_authoritative_round() -> bool:
	if magazine_ammo <= 0 or is_reloading:
		return false
	magazine_ammo -= 1
	_emit_ammunition()
	return true

# ─── RELOAD SEQUENCE ────────────────────────────────────────────────────────
func reload() -> bool:
	var capacity := int(data.get("magazine_size"))
	if is_reloading or magazine_ammo >= capacity or reserve_ammo <= 0:
		return false

	is_reloading = true
	_trigger_held = false

	var duration := float(data.get("reload_duration"))
	if not visuals_enabled:
		get_tree().create_timer(duration).timeout.connect(_finish_reload)
		return true

	var is_ak := str(data.get("weapon_id")) == "ak47"
	_reload_tween = create_tween()

	if is_ak:
		_build_ak_reload_choreography(duration)
	else:
		_build_m4_reload_choreography(duration)

	return true

func _build_ak_reload_choreography(duration: float) -> void:
	var rest_arm := _get_left_arm_rest_pos(true)

	# Stage 1: Weapon rolls to expose rock-and-lock underside latch (Right hand holds grip!)
	var tilt_rot := Vector3(0.14, 0.06, -0.16)
	var tilt_pos := Vector3(0.025, -0.035, 0.04)
	_reload_tween.tween_property(_model, "rotation", tilt_rot, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_reload_tween.parallel().tween_property(_model, "position", tilt_pos, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	# Stage 2: Left support hand sweeps from forend down to magazine release
	if _left_arm != null:
		var mag_grip_pos := Vector3(0.008, -0.040, -0.075)
		_reload_tween.parallel().tween_property(_left_arm, "position", mag_grip_pos, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	# Stage 3: Left hand pulls magazine forward and down; magazine moves WITH left hand
	var mag_drop_arm := Vector3(0.008, -0.22, -0.040)
	_reload_tween.tween_property(_magazine, "rotation:x", 0.22, 0.07).set_trans(Tween.TRANS_SINE)
	_reload_tween.tween_property(_magazine, "position", _magazine_low, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	if _left_arm != null:
		_reload_tween.parallel().tween_property(_left_arm, "position", mag_drop_arm, 0.14).set_trans(Tween.TRANS_SINE)
	_reload_tween.tween_callback(_play_eject_sound)

	# Stage 4: Swap to replacement magazine at low position
	_reload_tween.tween_callback(_show_replacement_magazine)

	# Stage 5: Pause to retrieve fresh magazine from vest rig
	var insert_time := maxf(duration - 0.85, 0.22)
	_reload_tween.tween_interval(insert_time * 0.50)

	# Stage 6: Fresh magazine rises with left hand and rocks backward into lock
	_replacement_magazine.rotation.x = 0.20
	var mag_insert_arm := Vector3(0.008, -0.035, -0.075)
	_reload_tween.tween_property(_replacement_magazine, "position", _magazine_rest, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_reload_tween.tween_property(_replacement_magazine, "rotation:x", 0.0, 0.06).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	if _left_arm != null:
		_reload_tween.parallel().tween_property(_left_arm, "position", mag_insert_arm, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_reload_tween.tween_callback(_play_insert_sound)

	# Stage 7: Settle and firm slap on floorplate
	_reload_tween.tween_interval(0.08)

	# Stage 8: Left hand returns to wood handguard; rifle recovers to ready stance
	if _left_arm != null:
		_reload_tween.tween_property(_left_arm, "position", rest_arm, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_reload_tween.parallel().tween_property(_model, "rotation", Vector3.ZERO, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_reload_tween.parallel().tween_property(_model, "position", Vector3.ZERO, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	# Stage 9: Finalize state
	_reload_tween.tween_callback(_finish_reload)

func _build_m4_reload_choreography(duration: float) -> void:
	var rest_arm := _get_left_arm_rest_pos(false)

	# Stage 1: Weapon rolls slightly left to reveal magazine well (Right hand holds A2 grip!)
	var tilt_rot := Vector3(-0.04, -0.06, 0.12)
	var tilt_pos := Vector3(-0.02, -0.03, 0.03)
	_reload_tween.tween_property(_model, "rotation", tilt_rot, 0.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_reload_tween.parallel().tween_property(_model, "position", tilt_pos, 0.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	# Stage 2: Left hand drops from handguard to grab magazine
	if _left_arm != null:
		var mag_grip_pos := Vector3(-0.005, -0.090, -0.020)
		_reload_tween.parallel().tween_property(_left_arm, "position", mag_grip_pos, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	# Stage 3: Magazine drops straight down with left hand
	var mag_drop_arm := Vector3(-0.005, -0.260, 0.010)
	_reload_tween.tween_property(_magazine, "position", _magazine_low, 0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	if _left_arm != null:
		_reload_tween.parallel().tween_property(_left_arm, "position", mag_drop_arm, 0.15).set_trans(Tween.TRANS_SINE)
	_reload_tween.tween_callback(_play_eject_sound)

	# Stage 4: Swap to replacement magazine
	_reload_tween.tween_callback(_show_replacement_magazine)

	# Stage 5: Pause to draw fresh STANAG magazine from pouch
	var insert_time := maxf(duration - 0.80, 0.22)
	_reload_tween.tween_interval(insert_time * 0.50)

	# Stage 6: Fresh magazine slides straight up into magwell with left hand
	var mag_insert_arm := Vector3(-0.005, -0.080, -0.020)
	_reload_tween.tween_property(_replacement_magazine, "position", _magazine_rest, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if _left_arm != null:
		_reload_tween.parallel().tween_property(_left_arm, "position", mag_insert_arm, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_reload_tween.tween_callback(_play_insert_sound)

	# Stage 7: Palm slap on base of magazine, then return to handguard
	_reload_tween.tween_interval(0.06)
	if _left_arm != null:
		_reload_tween.tween_property(_left_arm, "position", rest_arm, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_reload_tween.parallel().tween_property(_model, "rotation", Vector3.ZERO, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_reload_tween.parallel().tween_property(_model, "position", Vector3.ZERO, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	# Stage 8: Finish reload
	_reload_tween.tween_callback(_finish_reload)

func _get_left_arm_rest_pos(is_ak: bool) -> Vector3:
	return Vector3(-0.002, 0.055, -0.190) if is_ak else Vector3(-0.005, -0.015, -0.185)

func _get_right_arm_rest_pos(is_ak: bool) -> Vector3:
	return Vector3(0.008, -0.075, 0.082) if is_ak else Vector3(0.006, -0.090, 0.065)

func _apply_arm_rest_transforms(is_ak: bool) -> void:
	if _left_arm != null:
		_left_arm.position = _get_left_arm_rest_pos(is_ak)
		_left_arm.rotation = Vector3.ZERO
	if _right_arm != null:
		_right_arm.position = _get_right_arm_rest_pos(is_ak)
		_right_arm.rotation = Vector3.ZERO

# ─── AIM-DOWN-SIGHTS (ADS) ──────────────────────────────────────────────────
func set_aiming(enabled: bool) -> void:
	if _is_aiming == enabled:
		return
	_is_aiming = enabled
	if _camera == null:
		return
	if _aim_tween != null and _aim_tween.is_running():
		_aim_tween.kill()

	_aim_tween = create_tween().set_parallel(true)
	var weapon_id := str(data.get("weapon_id"))

	var aim_position := Vector3(0.0, -0.098, -0.38)
	if weapon_id == "ak47":
		aim_position = Vector3(0.0, -0.154, -0.42)
	elif weapon_id == "m4a1":
		aim_position = Vector3(0.0, -0.098, -0.36)

	var target_position := aim_position if enabled else _hip_position
	var target_fov := float(data.get("aim_fov")) if enabled else _base_camera_fov
	_aim_tween.tween_property(self, "position", target_position, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_aim_tween.tween_property(_camera, "fov", target_fov, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func publish_ammunition() -> void:
	_emit_ammunition()

# ─── FIRING MECHANICS ────────────────────────────────────────────────────────
func _fire_once() -> void:
	if magazine_ammo <= 0:
		_trigger_held = false
		return

	magazine_ammo -= 1
	_shot_cooldown = 1.0 / maxf(float(data.get("rate_of_fire")), 1.0)
	_emit_ammunition()
	shot_requested.emit(float(data.get("spread_radians")), float(data.get("damage")))
	recoil_requested.emit(
		float(data.get("recoil_pitch")),
		randf_range(-float(data.get("recoil_yaw")), float(data.get("recoil_yaw")))
	)
	_play_muzzle_flash()
	_play_kick()
	_play_shot_sound()

func _emit_ammunition() -> void:
	if data == null:
		return
	ammunition_changed.emit(
		magazine_ammo,
		reserve_ammo,
		int(data.get("magazine_size"))
	)

func _show_replacement_magazine() -> void:
	_magazine.visible = false
	_magazine.position = _magazine_low
	_magazine.rotation = Vector3.ZERO
	_replacement_magazine.position = _magazine_low
	_replacement_magazine.visible = true

func _finish_reload() -> void:
	var capacity := int(data.get("magazine_size"))
	var rounds_to_load := mini(capacity - magazine_ammo, reserve_ammo)
	magazine_ammo += rounds_to_load
	reserve_ammo -= rounds_to_load

	if visuals_enabled:
		var old_magazine := _magazine
		_magazine = _replacement_magazine
		_replacement_magazine = old_magazine
		_magazine.visible = true
		_magazine.position = _magazine_rest
		_magazine.rotation = Vector3.ZERO
		_replacement_magazine.visible = false
		_replacement_magazine.position = _magazine_low
		_replacement_magazine.rotation = Vector3.ZERO

	is_reloading = false
	_emit_ammunition()
	reload_finished.emit()

# ─── VIEW MODEL BUILD ────────────────────────────────────────────────────────
func _build_view_model() -> void:
	var weapon_id := str(data.get("weapon_id"))
	var is_ak := weapon_id == "ak47"

	_hip_position = Vector3(0.24, -0.22, -0.46)
	position = _hip_position

	_model = Node3D.new()
	_model.name = "ProceduralViewModel"
	add_child(_model)

	if is_ak:
		_build_ak47()
	else:
		_build_m4a1()

	_build_tactical_arms(is_ak)
	_build_muzzle_effects(is_ak)

func _build_ak47() -> void:
	var ak_scene = load(AK47_MODEL_PATH) as PackedScene
	if ak_scene != null:
		_weapon_mesh_instance = ak_scene.instantiate() as Node3D
		_weapon_mesh_instance.name = "AK47Realistic"
		_weapon_mesh_instance.scale = Vector3.ONE * 0.52
		_weapon_mesh_instance.rotation_degrees.y = -90.0
		_model.add_child(_weapon_mesh_instance)
	else:
		push_error("Could not load realistic AK-47 model.")

	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.12, 0.14, 0.15, 1.0)
	steel_mat.metallic = 0.85
	steel_mat.roughness = 0.40

	var rib_mat := StandardMaterial3D.new()
	rib_mat.albedo_color = Color(0.08, 0.09, 0.10, 1.0)
	rib_mat.metallic = 0.70
	rib_mat.roughness = 0.50

	_magazine_rest = Vector3(0.0, -0.06, -0.05)
	_magazine_low = _magazine_rest + Vector3(0.0, -0.26, 0.04)

	_magazine = _create_magazine_mesh("Magazine", true, steel_mat, rib_mat)
	_magazine.position = _magazine_rest
	_model.add_child(_magazine)

	_replacement_magazine = _create_magazine_mesh("ReplacementMagazine", true, steel_mat, rib_mat)
	_replacement_magazine.position = _magazine_low
	_replacement_magazine.visible = false
	_model.add_child(_replacement_magazine)

func _build_m4a1() -> void:
	var m4_scene = load(M4A1_MODEL_PATH) as PackedScene
	if m4_scene != null:
		_weapon_mesh_instance = m4_scene.instantiate() as Node3D
		_weapon_mesh_instance.name = "M4A1Realistic"
		_weapon_mesh_instance.scale = Vector3.ONE
		_model.add_child(_weapon_mesh_instance)

		_configure_optic_lens(_weapon_mesh_instance)
	else:
		push_error("Could not load realistic M4A1 model.")

	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.12, 0.14, 0.15, 1.0)
	steel_mat.metallic = 0.88
	steel_mat.roughness = 0.42

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color(0.06, 0.07, 0.08, 1.0)
	trim_mat.metallic = 0.65
	trim_mat.roughness = 0.45

	_magazine_rest = Vector3(0.0, 0.0, 0.0)
	_magazine_low = Vector3(0.0, -0.25, 0.02)

	var model_mag = _weapon_mesh_instance.find_child("Magazine", true, false) as Node3D if _weapon_mesh_instance != null else null
	if model_mag != null:
		_magazine = model_mag
	else:
		_magazine = _create_magazine_mesh("Magazine", false, steel_mat, trim_mat)
		_magazine.position = _magazine_rest
		_model.add_child(_magazine)

	_replacement_magazine = _create_magazine_mesh("ReplacementMagazine", false, steel_mat, trim_mat)
	_replacement_magazine.position = _magazine_low
	_replacement_magazine.visible = false
	_model.add_child(_replacement_magazine)

func _configure_optic_lens(root_node: Node3D) -> void:
	var rifle = root_node.find_child("M4A1_Rifle", true, false) as MeshInstance3D
	if rifle != null and rifle.mesh != null:
		for s in range(rifle.mesh.get_surface_count()):
			var mat = rifle.mesh.surface_get_material(s)
			if mat is StandardMaterial3D and mat.resource_name == "OpticGlass":
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.albedo_color = Color(0.9, 0.96, 1.0, 0.10)
				mat.roughness = 0.03
				mat.metallic = 0.0
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
				mat.emission_enabled = false
			elif mat is StandardMaterial3D and mat.resource_name == "OpticReticle":
				mat.emission_enabled = true
				mat.emission = Color(1.0, 0.05, 0.05, 1.0)
				mat.emission_energy_multiplier = 4.5
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED

# ─── TACTICAL ARMS & GLOVES RIG ──────────────────────────────────────────────
func _build_tactical_arms(is_ak: bool) -> void:
	var arms_scene = load(TACTICAL_ARMS_PATH) as PackedScene
	if arms_scene != null:
		_arms_instance = arms_scene.instantiate() as Node3D
		_arms_instance.name = "TacticalArms"
		_model.add_child(_arms_instance)

		_right_arm = _arms_instance.find_child("RightArm", true, false) as Node3D
		_left_arm = _arms_instance.find_child("LeftArm", true, false) as Node3D

		_apply_arm_rest_transforms(is_ak)

# ─── MUZZLE FLASH & SMOKE ────────────────────────────────────────────────────
func _build_muzzle_effects(is_ak: bool) -> void:
	var muzzle_z := -0.86 if is_ak else -0.58
	var muzzle_y := 0.08 if is_ak else 0.025
	var muzzle_pos := Vector3(0.0, muzzle_y, muzzle_z)

	var core_mesh := QuadMesh.new()
	core_mesh.size = Vector2(0.085, 0.085)
	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = Color(1.0, 0.94, 0.76, 1.0)
	core_mat.emission_enabled = true
	core_mat.emission = Color(1.0, 0.78, 0.35, 1.0)
	core_mat.emission_energy_multiplier = 5.5
	core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	core_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED

	_muzzle_flash = MeshInstance3D.new()
	_muzzle_flash.name = "MuzzleFlashCore"
	_muzzle_flash.position = muzzle_pos
	_muzzle_flash.mesh = core_mesh
	_muzzle_flash.material_override = core_mat
	_muzzle_flash.visible = false
	_model.add_child(_muzzle_flash)

	var ring_mesh := QuadMesh.new()
	ring_mesh.size = Vector2(0.145, 0.145)
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = Color(1.0, 0.55, 0.14, 0.75)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(1.0, 0.40, 0.09, 1.0)
	ring_mat.emission_energy_multiplier = 3.2
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED

	_muzzle_flash_ring = MeshInstance3D.new()
	_muzzle_flash_ring.name = "MuzzleFlashRing"
	_muzzle_flash_ring.position = muzzle_pos
	_muzzle_flash_ring.mesh = ring_mesh
	_muzzle_flash_ring.material_override = ring_mat
	_muzzle_flash_ring.visible = false
	_model.add_child(_muzzle_flash_ring)

	_muzzle_light = OmniLight3D.new()
	_muzzle_light.name = "MuzzleLight"
	_muzzle_light.position = muzzle_pos
	_muzzle_light.light_color = Color(1.0, 0.74, 0.30, 1.0)
	_muzzle_light.light_energy = 0.0
	_muzzle_light.omni_range = 3.0
	_muzzle_light.shadow_enabled = false
	_model.add_child(_muzzle_light)

	_muzzle_timer = Timer.new()
	_muzzle_timer.one_shot = true
	_muzzle_timer.wait_time = 0.038
	_muzzle_timer.timeout.connect(_hide_muzzle_flash)
	add_child(_muzzle_timer)

func _create_magazine_mesh(mag_name: String, is_ak: bool, body_mat: Material, detail_mat: Material) -> Node3D:
	var mag_node := Node3D.new()
	mag_node.name = mag_name

	if is_ak:
		for seg in range(5):
			var seg_y := -0.04 - float(seg) * 0.065
			var seg_z := float(seg) * 0.018 - float(seg * seg) * 0.003
			var seg_mesh := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.032, 0.075, 0.09)
			seg_mesh.mesh = box
			seg_mesh.material_override = body_mat
			seg_mesh.position = Vector3(0.0, seg_y, seg_z)
			mag_node.add_child(seg_mesh)

			var rib_mesh := MeshInstance3D.new()
			var rib_box := BoxMesh.new()
			rib_box.size = Vector3(0.034, 0.008, 0.092)
			rib_mesh.mesh = rib_box
			rib_mesh.material_override = detail_mat
			rib_mesh.position = Vector3(0.0, seg_y - 0.015, seg_z)
			mag_node.add_child(rib_mesh)

		var plate := MeshInstance3D.new()
		var p_box := BoxMesh.new()
		p_box.size = Vector3(0.035, 0.012, 0.095)
		plate.mesh = p_box
		plate.material_override = detail_mat
		plate.position = Vector3(0.0, -0.32, 0.04)
		mag_node.add_child(plate)
	else:
		for seg in range(6):
			var mz := -0.045 - seg * 0.006 - seg * seg * 0.0018
			var my := -0.105 - seg * 0.022
			var seg_mesh := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.026, 0.025, 0.072)
			seg_mesh.mesh = box
			seg_mesh.material_override = body_mat
			seg_mesh.position = Vector3(0.0, my, mz)
			mag_node.add_child(seg_mesh)

		var plate := MeshInstance3D.new()
		var p_box := BoxMesh.new()
		p_box.size = Vector3(0.028, 0.008, 0.076)
		plate.mesh = p_box
		plate.material_override = body_mat
		plate.position = Vector3(0.0, -0.245, -0.12)
		mag_node.add_child(plate)

	return mag_node

# ─── HIGH-FIDELITY AUDIO ─────────────────────────────────────────────────────
func _build_audio() -> void:
	var is_ak := str(data.get("weapon_id")) == "ak47"

	_shot_variations.clear()
	for v in range(3):
		_shot_variations.append(_make_tactical_gunshot_audio(is_ak, v))

	_shot_audio = AudioStreamPlayer3D.new()
	_shot_audio.name = "ShotAudio"
	_shot_audio.stream = _shot_variations[0]
	_shot_audio.volume_db = -4.0
	_shot_audio.unit_size = 6.0
	add_child(_shot_audio)

	_reload_audio_eject = AudioStreamPlayer3D.new()
	_reload_audio_eject.name = "EjectAudio"
	_reload_audio_eject.stream = _make_eject_audio(is_ak)
	_reload_audio_eject.volume_db = -8.5
	_reload_audio_eject.unit_size = 3.0
	add_child(_reload_audio_eject)

	_reload_audio_insert = AudioStreamPlayer3D.new()
	_reload_audio_insert.name = "InsertAudio"
	_reload_audio_insert.stream = _make_insert_audio(is_ak)
	_reload_audio_insert.volume_db = -7.5
	_reload_audio_insert.unit_size = 3.0
	add_child(_reload_audio_insert)

func _play_shot_sound() -> void:
	if _shot_audio != null and not _shot_variations.is_empty():
		_shot_audio.stream = _shot_variations.pick_random()
		_shot_audio.pitch_scale = randf_range(0.96, 1.04)
		_shot_audio.play()

func _play_eject_sound() -> void:
	if _reload_audio_eject != null:
		_reload_audio_eject.pitch_scale = randf_range(0.97, 1.03)
		_reload_audio_eject.play()

func _play_insert_sound() -> void:
	if _reload_audio_insert != null:
		_reload_audio_insert.pitch_scale = randf_range(0.97, 1.03)
		_reload_audio_insert.play()

func _make_tactical_gunshot_audio(is_ak: bool, variant: int) -> AudioStreamWAV:
	var sample_rate := 22050
	var duration := 0.28
	var sample_count := int(float(sample_rate) * duration)
	var pcm := PackedByteArray()
	pcm.resize(sample_count * 2)
	var random := RandomNumberGenerator.new()
	random.seed = (1337 + variant * 7919) if is_ak else (4242 + variant * 5323)

	var body_freq := 54.0 if is_ak else 96.0
	var bolt_freq := 1850.0 if is_ak else 2400.0
	var trans_decay := 340.0
	var body_decay := 16.0 if is_ak else 21.0
	var tail_decay := 10.0

	for index in range(sample_count):
		var time := float(index) / float(sample_rate)
		var env_trans := exp(-time * trans_decay)
		var env_bolt := exp(-absf(time - 0.012) * 90.0)
		var env_body := exp(-time * body_decay)
		var env_tail := exp(-time * tail_decay)

		var noise := random.randf_range(-1.0, 1.0)
		var body_sine := sin(TAU * body_freq * time) * 0.65 + sin(TAU * (body_freq * 2.3) * time) * 0.25
		var bolt_sine := sin(TAU * bolt_freq * time) * 0.45

		var sample := clampf(
			(noise * 0.95) * env_trans
			+ (bolt_sine + noise * 0.4) * env_bolt * 0.55
			+ body_sine * env_body * 0.82
			+ (noise * 0.32) * env_tail,
			-1.0, 1.0
		)
		pcm.encode_s16(index * 2, int(sample * 32767.0))

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = pcm
	return stream

func _make_eject_audio(is_ak: bool) -> AudioStreamWAV:
	var sample_rate := 22050
	var duration := 0.095
	var sample_count := int(float(sample_rate) * duration)
	var pcm := PackedByteArray()
	pcm.resize(sample_count * 2)
	var random := RandomNumberGenerator.new()
	random.seed = 8812 if is_ak else 9923
	var freq := 1550.0 if is_ak else 2180.0
	var decay := 62.0

	for index in range(sample_count):
		var time := float(index) / float(sample_rate)
		var env := exp(-time * decay)
		var noise := random.randf_range(-1.0, 1.0)
		var tone := sin(TAU * freq * time)
		var sample := clampf((tone * 0.45 + noise * 0.65) * env, -1.0, 1.0)
		pcm.encode_s16(index * 2, int(sample * 32767.0))

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = pcm
	return stream

func _make_insert_audio(is_ak: bool) -> AudioStreamWAV:
	var sample_rate := 22050
	var duration := 0.12
	var sample_count := int(float(sample_rate) * duration)
	var pcm := PackedByteArray()
	pcm.resize(sample_count * 2)
	var random := RandomNumberGenerator.new()
	random.seed = 6614 if is_ak else 7721
	var freq_low := 195.0 if is_ak else 340.0
	var freq_hi := 1250.0 if is_ak else 1650.0
	var decay_low := 38.0
	var decay_hi := 85.0

	for index in range(sample_count):
		var time := float(index) / float(sample_rate)
		var env_low := exp(-time * decay_low)
		var env_hi := exp(-time * decay_hi)
		var noise := random.randf_range(-1.0, 1.0)
		var tone_low := sin(TAU * freq_low * time)
		var tone_hi := sin(TAU * freq_hi * time)
		var sample := clampf(
			(tone_low * 0.62 + noise * 0.42) * env_low
			+ tone_hi * 0.38 * env_hi,
			-1.0, 1.0
		)
		pcm.encode_s16(index * 2, int(sample * 32767.0))

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = pcm
	return stream

# ─── MUZZLE FLASH PLAY/HIDE ──────────────────────────────────────────────────
func _play_muzzle_flash() -> void:
	if _muzzle_flash == null:
		return
	var quality := SettingsManager.get_graphics_quality()
	var flash_scale := randf_range(0.85, 1.25)
	_muzzle_flash.scale = Vector3.ONE * flash_scale
	_muzzle_flash_ring.scale = Vector3.ONE * randf_range(0.85, 1.30)
	_muzzle_flash.rotation_degrees.z = randf_range(0.0, 360.0)
	_muzzle_flash_ring.rotation_degrees.z = randf_range(0.0, 360.0)
	_muzzle_flash.visible = true
	_muzzle_flash_ring.visible = true
	if _muzzle_light != null:
		_muzzle_light.light_energy = 0.0 if quality == "low" else randf_range(2.0, 3.2)
	_muzzle_timer.start()
	_spawn_smoke()

func _hide_muzzle_flash() -> void:
	_muzzle_flash.visible = false
	_muzzle_flash_ring.visible = false
	if _muzzle_light != null:
		_muzzle_light.light_energy = 0.0

func _spawn_smoke() -> void:
	if _camera == null:
		return
	if SettingsManager.get_graphics_quality() == "low":
		return
	var smoke := MeshInstance3D.new()
	var smoke_mesh := SphereMesh.new()
	smoke_mesh.radius = 0.016
	smoke_mesh.height = 0.032
	smoke.mesh = smoke_mesh
	var smoke_material := StandardMaterial3D.new()
	smoke_material.albedo_color = Color(0.44, 0.48, 0.46, 0.36)
	smoke_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_material.roughness = 1.0
	smoke.material_override = smoke_material
	_model.add_child(smoke)
	var is_ak := str(data.get("weapon_id")) == "ak47"
	var muzzle_z := -0.86 if is_ak else -0.58
	var muzzle_y := 0.08 if is_ak else 0.025
	smoke.position = Vector3(randf_range(-0.008, 0.008), muzzle_y, muzzle_z)
	var smoke_tween := create_tween().set_parallel(true)
	smoke_tween.tween_property(smoke, "position", Vector3(randf_range(-0.025, 0.025), muzzle_y + 0.09, muzzle_z - 0.18), 0.36).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	smoke_tween.tween_property(smoke, "scale", Vector3.ONE * 3.2, 0.36)
	smoke_tween.tween_property(smoke_material, "albedo_color:a", 0.0, 0.36)
	smoke_tween.finished.connect(smoke.queue_free)

# ─── RECOIL KICK & RECOVERY ──────────────────────────────────────────────────
func _play_kick() -> void:
	if _kick_tween != null and _kick_tween.is_running():
		_kick_tween.kill()
	var is_ak := str(data.get("weapon_id")) == "ak47"
	var kick_back := 0.052 if is_ak else 0.038
	var kick_up := 0.009 if is_ak else 0.006
	if _is_aiming:
		kick_back *= 0.45
		kick_up *= 0.45
	_kick_tween = create_tween()
	_kick_tween.tween_property(_model, "position", Vector3(0.0, kick_up, kick_back), 0.028).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_kick_tween.tween_property(_model, "position", Vector3.ZERO, 0.13).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
