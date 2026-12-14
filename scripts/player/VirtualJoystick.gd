extends Control

signal movement_changed(value: Vector2)

@export var base_color := Color(0.04, 0.07, 0.10, 0.70)
@export var ring_color := Color(0.28, 0.72, 0.70, 0.75)
@export var knob_color := Color(0.30, 0.78, 0.76, 0.95)
@export var active_fill_color := Color(0.20, 0.60, 0.65, 0.22)
@export var dynamic_positioning := false
@export var deadzone_ratio := 0.10
@export var max_joystick_radius := 90.0

var _touch_index := -1
var _mouse_active := false
var _knob_offset := Vector2.ZERO
var _active := false
var _default_center := Vector2.ZERO
var _current_center := Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_default_center = size * 0.5
	_current_center = _default_center
	resized.connect(_on_resized)
	queue_redraw()

func _on_resized() -> void:
	_default_center = size * 0.5
	if not _active:
		_current_center = _default_center
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _touch_index == -1:
			_touch_index = event.index
			_active = true
			if dynamic_positioning:
				var r := _get_radius()
				_current_center = Vector2(
					clampf(event.position.x, r, size.x - r),
					clampf(event.position.y, r, size.y - r)
				)
			else:
				_current_center = _default_center
			_knob_offset = Vector2.ZERO
			_update_from_position(event.position)
			accept_event()
		elif not event.pressed and event.index == _touch_index:
			_release_control()
			accept_event()
	elif event is InputEventScreenDrag and event.index == _touch_index:
		_update_from_position(event.position)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_mouse_active = true
			_active = true
			if dynamic_positioning:
				var r := _get_radius()
				_current_center = Vector2(
					clampf(event.position.x, r, size.x - r),
					clampf(event.position.y, r, size.y - r)
				)
			else:
				_current_center = _default_center
			_knob_offset = Vector2.ZERO
			_update_from_position(event.position)
			accept_event()
		elif _mouse_active:
			_release_control()
			accept_event()
	elif event is InputEventMouseMotion and _mouse_active:
		_update_from_position(event.position)
		accept_event()

func _input(event: InputEvent) -> void:
	if not _active:
		return
	if event is InputEventScreenTouch and not event.pressed and event.index == _touch_index:
		_release_control()
	elif event is InputEventScreenDrag and event.index == _touch_index:
		var local_pos: Vector2 = get_global_transform().affine_inverse() * event.position
		_update_from_position(local_pos)
	elif event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _mouse_active:
		_release_control()

func _update_from_position(position: Vector2) -> void:
	var radius := _get_radius()
	if radius <= 0.0:
		return
	var offset := position - _current_center
	var raw_length := offset.length()
	_knob_offset = offset.limit_length(radius)

	var deadzone := radius * deadzone_ratio
	if raw_length < deadzone:
		movement_changed.emit(Vector2.ZERO)
	else:
		var normalized_mag := clampf((raw_length - deadzone) / maxf(radius - deadzone, 1.0), 0.0, 1.0)
		# Smooth power curve for fine low-speed control
		normalized_mag = pow(normalized_mag, 1.15)
		var dir := offset.normalized() * normalized_mag
		movement_changed.emit(Vector2(dir.x, -dir.y))
	queue_redraw()

func _release_control() -> void:
	_touch_index = -1
	_mouse_active = false
	_active = false
	_knob_offset = Vector2.ZERO
	_current_center = _default_center
	movement_changed.emit(Vector2.ZERO)
	queue_redraw()

func _get_radius() -> float:
	return clampf(minf(size.x, size.y) * 0.35, 45.0, max_joystick_radius)

func _draw() -> void:
	var center := _current_center if _active else (size * 0.5)
	var radius := _get_radius()
	if radius <= 0.0:
		return

	# Base plate
	draw_circle(center, radius, base_color)

	# Active directional arc fill
	if _active and _knob_offset.length() > (radius * deadzone_ratio):
		var angle := _knob_offset.angle()
		var spread := 0.52
		draw_arc(center, radius * 0.72, angle - spread, angle + spread, 24,
			active_fill_color, radius * 0.68, true)

	# Outer ring
	draw_arc(center, radius, 0.0, TAU, 64, ring_color, 2.5, true)

	# Inner deadzone indicator ring
	var deadzone_col := Color(ring_color.r, ring_color.g, ring_color.b, ring_color.a * 0.28)
	draw_arc(center, radius * deadzone_ratio, 0.0, TAU, 24, deadzone_col, 1.0, true)

	# Guide ring
	var inner_ring_col := Color(ring_color.r, ring_color.g, ring_color.b, ring_color.a * 0.38)
	draw_arc(center, radius * 0.55, 0.0, TAU, 48, inner_ring_col, 1.2, true)

	# 4 Cardinal tick marks
	var tick_col := Color(ring_color.r, ring_color.g, ring_color.b, 0.55)
	for i in range(4):
		var tick_angle := i * TAU * 0.25
		var tick_start := center + Vector2(cos(tick_angle), sin(tick_angle)) * (radius * 0.82)
		var tick_end := center + Vector2(cos(tick_angle), sin(tick_angle)) * (radius * 0.96)
		draw_line(tick_start, tick_end, tick_col, 2.0, true)

	# Knob with radial glow
	var knob_radius := radius * 0.33
	var knob_center := center + _knob_offset
	var glow_col := Color(knob_color.r, knob_color.g, knob_color.b, 0.28)
	draw_circle(knob_center, knob_radius * 1.38, glow_col)
	draw_circle(knob_center, knob_radius, knob_color)
	var hi_col := Color(1.0, 1.0, 1.0, 0.25)
	draw_circle(knob_center + Vector2(-knob_radius * 0.2, -knob_radius * 0.25), knob_radius * 0.42, hi_col)

