extends CanvasLayer

signal movement_changed(direction: Vector2)
signal fire_pressed
signal fire_released
signal reload_requested
signal aim_pressed
signal aim_released
signal switch_requested
signal menu_requested
signal aim_dragged(relative: Vector2)

@onready var joystick = $Root/Joystick
@onready var fire_button: Button = $Root/FireButton
@onready var reload_button: Button = $Root/ReloadButton
@onready var aim_button: Button = $Root/AimButton
@onready var switch_button: Button = $Root/SwitchButton
@onready var menu_button: Button = $Root/MenuButton
@onready var status_label: Label = $Root/InfoPanel/InfoLayout/StatusLabel
@onready var stats_label: Label = $Root/InfoPanel/InfoLayout/StatsLabel
@onready var campaign_panel: PanelContainer = $Root/CampaignPanel
@onready var campaign_title: Label = $Root/CampaignPanel/CampaignLayout/CampaignTitle
@onready var campaign_objective: Label = $Root/CampaignPanel/CampaignLayout/CampaignObjective
@onready var campaign_timer: Label = $Root/CampaignPanel/CampaignLayout/CampaignTimer
@onready var weapon_label: Label = $Root/WeaponPanel/WeaponLayout/WeaponLabel
@onready var ammo_label: Label = $Root/WeaponPanel/WeaponLayout/AmmoLabel

var _crosshair: Control
var _fire_touch_index := -1
const ACTION_BUTTON_SIZES := {
	"FireButton": Vector2(104.0, 104.0),
	"ReloadButton": Vector2(92.0, 60.0),
	"AimButton": Vector2(92.0, 60.0),
	"SwitchButton": Vector2(104.0, 60.0),
	"MenuButton": Vector2(72.0, 54.0)
}

func _ready() -> void:
	_apply_visual_theme()
	_build_crosshair()
	_apply_safe_area_insets()
	$Root.resized.connect(_apply_control_layout)
	_apply_control_layout()
	joystick.movement_changed.connect(_on_movement_changed)
	fire_button.button_down.connect(_on_fire_down)
	fire_button.button_up.connect(_on_fire_up)
	fire_button.gui_input.connect(_on_fire_button_gui_input)
	fire_button.keep_pressed_outside = true
	reload_button.pressed.connect(_on_reload_pressed)
	aim_button.button_down.connect(_on_aim_down)
	aim_button.button_up.connect(_on_aim_up)
	switch_button.pressed.connect(_on_switch_pressed)
	menu_button.pressed.connect(_on_menu_pressed)

func _apply_control_layout() -> void:
	var root_size: Vector2 = $Root.size
	if root_size.x <= 0.0 or root_size.y <= 0.0:
		return
	var positions := SettingsManager.get_control_positions()
	var scale := SettingsManager.get_control_scale()
	for control_name in ACTION_BUTTON_SIZES:
		var button := $Root.get_node(control_name) as Control
		var button_size: Vector2 = ACTION_BUTTON_SIZES[control_name] * scale
		var center: Vector2 = positions[control_name] * root_size
		center.x = clampf(center.x, button_size.x * 0.5 + 12.0, root_size.x - button_size.x * 0.5 - 12.0)
		center.y = clampf(center.y, button_size.y * 0.5 + 12.0, root_size.y - button_size.y * 0.5 - 12.0)
		var anchor := center / root_size
		button.anchor_left = anchor.x
		button.anchor_right = anchor.x
		button.anchor_top = anchor.y
		button.anchor_bottom = anchor.y
		button.offset_left = -button_size.x * 0.5
		button.offset_right = button_size.x * 0.5
		button.offset_top = -button_size.y * 0.5
		button.offset_bottom = button_size.y * 0.5
	var joystick_size := 190.0 * SettingsManager.get_joystick_scale()
	var joystick_center := SettingsManager.get_joystick_position() * root_size
	joystick_center.x = clampf(joystick_center.x, joystick_size * 0.5 + 12.0, root_size.x - joystick_size * 0.5 - 12.0)
	joystick_center.y = clampf(joystick_center.y, joystick_size * 0.5 + 12.0, root_size.y - joystick_size * 0.5 - 12.0)
	var joystick_anchor := joystick_center / root_size
	joystick.anchor_left = joystick_anchor.x
	joystick.anchor_right = joystick_anchor.x
	joystick.anchor_top = joystick_anchor.y
	joystick.anchor_bottom = joystick_anchor.y
	joystick.offset_left = -joystick_size * 0.5
	joystick.offset_right = joystick_size * 0.5
	joystick.offset_top = -joystick_size * 0.5
	joystick.offset_bottom = joystick_size * 0.5

func _input(event: InputEvent) -> void:
	if event is InputEventScreenDrag and event.index == _fire_touch_index:
		aim_dragged.emit(event.relative)
	elif event is InputEventScreenTouch and not event.pressed and event.index == _fire_touch_index:
		_fire_touch_index = -1

