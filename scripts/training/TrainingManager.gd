extends Node3D

const TARGET_SCRIPT := preload("res://scripts/training/TargetEntity.gd")
const CAMPAIGN_MENU_PATH := "res://scenes/CampaignMenu.tscn"

const LEVELS := {
	"level_1": {
		"title": "FUNDAMENTALS",
		"objective": "Clear two open target banks at different ranges.",
		"target_count": 8,
		"time_limit": 30.0,
		"ammunition": 20,
		"target_radius": 0.52,
		"minimum_score": 400,
		"accuracy_goal": 70.0,
		"target_positions": [
			Vector3(-4.8, 1.65, -9.0), Vector3(-1.6, 1.65, -9.0),
			Vector3(1.6, 1.65, -9.0), Vector3(4.8, 1.65, -9.0),
			Vector3(-3.9, 1.5, -15.0), Vector3(-1.3, 1.85, -15.0),
			Vector3(1.3, 1.5, -15.0), Vector3(3.9, 1.85, -15.0)
		]
	},
	"level_2": {
		"title": "PRECISION",
		"objective": "Pick off narrow, staggered targets across four distances.",
		"target_count": 10,
		"time_limit": 35.0,
		"ammunition": 22,
		"target_radius": 0.42,
		"minimum_score": 600,
		"accuracy_goal": 75.0,
		"target_positions": [
			Vector3(-4.8, 1.4, -7.5), Vector3(0.0, 1.95, -9.0),
			Vector3(4.8, 1.5, -7.5), Vector3(-3.0, 1.9, -12.0),
			Vector3(3.0, 1.4, -12.0), Vector3(-5.0, 1.6, -16.0),
			Vector3(0.0, 1.85, -17.0), Vector3(5.0, 1.45, -16.0),
			Vector3(-2.5, 1.35, -19.0), Vector3(2.5, 1.95, -19.0)
		]
	},
	"level_3": {
		"title": "REACTION",
		"objective": "Track pop-ups across three lanes and changing heights.",
		"target_count": 12,
		"time_limit": 40.0,
		"ammunition": 24,
		"target_radius": 0.35,
		"minimum_score": 800,
		"accuracy_goal": 80.0,
		"target_positions": [
			Vector3(-5.2, 1.5, -9.0), Vector3(0.0, 1.95, -9.5), Vector3(5.2, 1.55, -9.0),
			Vector3(-4.0, 1.35, -12.5), Vector3(0.0, 1.7, -13.0), Vector3(4.0, 2.0, -12.5),
			Vector3(-5.2, 1.85, -16.0), Vector3(0.0, 1.4, -16.5), Vector3(5.2, 1.9, -16.0),
			Vector3(-3.4, 1.5, -19.0), Vector3(0.0, 2.0, -19.0), Vector3(3.4, 1.45, -19.0)
		]
	},
	"level_4": {
		"title": "TACTICAL COURSE",
		"objective": "Track laterally moving targets around offset barricades.",
		"target_count": 14,
		"time_limit": 50.0,
		"ammunition": 26,
		"target_radius": 0.32,
		"minimum_score": 1000,
		"accuracy_goal": 82.0,
		"target_positions": [
			Vector3(-5.4, 1.45, -8.5), Vector3(-1.8, 1.95, -8.5),
			Vector3(1.8, 1.45, -8.5), Vector3(5.4, 1.9, -8.5),
			Vector3(-3.6, 1.4, -12.0), Vector3(0.0, 1.95, -12.0),
			Vector3(3.6, 1.55, -12.0), Vector3(-5.4, 1.85, -15.5),
			Vector3(-1.8, 1.45, -15.5), Vector3(1.8, 2.0, -15.5),
			Vector3(5.4, 1.5, -15.5), Vector3(-3.6, 1.5, -19.0),
			Vector3(0.0, 2.05, -19.0), Vector3(3.6, 1.4, -19.0)
		]
	},
	"level_5": {
		"title": "FINAL CHALLENGE",
		"objective": "Lead four moving target waves; flank pop-ups move too.",
		"target_count": 16,
		"time_limit": 55.0,
		"ammunition": 28,
		"target_radius": 0.28,
		"minimum_score": 1200,
		"accuracy_goal": 85.0,
		"reactive_indices": [3, 7, 11, 15],
		"target_positions": [
			Vector3(-5.4, 1.4, -8.5), Vector3(-1.8, 2.05, -8.5),
			Vector3(1.8, 1.45, -8.5), Vector3(5.4, 1.9, -8.5),
			Vector3(-5.4, 1.9, -12.0), Vector3(-1.8, 1.4, -12.0),
			Vector3(1.8, 2.05, -12.0), Vector3(5.4, 1.5, -12.0),
			Vector3(-5.4, 1.55, -15.5), Vector3(-1.8, 2.0, -15.5),
			Vector3(1.8, 1.4, -15.5), Vector3(5.4, 1.95, -15.5),
			Vector3(-5.4, 1.4, -19.0), Vector3(-1.8, 1.9, -19.0),
			Vector3(1.8, 1.45, -19.0), Vector3(5.4, 2.1, -19.0)
		]
	}
}

@onready var player = $Player
@onready var hud = $HUD

var _level_id := ""
var _level_data: Dictionary = {}
var _targets_remaining := 0
var _shots_fired := 0
var _hits := 0
var _score := 0
var _time_remaining := 0.0
var _displayed_second := -1
var _finished := false
var _result_overlay: CanvasLayer

func _ready() -> void:
	add_to_group("range_session")
	_level_id = GameProgress.selected_level_id
	if not LEVELS.has(_level_id) or not GameProgress.is_level_unlocked(_level_id):
		push_error("Cannot start locked or unknown campaign level: %s" % _level_id)
		call_deferred("_return_to_campaign_menu")
		return

	_level_data = LEVELS[_level_id]
	_time_remaining = float(_level_data["time_limit"])
	_targets_remaining = int(_level_data["target_count"])

	_build_environment()
	_connect_gameplay()
	_spawn_targets()
	_configure_hud()

