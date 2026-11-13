class_name FighterMovement
extends Node

var _maximum_speed: float = 200.0
var _acceleration: float = 1400.0
var _deceleration: float = 1800.0

func configure(data: FighterCharacterData) -> void:
	_maximum_speed = data.movement_speed
	_acceleration = data.acceleration
	_deceleration = data.deceleration

func calculate_velocity(
	current_velocity: Vector2,
	movement_axis: float,
	can_move: bool,
	delta: float
) -> Vector2:
	var result := current_velocity
	var desired_speed := 0.0
	if can_move:
		desired_speed = clampf(movement_axis, -1.0, 1.0) * _maximum_speed

	var change_rate := _acceleration if not is_zero_approx(desired_speed) else _deceleration
	result.x = move_toward(result.x, desired_speed, change_rate * delta)
	result.y = 0.0
	return result
