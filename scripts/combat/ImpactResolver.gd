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
	if attacker == null or defender == null or move == null or attacker.is_defeated() or defender.is_defeated() or move.action_kind == FighterMoveData.ActionKind.FOOTWORK:
		return &"invalid"

	var power := attacker.character_data.power_multiplier if attacker.character_data != null else 1.0
	var dealt_damage := move.damage * power
	var atk_weight := attacker.character_data.weight_factor if attacker.character_data != null else 1.0
	var def_weight := defender.character_data.weight_factor if defender.character_data != null else 1.0
	var weight_push := clampf(atk_weight / maxf(def_weight, 0.5), 0.75, 1.35)

	var result: StringName
	if defender.is_evading():
		result = &"evaded"
	elif move.action_kind == FighterMoveData.ActionKind.GRAB:
		if attacker.clinch == null or not attacker.clinch.can_grab(attacker, defender):
			return &"miss"
		if defender.has_parry_window():
			result = _parry(attacker, defender)
		else:
			attacker.clinch.grab(attacker, defender)
			result = &"grab"
	elif _can_block_move(defender, move):
		if defender.has_parry_window():
			result = _parry(attacker, defender)
		else:
			var guard_was_broken := defender.resources.take_block_damage(dealt_damage, move.guard_stamina_extra)
			if guard_was_broken:
				defender.enter_guard_break()
				result = &"guard_break"
			else:
				result = &"blocked"
	else:
		if move.clean_stamina_damage > 0.0:
			defender.resources.drain_stamina(move.clean_stamina_damage)
		defender.resources.take_raw_damage(dealt_damage)
		if not defender.is_defeated():
			defender.enter_hit_stun(move.hit_stun_duration, true)
			if move.knockback > 0.0:
				defender.receive_push(move.knockback * weight_push * attacker.facing)
		result = &"hit"

	defender.present_impact(result, move.get_impact_kind(not attacker.is_grounded()))
	hit_connected.emit(attacker, defender, result)
	return result

func _parry(attacker: FighterBase, defender: FighterBase) -> StringName:
	defender.resources.reset_recovery_delay()
	attacker.enter_hit_stun(0.35, true)
	parry_success.emit(defender)
	return &"parry"

func _can_block_move(defender: FighterBase, move: FighterMoveData) -> bool:
	if not defender.is_blocking():
		return false
	match move.hit_height:
		FighterMoveData.HitHeight.LOW:
			return defender.is_crouch_blocking()
		FighterMoveData.HitHeight.OVERHEAD:
			return defender.is_standing_blocking()
		_:
			return true