func _process(delta: float) -> void:
	if _finished:
		return
	_time_remaining = maxf(_time_remaining - delta, 0.0)
	var seconds_left := ceili(_time_remaining)
	if seconds_left != _displayed_second:
		_displayed_second = seconds_left
		hud.set_campaign_time(_time_remaining)
	if _time_remaining <= 0.0:
		_finish_level(false)

func report_shot() -> void:
	if _finished:
		return
	_shots_fired += 1
	_update_hud_stats()
	if player.get_total_ammunition() <= 0:
		call_deferred("_check_ammunition_exhausted")

func _connect_gameplay() -> void:
	hud.movement_changed.connect(player.set_mobile_movement)
	hud.aim_dragged.connect(player.rotate_look_touch)
	hud.fire_pressed.connect(_on_fire_pressed)
	hud.fire_released.connect(_on_fire_released)
	hud.reload_requested.connect(player.reload_weapon)
	player.get_node("Camera3D/WeaponManager").reload_state_changed.connect(hud.set_reload_state)
	hud.aim_pressed.connect(_on_aim_pressed)
	hud.aim_released.connect(_on_aim_released)
	hud.switch_requested.connect(player.switch_weapon)
	player.weapon_state_changed.connect(hud.set_weapon_state)
	player.set_weapon_switch_enabled(false)
	player.set_campaign_ammunition(int(_level_data["ammunition"]))
	hud.menu_requested.connect(_return_to_campaign_menu)
	hud.set_weapon_switch_enabled(false)
	hud.set_campaign_mode(true)

func _configure_hud() -> void:
	hud.show_campaign_briefing(
		GameProgress.LEVEL_IDS.find(_level_id) + 1,
		String(_level_data["title"]),
		String(_level_data["objective"])
	)
	hud.set_campaign_time(_time_remaining)
	_displayed_second = ceili(_time_remaining)
	_update_hud_stats()
	player.publish_weapon_state()

func _update_hud_stats() -> void:
	var accuracy := 0.0
	if _shots_fired > 0:
		accuracy = float(_hits) * 100.0 / float(_shots_fired)
	hud.set_campaign_stats(_score, _hits, _shots_fired, accuracy, _targets_remaining)

func _spawn_targets() -> void:
	var target_count := int(_level_data["target_count"])
	var reactive_indices: Array = _level_data.get("reactive_indices", [])
	var moving_targets := _level_id == "level_4" or _level_id == "level_5"
	var movement_amplitude := 0.6 if _level_id == "level_4" else 0.7
	var movement_speed := 0.95 if _level_id == "level_4" else 1.25
	for index in range(target_count):
		var target := AnimatableBody3D.new()
		target.set_script(TARGET_SCRIPT)
		target.name = "Target_%02d" % (index + 1)
		target.set("target_radius", float(_level_data["target_radius"]))
		target.set("score_value", 100)
		target.set("reactive", _level_id == "level_3" or reactive_indices.has(index))
		target.set("moving", moving_targets)
		target.set("movement_amplitude", movement_amplitude)
		target.set("movement_speed", movement_speed)
		target.set("movement_phase", float(index) * 1.13)
		target.position = _target_position(index)
		var direction_to_player: Vector3 = player.global_position - to_global(target.position)
		target.rotation.y = atan2(direction_to_player.x, direction_to_player.z)
		target.connect("was_hit", Callable(self, "_on_target_hit"))
		add_child(target)

func _target_position(index: int) -> Vector3:
	var positions: Array = _level_data["target_positions"]
	return positions[index]

func _on_target_hit(points: int) -> void:
	if _finished:
		return
	_hits += 1
	_score += points
	_targets_remaining = maxi(_targets_remaining - 1, 0)
	_update_hud_stats()
	if _targets_remaining == 0:
		_finish_level(true)

func _check_ammunition_exhausted() -> void:
	if not _finished and player.get_total_ammunition() <= 0:
		_finish_level(false)

func _finish_level(all_targets_hit: bool) -> void:
	if _finished:
		return
	_finished = true
	player.set_trigger_held(false)

	var accuracy := 0.0
	if _shots_fired > 0:
		accuracy = float(_hits) * 100.0 / float(_shots_fired)
	var time_bonus := floori(_time_remaining * 5.0) if all_targets_hit else 0
	var final_score := _score + time_bonus
	var passed := all_targets_hit and final_score >= int(_level_data["minimum_score"])
	var stars := 0
	if passed:
		stars = 1
		if accuracy >= float(_level_data["accuracy_goal"]):
			stars = 2
		if accuracy >= float(_level_data["accuracy_goal"]) + 10.0 and _time_remaining >= 8.0:
			stars = 3
		var save_error: Error = GameProgress.record_level_result(_level_id, final_score, stars)
		if save_error != OK:
			push_error("Could not save campaign progress: %s" % error_string(save_error))

	_score = final_score
	_update_hud_stats()
	_show_result(passed, stars, accuracy, final_score)

