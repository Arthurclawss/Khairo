class_name FighterController
extends Node

## Interface comum entre entrada humana e IA.
## FighterBase consome somente estes comandos e não consulta Input diretamente.

var controlled_fighter: CharacterBody2D

func setup(fighter: CharacterBody2D) -> void:
	controlled_fighter = fighter

func set_target(_target: Node2D) -> void:
	pass

func reset_for_round(target: Node2D) -> void:
	set_target(target)

func sample(_delta: float, intent: FighterIntent) -> void:
	intent.clear()
