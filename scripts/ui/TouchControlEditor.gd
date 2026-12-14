extends Control

const CONTROL_SIZES := {
	"FireButton": Vector2(104.0, 104.0),
	"ReloadButton": Vector2(92.0, 60.0),
	"AimButton": Vector2(92.0, 60.0),
	"SwitchButton": Vector2(104.0, 60.0),
	"MenuButton": Vector2(72.0, 54.0)
}

@onready var size_slider: HSlider = $Header/HeaderLayout/SizeRow/SizeSlider
@onready var size_label: Label = $Header/HeaderLayout/SizeRow/SizeLabel
@onready var size_target: OptionButton = $Header/HeaderLayout/TargetRow/SizeTarget
@onready var reset_button: Button = $Header/HeaderLayout/SizeRow/ResetButton
@onready var done_button: Button = $Header/HeaderLayout/SizeRow/DoneButton
@onready var decrease_button: Button = $Header/HeaderLayout/SizeRow/DecreaseButton
@onready var increase_button: Button = $Header/HeaderLayout/SizeRow/IncreaseButton

var _items: Dictionary = {}
var _positions: Dictionary = {}
var _dragged_item: Button
var _dragging_joystick := false
var _touch_index := -1
var _editing_joystick := false
var _joystick_label: Label
var _joystick_drag_area: Control
var _joystick_position := Vector2.ZERO

func _ready() -> void:
	_positions = SettingsManager.get_control_positions()
	_joystick_position = SettingsManager.get_joystick_position()
	size_target.add_item("ACTION BUTTONS", 0)
	size_target.add_item("MOVEMENT JOYSTICK", 1)
	size_slider.value = SettingsManager.get_control_scale()
	size_target.item_selected.connect(_on_size_target_selected)
	size_slider.value_changed.connect(_on_size_changed)
	reset_button.pressed.connect(_on_reset_pressed)
	done_button.pressed.connect(_on_done_pressed)
	decrease_button.pressed.connect(_on_decrease_size)
	increase_button.pressed.connect(_on_increase_size)
	resized.connect(_on_editor_resized)
	_joystick_label = Label.new()
	_joystick_label.text = "MOVE"
	_joystick_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_joystick_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_joystick_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joystick_label.add_theme_color_override("font_color", Color(0.9, 1.0, 0.96, 0.95))
	_joystick_label.add_theme_font_size_override("font_size", 18)
	add_child(_joystick_label)
	_joystick_drag_area = Control.new()
	_joystick_drag_area.name = "JoystickDragArea"
	_joystick_drag_area.mouse_filter = Control.MOUSE_FILTER_STOP
	_joystick_drag_area.gui_input.connect(_on_joystick_gui_input)
	add_child(_joystick_drag_area)
	_build_items()
	_update_size_display(size_slider.value)
	_layout_items()

func _build_items() -> void:
	var labels := {
		"FireButton": "FIRE",
		"ReloadButton": "RELOAD",
		"AimButton": "AIM / ADS",
		"SwitchButton": "SWAP",
		"MenuButton": "MENU"
	}
	for control_name in CONTROL_SIZES:
		var item := Button.new()
		item.name = control_name
		item.text = labels[control_name]
		item.focus_mode = Control.FOCUS_NONE
		item.mouse_filter = Control.MOUSE_FILTER_STOP
		item.add_theme_font_size_override("font_size", 18)
		item.gui_input.connect(_on_item_gui_input.bind(item))
		add_child(item)
		_items[control_name] = item

func _layout_items() -> void:
	var viewport_size := size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	var scale := SettingsManager.get_control_scale()
	for control_name in _items:
		var item: Button = _items[control_name]
		var item_size: Vector2 = CONTROL_SIZES[control_name] * scale
		item.size = item_size
		var center: Vector2 = _positions[control_name] * viewport_size
		center.x = clampf(center.x, item_size.x * 0.5 + 12.0, viewport_size.x - item_size.x * 0.5 - 12.0)
		center.y = clampf(center.y, _header_safe_height() + item_size.y * 0.5, viewport_size.y - item_size.y * 0.5 - 24.0)
		item.position = center - item_size * 0.5
	_layout_joystick_preview()

func _layout_joystick_preview() -> void:
	var preview_size := 190.0 * SettingsManager.get_joystick_scale()
	var center := _joystick_position * size
	center.x = clampf(center.x, preview_size * 0.5 + 12.0, size.x - preview_size * 0.5 - 12.0)
	center.y = clampf(center.y, _header_safe_height() + preview_size * 0.5, size.y - preview_size * 0.5 - 24.0)
	_joystick_drag_area.size = Vector2.ONE * preview_size
	_joystick_drag_area.position = center - _joystick_drag_area.size * 0.5
	_joystick_label.size = Vector2(90.0, 30.0)
	_joystick_label.position = center - _joystick_label.size * 0.5
	queue_redraw()

