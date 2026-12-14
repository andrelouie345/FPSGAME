extends Node3D

const TARGET_SCENE: PackedScene = preload("res://scenes/targets/TrainingTarget.tscn")

@onready var player = $Player
@onready var hud = $HUD

var _shots_fired := 0
var _targets_hit := 0
var _target_count := 0

func _ready() -> void:
	add_to_group("phase1_test_range")
	add_to_group("range_session")
	hud.movement_changed.connect(player.set_mobile_movement)
	hud.aim_dragged.connect(player.rotate_look_touch)
	hud.fire_pressed.connect(_on_fire_pressed)
	hud.fire_released.connect(_on_fire_released)
	hud.reload_requested.connect(player.reload_weapon)
	player.get_node("Camera3D/WeaponManager").reload_state_changed.connect(hud.set_reload_state)
	hud.aim_pressed.connect(_on_aim_pressed)
	hud.aim_released.connect(_on_aim_released)
	hud.switch_requested.connect(player.switch_weapon)
	hud.menu_requested.connect(_return_to_menu)
	player.weapon_state_changed.connect(hud.set_weapon_state)
	_build_test_range()
	_spawn_targets()
	hud.set_target_status("TACTICAL AIM  //  FACILITY RANGE 01")
	hud.set_stats(_shots_fired, _targets_hit, _target_count)
	player.publish_weapon_state()

func report_shot() -> void:
	_shots_fired += 1
	hud.set_stats(_shots_fired, _targets_hit, _target_count)

