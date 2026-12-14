extends SceneTree

const WEAPON_BASE_SCRIPT := preload("res://scripts/weapons/WeaponBase.gd")

func _init():
	DirAccess.make_dir_absolute("res://debug_captures")

	# Register input actions to silence warnings
	for act in ["move_forward", "move_back", "move_left", "move_right"]:
		if not InputMap.has_action(act):
			InputMap.add_action(act)

	# Test 1: AK-47 First Person Idle
	await _capture_weapon("ak47", "idle", "res://debug_captures/ak47_first_person_idle.png")

	# Test 2: AK-47 Reload in progress
	await _capture_weapon("ak47", "reload", "res://debug_captures/ak47_first_person_reload.png")

	# Test 3: AK-47 ADS
	await _capture_weapon("ak47", "ads", "res://debug_captures/ak47_first_person_ads.png")

	# Test 4: M4A1 First Person Idle
	await _capture_weapon("m4a1", "idle", "res://debug_captures/m4a1_first_person_idle.png")

	# Test 5: M4A1 Reload in progress
	await _capture_weapon("m4a1", "reload", "res://debug_captures/m4a1_first_person_reload.png")

	# Test 6: M4A1 ADS
	await _capture_weapon("m4a1", "ads", "res://debug_captures/m4a1_first_person_ads.png")

	print("Captures complete!")
	quit()

func _capture_weapon(weapon_id: String, state: String, output_path: String) -> void:
	var root_node = Node3D.new()
	root.add_child(root_node)

	var world_env = WorldEnvironment.new()
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.12, 0.15, 0.18, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.60, 0.65)
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	world_env.environment = env
	root_node.add_child(world_env)

	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -30, 0)
	sun.light_color = Color(1.0, 0.95, 0.9)
	sun.light_energy = 1.4
	root_node.add_child(sun)

	var fill_light = DirectionalLight3D.new()
	fill_light.rotation_degrees = Vector3(30, 150, 0)
	fill_light.light_color = Color(0.6, 0.7, 0.8)
	fill_light.light_energy = 0.6
	root_node.add_child(fill_light)

	var camera = Camera3D.new()
	camera.current = true
	camera.fov = 75.0
	camera.position = Vector3(0, 1.6, 0)
	root_node.add_child(camera)

	var manager = Node3D.new()
	manager.name = "WeaponManager"
	camera.add_child(manager)

	var data_path = "res://data/weapons/%s.tres" % ("AK47" if weapon_id == "ak47" else "M4A1")
	var data = load(data_path)

	var weapon = WEAPON_BASE_SCRIPT.new()
	weapon.data = data
	manager.add_child(weapon)

	# Await weapon initialization (_ready)
	await process_frame
	await process_frame

	if state == "ads":
		weapon.set_aiming(true)
		var at = weapon.get("_aim_tween") as Tween
		if at:
			at.custom_step(0.2)
	elif state == "reload":
		# Drain magazine so reload can start
		weapon.set_ammunition(0, 60)
		var started = weapon.reload()
		print("Reload started for ", weapon_id, ": ", started)
		var rt = weapon.get("_reload_tween") as Tween
		if rt:
			rt.custom_step(0.35)

	for f in range(6):
		await process_frame

	var img = root.get_texture().get_image()
	if img:
		var full_path = ProjectSettings.globalize_path(output_path)
		img.save_png(full_path)
		print("Saved capture: ", output_path)

	root_node.queue_free()
	await process_frame

