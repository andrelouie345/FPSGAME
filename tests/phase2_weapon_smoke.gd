extends Node

const TEST_RANGE_SCENE: PackedScene = preload("res://scenes/main/TestRange.tscn")

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	var test_range := TEST_RANGE_SCENE.instantiate() as Node3D
	add_child(test_range)
	await get_tree().process_frame

	var player := test_range.get_node("Player") as CharacterBody3D
	var camera := player.get_node("Camera3D") as Camera3D
	var manager = player.get_node("Camera3D/WeaponManager")
	var hud = test_range.get_node("HUD")
	var weapon = manager.get("_active_weapon")

	if str(hud.get_node("Root/WeaponPanel/WeaponLayout/WeaponLabel").text) != "AK-47":
		_fail("AK-47 was not equipped at test start.")
		return

	var fire_button := test_range.get_node("HUD/Root/FireButton") as Button
	fire_button.button_down.emit()
	if not bool(weapon.get("_trigger_held")):
		_fail("Fire button did not hold the weapon trigger.")
		return
	if not fire_button.keep_pressed_outside:
		_fail("Fire button does not remain held while dragging outside its bounds.")
		return
	var aim_drag_events: Array[Vector2] = []
	hud.aim_dragged.connect(func(relative: Vector2) -> void: aim_drag_events.append(relative))
	var fire_touch := InputEventScreenTouch.new()
	fire_touch.index = 4
	fire_touch.pressed = true
	hud.call("_on_fire_button_gui_input", fire_touch)
	var fire_drag := InputEventScreenDrag.new()
	fire_drag.index = 4
	fire_drag.relative = Vector2(32.0, 12.0)
	hud.call("_input", fire_drag)
	if aim_drag_events.size() != 1 or aim_drag_events[0] != Vector2(32.0, 12.0):
		_fail("Dragging while firing did not forward touch-look input.")
		return
	if not bool(weapon.get("_trigger_held")):
		_fail("Dragging to aim interrupted continuous fire.")
		return
	var fire_release := InputEventScreenTouch.new()
	fire_release.index = 4
	fire_release.pressed = false
	hud.call("_on_fire_button_gui_input", fire_release)
	fire_button.button_up.emit()
	if bool(weapon.get("_trigger_held")):
		_fail("Fire button release did not release the weapon trigger.")
		return

	player.request_single_shot()
	if int(weapon.get("magazine_ammo")) != 29:
		_fail("Firing did not consume one magazine round.")
		return

	var reload_button := test_range.get_node("HUD/Root/ReloadButton") as Button
	reload_button.pressed.emit()
	if not bool(weapon.get("is_reloading")):
		_fail("Reload did not enter the reloading state.")
		return
	var reload_tween := weapon.get("_reload_tween") as Tween
	reload_tween.kill()
	weapon.call("_finish_reload")
	if int(weapon.get("magazine_ammo")) != 30 or int(weapon.get("reserve_ammo")) != 89:
		_fail("Reload did not transfer reserve ammo into the magazine.")
		return

	var aim_button := test_range.get_node("HUD/Root/AimButton") as Button
	aim_button.button_down.emit()
	var aim_tween := weapon.get("_aim_tween") as Tween
	if not bool(manager.get("_aiming")) or not aim_tween.is_running():
		_fail("Aim-down-sights did not start its camera/weapon transition.")
		return
	var yaw_before_touch_look: float = player.rotation.y
	player.rotate_look_touch(Vector2(100.0, 0.0))
	if absf(player.rotation.y - yaw_before_touch_look) < 0.35:
		_fail("Touch-look sensitivity is too low while aiming.")
		return
	var pitch_before_ads_recoil: float = camera.rotation.x
	player.call("_apply_recoil", 0.1, 0.1)
	var ads_pitch_recoil: float = absf(camera.rotation.x - pitch_before_ads_recoil)
	if ads_pitch_recoil > 0.05 or ads_pitch_recoil < 0.04:
		_fail("Camera recoil was not reduced while aiming.")
		return
	aim_button.button_up.emit()

	var switch_button := test_range.get_node("HUD/Root/SwitchButton") as Button
	switch_button.pressed.emit()
	if str(hud.get_node("Root/WeaponPanel/WeaponLayout/WeaponLabel").text) != "M4A1":
		_fail("Weapon switch did not equip the M4A1.")
		return
	player.request_single_shot()
	if int(manager.get("_active_weapon").get("magazine_ammo")) != 29:
		_fail("M4A1 firing did not consume magazine ammunition.")
		return
	if not str(hud.get_node("Root/WeaponPanel/WeaponLayout/AmmoLabel").text).contains("29 / 30"):
		_fail("Ammo HUD did not update for the M4A1.")
		return
	switch_button.pressed.emit()
	if int(manager.get("_active_weapon").get("magazine_ammo")) != 30 or int(manager.get("_active_weapon").get("reserve_ammo")) != 89:
		_fail("Switching weapons did not preserve AK-47 ammunition.")
		return

	print("Phase 2 smoke test passed: weapon profiles, firing, ammo transfer, ADS transition, and switching.")
	get_tree().quit()

func _fail(message: String) -> void:
	push_error(message)
	get_tree().quit(1)
