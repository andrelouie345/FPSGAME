extends Node

const SAVE_PATH := "user://tactical_aim_settings.cfg"

var settings: Dictionary = {
	"master_volume": 1.0,
	"graphics_quality": "high",
	"orientation": "landscape",
	"auto_reload": true,
	"control_positions": {
		"FireButton": Vector2(0.958, 0.926),
		"ReloadButton": Vector2(0.849, 0.919),
		"AimButton": Vector2(0.849, 0.817),
		"SwitchButton": Vector2(0.958, 0.815),
		"MenuButton": Vector2(0.935, 0.06)
	},
	"control_scale": 1.0,
	"joystick_scale": 1.0,
	"joystick_position": Vector2(0.064, 0.886)
}

const DEFAULT_CONTROL_POSITIONS := {
	"FireButton": Vector2(0.958, 0.926),
	"ReloadButton": Vector2(0.849, 0.919),
	"AimButton": Vector2(0.849, 0.817),
	"SwitchButton": Vector2(0.958, 0.815),
	"MenuButton": Vector2(0.935, 0.06)
}

func get_control_positions() -> Dictionary:
	var saved_value: Variant = settings.get("control_positions", {})
	var saved: Dictionary = saved_value if saved_value is Dictionary else {}
	var positions: Dictionary = {}
	for control_name in DEFAULT_CONTROL_POSITIONS:
		var value: Variant = saved.get(control_name, DEFAULT_CONTROL_POSITIONS[control_name])
		positions[control_name] = value if value is Vector2 else DEFAULT_CONTROL_POSITIONS[control_name]
	return positions

func set_control_positions(positions: Dictionary) -> void:
	var validated := get_control_positions()
	for control_name in DEFAULT_CONTROL_POSITIONS:
		if positions.has(control_name) and positions[control_name] is Vector2:
			var position: Vector2 = positions[control_name]
			validated[control_name] = position.clamp(Vector2.ZERO, Vector2.ONE)
	settings["control_positions"] = validated
	save_settings()

func get_control_scale() -> float:
	return clampf(float(settings.get("control_scale", 1.0)), 0.7, 1.5)

func set_control_scale(scale: float) -> void:
	settings["control_scale"] = clampf(scale, 0.7, 1.5)
	save_settings()

func get_joystick_scale() -> float:
	return clampf(float(settings.get("joystick_scale", 1.0)), 0.7, 1.5)

func set_joystick_scale(scale: float) -> void:
	settings["joystick_scale"] = clampf(scale, 0.7, 1.5)
	save_settings()

func get_joystick_position() -> Vector2:
	var position: Variant = settings.get("joystick_position", Vector2(0.064, 0.886))
	return position if position is Vector2 else Vector2(0.064, 0.886)

func set_joystick_position(position: Vector2) -> void:
	settings["joystick_position"] = position.clamp(Vector2.ZERO, Vector2.ONE)
	save_settings()

func reset_control_layout() -> void:
	settings["control_positions"] = DEFAULT_CONTROL_POSITIONS.duplicate(true)
	settings["control_scale"] = 1.0
	settings["joystick_scale"] = 1.0
	settings["joystick_position"] = Vector2(0.064, 0.886)
	save_settings()

func get_graphics_quality() -> String:
	var is_mobile := OS.has_feature("mobile")
	var default_quality := "medium" if is_mobile else "high"
	return str(settings.get("graphics_quality", default_quality)).to_lower()

func set_graphics_quality(quality: String) -> void:
	set_setting("graphics_quality", quality.to_lower())

func _ready() -> void:
	load_settings()
	_apply_settings()

func set_setting(key: String, value: Variant) -> void:
	settings[key] = value
	save_settings()
	_apply_settings()

func save_settings() -> void:
	var config := ConfigFile.new()
	for key in settings.keys():
		config.set_value("settings", key, settings[key])
	config.save(SAVE_PATH)

func load_settings() -> void:
	var config := ConfigFile.new()
	var error := config.load(SAVE_PATH)
	if error != OK:
		return
	for key in settings.keys():
		if config.has_section_key("settings", key):
			settings[key] = config.get_value("settings", key)

func _apply_settings() -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_ORIENTATION):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)

	var master_bus := AudioServer.get_bus_index("Master")
	if master_bus >= 0:
		var volume := clampf(float(settings.get("master_volume", 1.0)), 0.0, 1.0)
		AudioServer.set_bus_volume_db(master_bus, linear_to_db(volume))

	var is_mobile := OS.has_feature("mobile")
	var default_quality := "medium" if is_mobile else "high"
	var quality := str(settings.get("graphics_quality", default_quality)).to_lower()
	var vp := get_viewport()
	var vp_rid := vp.get_viewport_rid()

	# Bilinear is supported by the mobile renderer; FSR is only used by Forward+.
	var renderer := str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "mobile"))
	if is_mobile or renderer == "mobile":
		RenderingServer.viewport_set_scaling_3d_mode(vp_rid, RenderingServer.VIEWPORT_SCALING_3D_MODE_BILINEAR)
	else:
		RenderingServer.viewport_set_scaling_3d_mode(vp_rid, RenderingServer.VIEWPORT_SCALING_3D_MODE_FSR)

	match quality:
		"low":
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
			RenderingServer.viewport_set_scaling_3d_scale(vp_rid, 0.65)
			RenderingServer.viewport_set_scaling_3d_scale(vp_rid, 0.60)
			ProjectSettings.set_setting("lights_and_shadows/directional_shadow/size", 512)
			Engine.set_max_fps(30 if is_mobile else 60)
		"medium":
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
			RenderingServer.viewport_set_scaling_3d_scale(vp_rid, 0.75)
			ProjectSettings.set_setting("lights_and_shadows/directional_shadow/size", 1024)
			Engine.set_max_fps(45 if is_mobile else 60)
		_:
			vp.msaa_3d = Viewport.MSAA_DISABLED if is_mobile else Viewport.MSAA_2X
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
			RenderingServer.viewport_set_scaling_3d_scale(vp_rid, 0.85 if is_mobile else 1.0)
			ProjectSettings.set_setting("lights_and_shadows/directional_shadow/size", 2048)
			Engine.set_max_fps(60)