func _show_result(passed: bool, stars: int, accuracy: float, final_score: int) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.set_combat_enabled(false)
	_result_overlay = CanvasLayer.new()
	_result_overlay.layer = 20
	add_child(_result_overlay)

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	_result_overlay.add_child(root)

	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.015, 0.025, 0.03, 0.82)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(600.0, 410.0)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.045, 0.075, 0.082, 0.98)
	panel_style.border_color = Color(0.32, 0.62, 0.64, 1.0)
	panel_style.border_width_left = 2
	panel_style.border_width_top = 2
	panel_style.border_width_right = 2
	panel_style.border_width_bottom = 2
	panel_style.corner_radius_top_left = 12
	panel_style.corner_radius_top_right = 12
	panel_style.corner_radius_bottom_left = 12
	panel_style.corner_radius_bottom_right = 12
	panel_style.content_margin_left = 24.0
	panel_style.content_margin_right = 24.0
	panel_style.content_margin_top = 20.0
	panel_style.content_margin_bottom = 20.0
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 14)
	panel.add_child(content)

	var heading := Label.new()
	heading.text = "MISSION COMPLETE" if passed else "MISSION FAILED"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 32)
	heading.add_theme_color_override("font_color", Color(0.96, 0.82, 0.48, 1.0) if passed else Color(1.0, 0.42, 0.34, 1.0))
	content.add_child(heading)

	var star_row := Label.new()
	var earned_stars := "★ ".repeat(stars).trim_suffix(" ")
	var empty_stars := "☆ ".repeat(3 - stars).trim_suffix(" ")
	star_row.text = earned_stars + (" " + empty_stars if empty_stars != "" else "")
	star_row.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	star_row.add_theme_font_size_override("font_size", 30)
	star_row.add_theme_color_override("font_color", Color(1.0, 0.74, 0.28, 1.0) if stars > 0 else Color(0.42, 0.46, 0.48, 1.0))
	content.add_child(star_row)

	var summary := Label.new()
	summary.text = "%s\n%d / %d targets    •    %d shots    •    %.0f%% accuracy\nScore %d    •    %d / 3 stars" % [
		String(_level_data["title"]),
		_hits,
		int(_level_data["target_count"]),
		_shots_fired,
		accuracy,
		final_score,
		stars
	]
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(summary)

	var retry_button := Button.new()
	retry_button.text = "↺  RETRY OPERATION"
	retry_button.custom_minimum_size.y = 52.0
	var retry_style := StyleBoxFlat.new()
	retry_style.bg_color = Color(0.12, 0.22, 0.26, 0.95)
	retry_style.border_color = Color(0.38, 0.72, 0.78, 1.0)
	retry_style.set_border_width_all(2)
	retry_style.set_corner_radius_all(8)
	retry_button.add_theme_stylebox_override("normal", retry_style)
	var retry_hover := retry_style.duplicate()
	retry_hover.bg_color = Color(0.18, 0.32, 0.38, 1.0)
	retry_button.add_theme_stylebox_override("hover", retry_hover)
	retry_button.add_theme_color_override("font_color", Color(0.92, 0.98, 0.98, 1.0))
	retry_button.pressed.connect(_retry_mission)
	content.add_child(retry_button)

	var campaign_button := Button.new()
	campaign_button.text = "◀  CAMPAIGN DOSSIER"
	campaign_button.custom_minimum_size.y = 52.0
	var camp_style := StyleBoxFlat.new()
	camp_style.bg_color = Color(0.08, 0.12, 0.15, 0.92)
	camp_style.border_color = Color(0.25, 0.45, 0.50, 0.9)
	camp_style.set_border_width_all(1)
	camp_style.set_corner_radius_all(8)
	campaign_button.add_theme_stylebox_override("normal", camp_style)
	var camp_hover := camp_style.duplicate()
	camp_hover.bg_color = Color(0.12, 0.18, 0.22, 1.0)
	campaign_button.add_theme_stylebox_override("hover", camp_hover)
	campaign_button.add_theme_color_override("font_color", Color(0.80, 0.90, 0.92, 1.0))
	campaign_button.pressed.connect(_return_to_campaign_menu)
	content.add_child(campaign_button)

func _retry_mission() -> void:
	var reload_error: Error = get_tree().reload_current_scene()
	if reload_error != OK:
		push_error("Could not restart campaign mission: %s" % error_string(reload_error))

func _return_to_campaign_menu() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var change_error: Error = get_tree().change_scene_to_file(CAMPAIGN_MENU_PATH)
	if change_error != OK:
		push_error("Could not open campaign menu: %s" % error_string(change_error))

func _on_fire_pressed() -> void:
	player.set_trigger_held(true)

func _on_fire_released() -> void:
	player.set_trigger_held(false)

func _on_aim_pressed() -> void:
	player.set_aiming(true)

func _on_aim_released() -> void:
	player.set_aiming(false)