func _build_test_range() -> void:
	# --- 1. REALISTIC PBR MATERIALS ---
	var concrete_floor := _make_pbr_material(Color(0.24, 0.25, 0.26, 1.0), 0.08, 0.78)
	var concrete_wall := _make_pbr_material(Color(0.32, 0.33, 0.34, 1.0), 0.05, 0.88)
	var acoustic_panel := _make_pbr_material(Color(0.12, 0.14, 0.15, 1.0), 0.02, 0.96)
	var steel_structural := _make_pbr_material(Color(0.14, 0.16, 0.18, 1.0), 0.85, 0.35)
	var steel_painted_yellow := _make_pbr_material(Color(0.88, 0.65, 0.10, 1.0), 0.20, 0.55)
	var steel_dark := _make_pbr_material(Color(0.08, 0.09, 0.10, 1.0), 0.75, 0.45)
	var wood_bench := _make_pbr_material(Color(0.42, 0.28, 0.16, 1.0), 0.0, 0.72)
	var rubber_backstop := _make_pbr_material(Color(0.06, 0.07, 0.07, 1.0), 0.0, 0.95)
	var sandbag_mat := _make_pbr_material(Color(0.52, 0.46, 0.35, 1.0), 0.0, 0.92)
	var crate_olive := _make_pbr_material(Color(0.22, 0.26, 0.18, 1.0), 0.05, 0.82)
	var lane_stripe_yellow := _make_pbr_material(Color(0.92, 0.72, 0.12, 1.0), 0.02, 0.60)
	var safety_red := _make_pbr_material(Color(0.85, 0.18, 0.12, 1.0), 0.05, 0.50)
	var light_luminaire := _make_emissive_material(Color(0.95, 0.98, 1.0, 1.0), 2.5)

	# --- 2. ARCHITECTURAL BOUNDARIES & COLLISION ---
	# Range floor
	_add_box("RangeFloor", Vector3(0.0, -0.25, -2.0), Vector3(24.0, 0.5, 42.0), concrete_floor)
	# Walls
	_add_box("LeftWall", Vector3(-11.5, 3.0, -2.0), Vector3(0.6, 6.0, 42.0), concrete_wall)
	_add_box("RightWall", Vector3(11.5, 3.0, -2.0), Vector3(0.6, 6.0, 42.0), concrete_wall)
	_add_box("BackWall", Vector3(0.0, 3.0, -22.5), Vector3(23.6, 6.0, 0.6), rubber_backstop)
	# Required by Phase 1 test
	_add_box("FrontWall", Vector3(0.0, 3.0, 18.5), Vector3(23.6, 6.0, 0.6), concrete_wall)
	# Front firing barrier shelf
	_add_box("FrontBarrier", Vector3(0.0, 0.65, 0.0), Vector3(18.0, 1.3, 0.45), wood_bench)
	# Range Ceiling
	_add_visual_box("RangeCeiling", Vector3(0.0, 5.8, -2.0), Vector3(23.6, 0.4, 42.0), steel_structural)

	# --- 3. ACOUSTIC BAFFLE PANELS ON SIDE WALLS ---
	for panel_idx in range(7):
		var pz := -18.0 + float(panel_idx) * 5.5
		# Left wall acoustic panels
		_add_visual_box("AcousticLeft_%02d" % panel_idx, Vector3(-11.15, 3.2, pz), Vector3(0.12, 3.8, 4.2), acoustic_panel)
		# Right wall acoustic panels
		_add_visual_box("AcousticRight_%02d" % panel_idx, Vector3(11.15, 3.2, pz), Vector3(0.12, 3.8, 4.2), acoustic_panel)
		# Structural steel column pilasters
		_add_visual_box("ColumnLeft_%02d" % panel_idx, Vector3(-11.0, 3.0, pz + 2.5), Vector3(0.45, 6.0, 0.35), steel_structural)
		_add_visual_box("ColumnRight_%02d" % panel_idx, Vector3(11.0, 3.0, pz + 2.5), Vector3(0.45, 6.0, 0.35), steel_structural)

	# --- 4. HEAVY BALLISTIC BULLET TRAP BACKSTOP ---
	# Deflector plates and crumb rubber trap
	_add_visual_box("BulletTrapDeflectorTop", Vector3(0.0, 4.6, -21.8), Vector3(22.0, 1.2, 0.4), steel_dark)
	_add_visual_box("BulletTrapDeflectorBot", Vector3(0.0, 0.8, -21.8), Vector3(22.0, 1.4, 0.6), rubber_backstop)
	# Timber retention bulkhead
	_add_visual_box("BackstopTimberFrame", Vector3(0.0, 2.8, -21.9), Vector3(22.5, 0.25, 0.25), wood_bench)

	# --- 5. OVERHEAD STRUCTURAL TRUSSES & TARGET RAILS ---
	for truss_idx in range(6):
		var tz := -18.0 + float(truss_idx) * 6.5
		# Steel I-Beam crossbeam
		_add_visual_box("TrussBeam_%02d" % truss_idx, Vector3(0.0, 5.4, tz), Vector3(22.4, 0.28, 0.22), steel_structural)
		# Suspended commercial LED light fixture
		_add_visual_box("LightFixture_%02d" % truss_idx, Vector3(0.0, 5.2, tz), Vector3(6.5, 0.08, 0.18), steel_dark)
		_add_visual_box("LightLumin_%02d" % truss_idx, Vector3(0.0, 5.14, tz), Vector3(6.2, 0.03, 0.12), light_luminaire)

	# Suspended target carrier tracks running down range
	for track_x in [-5.4, -2.7, 0.0, 2.7, 5.4]:
		_add_visual_box("TrackBeam_X%s" % str(track_x), Vector3(track_x, 5.25, -7.5), Vector3(0.06, 0.08, 29.0), steel_dark)

	# --- 6. INDIVIDUAL SHOOTING BOOTHS & BENCHES ---
	for divider_x in [-6.8, -4.1, -1.35, 1.35, 4.1, 6.8]:
		# Ballistic partition stall divider
		_add_visual_box("StallDivider_X%s" % str(divider_x), Vector3(divider_x, 1.5, 1.2), Vector3(0.08, 2.2, 2.6), acoustic_panel)
		_add_visual_box("StallFrame_X%s" % str(divider_x), Vector3(divider_x, 1.5, 1.2), Vector3(0.10, 2.25, 0.08), steel_structural)

	# Shooting bench counters in each booth
	for bench_x in [-5.4, -2.7, 0.0, 2.7, 5.4]:
		_add_visual_box("ShootingBench_X%s" % str(bench_x), Vector3(bench_x, 0.88, 0.5), Vector3(2.1, 0.08, 0.75), wood_bench)
		# Rubber maintenance mat on bench
		_add_visual_box("BenchMat_X%s" % str(bench_x), Vector3(bench_x, 0.93, 0.5), Vector3(0.9, 0.015, 0.5), acoustic_panel)
		# Ammo can on bench
		_add_visual_box("AmmoCan_X%s" % str(bench_x), Vector3(bench_x + 0.75, 1.05, 0.45), Vector3(0.18, 0.22, 0.32), crate_olive)

	# --- 7. FLOOR MARKINGS & DISTANCE PLACARDS ---
	# Firing threshold safety line (yellow hazard)
	_add_visual_box("FiringLineYellow", Vector3(0.0, 0.012, 0.0), Vector3(22.0, 0.02, 0.18), steel_painted_yellow)
	_add_visual_box("ReadyLineRed", Vector3(0.0, 0.012, 2.4), Vector3(22.0, 0.02, 0.12), safety_red)

	# Distance demarcation lines down range
	var distances := [
		{"z": -5.0, "label": "5M"},
		{"z": -10.0, "label": "10M"},
		{"z": -15.0, "label": "15M"},
		{"z": -20.0, "label": "20M"}
	]
	for dist in distances:
		var dz: float = dist["z"]
		_add_visual_box("DistLine_%s" % dist["label"], Vector3(0.0, 0.014, dz), Vector3(18.0, 0.018, 0.08), lane_stripe_yellow)
		# Left and right distance signs on walls
		_add_visual_box("DistSignL_%s" % dist["label"], Vector3(-11.1, 1.8, dz), Vector3(0.08, 0.45, 0.85), steel_painted_yellow)
		_add_visual_box("DistSignR_%s" % dist["label"], Vector3(11.1, 1.8, dz), Vector3(0.08, 0.45, 0.85), steel_painted_yellow)

	# --- 8. TACTICAL COVER PROPS (SANDBAGS, CRATES, DRUMS) ---
	# Flank sandbag revetments
	for side in [-1.0, 1.0]:
		var sb_x: float = float(side) * 9.2
		for row in range(3):
			for col in range(4):
				var s_pos := Vector3(sb_x + float(col) * 0.35 * float(side), 0.12 + float(row) * 0.22, -6.0 - float(row) * 0.1)
				_add_visual_box("Sandbag_%s_%d_%d" % [str(side), row, col], s_pos, Vector3(0.55, 0.20, 0.32), sandbag_mat)

		# Military equipment crates on flanks
		_add_box("AmmoCrateStack_%sA" % str(side), Vector3(side * 9.6, 0.55, -12.0), Vector3(1.2, 1.1, 1.4), crate_olive)
		_add_box("AmmoCrateStack_%sB" % str(side), Vector3(side * 9.6, 0.45, -16.0), Vector3(1.0, 0.9, 1.2), crate_olive)

		# 55-gallon steel drums
		_add_visual_cylinder("Drum_%sA" % str(side), 0.30, 0.95, Vector3(side * 8.8, 0.48, -3.5), steel_painted_yellow)
		_add_visual_cylinder("Drum_%sB" % str(side), 0.30, 0.95, Vector3(side * 9.2, 0.48, -4.2), steel_dark)

	# Safety rule signs on front walls
	_add_visual_box("SafetySignMain", Vector3(-6.5, 2.5, 18.1), Vector3(2.4, 1.2, 0.06), safety_red)
	_add_visual_box("SafetySignInner", Vector3(-6.5, 2.5, 18.04), Vector3(2.2, 1.0, 0.02), acoustic_panel)

	# --- 9. REALISTIC ENVIRONMENT & PBR LIGHTING ---
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.045, 0.055, 0.065, 1.0)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.35, 0.40, 0.44, 1.0)
	environment.ambient_light_energy = 0.65
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.05
	var quality := SettingsManager.get_graphics_quality()
	if str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "mobile")) != "mobile" and quality != "low":
		environment.ssao_enabled = true
	environment.ssao_radius = 1.4
	environment.ssao_intensity = 1.8
	environment.glow_enabled = quality != "low"
	environment.glow_intensity = 0.18
	environment.glow_bloom = 0.08
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.08, 0.11, 0.13, 1.0)
	environment.fog_density = 0.005
	world.environment = environment
	add_child(world)

	# Primary directional fill light (simulating high clerestory architectural windows)
	var is_mobile := OS.has_feature("mobile")
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, -25.0, 0.0)
	sun.light_color = Color(0.85, 0.90, 0.95, 1.0)
	sun.light_energy = 0.85
	sun.shadow_enabled = not is_mobile  # shadows are expensive on mobile GPU
	sun.shadow_enabled = sun.shadow_enabled and quality != "low"
	sun.shadow_bias = 0.02
	add_child(sun)

	# Downrange lane task lights — reduce to 2 on mobile for performance
	var omni_count := 1 if quality == "low" else (2 if is_mobile else 5)
	for light_idx in range(omni_count):
		var lz := 1.5 - float(light_idx) * 4.8
		var omni := OmniLight3D.new()
		omni.position = Vector3(0.0, 4.8, lz)
		omni.light_color = Color(0.92, 0.96, 1.0, 1.0)
		omni.light_energy = 1.2
		omni.omni_range = 10.0
		omni.shadow_enabled = false
		add_child(omni)

