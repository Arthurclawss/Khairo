class_name PlayerFighterController
extends FighterController

@export var move_left_action: StringName = &"move_left"
@export var move_right_action: StringName = &"move_right"
@export var jump_action: StringName = &"jump"
@export var crouch_action: StringName = &"crouch"
@export var light_attack_action: StringName = &"attack"
@export var straight_action: StringName = &"straight"
@export var hook_action: StringName = &"hook"
@export var heavy_attack_action: StringName = &"kick"
@export var clinch_action: StringName = &"clinch"
@export var block_action: StringName = &"block"
@export var technique_actions: Array[StringName] = [
	&"technique_1", &"technique_2", &"technique_3",
]

var _require_jump_release: bool = false
var _jump_lockout_remaining: float = 0.0
var _owner_fighter: CharacterBody2D

func configure_player_two() -> void:
	move_left_action = &"p2_move_left"
	move_right_action = &"p2_move_right"
	jump_action = &"p2_jump"
	crouch_action = &"p2_crouch"
	light_attack_action = &"p2_attack"
	straight_action = &"p2_straight"
	hook_action = &"p2_hook"
	heavy_attack_action = &"p2_kick"
	clinch_action = &"p2_clinch"
	block_action = &"p2_block"
	technique_actions = [&"p2_technique_1", &"p2_technique_2", &"p2_technique_3"]
	_require_jump_release = InputMap.has_action(jump_action) and (Input.is_action_pressed(jump_action) or Input.is_action_just_pressed(jump_action))

func setup(fighter: CharacterBody2D) -> void:
	super.setup(fighter)
	_owner_fighter = fighter
	_jump_lockout_remaining = 0.22
	if InputMap.has_action(jump_action) and (Input.is_action_pressed(jump_action) or Input.is_action_just_pressed(jump_action)):
		_require_jump_release = true

func sample(_delta: float, intent: FighterIntent) -> void:
	intent.clear()
	intent.movement_axis = Input.get_axis(move_left_action, move_right_action)
	if _jump_lockout_remaining > 0.0:
		_jump_lockout_remaining = maxf(0.0, _jump_lockout_remaining - _delta)
	if _require_jump_release:
		if not Input.is_action_pressed(jump_action):
			_require_jump_release = false
		intent.jump_pressed = false
	elif _jump_lockout_remaining > 0.0:
		intent.jump_pressed = false
	else:
		intent.jump_pressed = Input.is_action_just_pressed(jump_action)
	intent.clinch_pressed = Input.is_action_just_pressed(clinch_action)
	intent.crouch_held = Input.is_action_pressed(crouch_action)
	intent.light_pressed = Input.is_action_just_pressed(light_attack_action)
	intent.straight_pressed = Input.is_action_just_pressed(straight_action)
	intent.hook_pressed = Input.is_action_just_pressed(hook_action)
	intent.heavy_pressed = Input.is_action_just_pressed(heavy_attack_action) and _owner_fighter != null and not _owner_fighter.is_grounded()
	intent.guard_held = Input.is_action_pressed(block_action)
	for slot in technique_actions.size():
		if Input.is_action_just_pressed(technique_actions[slot]):
			intent.technique_slot = slot
			break
