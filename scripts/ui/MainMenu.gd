extends Control

@onready var campaign_button: Button = $CenterContainer/VBoxContainer/StartTestButton
@onready var training_button: Button = $CenterContainer/VBoxContainer/TrainingButton
@onready var customize_controls_button: Button = $CenterContainer/VBoxContainer/CustomizeControlsButton
@onready var online_button: Button = $CenterContainer/VBoxContainer/OnlineButton
@onready var quit_button: Button = $CenterContainer/VBoxContainer/QuitButton
@onready var graphics_quality: OptionButton = $GraphicsPanel/GraphicsQuality

var _online_navigation_pending := false

func _ready() -> void:
	_build_3d_backdrop()
	_apply_button_styles()
	campaign_button.pressed.connect(_on_campaign_pressed)
	training_button.pressed.connect(_on_training_pressed)
	customize_controls_button.pressed.connect(_on_customize_controls_pressed)
	online_button.pressed.connect(_on_online_pressed)
	online_button.disabled = false
	online_button.mouse_filter = Control.MOUSE_FILTER_STOP
	quit_button.pressed.connect(_on_quit_pressed)
	_build_graphics_selector()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed and online_button.get_global_rect().has_point(event.position):
		_on_online_pressed()

func _build_graphics_selector() -> void:
	graphics_quality.clear()
	graphics_quality.add_item("LOW", 0)
	graphics_quality.add_item("MEDIUM", 1)
	graphics_quality.add_item("HIGH", 2)
	var quality := SettingsManager.get_graphics_quality()
	match quality:
		"low":
			graphics_quality.select(0)
		"medium":
			graphics_quality.select(1)
		_:
			graphics_quality.select(2)
	graphics_quality.item_selected.connect(_on_graphics_quality_selected)

func _on_graphics_quality_selected(index: int) -> void:
	match index:
		0:
			SettingsManager.set_graphics_quality("low")
		1:
			SettingsManager.set_graphics_quality("medium")
		_:
			SettingsManager.set_graphics_quality("high")

