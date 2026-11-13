class_name FighterIntent
extends RefCounted

## Fotografia dos comandos desejados neste tick de física.
## Jogador e IA preenchem exatamente o mesmo contrato.

var movement_axis: float = 0.0
var guard_held: bool = false
var light_pressed: bool = false
var heavy_pressed: bool = false
var technique_pressed: bool = false
var dodge_pressed: bool = false

func clear() -> void:
	movement_axis = 0.0
	guard_held = false
	light_pressed = false
	heavy_pressed = false
	technique_pressed = false
	dodge_pressed = false
