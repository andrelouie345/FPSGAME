extends Node

const HUD_SCENE := preload("res://scenes/ui/Phase1HUD.tscn")
const EDITOR_SCENE := preload("res://scenes/ui/TouchControlEditor.tscn")
const DEFAULT_AIM_POSITION := Vector2(0.849, 0.817)

var _original_positions: Dictionary
var _original_button_scale := 1.0
var _original_joystick_scale := 1.0
var _original_joystick_position := Vector2.ZERO

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	_original_positions = SettingsManager.get_control_positions()
	_original_button_scale = SettingsManager.get_control_scale()
	_original_joystick_scale = SettingsManager.get_joystick_scale()
	_original_joystick_position = SettingsManager.get_joystick_position()
	var editor := EDITOR_SCENE.instantiate()
	add_child(editor)
	await get_tree().process_frame

	var fire_button := editor.get_node("FireButton") as Button
	editor.call("_on_size_changed", 1.25)
	if not is_equal_approx(SettingsManager.get_control_scale(), 1.25):
		_fail("Control size setting did not save.")
		return
	if fire_button.size != Vector2(130.0, 130.0):
		_fail("Control size setting did not resize the preview.")
		return

	var aim_button := editor.get_node("AimButton") as Button
	editor.set("_dragged_item", aim_button)
	editor.call("_move_dragged_item", Vector2(720.0, 360.0))
	editor.call("_finish_drag")
	var saved_aim: Vector2 = SettingsManager.get_control_positions()["AimButton"]
	var expected_aim: Vector2 = (aim_button.position + aim_button.size * 0.5) / editor.size
	if not saved_aim.is_equal_approx(expected_aim):
		_fail("Dragged control position did not persist.")
		return

	editor.call("_on_size_target_selected", 1)
	editor.call("_on_size_changed", 1.3)
	if not is_equal_approx(SettingsManager.get_joystick_scale(), 1.3):
		_fail("Joystick size setting did not save.")
		return
	var joystick_drag := InputEventMouseButton.new()
	joystick_drag.button_index = MOUSE_BUTTON_LEFT
	joystick_drag.pressed = true
	editor.call("_on_joystick_gui_input", joystick_drag)
	editor.call("_move_dragged_item", Vector2(350.0, 550.0))
	editor.call("_finish_drag")
	var saved_joystick_position: Vector2 = SettingsManager.get_joystick_position()
	if saved_joystick_position.is_equal_approx(_original_joystick_position):
		_fail("Joystick position did not change after dragging.")
		return
	var scaled_hud := HUD_SCENE.instantiate()
	add_child(scaled_hud)
	await get_tree().process_frame
	var scaled_joystick := scaled_hud.get_node("Root/Joystick") as Control
	if scaled_joystick.size != Vector2(247.0, 247.0):
		_fail("Joystick size setting did not resize the gameplay joystick.")
		return
	if not is_equal_approx(scaled_joystick.anchor_left, saved_joystick_position.x):
		_fail("Gameplay HUD did not apply the saved joystick position.")
		return

	editor.call("_on_reset_pressed")
	if not is_equal_approx(SettingsManager.get_control_scale(), 1.0):
		_fail("Reset did not restore the default control size.")
		return
	if not is_equal_approx(SettingsManager.get_joystick_scale(), 1.0):
		_fail("Reset did not restore the default joystick size.")
		return
	if not SettingsManager.get_joystick_position().is_equal_approx(Vector2(0.064, 0.886)):
		_fail("Reset did not restore the default joystick position.")
		return
	var reset_aim: Vector2 = SettingsManager.get_control_positions()["AimButton"]
	if not reset_aim.is_equal_approx(DEFAULT_AIM_POSITION):
		_fail("Reset did not restore the default control layout.")
		return

	var hud := HUD_SCENE.instantiate()
	add_child(hud)
	await get_tree().process_frame
	var hud_fire := hud.get_node("Root/FireButton") as Button
	if hud_fire.size != Vector2(104.0, 104.0):
		_fail("Gameplay HUD did not apply the configured button size.")
		return

	_restore_user_settings()
	print("Touch controls smoke test passed: drag, resize, reset, and HUD layout.")
	get_tree().quit()

func _fail(message: String) -> void:
	_restore_user_settings()
	push_error(message)
	get_tree().quit(1)

func _restore_user_settings() -> void:
	SettingsManager.set_control_positions(_original_positions)
	SettingsManager.set_control_scale(_original_button_scale)
	SettingsManager.set_joystick_scale(_original_joystick_scale)
	SettingsManager.set_joystick_position(_original_joystick_position)
