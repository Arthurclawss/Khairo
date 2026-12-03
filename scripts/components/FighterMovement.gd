class_name FighterMovement
extends Node

var _maximum_speed: float = 200.0
var _acceleration: float = 1400.0
var _deceleration: float = 1800.0
var _jump_velocity: float = 740.0
var _gravity: float = 1850.0
var _air_control: float = 0.65
var _air_max_horizontal_speed: float = 240.0

func configure(data: FighterCharacterData) -> void:
	var phys_scale := clampf(1.0 / (data.weight_factor * 0.65 + data.height_factor * 0.35), 0.78, 1.32)
	_maximum_speed = data.movement_speed
	_acceleration = data.acceleration
	_deceleration = data.deceleration
	_jump_velocity = data.jump_velocity
	_gravity = data.gravity
	_air_control = clampf(data.air_control * phys_scale, 0.15, 0.70)
	_air_max_horizontal_speed = data.air_max_horizontal_speed * phys_scale

func calculate_velocity(
	current_velocity: Vector2,
	movement_axis: float,
	can_move: bool,
	delta: float,
	is_grounded: bool = true,
	jump_requested: bool = false
) -> Vector2:
	var result := current_velocity
	var clamped_axis := clampf(movement_axis, -1.0, 1.0)

	if is_grounded:
		if jump_requested:
			result.x = clamped_axis * _air_max_horizontal_speed
			result.y = -_jump_velocity
			return result

		var desired_speed := clamped_axis * _maximum_speed if can_move else 0.0
		var change_rate := _acceleration if not is_zero_approx(desired_speed) else _deceleration
		result.x = move_toward(result.x, desired_speed, change_rate * delta)
		result.y = 0.0
		return result

	if can_move and not is_zero_approx(clamped_axis):
		var target_air_speed := clamped_axis * _air_max_horizontal_speed
		result.x = move_toward(result.x, target_air_speed, _acceleration * _air_control * delta)

	result.y += _gravity * delta
	return result
