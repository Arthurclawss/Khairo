class_name FighterPresentation
extends Node2D

## Contrato visual de um lutador.
## A apresentação observa a simulação, mas nunca altera combate, colisões ou estados.

var character_data: FighterCharacterData

func configure(data: FighterCharacterData) -> void:
	character_data = data

func present(
	_delta: float,
	_state: FighterFSM.State,
	_velocity: Vector2,
	_phase_progress: float,
	_move: FighterMoveData
) -> void:
	pass
