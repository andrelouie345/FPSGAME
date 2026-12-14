extends Node

const TRAINING_MANAGER_SCRIPT := preload("res://scripts/training/TrainingManager.gd")
const TRAINING_SCENE: PackedScene = preload("res://scenes/TrainingArena.tscn")
const CAMPAIGN_MENU_SCENE: PackedScene = preload("res://scenes/CampaignMenu.tscn")
const TEST_SAVE_PATH := "user://phase3_smoke_progress.cfg"

var _original_save_path := GameProgress.DEFAULT_SAVE_PATH

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	_original_save_path = GameProgress.save_path
	GameProgress.save_path = TEST_SAVE_PATH
	GameProgress.call("_reset_defaults")
	if FileAccess.file_exists(TEST_SAVE_PATH):
		var remove_error: Error = DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE_PATH))
		if remove_error != OK:
			_fail("Could not clear the isolated campaign smoke-test save.")
			return

	if TRAINING_MANAGER_SCRIPT.LEVELS.size() != 5:
		_fail("Campaign does not define exactly five missions.")
		return
	for level_id in GameProgress.LEVEL_IDS:
		if not TRAINING_MANAGER_SCRIPT.LEVELS.has(level_id):
			_fail("Campaign level data is missing for %s." % level_id)
			return
	var campaign_menu := CAMPAIGN_MENU_SCENE.instantiate()
	add_child(campaign_menu)
	await get_tree().process_frame
	var level_list := campaign_menu.get_node("SafeArea/CampaignCard/CampaignLayout/LevelScroll/LevelList")
	if level_list.get_child_count() != GameProgress.LEVEL_IDS.size():
		_fail("Campaign menu did not create an entry for every mission.")
		return
	if level_list.get_child(0).get_child(0).disabled or not level_list.get_child(1).get_child(0).disabled:
		_fail("Campaign menu has incorrect initial unlocked/locked mission states.")
		return
	campaign_menu.queue_free()
	await get_tree().process_frame
	if GameProgress.select_level("level_2"):
		_fail("A locked campaign mission was selectable.")
		return

	var arena := TRAINING_SCENE.instantiate()
	add_child(arena)
	await get_tree().process_frame

	var player = arena.get_node("Player")
	var manager = player.get_node("Camera3D/WeaponManager")
	if player.get_total_ammunition() != int(TRAINING_MANAGER_SCRIPT.LEVELS["level_1"]["ammunition"]):
		_fail("The first mission ammunition limit was not applied.")
		return
	for boundary_name in ["FrontBoundary", "Backstop", "LeftBoundary", "RightBoundary"]:
		var boundary := arena.get_node_or_null(boundary_name) as StaticBody3D
		if boundary == null:
			_fail("Campaign level is missing the %s collision boundary." % boundary_name)
			return
		var collision := boundary.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if collision == null or collision.shape == null:
			_fail("Campaign level is missing the %s collision boundary." % boundary_name)
			return
	player.switch_weapon()
	if int(manager.get("_active_index")) != 0:
		_fail("Weapon switching was not disabled for the campaign.")
		return

	var targets: Array = arena.get_tree().get_nodes_in_group("training_target")
	if targets.size() != int(TRAINING_MANAGER_SCRIPT.LEVELS["level_1"]["target_count"]):
		_fail("The first mission did not spawn its configured number of targets.")
		return
	var first_target := targets[0] as AnimatableBody3D
	var direction_to_player: Vector3 = player.global_position - first_target.global_position
	direction_to_player.y = 0.0
	if first_target.global_transform.basis.z.dot(direction_to_player.normalized()) < 0.99:
		_fail("Campaign target face is not oriented toward the firing lane.")
		return
	await get_tree().physics_frame
	var camera = player.get_node("Camera3D")
	var aim_direction: Vector3 = (targets[0].global_position - camera.global_position).normalized()
	player.rotation.y = atan2(-aim_direction.x, -aim_direction.z)
	camera.rotation.x = atan2(aim_direction.y, Vector2(aim_direction.x, aim_direction.z).length())
	manager.get("_active_weapon").set("_shot_cooldown", 0.0)
	player.request_single_shot()
	if bool(targets[0].get("active")) or int(arena.get("_hits")) != 1:
		_fail("Player raycast did not damage the campaign target.")
		return
	for target in targets:
		if bool(target.get("active")):
			target.hit()

	if not GameProgress.is_level_unlocked("level_2"):
		_fail("Completing the first mission did not unlock the second.")
		return
	if int(GameProgress.stars.get("level_1", 0)) < 1:
		_fail("Mission completion did not record stars.")
		return
	if not FileAccess.file_exists(TEST_SAVE_PATH):
		_fail("Mission completion did not write the isolated progression save.")
		return

	GameProgress.call("_reset_defaults")
	GameProgress.load_progress()
	if not GameProgress.is_level_unlocked("level_2"):
		_fail("Saved campaign progression was not restored.")
		return
	if int(GameProgress.best_scores.get("level_1", 0)) <= 0:
		_fail("Saved campaign score was not restored.")
		return

	arena.queue_free()
	await get_tree().process_frame
	for index in range(1, GameProgress.LEVEL_IDS.size()):
		var level_id: String = GameProgress.LEVEL_IDS[index]
		GameProgress.unlocked_levels[level_id] = true
		if not GameProgress.select_level(level_id):
			_fail("Could not select unlocked mission %s." % level_id)
			return
		var mission := TRAINING_SCENE.instantiate()
		add_child(mission)
		await get_tree().process_frame
		var mission_targets := get_tree().get_nodes_in_group("training_target")
		var expected_count := int(TRAINING_MANAGER_SCRIPT.LEVELS[level_id]["target_count"])
		if mission_targets.size() != expected_count:
			_fail("%s spawned %d targets instead of %d." % [level_id, mission_targets.size(), expected_count])
			return
		var level_data: Dictionary = TRAINING_MANAGER_SCRIPT.LEVELS[level_id]
		var target_positions: Array = level_data["target_positions"]
		if target_positions.size() != expected_count:
			_fail("%s has mismatched target placement data." % level_id)
			return
		var reactive_indices: Array = level_data.get("reactive_indices", [])
		var expected_moving := level_id == "level_4" or level_id == "level_5"
		var distinct_depths: Dictionary = {}
		for target_index in range(mission_targets.size()):
			var target = mission_targets[target_index]
			var expected_reactive: bool = level_id == "level_3" or reactive_indices.has(target_index)
			if bool(target.get("reactive")) != expected_reactive:
				_fail("%s has incorrect target behavior at index %d." % [level_id, target_index])
				return
			if bool(target.get("moving")) != expected_moving:
				_fail("%s has incorrect target movement at index %d." % [level_id, target_index])
				return
			var target_position: Vector3 = target_positions[target_index]
			if absf(target_position.x) > 8.0 or target_position.y < 1.2 or target_position.y > 2.2:
				_fail("%s has an out-of-lane or unreachable target position." % level_id)
				return
			distinct_depths[target_position.z] = true
		if distinct_depths.size() < 3:
			_fail("%s does not vary target distance enough." % level_id)
			return
		if expected_moving:
			for target_index in range(target_positions.size()):
				var nearest_distance := INF
				for other_index in range(target_positions.size()):
					if other_index == target_index:
						continue
					nearest_distance = minf(nearest_distance, target_positions[target_index].distance_to(target_positions[other_index]))
				if nearest_distance < 3.0 or nearest_distance > 5.0:
					_fail("%s target spacing is too tight or too spread out." % level_id)
					return
			var moving_target := mission_targets[0]
			var starting_x: float = moving_target.position.x
			await get_tree().physics_frame
			if float(moving_target.get("_movement_time")) <= 0.0 or absf(moving_target.position.x - starting_x) < 0.001:
				_fail("%s targets are configured to move but did not advance." % level_id)
				return
			for target_index in range(mission_targets.size()):
				var nearest_live_distance := INF
				for other_index in range(mission_targets.size()):
					if other_index == target_index:
						continue
					nearest_live_distance = minf(nearest_live_distance, mission_targets[target_index].global_position.distance_to(mission_targets[other_index].global_position))
				if nearest_live_distance < 2.0 or nearest_live_distance > 5.0:
					_fail("%s moving targets are crowded or too far apart." % level_id)
					return
			if level_id == "level_4":
				var mission_player = mission.get_node("Player")
				var mission_camera = mission_player.get_node("Camera3D")
				var aim_at_moving_target: Vector3 = (moving_target.global_position - mission_camera.global_position).normalized()
				mission_player.rotation.y = atan2(-aim_at_moving_target.x, -aim_at_moving_target.z)
				mission_camera.rotation.x = atan2(aim_at_moving_target.y, Vector2(aim_at_moving_target.x, aim_at_moving_target.z).length())
				var mission_weapon_manager = mission_player.get_node("Camera3D/WeaponManager")
				mission_weapon_manager.get("_active_weapon").set("_shot_cooldown", 0.0)
				mission_player.request_single_shot()
				if bool(moving_target.get("active")) or int(mission.get("_hits")) != 1:
					_fail("Raycast could not hit a moving Level 4 target.")
					return
		for target in mission_targets:
			target.queue_free()
		mission.queue_free()
		await get_tree().process_frame

	var cleanup_error: Error = DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE_PATH))
	if cleanup_error != OK:
		_fail("Could not remove the isolated campaign smoke-test save.")
		return
	GameProgress.save_path = _original_save_path
	print("Phase 3 smoke test passed: five layouts, spaced moving targets, raycast hits, locked selection, scoring, unlocks, and save reload.")
	get_tree().quit()

func _fail(message: String) -> void:
	push_error(message)
	GameProgress.save_path = _original_save_path
	if FileAccess.file_exists(TEST_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE_PATH))
	get_tree().quit(1)
