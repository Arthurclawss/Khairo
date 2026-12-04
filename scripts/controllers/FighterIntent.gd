class_name FighterIntent
extends RefCounted

## Fotografia dos comandos desejados neste tick de física.
## Jogador e IA preenchem exatamente o mesmo contrato.

var movement_axis: float = 0.0
var jump_pressed: bool = false
var crouch_held: bool = false
var guard_held: bool = false
var guard_can_parry: bool = true
var guard_advance: bool = false
var light_pressed: bool = false
var straight_pressed: bool = false
var hook_pressed: bool = false
var heavy_pressed: bool = false
var technique_pressed: bool = false
var technique_slot: int = -1
var dodge_pressed: bool = false
var clinch_pressed: bool = false
var special_pressed: bool = false

func clear() -> void:
	movement_axis = 0.0
	jump_pressed = false
	crouch_held = false
	guard_held = false
	guard_can_parry = true
	guard_advance = false
	light_pressed = false
	straight_pressed = false
	hook_pressed = false
	heavy_pressed = false
	technique_pressed = false
	technique_slot = -1
	dodge_pressed = false
	clinch_pressed = false
	special_pressed = false