func _build_environment() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	var quality := SettingsManager.get_graphics_quality()
	if str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "mobile")) != "mobile" and quality != "low":
		environment.ssao_enabled = true
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	
	var sunlight := DirectionalLight3D.new()
	sunlight.shadow_enabled = quality != "low"
	sunlight.shadow_bias = 0.04
	sunlight.directional_shadow_max_distance = 65.0

	# Mission-specific lighting and atmosphere presets
	match _level_id:
		"level_1": # Indoor Military Firing Bay
			sky_material.sky_top_color = Color(0.06, 0.12, 0.15)
			sky_material.sky_horizon_color = Color(0.35, 0.42, 0.45)
			sky_material.ground_bottom_color = Color(0.04, 0.05, 0.06)
			sky_material.ground_horizon_color = Color(0.18, 0.22, 0.24)
			environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			environment.ambient_light_color = Color(0.42, 0.48, 0.52)
			environment.ambient_light_energy = 0.85
			environment.tonemap_mode = Environment.TONE_MAPPER_ACES
			environment.tonemap_exposure = 1.05
			environment.fog_enabled = true
			environment.fog_light_color = Color(0.32, 0.38, 0.42)
			environment.fog_density = 0.005
			sunlight.rotation_degrees = Vector3(-65.0, -15.0, 0.0)
			sunlight.light_color = Color(0.92, 0.96, 1.0)
			sunlight.light_energy = 1.2
		"level_2": # Desert Shoot-House Compound (Golden Hour)
			sky_material.sky_top_color = Color(0.14, 0.24, 0.38)
			sky_material.sky_horizon_color = Color(0.78, 0.62, 0.44)
			sky_material.ground_bottom_color = Color(0.18, 0.14, 0.10)
			sky_material.ground_horizon_color = Color(0.48, 0.38, 0.26)
			environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			environment.ambient_light_color = Color(0.58, 0.48, 0.38)
			environment.ambient_light_energy = 0.75
			environment.tonemap_mode = Environment.TONE_MAPPER_ACES
			environment.tonemap_exposure = 1.1
			environment.fog_enabled = true
			environment.fog_light_color = Color(0.65, 0.54, 0.40)
			environment.fog_density = 0.008
			sunlight.rotation_degrees = Vector3(-32.0, -55.0, 0.0)
			sunlight.light_color = Color(1.0, 0.84, 0.62)
			sunlight.light_energy = 1.6
		"level_3": # Industrial CQB Drill Center (Sodium Vapor & Steel)
			sky_material.sky_top_color = Color(0.02, 0.04, 0.06)
			sky_material.sky_horizon_color = Color(0.24, 0.20, 0.14)
			sky_material.ground_bottom_color = Color(0.02, 0.02, 0.02)
			sky_material.ground_horizon_color = Color(0.12, 0.10, 0.08)
			environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			environment.ambient_light_color = Color(0.38, 0.34, 0.26)
			environment.ambient_light_energy = 0.65
			environment.tonemap_mode = Environment.TONE_MAPPER_ACES
			environment.tonemap_exposure = 1.15
			environment.fog_enabled = true
			environment.fog_light_color = Color(0.22, 0.20, 0.16)
			environment.fog_density = 0.012
			sunlight.rotation_degrees = Vector3(-58.0, 32.0, 0.0)
			sunlight.light_color = Color(1.0, 0.74, 0.42)
			sunlight.light_energy = 1.3
		"level_4": # SWAT Obstacle Course (Crisp Range Daylight)
			sky_material.sky_top_color = Color(0.08, 0.22, 0.42)
			sky_material.sky_horizon_color = Color(0.68, 0.72, 0.76)
			sky_material.ground_bottom_color = Color(0.08, 0.09, 0.08)
			sky_material.ground_horizon_color = Color(0.26, 0.28, 0.24)
			environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			environment.ambient_light_color = Color(0.48, 0.52, 0.56)
			environment.ambient_light_energy = 0.7
			environment.tonemap_mode = Environment.TONE_MAPPER_ACES
			environment.tonemap_exposure = 1.05
			environment.fog_enabled = true
			environment.fog_light_color = Color(0.46, 0.50, 0.54)
			environment.fog_density = 0.004
			sunlight.rotation_degrees = Vector3(-50.0, -35.0, 0.0)
			sunlight.light_color = Color(1.0, 0.95, 0.88)
			sunlight.light_energy = 1.45
		_: # Level 5: Fortified Night Operations (Perimeter Floodlights)
			sky_material.sky_top_color = Color(0.01, 0.02, 0.04)
			sky_material.sky_horizon_color = Color(0.08, 0.10, 0.14)
			sky_material.ground_bottom_color = Color(0.01, 0.01, 0.02)
			sky_material.ground_horizon_color = Color(0.04, 0.05, 0.07)
			environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			environment.ambient_light_color = Color(0.22, 0.26, 0.34)
			environment.ambient_light_energy = 0.4
			environment.tonemap_mode = Environment.TONE_MAPPER_ACES
			environment.tonemap_exposure = 1.3
			environment.fog_enabled = true
			environment.fog_light_color = Color(0.06, 0.08, 0.12)
			environment.fog_density = 0.014
			sunlight.rotation_degrees = Vector3(-72.0, -10.0, 0.0)
			sunlight.light_color = Color(0.55, 0.68, 0.85)
			sunlight.light_energy = 0.45
	
	environment.sky.sky_material = sky_material
	world.environment = environment
	add_child(world)
	add_child(sunlight)

	# Surface Materials
	var floor_mat: StandardMaterial3D
	var wall_mat: StandardMaterial3D
	var backstop_mat: StandardMaterial3D
	var trim_mat := _make_material(Color(0.85, 0.58, 0.12), 0.1, 0.6)
	var dark_steel := _make_material(Color(0.12, 0.14, 0.15), 0.85, 0.3)
	var galvanized_steel := _make_material(Color(0.42, 0.45, 0.46), 0.75, 0.4)
	var acoustic_panel_mat := _make_material(Color(0.18, 0.20, 0.22), 0.0, 0.95)

	match _level_id:
		"level_1": # Polished range concrete & acoustic walls
			floor_mat = _make_material(Color(0.24, 0.26, 0.27), 0.08, 0.72)
			wall_mat = _make_material(Color(0.30, 0.32, 0.33), 0.05, 0.85)
			backstop_mat = _make_material(Color(0.10, 0.11, 0.12), 0.02, 0.96)
		"level_2": # Sun-baked desert sand/gravel & weathered cinderblock
			floor_mat = _make_material(Color(0.52, 0.44, 0.34), 0.0, 0.96)
			wall_mat = _make_material(Color(0.58, 0.52, 0.42), 0.02, 0.92)
			backstop_mat = _make_material(Color(0.38, 0.30, 0.22), 0.0, 0.98)
		"level_3": # Industrial stained concrete slab & corrugated steel
			floor_mat = _make_material(Color(0.16, 0.17, 0.18), 0.15, 0.78)
			wall_mat = _make_material(Color(0.22, 0.25, 0.28), 0.55, 0.52)
			backstop_mat = _make_material(Color(0.08, 0.09, 0.10), 0.1, 0.9)
		"level_4": # Crushed range gravel & military drab walls
			floor_mat = _make_material(Color(0.32, 0.33, 0.31), 0.02, 0.94)
			wall_mat = _make_material(Color(0.28, 0.31, 0.27), 0.05, 0.88)
			backstop_mat = _make_material(Color(0.12, 0.13, 0.12), 0.05, 0.95)
		_: # Level 5: Dark wet asphalt & reinforced blast walls
			floor_mat = _make_material(Color(0.09, 0.11, 0.13), 0.35, 0.45)
			wall_mat = _make_material(Color(0.15, 0.17, 0.20), 0.15, 0.8)
			backstop_mat = _make_material(Color(0.06, 0.07, 0.08), 0.1, 0.92)

	# Main Floor and Boundaries (StaticBody3D nodes strictly preserved)
	_add_static_box("Ground", Vector3(0.0, -0.2, -10.0), Vector3(26.0, 0.4, 40.0), floor_mat)
	_add_static_box("Backstop", Vector3(0.0, 3.0, -21.0), Vector3(26.0, 6.0, 1.2), backstop_mat)
	_add_static_box("FrontBoundary", Vector3(0.0, 2.5, 7.75), Vector3(26.0, 5.0, 0.8), wall_mat)
	_add_static_box("LeftBoundary", Vector3(-12.0, 2.5, -10.0), Vector3(0.8, 5.0, 40.0), wall_mat)
	_add_static_box("RightBoundary", Vector3(12.0, 2.5, -10.0), Vector3(0.8, 5.0, 40.0), wall_mat)

	# Heavy backstop bullet catcher berm at rear
	_add_visual_box("BackstopAngledBerm", Vector3(0.0, 1.2, -20.2), Vector3(24.0, 2.4, 0.8), _make_material(Color(0.08, 0.09, 0.08), 0.0, 0.98))
	_add_visual_box("BulletTrapDeflector", Vector3(0.0, 4.2, -20.5), Vector3(24.0, 0.15, 0.8), dark_steel)

	# Firing position concrete shooter pad
	_add_visual_box("ShooterPad", Vector3(0.0, 0.02, 5.5), Vector3(18.0, 0.04, 3.6), _make_material(Color(0.20, 0.22, 0.24), 0.05, 0.88))
	_add_visual_box("ShooterPadBorder", Vector3(0.0, 0.025, 3.68), Vector3(18.0, 0.05, 0.12), trim_mat)

	# Distance Lines & Markers (5M, 10M, 15M, 20M)
	var distance_markers := [
		{"z": 0.0, "text": "5M"},
		{"z": -5.0, "text": "10M"},
		{"z": -10.0, "text": "15M"},
		{"z": -15.0, "text": "20M"},
		{"z": -20.0, "text": "25M"}
	]
	for marker in distance_markers:
		var mz: float = float(marker["z"])
		_add_visual_box("DistLine_%s" % marker["text"], Vector3(0.0, 0.015, mz), Vector3(22.0, 0.03, 0.08), trim_mat)
		for side in [-10.8, 10.8]:
			_add_sign_placard("Placard_%s_%s" % [marker["text"], "L" if side < 0 else "R"], Vector3(side, 0.45, mz), marker["text"])

	# Acoustic / Architectural side-wall relief pillars
	for col_z in [-18.0, -12.0, -6.0, 0.0, 5.0]:
		for side in [-11.5, 11.5]:
			_add_visual_box("WallPillar_%.0f_%s" % [col_z, "L" if side < 0 else "R"], Vector3(side, 2.5, col_z), Vector3(0.6, 5.0, 0.8), dark_steel)
			_add_visual_box("AcousticPanel_%.0f_%s" % [col_z, "L" if side < 0 else "R"], Vector3(side * 0.98, 2.4, col_z + 2.5), Vector3(0.12, 3.2, 3.8), acoustic_panel_mat)

	# Facility Title Sign on Backstop
	var title_text := "TACTICAL RANGE"
	match _level_id:
		"level_1": title_text = "MARKSMANSHIP BAY // FUNDAMENTALS"
		"level_2": title_text = "DESERT COMPOUND // PRECISION"
		"level_3": title_text = "KILLHOUSE // RAPID REACTION"
		"level_4": title_text = "SWAT COURSE // TACTICAL MOVEMENT"
		"level_5": title_text = "FORTIFIED SECTOR // NIGHT OPERATIONS"
	_add_sign(title_text, Vector3(0.0, 4.6, -20.5), Vector3(10.5, 1.1, 0.08), dark_steel)

	# Mission-Specific Architectural & Tactical Dressing
	match _level_id:
		"level_1":
			# Indoor Firing Stalls with partitions and target carrier rails
			_build_level_1_indoor_range(dark_steel, galvanized_steel, trim_mat)
		"level_2":
			# Desert Shoot-House: Hesco-style barriers, camo netting, ammo crates, sandbag revetments
			_build_level_2_desert_compound(dark_steel)
		"level_3":
			# Industrial CQB: Steel roof trusses, hazmat steel drums, pallet stacks, pneumatic piping
			_build_level_3_industrial_drill(dark_steel, galvanized_steel, trim_mat)
		"level_4":
			# SWAT Course: Realistic VTAC multi-port shooting barricades, tire stacks, tactical benches
			_build_level_4_swat_course(dark_steel, trim_mat)
		"level_5":
			# Night Operations: Reinforced blast barriers, floodlight towers, perimeter razor-wire fences
			_build_level_5_night_operations(dark_steel, trim_mat)

