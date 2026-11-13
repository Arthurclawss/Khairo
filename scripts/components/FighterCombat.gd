class_name FighterCombat
extends Node

signal move_started(move: FighterMoveData)
signal phase_changed(phase: Phase, move: FighterMoveData)
signal move_finished(move: FighterMoveData)

enum Phase {
	NONE,
	STARTUP,
	ACTIVE,
	RECOVERY,
}

var current_move: FighterMoveData
var current_phase: Phase = Phase.NONE
var attack_id: int = 0
var _phase_time: float = 0.0

func try_start(move: FighterMoveData, resources: FighterResources) -> bool:
	if move == null or current_phase != Phase.NONE:
		return false
	if not resources.consume_stamina(move.stamina_cost):
		return false

	current_move = move
	current_phase = Phase.STARTUP
	_phase_time = 0.0
	attack_id += 1
	move_started.emit(current_move)
	phase_changed.emit(current_phase, current_move)
	return true

func physics_step(delta: float) -> void:
	if current_phase == Phase.NONE or current_move == null:
		return

	_phase_time += delta
	match current_phase:
		Phase.STARTUP:
			if _phase_time >= current_move.startup_duration:
				_advance_to(Phase.ACTIVE)
		Phase.ACTIVE:
			if _phase_time >= current_move.active_duration:
				_advance_to(Phase.RECOVERY)
		Phase.RECOVERY:
			if _phase_time >= current_move.recovery_duration:
				_finish_move()

func cancel() -> void:
	if current_phase == Phase.NONE:
		return
	var cancelled_move := current_move
	current_move = null
	current_phase = Phase.NONE
	_phase_time = 0.0
	move_finished.emit(cancelled_move)

func is_attacking() -> bool:
	return current_phase != Phase.NONE

func get_phase_progress() -> float:
	if current_move == null or current_phase == Phase.NONE:
		return 0.0
	var duration := 0.0
	match current_phase:
		Phase.STARTUP:
			duration = current_move.startup_duration
		Phase.ACTIVE:
			duration = current_move.active_duration
		Phase.RECOVERY:
			duration = current_move.recovery_duration
	if duration <= 0.0:
		return 1.0
	return clampf(_phase_time / duration, 0.0, 1.0)

func _advance_to(next_phase: Phase) -> void:
	_phase_time = 0.0
	current_phase = next_phase
	phase_changed.emit(current_phase, current_move)

func _finish_move() -> void:
	var finished_move := current_move
	current_move = null
	current_phase = Phase.NONE
	_phase_time = 0.0
	move_finished.emit(finished_move)