func _build_crosshair() -> void:
	var old_crosshair := $Root/Crosshair as Label
	old_crosshair.visible = false
	var crosshair_root := Control.new()
	crosshair_root.name = "TacticalCrosshair"
	crosshair_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair_root.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	crosshair_root.custom_minimum_size = Vector2(40.0, 40.0)
	crosshair_root.position = crosshair_root.position - Vector2(20.0, 20.0)
	$Root.add_child(crosshair_root)
	_crosshair = crosshair_root

	# Crisp tactical crosshair reticle
	for line_data in [
		["Top", Vector2(19.0, 2.0), Vector2(2.0, 10.0)],
		["Bottom", Vector2(19.0, 28.0), Vector2(2.0, 10.0)],
		["Left", Vector2(2.0, 19.0), Vector2(10.0, 2.0)],
		["Right", Vector2(28.0, 19.0), Vector2(10.0, 2.0)]
	]:
		var segment := ColorRect.new()
		segment.name = line_data[0]
		segment.position = line_data[1]
		segment.size = line_data[2]
		segment.color = Color(0.88, 0.95, 0.92, 0.88)
		segment.mouse_filter = Control.MOUSE_FILTER_IGNORE
		crosshair_root.add_child(segment)

	var center := ColorRect.new()
	center.name = "CenterDot"
	center.position = Vector2(19.0, 19.0)
	center.size = Vector2(2.0, 2.0)
	center.color = Color(1.0, 0.35, 0.2, 0.95)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair_root.add_child(center)

func _apply_visual_theme() -> void:
	var theme := Theme.new()
	theme.set_stylebox("panel", "PanelContainer", _make_stylebox(Color(0.03, 0.05, 0.07, 0.90), Color(0.16, 0.30, 0.34, 0.95), 1))
	theme.set_stylebox("normal", "Button", _make_stylebox(Color(0.05, 0.08, 0.11, 0.86), Color(0.22, 0.42, 0.46, 0.92), 1))
	theme.set_stylebox("hover", "Button", _make_stylebox(Color(0.10, 0.19, 0.24, 0.96), Color(0.36, 0.72, 0.76, 1.0), 2))
	theme.set_stylebox("pressed", "Button", _make_stylebox(Color(0.14, 0.26, 0.30, 0.98), Color(0.52, 0.90, 0.86, 1.0), 2))
	theme.set_color("font_color", "Button", Color(0.84, 0.92, 0.90, 1.0))
	theme.set_color("font_hover_color", "Button", Color(0.96, 1.0, 0.98, 1.0))
	theme.set_color("font_pressed_color", "Button", Color(1.0, 1.0, 1.0, 1.0))
	$Root.theme = theme

	var fire_normal := _make_stylebox_round(Color(0.52, 0.13, 0.06, 0.96), Color(1.0, 0.44, 0.14, 1.0), 2, 42)
	var fire_hover := _make_stylebox_round(Color(0.68, 0.22, 0.09, 0.98), Color(1.0, 0.66, 0.28, 1.0), 3, 42)
	var fire_pressed := _make_stylebox_round(Color(0.34, 0.09, 0.04, 0.98), Color(1.0, 0.52, 0.18, 1.0), 3, 42)
	fire_button.add_theme_stylebox_override("normal", fire_normal)
	fire_button.add_theme_stylebox_override("hover", fire_hover)
	fire_button.add_theme_stylebox_override("pressed", fire_pressed)
	fire_button.add_theme_color_override("font_color", Color(1.0, 0.95, 0.90, 1.0))
	fire_button.add_theme_font_size_override("font_size", 16)
	fire_button.text = "FIRE"

	for btn in [reload_button, aim_button, switch_button]:
		btn.add_theme_stylebox_override("normal", _make_stylebox_round(Color(0.06, 0.10, 0.14, 0.88), Color(0.28, 0.58, 0.60, 0.95), 1, 20))
		btn.add_theme_stylebox_override("hover",  _make_stylebox_round(Color(0.10, 0.18, 0.24, 0.96), Color(0.42, 0.78, 0.80, 1.0), 2, 20))
		btn.add_theme_stylebox_override("pressed",_make_stylebox_round(Color(0.16, 0.28, 0.32, 0.98), Color(0.60, 0.92, 0.88, 1.0), 2, 20))
		btn.add_theme_color_override("font_color", Color(0.82, 0.94, 0.92, 1.0))
		btn.add_theme_font_size_override("font_size", 14)
	reload_button.text = "↺  RELOAD"
	aim_button.text = "◎  ADS"
	switch_button.text = "⇆  SWAP"
	menu_button.text = "≡"
	menu_button.add_theme_stylebox_override("normal", _make_stylebox_round(Color(0.05, 0.09, 0.12, 0.92), Color(0.34, 0.64, 0.66, 0.92), 1, 18))
	menu_button.add_theme_stylebox_override("pressed", _make_stylebox_round(Color(0.12, 0.24, 0.28, 0.98), Color(0.60, 0.92, 0.88, 1.0), 2, 18))
	menu_button.add_theme_font_size_override("font_size", 19)

	for btn in [fire_button, reload_button, aim_button, switch_button, menu_button]:
		btn.focus_mode = Control.FOCUS_NONE

	joystick.base_color = Color(0.03, 0.06, 0.09, 0.68)
	joystick.ring_color = Color(0.28, 0.72, 0.70, 0.78)
	joystick.knob_color = Color(0.30, 0.78, 0.76, 0.96)

