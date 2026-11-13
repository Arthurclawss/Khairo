class_name AIFighterController
extends FighterController

@export_range(0.1, 10.0, 0.1) var minimum_action_interval: float = 0.7
@export_range(0.1, 10.0, 0.1) var maximum_action_interval: float = 1.3
@export_range(0.0, 1.0, 0.05) var attack_chance: float = 0.75

var _target: Node2D
var _action_timer: float = 0.0
var _next_action_time: float = 1.0
var _block_timer: float = 0.0

func _ready() -> void:
	_schedule_next_action()

func set_target(target: Node2D) -> void:
	_target = target

func sample(delta: float, intent: FighterIntent) -> void:
	intent.clear()

	if _block_timer > 0.0:
		_block_timer -= delta
		intent.guard_held = _block_timer > 0.0
		return

	if not is_instance_valid(_target) or not is_instance_valid(controlled_fighter):
		return

	var distance: float = _target.global_position.x - controlled_fighter.global_position.x
	var attack_range: float = 50.0
	if controlled_fighter.has_method("get_attack_reach"):
		attack_range = controlled_fighter.get_attack_reach()

	if abs(distance) > attack_range:
		intent.movement_axis = sign(distance)
		_action_timer = 0.0
		return

	_action_timer += delta
	if _action_timer < _next_action_time:
		return

	_action_timer = 0.0
	_schedule_next_action()
	if randf() <= attack_chance:
		intent.light_pressed = true
	else:
		_block_timer = randf_range(0.35, 0.80)
		intent.guard_held = true

func _schedule_next_action() -> void:
	_next_action_time = randf_range(minimum_action_interval, maximum_action_interval)