func _build_level_1_indoor_range(dark_steel: Material, galvanized: Material, trim_mat: Material) -> void:
	# Overhead target carrier I-beams running down the ceiling
	for rail_x in [-7.5, -4.5, -1.5, 1.5, 4.5, 7.5]:
		_add_visual_box("TargetCarrierRail_%s" % str(rail_x), Vector3(rail_x, 4.4, -6.5), Vector3(0.15, 0.22, 27.0), dark_steel)
		# Overhead fluorescent task light fixtures
		for lz in [2.0, -4.0, -10.0, -16.0]:
			_add_visual_box("FluoLight_%s_%s" % [str(rail_x), str(lz)], Vector3(rail_x, 4.25, lz), Vector3(0.3, 0.1, 1.8), galvanized)
			var lamp := OmniLight3D.new()
			lamp.position = Vector3(rail_x, 4.0, lz)
			lamp.light_color = Color(0.92, 0.96, 1.0)
			lamp.light_energy = 0.65
			lamp.omni_range = 7.5
			lamp.shadow_enabled = false
			add_child(lamp)

	# Firing stall dividers at the shooter line
	for stall_x in [-6.0, -3.0, 0.0, 3.0, 6.0]:
		_add_visual_box("StallDivider_%s" % str(stall_x), Vector3(stall_x, 1.4, 5.2), Vector3(0.08, 2.6, 2.4), dark_steel)
		# Wooden shooting shelf bench
		_add_visual_box("ShootingShelf_%s" % str(stall_x + 1.5), Vector3(stall_x + 1.5, 0.95, 4.3), Vector3(2.6, 0.06, 0.55), _make_material(Color(0.28, 0.18, 0.12), 0.0, 0.8))

	# Tactical supply lockers and safety gear along the flank
	for side in [-10.8, 10.8]:
		_add_visual_box("Locker_%s" % ("L" if side < 0 else "R"), Vector3(side, 1.1, 5.0), Vector3(0.7, 2.2, 1.6), dark_steel)
		_add_visual_box("AmmoChest_%s" % ("L" if side < 0 else "R"), Vector3(side, 0.4, 2.5), Vector3(0.8, 0.8, 1.4), _make_material(Color(0.22, 0.28, 0.20), 0.1, 0.85))

