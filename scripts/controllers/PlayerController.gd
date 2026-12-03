class_name PlayerFighterController
extends FighterController

@export var move_left_action: StringName = &"move_left"
@export var move_right_action: StringName = &"move_right"
@export var jump_action: StringName = &"jump"
@export var crouch_action: StringName = &"crouch"
@export var light_attack_action: StringName = &"attack"
@export var heavy_attack_action: StringName = &"kick"
@export var block_action: StringName = &"block"
@export var technique_actions: Array[StringName] = [
	&"technique_1", &"technique_2", &"technique_3",
]

func sample(_delta: float, intent: FighterIntent) -> void:
	intent.clear()
	intent.movement_axis = Input.get_axis(move_left_action, move_right_action)
	intent.jump_pressed = Input.is_action_just_pressed(jump_action)
	intent.clinch_pressed = Input.is_action_just_pressed(&"clinch")
	intent.crouch_held = Input.is_action_pressed(crouch_action)
	intent.light_pressed = Input.is_action_just_pressed(light_attack_action)
	intent.straight_pressed = Input.is_action_just_pressed(&"straight")
	intent.hook_pressed = Input.is_action_just_pressed(&"hook")
	intent.heavy_pressed = Input.is_action_just_pressed(heavy_attack_action)
	intent.guard_held = Input.is_action_pressed(block_action)
	var fighter := controlled_fighter as FighterBase
	if fighter.technique_loadout.size() > 3 and Input.is_action_just_pressed(&"technique_page"):
		fighter.technique_page = (fighter.technique_page + 1) % ceili(fighter.technique_loadout.size() / 3.0)
	for slot in technique_actions.size():
		if Input.is_action_just_pressed(technique_actions[slot]):
			intent.technique_slot = fighter.technique_page * 3 + slot
			break