func _apply_safe_area_insets() -> void:
	if not OS.has_feature("mobile"):
		return
	var safe_area := DisplayServer.get_display_safe_area()
	var window_size := DisplayServer.window_get_size()
	if window_size.x > 0 and window_size.y > 0 and safe_area.size.x > 0 and safe_area.size.x < window_size.x:
		var left_inset: float = float(safe_area.position.x)
		var right_inset: float = float(window_size.x - (safe_area.position.x + safe_area.size.x))
		var top_inset: float = float(safe_area.position.y)
		var bottom_inset: float = float(window_size.y - (safe_area.position.y + safe_area.size.y))
		$Root.offset_left = maxf(left_inset, 0.0)
		$Root.offset_right = -maxf(right_inset, 0.0)
		$Root.offset_top = maxf(top_inset, 0.0)
		$Root.offset_bottom = -maxf(bottom_inset, 0.0)

func _make_stylebox(background: Color, border: Color, border_width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(6)
	style.content_margin_left = 12.0
	style.content_margin_top = 8.0
	style.content_margin_right = 12.0
	style.content_margin_bottom = 8.0
	return style

func _make_stylebox_round(background: Color, border: Color, border_width: int, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 14.0
	style.content_margin_top = 10.0
	style.content_margin_right = 14.0
	style.content_margin_bottom = 10.0
	return style

func set_target_status(message: String) -> void:
	status_label.text = message

func set_stats(shots: int, hits: int, targets: int) -> void:
	stats_label.text = "SHOTS  %02d     TARGETS  %d / %d" % [shots, hits, targets]

func set_campaign_mode(enabled: bool) -> void:
	campaign_panel.visible = enabled
	reload_button.visible = not enabled
	switch_button.visible = not enabled

func set_weapon_switch_enabled(enabled: bool) -> void:
	switch_button.disabled = not enabled

func set_reload_enabled(enabled: bool) -> void:
	reload_button.disabled = not enabled
	reload_button.modulate = Color(1.0, 1.0, 1.0, 0.48) if not enabled else Color.WHITE

func set_reload_state(_reloading: bool, available: bool) -> void:
	set_reload_enabled(available)

func show_campaign_briefing(mission_number: int, title: String, objective: String) -> void:
	campaign_panel.visible = true
	campaign_title.text = "▶ MISSION %02d  //  %s" % [mission_number, title.to_upper()]
	campaign_objective.text = "⬡ %s" % objective

func set_campaign_stats(score: int, hits: int, shots: int, accuracy: float, targets_remaining: int) -> void:
	status_label.text = "SCORE  %05d     ACCURACY  %02.0f%%" % [score, accuracy]
	stats_label.text = "HITS  %02d   SHOTS  %02d   TARGETS LEFT  %02d" % [hits, shots, targets_remaining]

func set_campaign_time(seconds: float) -> void:
	var total_seconds := maxi(ceili(seconds), 0)
	campaign_timer.text = "TIME  %02d:%02d" % [total_seconds / 60, total_seconds % 60]

func set_weapon_state(display_name: String, magazine_ammo: int, reserve_ammo: int, magazine_size: int) -> void:
	weapon_label.text = display_name.to_upper()
	# Filled bar using block chars for magazine
	var filled := clampi(magazine_ammo, 0, magazine_size)
	var bar_len := mini(magazine_size, 20)
	var filled_blocks := int(round(float(filled) / float(maxi(magazine_size, 1)) * float(bar_len)))
	var bar := "▮".repeat(filled_blocks) + "▯".repeat(bar_len - filled_blocks)
	ammo_label.text = "%02d / %02d  %s\nRES  %03d" % [magazine_ammo, magazine_size, bar, reserve_ammo]

func _on_movement_changed(direction: Vector2) -> void:
	movement_changed.emit(direction)

func _on_fire_down() -> void:
	fire_pressed.emit()

func _on_fire_up() -> void:
	fire_released.emit()

func _on_fire_button_gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		_fire_touch_index = event.index
	elif event is InputEventScreenTouch and not event.pressed and event.index == _fire_touch_index:
		_fire_touch_index = -1

func _on_reload_pressed() -> void:
	reload_requested.emit()

func _on_aim_down() -> void:
	if _crosshair:
		_crosshair.visible = false
	aim_pressed.emit()

func _on_aim_up() -> void:
	if _crosshair:
		_crosshair.visible = true
	aim_released.emit()

func _on_switch_pressed() -> void:
	switch_requested.emit()

func _on_menu_pressed() -> void:
	menu_requested.emit()