func _build_level_2_desert_compound(dark_steel: Material) -> void:
	var sandbag_mat := _make_material(Color(0.55, 0.46, 0.32), 0.0, 0.95)
	var wood_crate_mat := _make_material(Color(0.44, 0.32, 0.20), 0.0, 0.88)
	var weathered_olive := _make_material(Color(0.26, 0.32, 0.22), 0.2, 0.78)

	# Sandbag bunkers along the sides (out of sightlines)
	_add_sandbag_fortification("DesertBunker_L", Vector3(-8.8, 0.0, -6.0), sandbag_mat)
	_add_sandbag_fortification("DesertBunker_R", Vector3(8.8, 0.0, -13.0), sandbag_mat)

	# Ammo crate stacks and military supply cache
	_add_detailed_crate_stack("DesertCrates_L", Vector3(-8.5, 0.0, 1.5), wood_crate_mat, dark_steel)
	_add_detailed_crate_stack("DesertCrates_R", Vector3(8.5, 0.0, -3.0), wood_crate_mat, dark_steel)

	# Overhead desert camouflage shade poles along the side
	for pz in [-15.0, -7.0, 1.0]:
		for side in [-10.5, 10.5]:
			_add_visual_box("ShadePost_%s_%s" % [str(pz), "L" if side < 0 else "R"], Vector3(side, 2.2, pz), Vector3(0.12, 4.4, 0.12), dark_steel)
	_add_visual_box("CamoNetting_L", Vector3(-9.2, 4.2, -7.0), Vector3(3.2, 0.05, 18.0), _make_material(Color(0.48, 0.42, 0.30), 0.0, 0.95))
	_add_visual_box("CamoNetting_R", Vector3(9.2, 4.2, -7.0), Vector3(3.2, 0.05, 18.0), _make_material(Color(0.48, 0.42, 0.30), 0.0, 0.95))

	# Heavy steel fuel drums
	_add_drum_cluster("DrumCluster_L", Vector3(-8.8, 0.0, -15.5), weathered_olive)
	_add_drum_cluster("DrumCluster_R", Vector3(8.8, 0.0, 3.5), weathered_olive)

func _build_level_3_industrial_drill(dark_steel: Material, galvanized: Material, trim_mat: Material) -> void:
	var pallet_mat := _make_material(Color(0.42, 0.30, 0.18), 0.0, 0.9)
	var hazmat_blue := _make_material(Color(0.12, 0.28, 0.45), 0.3, 0.6)
	var hazmat_yellow := _make_material(Color(0.78, 0.62, 0.12), 0.2, 0.65)

	# Overhead industrial steel roof trusses spanning the bay
	for tz in [-18.0, -11.0, -4.0, 3.0]:
		_add_visual_box("TrussBeamTop_%.0f" % tz, Vector3(0.0, 4.8, tz), Vector3(23.6, 0.25, 0.25), dark_steel)
		_add_visual_box("TrussBeamBottom_%.0f" % tz, Vector3(0.0, 4.0, tz), Vector3(23.6, 0.2, 0.2), dark_steel)
		for tx in [-9.0, -4.5, 0.0, 4.5, 9.0]:
			_add_visual_box("TrussVertical_%.0f_%s" % [tz, str(tx)], Vector3(tx, 4.4, tz), Vector3(0.15, 0.8, 0.15), dark_steel)

		# Sodium-vapor work lamps casting warm industrial glow
		var sodium_lamp := OmniLight3D.new()
		sodium_lamp.position = Vector3(0.0, 3.8, tz)
		sodium_lamp.light_color = Color(1.0, 0.72, 0.35)
		sodium_lamp.light_energy = 0.95
		sodium_lamp.omni_range = 9.0
		sodium_lamp.shadow_enabled = false
		add_child(sodium_lamp)
		_add_visual_box("SodiumLampFixture_%.0f" % tz, Vector3(0.0, 4.0, tz), Vector3(0.6, 0.35, 0.6), galvanized)

	# Industrial pallet stacks and hazardous material drum groups along the perimeter
	_add_pallet_stack("Pallets_L", Vector3(-8.8, 0.0, -4.0), pallet_mat)
	_add_pallet_stack("Pallets_R", Vector3(8.8, 0.0, -14.0), pallet_mat)
	_add_drum_cluster("IndustrialDrums_L", Vector3(-8.8, 0.0, -14.0), hazmat_blue)
	_add_drum_cluster("IndustrialDrums_R", Vector3(8.8, 0.0, 2.0), hazmat_yellow)

	# Pneumatic compressor stations with air hoses powering pop-up targets
	_add_visual_box("PneumaticStation", Vector3(-10.8, 0.6, 3.0), Vector3(0.9, 1.2, 1.4), dark_steel)
	_add_visual_box("AirTanks", Vector3(-10.8, 1.4, 3.0), Vector3(0.6, 0.7, 1.2), galvanized)
	# High-pressure pneumatic conduit running along the wall base
	_add_visual_box("AirConduit_L", Vector3(-11.2, 0.1, -8.0), Vector3(0.08, 0.08, 30.0), galvanized)