func _build_3d_backdrop() -> void:
	var viewport_container := SubViewportContainer.new()
	viewport_container.name = "SceneBackdrop"
	viewport_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	viewport_container.stretch = true
	viewport_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(viewport_container)
	move_child(viewport_container, 1)

	var viewport := SubViewport.new()
	viewport.transparent_bg = false
	var is_mobile := OS.has_feature("mobile")
	viewport.size = Vector2i(1280, 720) if is_mobile else Vector2i(1920, 1080)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport_container.add_child(viewport)

	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.04, 0.05, 0.06, 1.0)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.35, 0.40, 0.42, 1.0)
	environment.ambient_light_energy = 0.65
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.15
	if str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "mobile")) != "mobile":
		environment.ssao_enabled = true
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.08, 0.10, 0.12, 1.0)
	environment.fog_density = 0.015
	world.environment = environment
	viewport.add_child(world)

	var camera := Camera3D.new()
	camera.position = Vector3(1.6, 1.35, 2.2)
	camera.look_at_from_position(Vector3(1.6, 1.35, 2.2), Vector3(0.5, 0.95, 0.2), Vector3.UP)
	camera.fov = 38.0
	viewport.add_child(camera)

	# Key directional armory light
	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-45.0, -30.0, 0.0)
	key_light.light_color = Color(0.95, 0.92, 0.85, 1.0)
	key_light.light_energy = 1.2
	key_light.shadow_enabled = not is_mobile  # shadows disabled on mobile
	key_light.shadow_bias = 0.03
	viewport.add_child(key_light)

	# Warm overhead workbench task light
	var bench_spot := SpotLight3D.new()
	bench_spot.position = Vector3(0.6, 2.8, 0.3)
	bench_spot.rotation_degrees = Vector3(-80.0, 10.0, 0.0)
	bench_spot.light_color = Color(1.0, 0.82, 0.60, 1.0)
	bench_spot.light_energy = 2.4
	bench_spot.spot_range = 5.0
	bench_spot.spot_angle = 55.0
	bench_spot.shadow_enabled = not is_mobile  # shadows disabled on mobile
	viewport.add_child(bench_spot)

	# Blue rim light on the weapons
	var rim_light := OmniLight3D.new()
	rim_light.position = Vector3(-1.2, 1.5, -0.6)
	rim_light.light_color = Color(0.35, 0.65, 0.95, 1.0)
	rim_light.light_energy = 1.2
	rim_light.omni_range = 4.0
	viewport.add_child(rim_light)

	# Materials
	var concrete := _backdrop_material(Color(0.16, 0.18, 0.19, 1.0), 0.05, 0.88)
	var dark_steel := _backdrop_material(Color(0.08, 0.09, 0.10, 1.0), 0.85, 0.32)
	var gunmetal := _backdrop_material(Color(0.18, 0.20, 0.22, 1.0), 0.80, 0.28)
	var wood_table := _backdrop_material(Color(0.32, 0.20, 0.12, 1.0), 0.02, 0.75)
	var rubber_mat := _backdrop_material(Color(0.07, 0.08, 0.09, 1.0), 0.0, 0.92)
	var ammo_box_green := _backdrop_material(Color(0.20, 0.26, 0.18, 1.0), 0.15, 0.82)
	var caution_yellow := _backdrop_material(Color(0.85, 0.62, 0.12, 1.0), 0.1, 0.6)

	# Armory Wall & Floor
	_add_backdrop_box(viewport, "ArmoryFloor", Vector3(0.0, -0.2, 0.0), Vector3(14.0, 0.4, 14.0), concrete)
	_add_backdrop_box(viewport, "BackWall", Vector3(0.0, 3.0, -3.5), Vector3(14.0, 6.0, 0.4), dark_steel)
	_add_backdrop_box(viewport, "SideWall", Vector3(-6.5, 3.0, 0.0), Vector3(0.4, 6.0, 14.0), concrete)

	# Heavy Tactical Armory Workbench
	_add_backdrop_box(viewport, "WorkbenchTop", Vector3(0.5, 0.85, 0.2), Vector3(3.2, 0.12, 1.4), wood_table)
	_add_backdrop_box(viewport, "WorkbenchTrim", Vector3(0.5, 0.85, 0.91), Vector3(3.22, 0.14, 0.04), dark_steel)
	# Workbench Legs & Frame
	for lx in [-0.9, 1.9]:
		for lz in [-0.4, 0.8]:
			_add_backdrop_box(viewport, "WorkbenchLeg_%s_%s" % [str(lx), str(lz)], Vector3(lx, 0.42, lz), Vector3(0.12, 0.84, 0.12), dark_steel)
	# Rubber Armorer's Cleaning Mat
	_add_backdrop_box(viewport, "CleaningMat", Vector3(0.65, 0.915, 0.25), Vector3(2.2, 0.015, 0.85), rubber_mat)
	_add_backdrop_box(viewport, "CleaningMatBorder", Vector3(0.65, 0.918, -0.16), Vector3(2.18, 0.016, 0.02), caution_yellow)

	# Pegboard Weapon Rack on Back Wall
	_add_backdrop_box(viewport, "Pegboard", Vector3(0.5, 2.2, -3.25), Vector3(4.0, 1.8, 0.06), dark_steel)
	_add_backdrop_box(viewport, "PegboardFrame", Vector3(0.5, 2.2, -3.22), Vector3(4.1, 1.9, 0.03), caution_yellow)

	# Ammo Canister Stacks on Workbench
	_add_backdrop_box(viewport, "AmmoCan1", Vector3(-0.6, 1.05, 0.55), Vector3(0.35, 0.30, 0.65), ammo_box_green)
	_add_backdrop_box(viewport, "AmmoCan2", Vector3(-0.6, 1.35, 0.52), Vector3(0.35, 0.30, 0.65), ammo_box_green)
	_add_backdrop_box(viewport, "AmmoCanLid", Vector3(-0.6, 1.51, 0.52), Vector3(0.37, 0.04, 0.67), dark_steel)

	# Realistic M4A1 on the Armory Workbench
	var m4a1_scene: PackedScene = load("res://assets/weapons/m4a1/m4a1_realistic.glb")
	if m4a1_scene:
		var m4a1 = m4a1_scene.instantiate()
		m4a1.name = "ShowcaseM4A1"
		m4a1.position = Vector3(0.65, 0.98, 0.25)
		# Tilted slightly on cleaning block
		m4a1.rotation_degrees = Vector3(-6.0, 82.0, -85.0)
		m4a1.scale = Vector3.ONE * 1.05
		viewport.add_child(m4a1)

	# Realistic AK-47 mounted on the Armory Pegboard
	var ak47_scene: PackedScene = load("res://assets/weapons/ak47/ak47_realistic.glb")
	if ak47_scene:
		var ak47 = ak47_scene.instantiate()
		ak47.name = "ShowcaseAK47"
		ak47.position = Vector3(0.5, 2.2, -3.1)
		# Mounted horizontally on gun hooks
		ak47.rotation_degrees = Vector3(0.0, 0.0, 0.0)
		ak47.scale = Vector3.ONE * 0.72
		viewport.add_child(ak47)
		# Pegboard rifle hooks
		_add_backdrop_box(viewport, "RifleHook1", Vector3(0.1, 2.15, -3.15), Vector3(0.05, 0.05, 0.22), dark_steel)
		_add_backdrop_box(viewport, "RifleHook2", Vector3(1.1, 2.15, -3.15), Vector3(0.05, 0.05, 0.22), dark_steel)

	# Standalone STANAG Magazines on Workbench
	var mag_scene: PackedScene = load("res://assets/weapons/m4a1/m4a1_magazine.glb")
	if mag_scene:
		var mag1 = mag_scene.instantiate()
		mag1.position = Vector3(1.5, 0.94, 0.45)
		mag1.rotation_degrees = Vector3(0.0, 35.0, 90.0)
		mag1.scale = Vector3.ONE * 1.05
		viewport.add_child(mag1)

		var mag2 = mag_scene.instantiate()
		mag2.position = Vector3(1.65, 0.94, 0.15)
		mag2.rotation_degrees = Vector3(0.0, -15.0, 90.0)
		mag2.scale = Vector3.ONE * 1.05
		viewport.add_child(mag2)

	# Tactical Armory Labels
	var armory_label := Label3D.new()
	armory_label.text = "TACTICAL ARMORY // STATION 04"
	armory_label.position = Vector3(0.5, 3.25, -3.22)
	armory_label.font_size = 32
	armory_label.pixel_size = 0.005
	armory_label.modulate = Color(0.85, 0.75, 0.25, 0.9)
	armory_label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	armory_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	viewport.add_child(armory_label)

	var overlay := ColorRect.new()
	overlay.name = "BackdropShade"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.color = Color(0.015, 0.022, 0.026, 0.32)
	add_child(overlay)
	move_child(overlay, 2)

