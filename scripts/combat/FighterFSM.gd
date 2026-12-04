class_name FighterFSM
extends Node

## Estados mecânicos compartilhados por todos os lutadores.
## Idle e caminhada usam NEUTRAL; a apresentação escolhe a animação pela velocidade.

signal state_changed(old_state: State, new_state: State)

enum State {
	NEUTRAL,
	CROUCHING,
	BLOCKING,
	CROUCH_BLOCKING,
	JUMP_SQUAT,
	AIRBORNE,
	LANDING,
	ATTACK_STARTUP,
	ATTACK_ACTIVE,
	ATTACK_RECOVERY,
	HIT_STUN,
	DODGE,
	KNOCKDOWN,
	DEFEATED,
	CLINCH_HOLD,
	CLINCH_HELD,
	CLINCH_KNEE,
	CLINCH_EXIT,
}

var current_state: State = State.NEUTRAL

func request_state(new_state: State) -> bool:
	if new_state == current_state or not can_enter(new_state):
		return false
	_change_state(new_state)
	return true

func can_enter(new_state: State) -> bool:
	if current_state == State.DEFEATED:
		return false
	if new_state in [State.DEFEATED, State.HIT_STUN, State.KNOCKDOWN]:
		return true

	match current_state:
		State.CLINCH_HOLD:
			return new_state in [State.CLINCH_HELD, State.CLINCH_KNEE, State.CLINCH_EXIT, State.NEUTRAL]
		State.CLINCH_HELD:
			return new_state in [State.CLINCH_KNEE, State.CLINCH_EXIT, State.NEUTRAL]
		State.CLINCH_KNEE:
			return new_state in [State.CLINCH_EXIT, State.NEUTRAL]
		State.CLINCH_EXIT:
			return new_state == State.NEUTRAL
		State.NEUTRAL:
			return new_state in [
				State.CROUCHING,
				State.BLOCKING,
				State.CROUCH_BLOCKING,
				State.JUMP_SQUAT,
				State.AIRBORNE,
				State.ATTACK_STARTUP,
				State.DODGE,
			]
		State.CROUCHING:
			return new_state in [
				State.NEUTRAL,
				State.BLOCKING,
				State.CROUCH_BLOCKING,
				State.JUMP_SQUAT,
				State.AIRBORNE,
				State.ATTACK_STARTUP,
			]
		State.BLOCKING:
			return new_state in [State.NEUTRAL, State.CROUCH_BLOCKING, State.CROUCHING]
		State.CROUCH_BLOCKING:
			return new_state in [State.CROUCHING, State.NEUTRAL, State.BLOCKING]
		State.JUMP_SQUAT:
			return new_state in [State.AIRBORNE, State.NEUTRAL]
		State.AIRBORNE:
			return new_state in [State.LANDING, State.NEUTRAL, State.CROUCHING, State.ATTACK_STARTUP]
		State.LANDING:
			return new_state in [
				State.NEUTRAL,
				State.CROUCHING,
				State.BLOCKING,
				State.CROUCH_BLOCKING,
				State.JUMP_SQUAT,
				State.ATTACK_STARTUP,
			]
		State.ATTACK_STARTUP:
			return new_state == State.ATTACK_ACTIVE
		State.ATTACK_ACTIVE:
			return new_state in [State.ATTACK_RECOVERY, State.ATTACK_STARTUP]
		State.ATTACK_RECOVERY:
			return new_state in [State.NEUTRAL, State.CROUCHING, State.AIRBORNE, State.LANDING]
		State.HIT_STUN:
			return new_state in [State.NEUTRAL, State.AIRBORNE, State.KNOCKDOWN]
		State.DODGE:
			return new_state == State.NEUTRAL
		State.KNOCKDOWN:
			return new_state == State.NEUTRAL
	return false

func is_attacking() -> bool:
	return current_state in [
		State.ATTACK_STARTUP,
		State.ATTACK_ACTIVE,
		State.ATTACK_RECOVERY,
	]

func enter_clinch(holding: bool) -> void:
	if current_state != State.DEFEATED:
		_change_state(State.CLINCH_HOLD if holding else State.CLINCH_HELD)

func in_clinch() -> bool:
	return current_state in [State.CLINCH_HOLD, State.CLINCH_HELD, State.CLINCH_KNEE]

func can_accept_commands() -> bool:
	return current_state in [
		State.NEUTRAL,
		State.CROUCHING,
		State.BLOCKING,
		State.CROUCH_BLOCKING,
		State.JUMP_SQUAT,
		State.AIRBORNE,
		State.LANDING,
	]

func is_blocking() -> bool:
	return current_state in [State.BLOCKING, State.CROUCH_BLOCKING]

func is_crouching() -> bool:
	return current_state in [State.CROUCHING, State.CROUCH_BLOCKING]

func cancel_to_neutral() -> void:
	if current_state != State.DEFEATED and current_state != State.NEUTRAL:
		_change_state(State.NEUTRAL)

func enter_defeated() -> void:
	if current_state != State.DEFEATED:
		_change_state(State.DEFEATED)

func reset_for_round() -> void:
	if current_state != State.NEUTRAL:
		_change_state(State.NEUTRAL)

func _change_state(new_state: State) -> void:
	var old_state := current_state
	current_state = new_state
	state_changed.emit(old_state, new_state)
