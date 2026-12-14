extends AnimatableBody3D

signal was_hit(score_value: int)

@export var score_value := 100
@export_range(0.15, 1.0, 0.01) var target_radius := 0.5
@export var reactive := false
@export var moving := false
@export_range(0.0, 1.0, 0.05) var movement_amplitude := 0.0
@export_range(0.0, 2.5, 0.05) var movement_speed := 0.0
@export var movement_phase := 0.0

var active := true
var _raised := true
var _cycle_timer := 0.0
var _movement_time := 0.0
var _base_position := Vector3.ZERO
var _visual_root: Node3D
var _collision_shape: CollisionShape3D
var _motion_tween: Tween

func _ready() -> void:
	add_to_group("training_target")
	sync_to_physics = true
	_base_position = position
	_build_target()
	if reactive:
		_set_raised(false)
		_cycle_timer = randf_range(0.35, 1.0)

func _physics_process(delta: float) -> void:
	if not active:
		return
	if moving:
		_movement_time += delta
		position.x = _base_position.x + sin(_movement_time * movement_speed + movement_phase) * movement_amplitude
	if reactive:
		_cycle_timer -= delta
		if _cycle_timer <= 0.0:
			_set_raised(not _raised)
			_cycle_timer = randf_range(0.75, 1.5) if _raised else randf_range(0.45, 1.15)

func take_damage(amount: float) -> void:
	if amount > 0.0:
		hit()

func hit() -> void:
	if not active or not _raised:
		return
	active = false
	collision_layer = 0
	collision_mask = 0
	_collision_shape.set_deferred("disabled", true)
	_visual_root.visible = false
	was_hit.emit(score_value)

func _build_target() -> void:
	# Realistic PBR Materials for Tactical Targets
	var steel_base_mat := _make_material(Color(0.10, 0.12, 0.13, 1.0), 0.85, 0.38)
	var pine_wood_mat := _make_material(Color(0.58, 0.45, 0.30, 1.0), 0.0, 0.76)
	var cardboard_mat := _make_material(Color(0.60, 0.48, 0.34, 1.0), 0.0, 0.86)
	var paper_mat := _make_material(Color(0.92, 0.92, 0.88, 1.0), 0.0, 0.94)
	var zone_mat := _make_material(Color(0.84, 0.34, 0.10, 1.0), 0.04, 0.55)
	var dark_ring_mat := _make_material(Color(0.08, 0.09, 0.10, 1.0), 0.18, 0.48)
	var bullseye_red_mat := _make_material(Color(0.96, 0.22, 0.08, 1.0), 0.0, 0.42)

	_visual_root = Node3D.new()
	_visual_root.name = "TargetVisuals"
	add_child(_visual_root)

	# 1. Cardboard Silhouette Backer
	var backer_w := target_radius * 2.1
	var backer_h := target_radius * 2.3
	_add_box("CardboardBacker", Vector3(backer_w, backer_h, 0.014), Vector3(0.0, 0.0, -0.015), cardboard_mat)
	# Silhouette Head
	_add_box("SilhouetteHead", Vector3(backer_w * 0.48, target_radius * 0.65, 0.014), Vector3(0.0, backer_h * 0.5 + target_radius * 0.28, -0.015), cardboard_mat)

	# 2. Paper Target Face
	_add_box("PaperFace", Vector3(backer_w * 0.92, backer_h * 0.92, 0.005), Vector3(0.0, 0.0, -0.005), paper_mat)
	_add_box("PaperHeadFace", Vector3(backer_w * 0.42, target_radius * 0.58, 0.005), Vector3(0.0, backer_h * 0.5 + target_radius * 0.28, -0.005), paper_mat)

	# 3. Concentric Tactical Scoring Rings & Bullseye
	_add_disc("OuterScoringRing", target_radius * 0.85, 0.008, Vector3(0.0, 0.0, 0.002), zone_mat)
	_add_disc("InnerPaperZone", target_radius * 0.66, 0.010, Vector3(0.0, 0.0, 0.007), paper_mat)
	_add_disc("CenterScoringRing", target_radius * 0.44, 0.012, Vector3(0.0, 0.0, 0.012), zone_mat)
	_add_disc("BullseyeRing", target_radius * 0.25, 0.014, Vector3(0.0, 0.0, 0.018), dark_ring_mat)
	_add_disc("Bullseye10Dot", target_radius * 0.10, 0.016, Vector3(0.0, 0.0, 0.024), bullseye_red_mat)
	
	# Head A-Zone "Credit Card" target
	_add_box("HeadCreditCard", Vector3(backer_w * 0.28, target_radius * 0.28, 0.008), Vector3(0.0, backer_h * 0.5 + target_radius * 0.28, 0.005), zone_mat)

	# 4. Stand Uprights & Ground Feet
	var stand_height := maxf(global_position.y - target_radius * 1.1, 0.25)
	# Dual Pine Furring Strips
	var post_spacing := target_radius * 0.65
	_add_box("FurringLeft", Vector3(0.038, stand_height, 0.035), Vector3(-post_spacing, -target_radius - stand_height * 0.5, -0.03), pine_wood_mat)
	_add_box("FurringRight", Vector3(0.038, stand_height, 0.035), Vector3(post_spacing, -target_radius - stand_height * 0.5, -0.03), pine_wood_mat)
	
	# Ground Steel Base Plate & Sockets
	var ground_y := -global_position.y
	_add_box("SteelBaseSpine", Vector3(0.065, 0.045, 0.65), Vector3(0.0, ground_y + 0.022, -0.03), steel_base_mat)
	_add_box("SteelBaseFootFront", Vector3(target_radius * 1.6, 0.045, 0.065), Vector3(0.0, ground_y + 0.022, 0.26), steel_base_mat)
	_add_box("SteelBaseFootRear", Vector3(target_radius * 1.6, 0.045, 0.065), Vector3(0.0, ground_y + 0.022, -0.32), steel_base_mat)
	_add_box("SteelSocketLeft", Vector3(0.055, 0.14, 0.055), Vector3(-post_spacing, ground_y + 0.07, -0.03), steel_base_mat)
	_add_box("SteelSocketRight", Vector3(0.055, 0.14, 0.055), Vector3(post_spacing, ground_y + 0.07, -0.03), steel_base_mat)

	# 5. Reactive Pneumatic Popup Mechanism
	if reactive:
		var actuator_mat := _make_material(Color(0.18, 0.20, 0.22, 1.0), 0.88, 0.35)
		var brass_pivot_mat := _make_material(Color(0.85, 0.65, 0.25, 1.0), 0.90, 0.28)
		# Pivot cross-bracket
		_add_box("ReactiveHinge", Vector3(target_radius * 1.5, 0.08, 0.08), Vector3(0.0, -target_radius * 1.1, -0.06), steel_base_mat)
		# Pneumatic cylinder body
		_add_cylinder("PneumaticActuator", 0.032, 0.18, Vector3(0.0, -target_radius * 1.25, -0.12), actuator_mat)
		# Brass pivot pin
		_add_cylinder("HingePin", 0.016, target_radius * 1.6, Vector3(0.0, -target_radius * 1.1, -0.06), brass_pivot_mat)

	_collision_shape = CollisionShape3D.new()
	_collision_shape.name = "Hitbox"
	var hitbox := BoxShape3D.new()
	hitbox.size = Vector3(target_radius * 2.0, target_radius * 2.0, 0.18)
	_collision_shape.shape = hitbox
	add_child(_collision_shape)