func _build_level_4_swat_course(dark_steel: Material, trim_mat: Material) -> void:
	var barricade_mat := _make_material(Color(0.25, 0.28, 0.26), 0.1, 0.82)
	var tire_mat := _make_material(Color(0.08, 0.09, 0.09), 0.0, 0.95)

	# Authentic VTAC-style tactical shooting barricades (StaticBody3D nodes strictly preserved)
	_build_vtac_barricade("OffsetBarricadeA", Vector3(-2.0, 0.65, -7.5), Vector3(2.4, 1.3, 0.7), barricade_mat, dark_steel, "STATION 1")
	_build_vtac_barricade("OffsetBarricadeB", Vector3(2.1, 0.95, -12.5), Vector3(2.0, 1.9, 0.7), barricade_mat, dark_steel, "STATION 2")
	_build_vtac_barricade("OffsetBarricadeC", Vector3(-1.9, 0.65, -16.5), Vector3(2.5, 1.3, 0.7), barricade_mat, dark_steel, "STATION 3")

	# Heavy ballistic tire stacks providing tactical range aesthetics along the perimeter
	_add_tire_stack("Tires_L1", Vector3(-8.5, 0.0, -4.0), tire_mat)
	_add_tire_stack("Tires_L2", Vector3(-8.5, 0.0, -13.0), tire_mat)
	_add_tire_stack("Tires_R1", Vector3(8.5, 0.0, -8.0), tire_mat)
	_add_tire_stack("Tires_R2", Vector3(8.5, 0.0, -18.0), tire_mat)

	# Tactical staging tables at the rear
	_add_visual_box("StagingTable_L", Vector3(-8.2, 0.45, 4.0), Vector3(1.2, 0.9, 2.2), dark_steel)
	_add_visual_box("StagingTable_R", Vector3(8.2, 0.45, 4.0), Vector3(1.2, 0.9, 2.2), dark_steel)

func _build_level_5_night_operations(dark_steel: Material, trim_mat: Material) -> void:
	var blast_wall_mat := _make_material(Color(0.18, 0.20, 0.22), 0.15, 0.75)
	var warning_mat := _make_material(Color(0.85, 0.20, 0.10), 0.2, 0.5)

	# Fortified Blast Barriers (StaticBody3D nodes strictly preserved)
	_add_static_box("FinalCoverA", Vector3(-2.2, 0.7, -8.5), Vector3(2.3, 1.4, 0.75), blast_wall_mat)
	_add_static_box("FinalCoverB", Vector3(2.3, 0.9, -13.0), Vector3(2.0, 1.8, 0.75), blast_wall_mat)
	_add_static_box("FinalCoverC", Vector3(-2.0, 0.7, -17.0), Vector3(2.3, 1.4, 0.75), blast_wall_mat)
	_add_static_box("FinalSideCover", Vector3(7.8, 0.8, -10.5), Vector3(2.2, 1.6, 0.8), blast_wall_mat)

	# High-intensity perimeter floodlight stanchions
	for light_pos in [
		Vector3(-9.5, 0.0, 4.0),
		Vector3(9.5, 0.0, 4.0),
		Vector3(-9.5, 0.0, -11.0),
		Vector3(9.5, 0.0, -11.0)
	]:
		_add_floodlight_tower(light_pos, dark_steel)

	# Security catwalk walkway along the left perimeter wall
	_add_visual_box("SecurityCatwalk", Vector3(-10.5, 3.2, -8.0), Vector3(1.4, 0.1, 28.0), dark_steel)
	_add_visual_box("CatwalkRailing", Vector3(-9.8, 3.8, -8.0), Vector3(0.08, 1.1, 28.0), dark_steel)
	# Red obstacle beacon warning lights
	for bz in [-18.0, -8.0, 2.0]:
		var beacon := OmniLight3D.new()
		beacon.position = Vector3(-9.8, 4.4, bz)
		beacon.light_color = Color(1.0, 0.15, 0.15)
		beacon.light_energy = 0.85
		beacon.omni_range = 4.0
		add_child(beacon)
		_add_visual_box("BeaconHousing_%s" % str(bz), Vector3(-9.8, 4.35, bz), Vector3(0.18, 0.25, 0.18), warning_mat)

func _build_vtac_barricade(box_name: String, pos: Vector3, size: Vector3, mat: Material, steel_mat: Material, label_text: String) -> void:
	# Base static collision body
	_add_static_box(box_name, pos, size, mat)
	# Steel angle iron edge reinforcement
	_add_visual_box("%s_TopFrame" % box_name, pos + Vector3(0.0, size.y * 0.48, 0.0), Vector3(size.x * 1.02, 0.06, size.z * 1.02), steel_mat)
	_add_visual_box("%s_LeftFrame" % box_name, pos + Vector3(-size.x * 0.48, 0.0, 0.0), Vector3(0.06, size.y, size.z * 1.02), steel_mat)
	_add_visual_box("%s_RightFrame" % box_name, pos + Vector3(size.x * 0.48, 0.0, 0.0), Vector3(0.06, size.y, size.z * 1.02), steel_mat)
	# Stenciled tactical station marker
	var label := Label3D.new()
	label.text = label_text
	label.position = pos + Vector3(0.0, size.y * 0.25, size.z * 0.52)
	label.font_size = 28
	label.pixel_size = 0.005
	label.modulate = Color(0.9, 0.85, 0.3)
	label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(label)

