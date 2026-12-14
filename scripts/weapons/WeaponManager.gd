extends Node3D

signal weapon_state_changed(display_name: String, magazine_ammo: int, reserve_ammo: int, magazine_size: int)
signal reload_state_changed(reloading: bool, available: bool)
signal shot_requested(spread_radians: float, damage: float)
signal recoil_requested(pitch: float, yaw: float)

const WEAPON_BASE_SCRIPT := preload("res://scripts/weapons/WeaponBase.gd")

@export var weapon_data: Array[Resource] = []

var _weapons: Array = []
var _active_weapon
var _active_index := 0
var _aiming := false
var _weapon_switch_enabled := true
var _build_view_models := true

func _ready() -> void:
	if weapon_data.is_empty():
		push_error("WeaponManager requires at least one WeaponData resource.")
		return
	var player_controller := get_parent().get_parent()
	if player_controller != null:
		_build_view_models = bool(player_controller.get("is_local_player"))

	for index in range(weapon_data.size()):
		var weapon = WEAPON_BASE_SCRIPT.new()
		weapon.data = weapon_data[index]
		weapon.visuals_enabled = _build_view_models
		weapon.set_physics_process(_build_view_models)
		weapon.visible = index == 0
		weapon.shot_requested.connect(_on_shot_requested.bind(weapon))
		weapon.ammunition_changed.connect(_on_ammunition_changed.bind(weapon))
		weapon.recoil_requested.connect(_on_recoil_requested.bind(weapon))
		weapon.reload_finished.connect(_on_reload_finished.bind(weapon))
		add_child(weapon)
		_weapons.append(weapon)

	_active_weapon = _weapons[0]
	publish_state()

func set_trigger_held(held: bool) -> void:
	if _active_weapon != null:
		_active_weapon.set_trigger_held(held)

func fire_once() -> void:
	if _active_weapon != null:
		_active_weapon.request_single_shot()

func reload() -> bool:
	if _active_weapon == null:
		return false
	var started: bool = _active_weapon.reload()
	_emit_reload_state()
	return started

func set_total_ammunition(total_rounds: int) -> void:
	if _active_weapon == null:
		push_error("Cannot configure ammunition before WeaponManager is ready.")
		return
	var magazine_size := int(_active_weapon.data.get("magazine_size"))
	var bounded_total := maxi(total_rounds, 0)
	var magazine_rounds := mini(bounded_total, magazine_size)
	_active_weapon.set_ammunition(magazine_rounds, bounded_total - magazine_rounds)

func get_total_ammunition() -> int:
	if _active_weapon == null:
		return 0
	return _active_weapon.magazine_ammo + _active_weapon.reserve_ammo

func set_weapon_switch_enabled(enabled: bool) -> void:
	_weapon_switch_enabled = enabled

func set_combat_enabled(enabled: bool) -> void:
	for weapon in _weapons:
		weapon.set_physics_process(enabled and _build_view_models)
	if not enabled:
		set_trigger_held(false)

func switch_next() -> void:
	if not _weapon_switch_enabled or _weapons.size() < 2 or _active_weapon.is_reloading:
		return
	_active_weapon.set_trigger_held(false)
	_active_weapon.set_aiming(false)
	_aiming = false
	_active_weapon.visible = false
	_active_index = (_active_index + 1) % _weapons.size()
	_active_weapon = _weapons[_active_index]
	_active_weapon.visible = true
	publish_state()

func set_aiming(enabled: bool) -> void:
	_aiming = enabled
	if _active_weapon != null:
		_active_weapon.set_aiming(enabled)

func is_aiming() -> bool:
	return _aiming

func publish_state() -> void:
	if _active_weapon == null:
		return
	weapon_state_changed.emit(
		_active_weapon.display_name,
		_active_weapon.magazine_ammo,
		_active_weapon.reserve_ammo,
		int(_active_weapon.data.get("magazine_size"))
	)
	_emit_reload_state()

func _on_shot_requested(spread_radians: float, damage: float, source) -> void:
	if source == _active_weapon:
		shot_requested.emit(spread_radians, damage)

func _on_ammunition_changed(_magazine_ammo: int, _reserve_ammo: int, _magazine_size: int, source) -> void:
	if source == _active_weapon:
		publish_state()
		_emit_reload_state()

func _on_reload_finished(source) -> void:
	if source == _active_weapon:
		_emit_reload_state()

func _emit_reload_state() -> void:
	if _active_weapon == null:
		reload_state_changed.emit(false, false)
		return
	var capacity := int(_active_weapon.data.get("magazine_size"))
	var available: bool = (
		not _active_weapon.is_reloading
		and _active_weapon.magazine_ammo < capacity
		and _active_weapon.reserve_ammo > 0
	)
	reload_state_changed.emit(_active_weapon.is_reloading, available)

func _on_recoil_requested(pitch: float, yaw: float, source) -> void:
	if source == _active_weapon:
		recoil_requested.emit(pitch, yaw)