func _set_raised(raised: bool) -> void:
	_raised = raised
	if _motion_tween != null and _motion_tween.is_running():
		_motion_tween.kill()
	if raised:
		_visual_root.visible = true
		_visual_root.position.y = -target_radius * 1.8
		_collision_shape.position.y = -target_radius * 1.8
		_collision_shape.set_deferred("disabled", false)
		collision_layer = 1
		_motion_tween = create_tween().set_parallel(true)
		_motion_tween.tween_property(_visual_root, "position:y", 0.0, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_motion_tween.tween_property(_collision_shape, "position:y", 0.0, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		collision_layer = 0
		_collision_shape.set_deferred("disabled", true)
		_motion_tween = create_tween()
		_motion_tween.tween_property(_visual_root, "position:y", -target_radius * 1.8, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_motion_tween.tween_callback(func() -> void:
			if active and not _raised:
				_visual_root.visible = false
		)

func _add_box(part_name: String, dimensions: Vector3, local_position: Vector3, material: Material) -> void:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = part_name
	var box_mesh := BoxMesh.new()
	box_mesh.size = dimensions
	mesh_instance.mesh = box_mesh
	mesh_instance.material_override = material
	mesh_instance.position = local_position
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_root.add_child(mesh_instance)

func _add_cylinder(part_name: String, radius: float, length: float, local_position: Vector3, material: Material) -> void:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = part_name
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = length
	mesh_instance.mesh = cylinder
	mesh_instance.material_override = material
	mesh_instance.position = local_position
	mesh_instance.rotation_degrees.x = 90.0
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_root.add_child(mesh_instance)

func _add_disc(part_name: String, radius: float, thickness: float, local_position: Vector3, material: Material) -> void:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = part_name
	var cylinder_mesh := CylinderMesh.new()
	cylinder_mesh.top_radius = radius
	cylinder_mesh.bottom_radius = radius
	cylinder_mesh.height = thickness
	mesh_instance.mesh = cylinder_mesh
	mesh_instance.material_override = material
	mesh_instance.position = local_position
	mesh_instance.rotation_degrees.x = 90.0
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_root.add_child(mesh_instance)

func _make_material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	return material