func _spawn_targets() -> void:
	var positions := [
		Vector3(-5.4, 0.0, -10.0),
		Vector3(-2.7, 0.0, -11.0),
		Vector3(0.0, 0.0, -12.0),
		Vector3(2.7, 0.0, -11.0),
		Vector3(5.4, 0.0, -10.0)
	]
	_target_count = positions.size()
	for index in range(positions.size()):
		var target_node := TARGET_SCENE.instantiate()
		var target := target_node as StaticBody3D
		if target == null:
			push_error("TrainingTarget.tscn root must be a StaticBody3D.")
			continue
		target.name = "Target_%02d" % (index + 1)
		target.position = positions[index]
		target.connect("struck", Callable(self, "_on_target_struck"))
		add_child(target)

func _on_target_struck() -> void:
	_targets_hit += 1
	hud.set_stats(_shots_fired, _targets_hit, _target_count)

func _on_fire_pressed() -> void:
	player.set_trigger_held(true)

func _on_fire_released() -> void:
	player.set_trigger_held(false)

func _on_aim_pressed() -> void:
	player.set_aiming(true)

func _on_aim_released() -> void:
	player.set_aiming(false)

func _return_to_menu() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var change_error: Error = get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
	if change_error != OK:
		push_error("Could not return to main menu: %s" % error_string(change_error))

func _add_box(box_name: String, position: Vector3, dimensions: Vector3, material: Material) -> void:
	var body := StaticBody3D.new()
	body.name = box_name
	body.position = position
	add_child(body)

	var mesh_instance := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = dimensions
	mesh_instance.mesh = box_mesh
	mesh_instance.material_override = material
	body.add_child(mesh_instance)

	var collision := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = dimensions
	collision.shape = box_shape
	body.add_child(collision)

func _add_visual_box(box_name: String, position: Vector3, dimensions: Vector3, material: Material) -> void:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = box_name
	mesh_instance.position = position
	var box_mesh := BoxMesh.new()
	box_mesh.size = dimensions
	mesh_instance.mesh = box_mesh
	mesh_instance.material_override = material
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh_instance)

func _add_visual_cylinder(cyl_name: String, radius: float, height: float, position: Vector3, material: Material) -> void:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = cyl_name
	mesh_instance.position = position
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	mesh_instance.mesh = cyl
	mesh_instance.material_override = material
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh_instance)

func _make_pbr_material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	return material

func _make_emissive_material(color: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material