func _backdrop_material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	return material

func _add_backdrop_box(parent: Node, part_name: String, position: Vector3, dimensions: Vector3, material: Material) -> void:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = part_name
	mesh_instance.position = position
	var box := BoxMesh.new()
	box.size = dimensions
	mesh_instance.mesh = box
	mesh_instance.material_override = material
	parent.add_child(mesh_instance)

func _apply_button_styles() -> void:
	var all_buttons := [campaign_button, training_button, online_button, quit_button]
	for button in all_buttons:
		button.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
		button.add_theme_color_override("font_pressed_color", Color(1.0, 1.0, 1.0))
		button.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
		button.add_theme_constant_override("outline_size", 0)
		var normal := StyleBoxFlat.new()
		normal.bg_color = Color(0.12, 0.22, 0.32, 1.0)
		normal.border_color = Color(0.37, 0.72, 0.87, 1.0)
		normal.border_width_left = 2
		normal.border_width_top = 2
		normal.border_width_right = 2
		normal.border_width_bottom = 2
		normal.corner_radius_top_left = 12
		normal.corner_radius_top_right = 12
		normal.corner_radius_bottom_left = 12
		normal.corner_radius_bottom_right = 12
		normal.content_margin_left = 12.0
		normal.content_margin_right = 12.0
		normal.content_margin_top = 8.0
		normal.content_margin_bottom = 8.0
		button.add_theme_stylebox_override("normal", normal)
		var hover := normal.duplicate()
		hover.bg_color = Color(0.18, 0.3, 0.42, 1.0)
		button.add_theme_stylebox_override("hover", hover)
		var pressed := normal.duplicate()
		pressed.bg_color = Color(0.08, 0.17, 0.25, 1.0)
		button.add_theme_stylebox_override("pressed", pressed)
		var disabled := normal.duplicate()
		disabled.bg_color = Color(0.12, 0.12, 0.14, 1.0)
		disabled.border_color = Color(0.35, 0.35, 0.38, 1.0)
		button.add_theme_stylebox_override("disabled", disabled)
		button.focus_mode = Control.FOCUS_NONE

func _on_campaign_pressed() -> void:
	var error := get_tree().change_scene_to_file("res://scenes/CampaignMenu.tscn")
	if error != OK:
		push_error("Could not open the campaign menu (error %d)." % error)

func _on_training_pressed() -> void:
	var error := get_tree().change_scene_to_file("res://scenes/main/TestRange.tscn")
	if error != OK:
		push_error("Could not open the free training range (error %d)." % error)

func _on_customize_controls_pressed() -> void:
	var error := get_tree().change_scene_to_file("res://scenes/ui/TouchControlEditor.tscn")
	if error != OK:
		push_error("Could not open touch control settings (error %d)." % error)

func _on_online_pressed() -> void:
	if _online_navigation_pending:
		return
	_online_navigation_pending = true
	var error := get_tree().change_scene_to_file("res://scenes/multiplayer/OnlineLobby.tscn")
	if error != OK:
		_online_navigation_pending = false
		push_error("Could not open the online lobby (error %d)." % error)

func _on_quit_pressed() -> void:
	get_tree().quit()
