class_name PlayerFighterController
extends FighterController

@export var move_left_action: StringName = &"move_left"
@export var move_right_action: StringName = &"move_right"
@export var light_attack_action: StringName = &"attack"
@export var heavy_attack_action: StringName = &"kick"
@export var block_action: StringName = &"block"

func sample(_delta: float, intent: FighterIntent) -> void:
	intent.clear()
	intent.movement_axis = Input.get_axis(move_left_action, move_right_action)
	intent.light_pressed = Input.is_action_just_pressed(light_attack_action)
	intent.heavy_pressed = Input.is_action_just_pressed(heavy_attack_action)
	intent.guard_held = Input.is_action_pressed(block_action)
