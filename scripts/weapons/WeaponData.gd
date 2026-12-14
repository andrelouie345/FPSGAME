extends Resource

@export var weapon_id: StringName
@export var display_name := ""
@export_range(1, 100, 1) var magazine_size := 30
@export_range(0, 500, 1) var reserve_ammo := 90
@export_range(1.0, 200.0, 1.0) var damage := 30.0
@export_range(1.0, 30.0, 0.5) var rate_of_fire := 10.0
@export_range(0.0, 0.1, 0.001) var spread_radians := 0.01
@export_range(0.0, 0.1, 0.001) var recoil_pitch := 0.02
@export_range(0.0, 0.05, 0.001) var recoil_yaw := 0.004
@export_range(0.1, 5.0, 0.05) var reload_duration := 1.6
@export_range(40.0, 75.0, 1.0) var aim_fov := 58.0
@export var receiver_color := Color(0.12, 0.14, 0.15, 1.0)
@export var furniture_color := Color(0.23, 0.2, 0.15, 1.0)
@export var grip_color := Color(0.08, 0.09, 0.09, 1.0)