func _on_editor_resized() -> void:
	_layout_items()

func _draw() -> void:
	var preview_size := 190.0 * SettingsManager.get_joystick_scale()
	var center := _joystick_position * size
	center.x = clampf(center.x, preview_size * 0.5 + 12.0, size.x - preview_size * 0.5 - 12.0)
	center.y = clampf(center.y, _header_safe_height() + preview_size * 0.5, size.y - preview_size * 0.5 - 24.0)
	var radius := minf(preview_size * 0.35, 95.0)
	draw_circle(center, radius, Color(0.03, 0.06, 0.09, 0.86))
	draw_arc(center, radius, 0.0, TAU, 64, Color(0.28, 0.72, 0.70, 0.95), 3.0, true)
	draw_arc(center, radius * 0.55, 0.0, TAU, 48, Color(0.28, 0.72, 0.70, 0.48), 2.0, true)
	draw_circle(center, radius * 0.33, Color(0.30, 0.78, 0.76, 0.96))

func _header_safe_height() -> float:
	return size.y * 0.24

func _on_item_gui_input(event: InputEvent, item: Button) -> void:
	if event is InputEventScreenTouch and event.pressed and _dragged_item == null and not _dragging_joystick:
		_dragged_item = item
		_touch_index = event.index
		item.accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and _dragged_item == null and not _dragging_joystick:
		_dragged_item = item
		_touch_index = -1
		item.accept_event()

func _on_joystick_gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed and _dragged_item == null and not _dragging_joystick:
		_dragging_joystick = true
		_touch_index = event.index
		_joystick_drag_area.accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and _dragged_item == null and not _dragging_joystick:
		_dragging_joystick = true
		_touch_index = -1
		_joystick_drag_area.accept_event()

func _input(event: InputEvent) -> void:
	if _dragged_item == null and not _dragging_joystick:
		return
	if event is InputEventScreenDrag and event.index == _touch_index:
		_move_dragged_item(event.position)
	elif event is InputEventScreenTouch and not event.pressed and event.index == _touch_index:
		_finish_drag()
	elif event is InputEventMouseMotion and _touch_index == -1:
		_move_dragged_item(get_global_mouse_position())
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and _touch_index == -1:
		_finish_drag()

func _move_dragged_item(pointer: Vector2) -> void:
	var item_size := Vector2.ONE * (190.0 * SettingsManager.get_joystick_scale()) if _dragging_joystick else _dragged_item.size
	var max_center := size - Vector2(item_size.x * 0.5 + 12.0, item_size.y * 0.5 + 24.0)
	max_center.y = maxf(max_center.y, _header_safe_height() + item_size.y * 0.5)
	var center := pointer.clamp(
		Vector2(item_size.x * 0.5 + 12.0, _header_safe_height() + item_size.y * 0.5),
		max_center
	)
	if _dragging_joystick:
		_joystick_position = center / size
		_layout_joystick_preview()
		return
	_dragged_item.position = center - item_size * 0.5
	_positions[_dragged_item.name] = center / size

func _finish_drag() -> void:
	_dragged_item = null
	if _dragging_joystick:
		_dragging_joystick = false
		SettingsManager.set_joystick_position(_joystick_position)
		_touch_index = -1
		return
	_touch_index = -1
	SettingsManager.set_control_positions(_positions)

func _on_size_target_selected(index: int) -> void:
	_editing_joystick = index == 1
	var scale := SettingsManager.get_joystick_scale() if _editing_joystick else SettingsManager.get_control_scale()
	size_slider.set_value_no_signal(scale)
	_update_size_display(scale)

func _on_size_changed(value: float) -> void:
	if _editing_joystick:
		SettingsManager.set_joystick_scale(value)
		_layout_joystick_preview()
	else:
		SettingsManager.set_control_scale(value)
		_layout_items()
	_update_size_display(value)

func _on_decrease_size() -> void:
	size_slider.value = maxf(size_slider.value - size_slider.step, size_slider.min_value)

func _on_increase_size() -> void:
	size_slider.value = minf(size_slider.value + size_slider.step, size_slider.max_value)

func _update_size_display(value: float) -> void:
	var target_name := "JOYSTICK" if _editing_joystick else "BUTTONS"
	size_label.text = "%s  %d%%" % [target_name, roundi(value * 100.0)]

func _on_reset_pressed() -> void:
	SettingsManager.reset_control_layout()
	_positions = SettingsManager.get_control_positions()
	_joystick_position = SettingsManager.get_joystick_position()
	_editing_joystick = false
	size_target.select(0)
	size_slider.set_value_no_signal(1.0)
	_update_size_display(1.0)
	_layout_items()

func _on_done_pressed() -> void:
	var error := get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
	if error != OK:
		push_error("Could not close the touch control editor: %s" % error_string(error))
