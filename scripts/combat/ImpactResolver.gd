class_name ImpactResolver
extends Node

signal parry_success(defender: FighterBase)
signal hit_connected(
	attacker: FighterBase,
	defender: FighterBase,
	result: StringName
)

const PARRY_WINDOW: float = 0.12

func resolve_impact(
	attacker: FighterBase,
	defender: FighterBase,
	move: FighterMoveData
) -> StringName:
	if attacker == null or defender == null or move == null or defender.is_defeated():
		return &"invalid"

	var result: StringName
	if defender.is_blocking():
		if defender.get_block_time() <= PARRY_WINDOW:
			defender.resources.reset_recovery_delay()
			parry_success.emit(defender)
			result = &"parry"
		else:
			var guard_was_broken := defender.resources.take_block_damage(move.damage)
			if guard_was_broken:
				defender.enter_guard_break()
				result = &"guard_break"
			else:
				result = &"blocked"
	else:
		defender.resources.take_raw_damage(move.damage)
		if not defender.is_defeated():
			defender.enter_hit_stun(move.hit_stun_duration)
		result = &"hit"

	hit_connected.emit(attacker, defender, result)
	return result