func _add_floodlight_tower(base_pos: Vector3, steel_mat: Material) -> void:
	_add_visual_box("FloodTowerMast", base_pos + Vector3(0.0, 2.8, 0.0), Vector3(0.2, 5.6, 0.2), steel_mat)
	_add_visual_box("FloodTowerArm", base_pos + Vector3(0.0, 5.5, -0.4), Vector3(0.15, 0.15, 0.9), steel_mat)
	_add_visual_box("FloodHead", base_pos + Vector3(0.0, 5.4, -0.8), Vector3(0.7, 0.4, 0.3), steel_mat)
	
	var spot := SpotLight3D.new()
	spot.position = base_pos + Vector3(0.0, 5.4, -0.8)
	spot.rotation_degrees = Vector3(-45.0, 0.0 if base_pos.x == 0 else (-15.0 if base_pos.x < 0 else 15.0), 0.0)
	spot.light_color = Color(0.95, 0.98, 1.0)
	spot.light_energy = 2.2
	spot.spot_range = 28.0
	spot.spot_angle = 48.0
	spot.spot_attenuation = 1.2
	spot.shadow_enabled = true
	add_child(spot)

func _add_sandbag_fortification(fort_name: String, base_pos: Vector3, bag_mat: Material) -> void:
	for row in range(4):
		for col in range(5):
			var bpos := base_pos + Vector3(float(col - 2) * 0.65, 0.14 + float(row) * 0.24, -float(row) * 0.06)
			_add_visual_box("%s_%d_%d" % [fort_name, row, col], bpos, Vector3(0.62, 0.23, 0.38), bag_mat)

func _add_detailed_crate_stack(stack_name: String, base_pos: Vector3, crate_mat: Material, steel_mat: Material) -> void:
	_add_visual_box("%s_Crate1" % stack_name, base_pos + Vector3(0.0, 0.5, 0.0), Vector3(1.3, 1.0, 1.1), crate_mat)
	_add_visual_box("%s_Crate2" % stack_name, base_pos + Vector3(0.1, 1.35, -0.05), Vector3(1.1, 0.7, 0.9), crate_mat)
	_add_visual_box("%s_Band1" % stack_name, base_pos + Vector3(0.0, 0.5, 0.56), Vector3(1.32, 0.08, 0.02), steel_mat)

func _add_drum_cluster(cluster_name: String, base_pos: Vector3, drum_mat: Material) -> void:
	var drum_mesh := CylinderMesh.new()
	drum_mesh.top_radius = 0.32
	drum_mesh.bottom_radius = 0.32
	drum_mesh.height = 0.95
	var offsets := [Vector3(0.0, 0.48, 0.0), Vector3(0.65, 0.48, 0.1), Vector3(0.3, 0.48, -0.6)]
	for i in range(offsets.size()):
		var mi := MeshInstance3D.new()
		mi.name = "%s_%d" % [cluster_name, i]
		mi.position = base_pos + offsets[i]
		mi.mesh = drum_mesh
		mi.material_override = drum_mat
		add_child(mi)

func _add_pallet_stack(stack_name: String, base_pos: Vector3, pallet_mat: Material) -> void:
	for i in range(4):
		_add_visual_box("%s_%d" % [stack_name, i], base_pos + Vector3(0.0, 0.1 + float(i) * 0.2, 0.0), Vector3(1.4, 0.16, 1.2), pallet_mat)

func _add_tire_stack(stack_name: String, base_pos: Vector3, tire_mat: Material) -> void:
	var tire_mesh := CylinderMesh.new()
	tire_mesh.top_radius = 0.4
	tire_mesh.bottom_radius = 0.4
	tire_mesh.height = 0.28
	for i in range(4):
		var mi := MeshInstance3D.new()
		mi.name = "%s_%d" % [stack_name, i]
		mi.position = base_pos + Vector3(0.0, 0.14 + float(i) * 0.27, 0.0)
		mi.mesh = tire_mesh
		mi.material_override = tire_mat
		add_child(mi)

func _add_sign_placard(placard_name: String, pos: Vector3, text: String) -> void:
	_add_visual_box(placard_name, pos, Vector3(0.4, 0.3, 0.04), _make_material(Color(0.85, 0.85, 0.85), 0.1, 0.5))
	var label := Label3D.new()
	label.text = text
	label.position = pos + Vector3(0.0, 0.0, 0.03)
	label.font_size = 32
	label.pixel_size = 0.005
	label.modulate = Color(0.1, 0.1, 0.1)
	label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(label)

func _add_sign(sign_text: String, sign_position: Vector3, dimensions: Vector3, material: Material) -> void:
	_add_visual_box("FacilitySign", sign_position, dimensions, material)
	var edge_material := _make_material(Color(0.68, 0.40, 0.17, 1.0), 0.42, 0.52)
	_add_visual_box("FacilitySignEdgeTop", sign_position + Vector3(0.0, dimensions.y * 0.43, 0.05), Vector3(dimensions.x * 0.92, 0.055, 0.035), edge_material)
	_add_visual_box("FacilitySignEdgeBottom", sign_position + Vector3(0.0, -dimensions.y * 0.43, 0.05), Vector3(dimensions.x * 0.92, 0.055, 0.035), edge_material)
	var label := Label3D.new()
	label.text = sign_text
	label.position = sign_position + Vector3(0.0, 0.0, dimensions.z * 0.6)
	label.font_size = 42
	label.pixel_size = 0.006
	label.modulate = Color(0.82, 0.86, 0.82, 1.0)
	label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(label)

func _add_visual_box(box_name: String, box_position: Vector3, dimensions: Vector3, material: Material) -> void:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = box_name
	mesh_instance.position = box_position
	var box_mesh := BoxMesh.new()
	box_mesh.size = dimensions
	mesh_instance.mesh = box_mesh
	mesh_instance.material_override = material
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh_instance)

func _add_static_box(box_name: String, box_position: Vector3, dimensions: Vector3, material: Material) -> void:
	var body := StaticBody3D.new()
	body.name = box_name
	body.position = box_position
	var collision := CollisionShape3D.new()
	collision.name = "CollisionShape3D"
	var shape := BoxShape3D.new()
	shape.size = dimensions
	collision.shape = shape
	body.add_child(collision)
	var mesh_instance := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = dimensions
	mesh_instance.mesh = box_mesh
	mesh_instance.material_override = material
	body.add_child(mesh_instance)
	add_child(body)

func _make_material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	return material
