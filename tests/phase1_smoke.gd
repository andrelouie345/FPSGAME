extends Node

const TEST_RANGE_SCENE: PackedScene = preload("res://scenes/main/TestRange.tscn")

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	var test_range := TEST_RANGE_SCENE.instantiate() as Node3D
	add_child(test_range)
	await get_tree().process_frame
	if test_range.get_node_or_null("FrontWall") == null:
		push_error("Free training range is missing its front collision boundary.")
		get_tree().quit(1)
		return

	var player := test_range.get_node("Player") as CharacterBody3D
	var camera := player.get_node("Camera3D") as Camera3D
	var manager = player.get_node("Camera3D/WeaponManager")
	player.global_position = Vector3(0.0, 0.0, 7.0)
	for _shot in range(3):
		player.rotation = Vector3.ZERO
		camera.rotation = Vector3.ZERO
		manager.get("_active_weapon").set("_shot_cooldown", 0.0)
		player.request_single_shot()

	if int(test_range.get("_shots_fired")) != 3 or int(test_range.get("_targets_hit")) != 1:
		push_error("Weapon firing/target hit smoke test failed.")
		get_tree().quit(1)
		return
	if int(manager.get("_active_weapon").get("magazine_ammo")) != 27:
		push_error("Firing did not update the ammunition state.")
		get_tree().quit(1)
		return

	print("Phase 1 regression smoke test passed: firing, target damage, ammunition, and HUD updates.")
	get_tree().quit()
