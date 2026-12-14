extends Control

const TRAINING_MANAGER_SCRIPT := preload("res://scripts/training/TrainingManager.gd")

@onready var level_list: VBoxContainer = $SafeArea/CampaignCard/CampaignLayout/LevelScroll/LevelList
@onready var back_button: Button = $SafeArea/CampaignCard/CampaignLayout/BackButton

func _ready() -> void:
	back_button.pressed.connect(_on_back_pressed)
	_apply_menu_style()
	_populate_levels()

func _apply_menu_style() -> void:
	var card := $SafeArea/CampaignCard as PanelContainer
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.04, 0.065, 0.08, 0.96)
	card_style.border_color = Color(0.24, 0.52, 0.58, 1.0)
	card_style.border_width_left = 2
	card_style.border_width_top = 2
	card_style.border_width_right = 2
	card_style.border_width_bottom = 2
	card_style.corner_radius_top_left = 14
	card_style.corner_radius_top_right = 14
	card_style.corner_radius_bottom_left = 14
	card_style.corner_radius_bottom_right = 14
	card_style.content_margin_left = 24.0
	card_style.content_margin_right = 24.0
	card_style.content_margin_top = 20.0
	card_style.content_margin_bottom = 20.0
	card.add_theme_stylebox_override("panel", card_style)

	var back_normal := StyleBoxFlat.new()
	back_normal.bg_color = Color(0.08, 0.14, 0.18, 0.9)
	back_normal.border_color = Color(0.32, 0.65, 0.70, 0.95)
	back_normal.set_border_width_all(1)
	back_normal.set_corner_radius_all(8)
	back_normal.content_margin_left = 16.0
	back_normal.content_margin_right = 16.0
	back_normal.content_margin_top = 10.0
	back_normal.content_margin_bottom = 10.0
	back_button.add_theme_stylebox_override("normal", back_normal)

	var back_hover := back_normal.duplicate()
	back_hover.bg_color = Color(0.12, 0.22, 0.28, 0.98)
	back_hover.border_color = Color(0.48, 0.85, 0.88, 1.0)
	back_button.add_theme_stylebox_override("hover", back_hover)

	back_button.add_theme_font_size_override("font_size", 18)
	back_button.add_theme_color_override("font_color", Color(0.85, 0.94, 0.94, 1.0))
	back_button.text = "◀  RETURN TO MAIN MENU"

func _make_mission_style(background: Color, border: Color, border_width_left: int = 4) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.border_width_left = border_width_left
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.set_corner_radius_all(8)
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 12.0
	style.content_margin_bottom = 12.0
	return style

func _populate_levels() -> void:
	for index in range(GameProgress.LEVEL_IDS.size()):
		var level_id: String = GameProgress.LEVEL_IDS[index]
		var level_data: Dictionary = TRAINING_MANAGER_SCRIPT.LEVELS[level_id]
		var record := GameProgress.get_level_record(level_id)
		var unlocked: bool = record["unlocked"]
		var stars: int = int(record["stars"])
		var best_score: int = int(record["best_score"])

		var mission_card := VBoxContainer.new()
		mission_card.add_theme_constant_override("separation", 6)
		level_list.add_child(mission_card)

		# Mission button MUST be child(0) of mission_card for test invariant
		var mission_button := Button.new()
		mission_button.custom_minimum_size = Vector2(0.0, 72.0)
		mission_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mission_button.add_theme_font_size_override("font_size", 19)

		var title_text: String = str(level_data["title"]).to_upper()
		if unlocked:
			var stars_text := "★".repeat(stars) + "☆".repeat(3 - stars)
			mission_button.text = "[OP %02d]  %s       %s       BEST: %04d PTS" % [
				index + 1,
				title_text,
				stars_text,
				best_score
			]
			var accent := Color(0.95, 0.75, 0.25, 1.0) if stars == 3 else Color(0.32, 0.72, 0.75, 1.0)
			mission_button.add_theme_stylebox_override("normal", _make_mission_style(Color(0.07, 0.12, 0.15, 0.95), accent, 5))
			mission_button.add_theme_stylebox_override("hover", _make_mission_style(Color(0.12, 0.20, 0.25, 0.98), Color(0.50, 0.88, 0.82, 1.0), 6))
			mission_button.add_theme_stylebox_override("pressed", _make_mission_style(Color(0.05, 0.09, 0.12, 1.0), Color(0.70, 0.95, 0.85, 1.0), 6))
			mission_button.add_theme_color_override("font_color", Color(0.92, 0.97, 0.96, 1.0))
			mission_button.pressed.connect(_on_level_selected.bind(level_id))
		else:
			mission_button.text = "[OP %02d]  %s       🔒 CLASSIFIED / LOCKED" % [index + 1, title_text]
			mission_button.disabled = true
			mission_button.add_theme_stylebox_override("disabled", _make_mission_style(Color(0.04, 0.06, 0.07, 0.65), Color(0.20, 0.25, 0.28, 0.6), 4))
			mission_button.add_theme_color_override("font_color", Color(0.45, 0.50, 0.52, 0.8))

		mission_card.add_child(mission_button)

		# Tactical mission parameters description
		var mission_description := Label.new()
		mission_description.text = "   ⬡ TARGETS: %d    ⬡ TIME LIMIT: %02ds    ⬡ ALLOTTED AMMO: %d RDS\n   ▶ %s" % [
			int(level_data["target_count"]),
			int(level_data["time_limit"]),
			int(level_data["ammunition"]),
			str(level_data["objective"])
		]
		mission_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		mission_description.add_theme_color_override("font_color", Color(0.58, 0.74, 0.76, 0.9))
		mission_description.add_theme_font_size_override("font_size", 13)
		mission_card.add_child(mission_description)

func _on_level_selected(level_id: String) -> void:
	if not GameProgress.select_level(level_id):
		return
	var error := get_tree().change_scene_to_file("res://scenes/TrainingArena.tscn")
	if error != OK:
		push_error("Could not start campaign mission '%s' (error %d)." % [level_id, error])

func _on_back_pressed() -> void:
	var error := get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
	if error != OK:
		push_error("Could not return to the main menu (error %d)." % error)
