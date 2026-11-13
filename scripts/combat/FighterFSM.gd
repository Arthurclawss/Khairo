class_name FighterFSM
extends Node

## Estados mecânicos compartilhados por todos os lutadores.
## Idle e caminhada usam NEUTRAL; a apresentação escolhe a animação pela velocidade.

signal state_changed(old_state: State, new_state: State)

enum State {
	NEUTRAL,
	BLOCKING,
	ATTACK_STARTUP,
	ATTACK_ACTIVE,
	ATTACK_RECOVERY,
	HIT_STUN,
	DODGE,
	KNOCKDOWN,
	DEFEATED,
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
		State.NEUTRAL:
			return new_state in [State.BLOCKING, State.ATTACK_STARTUP, State.DODGE]
		State.BLOCKING:
			return new_state == State.NEUTRAL
		State.ATTACK_STARTUP:
			return new_state == State.ATTACK_ACTIVE
		State.ATTACK_ACTIVE:
			return new_state == State.ATTACK_RECOVERY
		State.ATTACK_RECOVERY:
			return new_state == State.NEUTRAL
		State.HIT_STUN:
			return new_state in [State.NEUTRAL, State.KNOCKDOWN]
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

func can_accept_commands() -> bool:
	return current_state in [State.NEUTRAL, State.BLOCKING]

func is_blocking() -> bool:
	return current_state == State.BLOCKING

func enter_defeated() -> void:
	if current_state != State.DEFEATED:
		_change_state(State.DEFEATED)

func _change_state(new_state: State) -> void:
	var old_state := current_state
	current_state = new_state
	state_changed.emit(old_state, new_state)
