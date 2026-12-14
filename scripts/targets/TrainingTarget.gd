extends StaticBody3D

signal struck

var _active := true
var _health := 100.0

func _ready() -> void:
	_build_target_art()

func take_damage(amount: float) -> void:
	if not _active or amount <= 0.0:
		return
	_health = maxf(_health - amount, 0.0)
	if _health <= 0.0:
		hit()

func hit() -> void:
	if not _active:
		return
	_active = false
	collision_layer = 0
	collision_mask = 0
	visible = false
	for child in get_children():
		if child is CollisionShape3D:
			child.set_deferred("disabled", true)
	struck.emit()

func _build_target_art() -> void:
	# Realistic tactical IPSC/USPSA target stand
	var steel_base_mat := _make_pbr_material(Color(0.10, 0.12, 0.13, 1.0), 0.82, 0.40)
	var wood_stand_mat := _make_pbr_material(Color(0.55, 0.42, 0.28, 1.0), 0.0, 0.78)
	var cardboard_mat := _make_pbr_material(Color(0.62, 0.50, 0.36, 1.0), 0.0, 0.88)
	var target_paper_mat := _make_pbr_material(Color(0.92, 0.91, 0.86, 1.0), 0.0, 0.94)
	var scoring_zone_mat := _make_pbr_material(Color(0.82, 0.32, 0.12, 1.0), 0.02, 0.60)
	var bullseye_mat := _make_pbr_material(Color(0.08, 0.09, 0.10, 1.0), 0.15, 0.50)
	var center_dot_mat := _make_pbr_material(Color(0.96, 0.25, 0.08, 1.0), 0.0, 0.40)

	# 1. Welded Steel H-Base on ground
	_add_box("StandBaseSpine", Vector3(0.08, 0.05, 0.72), Vector3(0.0, 0.025, 0.0), steel_base_mat)
	_add_box("StandBaseFootLeft", Vector3(0.65, 0.05, 0.08), Vector3(-0.30, 0.025, -0.28), steel_base_mat)
	_add_box("StandBaseFootRight", Vector3(0.65, 0.05, 0.08), Vector3(0.30, 0.025, -0.28), steel_base_mat)
	_add_box("StandSocketLeft", Vector3(0.065, 0.16, 0.065), Vector3(-0.25, 0.10, 0.0), steel_base_mat)
	_add_box("StandSocketRight", Vector3(0.065, 0.16, 0.065), Vector3(0.25, 0.10, 0.0), steel_base_mat)

	# 2. Pine Wooden Furring Strip Uprights (1x2 lumber)
	_add_box("WoodFurringLeft", Vector3(0.045, 1.85, 0.035), Vector3(-0.25, 0.98, 0.0), wood_stand_mat)
	_add_box("WoodFurringRight", Vector3(0.045, 1.85, 0.035), Vector3(0.25, 0.98, 0.0), wood_stand_mat)

	# 3. Corrugated Cardboard Silhouette Backer
	_add_box("CardboardBacker", Vector3(0.52, 0.85, 0.012), Vector3(0.0, 1.35, 0.022), cardboard_mat)
	# Cardboard head section
	_add_box("CardboardHead", Vector3(0.22, 0.24, 0.012), Vector3(0.0, 1.88, 0.022), cardboard_mat)

	# 4. Realistic Tactical Paper Target Face with USPSA Scoring Zones
	# Torso target paper
	_add_box("PaperTorso", Vector3(0.48, 0.80, 0.004), Vector3(0.0, 1.35, 0.030), target_paper_mat)
	# Head target paper
	_add_box("PaperHead", Vector3(0.18, 0.20, 0.004), Vector3(0.0, 1.88, 0.030), target_paper_mat)

	# High-visibility scoring zones (C-Zone, A-Zone, Center Bullseye)
	_add_box("CZoneBorder", Vector3(0.36, 0.62, 0.006), Vector3(0.0, 1.32, 0.032), scoring_zone_mat)
	_add_box("AZoneChest", Vector3(0.22, 0.38, 0.008), Vector3(0.0, 1.35, 0.035), target_paper_mat)
	_add_box("AZoneHeadCreditCard", Vector3(0.12, 0.10, 0.008), Vector3(0.0, 1.88, 0.035), scoring_zone_mat)

	# Center 10-Ring Bullseye on chest
	_add_disc("TargetBullseyeRing", 0.14, 0.010, Vector3(0.0, 1.35, 0.040), bullseye_mat)
	_add_disc("TargetInnerRing", 0.09, 0.012, Vector3(0.0, 1.35, 0.045), target_paper_mat)
	_add_disc("TargetCenter10Dot", 0.045, 0.014, Vector3(0.0, 1.35, 0.050), center_dot_mat)

func _add_box(part_name: String, dimensions: Vector3, local_position: Vector3, material: Material) -> void:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = part_name
	var box_mesh := BoxMesh.new()
	box_mesh.size = dimensions
	mesh_instance.mesh = box_mesh
	mesh_instance.material_override = material
	mesh_instance.position = local_position
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh_instance)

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
	add_child(mesh_instance)

func _make_pbr_material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	return material
