class_name AIFighterController
extends FighterController

enum Action { WAIT, ADVANCE, RETREAT, GUARD, LIGHT, HEAVY, TECHNIQUE_1, TECHNIQUE_2, TECHNIQUE_3 }

const POLICY_VERSION := 1
const POLICY_INPUTS := 13
const DODGE_READ_WINDOW := 0.105

@export_range(0.1, 10.0, 0.1) var minimum_action_interval: float = 0.7
@export_range(0.1, 10.0, 0.1) var maximum_action_interval: float = 1.3
@export_range(0.0, 1.0, 0.05) var attack_chance: float = 0.75

var _target: Node2D
var _action_timer: float = 0.0
var _next_action_time: float = 1.0
var _block_timer: float = 0.0
var _fighter: FighterBase
var _profile: RivalAIProfile
var _policy: RivalPolicy
var _history: Array[PackedFloat32Array] = []
var _observed := PackedFloat32Array()
var _decision_time: float = 0.0
var _held_action: int = Action.WAIT
var _sequence: int = 0
var _external_action: int = -1
var _external_pending: bool = false
var _checked_attack_id: int = -1
var _dodge_attack_id: int = -1
var _dodge_cooldown: float = 0.0
var _pending_air_attack: bool = false
var _combo_step: int = 0

func setup(fighter: CharacterBody2D) -> void:
	super.setup(fighter)
	_fighter = fighter as FighterBase
	_profile = _fighter.character_data.ai_profile
	if _profile == null or _profile.policy == null:
		return
	if _profile.policy.is_compatible(POLICY_VERSION, POLICY_INPUTS, Action.size()):
		_policy = _profile.policy
	else:
		push_warning("Política incompatível para %s. Usando o perfil por regras." % _fighter.character_data.display_name)

func _ready() -> void:
	_schedule_next_action()

func set_target(target: Node2D) -> void:
	_target = target
	_history.clear()
	_observed.clear()
	_checked_attack_id = -1
	_dodge_attack_id = -1

func sample(delta: float, intent: FighterIntent) -> void:
	intent.clear()
	if not is_instance_valid(_target) or not is_instance_valid(_fighter):
		return
	if _fighter.fsm.in_clinch() and _external_action < 0:
		var tier := _effective_tier()
		_decision_time -= delta
		var press_interval := lerpf(0.22, 0.11, float(tier - 1) / 5.0)
		if _decision_time <= 0.0 and _fighter.clinch != null and _fighter.clinch.elapsed >= 0.14:
			_decision_time = press_interval
			intent.clinch_pressed = true
			for slot in _fighter.technique_loadout.size():
				var technique := _fighter.get_technique(slot)
				if technique != null and technique.clinch_compatible:
					intent.technique_slot = slot
					break
		return
	if _profile == null and _external_action < 0:
		_sample_training_opponent(delta, intent)
		return

	var target := _target as FighterBase
	_sample_visible_state(target, delta)
	var legal := _legal_actions(_policy == null and _external_action < 0)
	if _external_action >= 0:
		if _external_action in legal:
			_apply_action(_external_action, intent, _external_pending)
		_external_pending = false
		return

	if _consider_dodge(target, delta, intent):
		return

	if _policy == null and _fighter.fsm.current_state == FighterFSM.State.AIRBORNE:
		if _pending_air_attack and absf(target.global_position.x - _fighter.global_position.x) < 120.0:
			intent.heavy_pressed = randf() < 0.7
			intent.light_pressed = not intent.heavy_pressed
			_pending_air_attack = false
		return

	if _policy == null and _fighter.fsm.current_state == FighterFSM.State.CROUCHING:
		intent.crouch_held = _fighter.is_grounded()
		intent.light_pressed = true
		return

	_decision_time -= delta
	if _decision_time > 0.0:
		if _held_action in legal:
			_apply_action(_held_action, intent, false)
		return

	_decision_time = _profile.decision_interval
	var spacing := absf(_observed[0])
	var inside_preferred_range := spacing >= _profile.preferred_distance.x and spacing <= _profile.preferred_distance.y
	var seeks_clinch := _profile.style == RivalAIProfile.Style.CLINCH
	var is_ranger := _profile.style == RivalAIProfile.Style.RANGE
	if _external_action < 0 and _policy == null and (seeks_clinch or (not is_ranger and _fighter.character_data.full_muay_thai and inside_preferred_range)) and _fighter.clinch != null:
		var grab_chance := 0.48 if seeks_clinch else (0.04 + 0.02 * float(_effective_tier() - 1))
		if _fighter.fsm.current_state == FighterFSM.State.NEUTRAL and _fighter.clinch.can_grab(_fighter, target) and randf() < grab_chance:
			intent.clinch_pressed = true
			return
	if _policy == null and _try_tactical_read(target, legal, intent):
		return
	if _policy == null and not is_ranger and _fighter.character_data.full_muay_thai and inside_preferred_range and Action.LIGHT in legal and randf() < 0.07:
		if randf() < 0.4:
			intent.jump_pressed = true
			_pending_air_attack = true
		else:
			intent.crouch_held = true
		return
	var chosen := _policy.choose(_observation(), legal) if _policy != null else -1
	var used_policy := chosen >= 0
	if chosen < 0:
		chosen = _choose_by_style(legal)
	_held_action = chosen
	_apply_action(chosen, intent, true)
	if used_policy:
		return
	var move := _move_for_action(chosen)
	if move != null:
		_sequence += 1
		if _sequence >= _profile.sequence_limit:
			_held_action = Action.WAIT
			_decision_time = move.startup_duration + move.active_duration + move.recovery_duration + _profile.sequence_pause
			_sequence = 0
	elif chosen == Action.RETREAT or chosen == Action.GUARD:
		_sequence = 0

func _consider_dodge(target: FighterBase, delta: float, intent: FighterIntent) -> bool:
	if _policy != null or _profile.dodge_chance <= 0.0:
		return false
	_dodge_cooldown = maxf(0.0, _dodge_cooldown - delta)
	if target.combat.current_phase != FighterCombat.Phase.STARTUP or not _fighter.can_dodge():
		return false

	var move := target.combat.current_move
	if move.action_kind == FighterMoveData.ActionKind.FOOTWORK:
		return false
	var startup := target.combat.startup_time()
	var time_elapsed := target.combat.get_phase_progress() * startup
	if time_elapsed < _profile.dodge_reaction_time:
		return false
	var time_until_contact := startup - time_elapsed
	if time_until_contact < FighterBase.DODGE_SAFE_START:
		return false

	var spacing := _fighter.global_position.x - target.global_position.x
	if absf(spacing) > target.get_move_reach(move) + 5.0 or signf(spacing) != float(target.facing):
		return false

	var attack_id := target.combat.attack_id
	if attack_id != _checked_attack_id:
		_checked_attack_id = attack_id
		if _dodge_cooldown <= 0.0 and randf() <= _profile.dodge_chance:
			_dodge_attack_id = attack_id
	if _dodge_attack_id != attack_id:
		return false
	if time_until_contact <= DODGE_READ_WINDOW:
		intent.dodge_pressed = true
		_dodge_cooldown = _profile.dodge_interval
		_dodge_attack_id = -1
		_held_action = Action.WAIT
		_sequence = 0
	return true

func set_external_action(action: int) -> void:
	_external_action = action if action >= Action.WAIT and action < Action.size() else Action.WAIT
	_external_pending = true

func get_policy_state() -> Dictionary:
	if _observed.is_empty() and is_instance_valid(_target):
		_observed = _target_state(_target as FighterBase)
	var legal := _legal_actions()
	return {
		"version": POLICY_VERSION,
		"observation": _observation(),
		"legal_actions": legal,
		"rule_action": _choose_by_style(legal) if _profile != null and not _observed.is_empty() else Action.WAIT,
	}

func _sample_visible_state(target: FighterBase, delta: float) -> void:
	var delay := _profile.reaction_delay if _profile != null else 0.0
	var history_size := ceili(delay / maxf(delta, 0.001)) + 1
	_history.append(_target_state(target))
	while _history.size() > history_size:
		_history.pop_front()
	_observed = _history[0]

func _target_state(target: FighterBase) -> PackedFloat32Array:
	var horizontal := target.global_position.x - _fighter.global_position.x
	return PackedFloat32Array([
		horizontal,
		target.velocity.x * signf(horizontal),
		target.global_position.y - _fighter.global_position.y,
		target.resources.current_health / target.resources.max_health,
		target.resources.current_stamina / target.resources.max_stamina,
		float(target.combat.current_phase),
		float(target.is_blocking()),
	])

func _observation() -> PackedFloat32Array:
	if _observed.is_empty():
		return PackedFloat32Array()
	var bounds := _fighter.combat_bounds
	var width := bounds.y - bounds.x if _fighter.has_combat_bounds() else 1000.0
	var wall_clearance := (
		minf(_fighter.global_position.x - bounds.x, bounds.y - _fighter.global_position.x)
		if _fighter.has_combat_bounds() else width * 0.5
	)
	return PackedFloat32Array([
		clampf(absf(_observed[0]) / width, 0.0, 1.0),
		clampf(_observed[1] / 300.0, -1.0, 1.0),
		clampf(_observed[2] / 250.0, -1.0, 1.0),
		_fighter.resources.current_health / _fighter.resources.max_health,
		_fighter.resources.current_stamina / _fighter.resources.max_stamina,
		_observed[3],
		_observed[4],
		float(_fighter.combat.current_phase) / 3.0,
		_observed[5] / 3.0,
		_observed[6],
		clampf(wall_clearance * 2.0 / width, 0.0, 1.0),
		float(_fighter.is_grounded()),
		float(_fighter.is_blocking()),
	])

func _legal_actions(full_repertoire := false) -> PackedInt32Array:
	var actions := PackedInt32Array([Action.WAIT])
	if _fighter.is_defeated() or not _fighter.is_grounded():
		return actions
	if _fighter.fsm.current_state == FighterFSM.State.BLOCKING:
		actions.append(Action.GUARD)
		return actions
	if _fighter.fsm.current_state != FighterFSM.State.NEUTRAL:
		return actions
	actions.append_array(PackedInt32Array([Action.ADVANCE, Action.RETREAT, Action.GUARD]))
	var end := Action.TECHNIQUE_1 + _fighter.technique_loadout.size() if full_repertoire else Action.size()
	for action in range(Action.LIGHT, end):
		var move := _move_for_action(action)
		if not _fighter.combat.can_start(move, _fighter.resources):
			continue
		var closing_distance := clampf(-_observed[1] * move.startup_duration, 0.0, 40.0)
		if move.action_kind == FighterMoveData.ActionKind.FOOTWORK or absf(_observed[0]) <= _fighter.get_move_reach(move) + move.step_distance + closing_distance + 8.0:
			actions.append(action)
	return actions

func _effective_tier() -> int:
	return clampi(_profile.difficulty_tier if _profile != null else 1, 1, 6)

func _try_tactical_read(target: FighterBase, legal: PackedInt32Array, intent: FighterIntent) -> bool:
	if target == null or _profile == null or _fighter.fsm.current_state != FighterFSM.State.NEUTRAL:
		return false
	var tier := _effective_tier()
	var distance := absf(_observed[0])
	var stamina_ratio := _fighter.resources.current_stamina / maxf(_fighter.resources.max_stamina, 1.0)
	var target_phase := int(_observed[5])
	var exposed := target_phase == FighterCombat.Phase.RECOVERY
	var is_heavy := _fighter.character_data.weight_factor >= 1.2
	var is_light := _fighter.character_data.weight_factor <= 0.92

	# 0. Light/agile zoners jump out of corner pressure to switch sides
	if is_light and _profile.style == RivalAIProfile.Style.RANGE and _fighter.has_combat_bounds():
		var wall_clearance := minf(_fighter.global_position.x - _fighter.combat_bounds.x, _fighter.combat_bounds.y - _fighter.global_position.x)
		if wall_clearance < 55.0 and distance < 105.0 and tier >= 2 and randf() < 0.45:
			intent.jump_pressed = true
			intent.movement_axis = signf(_observed[0])
			_pending_air_attack = true
			return true

	# 0b. Heavy tanks and Muay Khao (Odrak) actively seek and exploit clinch leverage
	var is_clinch_style := _profile.style == RivalAIProfile.Style.CLINCH
	if (is_heavy or is_clinch_style) and _fighter.clinch != null:
		if _fighter.clinch.can_grab(_fighter, target):
			var clinch_prob := (0.42 + 0.08 * float(tier - 1)) if is_clinch_style else (0.16 + 0.04 * float(tier - 1))
			if randf() < clinch_prob:
				intent.clinch_pressed = true
				return true
		elif is_clinch_style and _fighter.clinch.can_attempt() and distance <= _fighter.clinch.grab_reach(_fighter) + 34.0 and randf() < 0.35:
			_held_action = Action.ADVANCE
			_apply_action(Action.ADVANCE, intent, false)
			return true

	# 1. Anti-air guard/check when opponent jumps in close
	if not target.is_grounded() and distance < 135.0 and tier >= 2:
		if randf() < (0.35 + 0.10 * float(tier - 1)):
			if Action.HEAVY in legal and distance <= _fighter.get_move_reach(_fighter.character_data.heavy_attack) + 8.0 and randf() < 0.45:
				intent.heavy_pressed = true
			else:
				_held_action = Action.GUARD
				intent.guard_held = true
			return true

	# 1b. Active guard against incoming attacks (heavy tanks guard more reliably)
	if target_phase in [FighterCombat.Phase.STARTUP, FighterCombat.Phase.ACTIVE] and distance <= _profile.preferred_distance.y + 28.0:
		var guard_prob := (0.14 + 0.12 * float(tier - 1)) + (0.16 if is_heavy else 0.0)
		if randf() < guard_prob:
			_held_action = Action.GUARD
			intent.guard_held = true
			if target.is_crouching() and tier >= 3:
				intent.crouch_held = true
			return true

	# 2. Stamina conservation: back off or guard briefly when depleted
	if stamina_ratio < 0.22 and tier >= 2 and distance <= _profile.preferred_distance.y + 18.0:
		if Action.RETREAT in legal and randf() < 0.55:
			_held_action = Action.RETREAT
			_apply_action(Action.RETREAT, intent, false)
			return true
		if Action.GUARD in legal:
			_held_action = Action.GUARD
			intent.guard_held = true
			return true

	# 3. Mixups against a blocking opponent (low sweep vs standing block, overhead jump vs crouch block)
	if target.is_blocking() and distance <= _profile.preferred_distance.y + 6.0 and tier >= 2:
		var mixup_chance := 0.24 + 0.10 * float(tier - 2)
		if randf() < mixup_chance:
			if target.is_crouching() and tier >= 3 and _fighter.character_data.full_muay_thai:
				intent.jump_pressed = true
				_pending_air_attack = true
				return true
			elif not target.is_crouching():
				intent.crouch_held = true
				return true

	# 4. Immediate whiff/recovery punish for higher tiers
	if exposed and tier >= 2 and randf() < (0.30 + 0.15 * float(tier - 2)):
		for action in [Action.TECHNIQUE_1, Action.TECHNIQUE_2, Action.TECHNIQUE_3, Action.HEAVY, Action.LIGHT]:
			if action in legal:
				var move := _move_for_action(action)
				if move != null and move.action_kind == FighterMoveData.ActionKind.STRIKE and distance <= _fighter.get_move_reach(move) + move.step_distance:
					_held_action = action
					_apply_action(action, intent, true)
					return true
	return false

func _choose_by_style(legal: PackedInt32Array) -> int:
	if Action.ADVANCE not in legal:
		var keep_guard := _held_action == Action.GUARD and Action.GUARD in legal and randf() < 0.35
		return Action.GUARD if keep_guard else Action.WAIT

	var distance := absf(_observed[0])
	var target_phase := int(_observed[5])
	var target_attacking := target_phase in [FighterCombat.Phase.STARTUP, FighterCombat.Phase.ACTIVE]
	var exposed := target_phase == FighterCombat.Phase.RECOVERY
	var retreat_clearance := (
		_fighter.global_position.x - _fighter.combat_bounds.x if _observed[0] > 0.0
		else _fighter.combat_bounds.y - _fighter.global_position.x
	)
	var can_retreat := not _fighter.has_combat_bounds() or retreat_clearance > 14.0
	for action in legal:
		var step := _move_for_action(action)
		if step != null and step.action_kind == FighterMoveData.ActionKind.FOOTWORK:
			var useful := (step.step_distance > 0.0 and distance > _profile.preferred_distance.y + 12 and distance < 200) or (step.step_distance < 0 and can_retreat and target_attacking)
			var preference := 0.5 if step in _fighter.character_data.rival_techniques else 0.08
			if useful and randf() < preference:
				return action
	if _profile.style == RivalAIProfile.Style.RANGE and distance < _profile.preferred_distance.x and can_retreat:
		return Action.RETREAT
	if target_attacking and distance <= _profile.preferred_distance.y:
		if _profile.style in [RivalAIProfile.Style.AMBUSH, RivalAIProfile.Style.COUNTER]:
			return Action.GUARD
	if distance > _profile.preferred_distance.y:
		return Action.ADVANCE
	if _profile.style == RivalAIProfile.Style.CLINCH and _fighter.clinch != null and _fighter.clinch.can_attempt():
		if distance > _fighter.clinch.grab_reach(_fighter) and randf() < 0.6:
			return Action.ADVANCE

	var in_range := PackedInt32Array()
	for action in legal:
		var move := _move_for_action(action)
		if move != null and move.action_kind == FighterMoveData.ActionKind.STRIKE and distance <= _fighter.get_move_reach(move) + move.step_distance:
			in_range.append(action)
	if in_range.is_empty():
		if _profile.style == RivalAIProfile.Style.RANGE:
			if distance < _profile.preferred_distance.y - 12.0 and can_retreat:
				return Action.RETREAT
			return Action.WAIT
		return Action.ADVANCE if _fighter.resources.current_stamina > 20.0 else Action.WAIT
	if _profile.style == RivalAIProfile.Style.COUNTER and not exposed and randf() < 0.73:
		return Action.WAIT
	if _profile.style == RivalAIProfile.Style.AMBUSH and not exposed and _observed[1] > -10.0 and randf() < 0.55:
		return Action.WAIT
	if randf() <= _profile.signature_preference:
		var techniques: Array[int] = []
		for action in in_range:
			if action >= Action.TECHNIQUE_1:
				techniques.append(action)
				var native_move := _move_for_action(action)
				if native_move == _fighter.character_data.signature_move:
					for extra_weight in 9:
						techniques.append(action)
				elif native_move in _fighter.character_data.rival_techniques or native_move == _fighter.character_data.technique:
					for extra_weight in 6:
						techniques.append(action)
		if not techniques.is_empty():
			return techniques.pick_random()
	if Action.HEAVY in in_range and randf() <= _profile.heavy_preference:
		return Action.HEAVY
	if Action.LIGHT in in_range:
		return Action.LIGHT
	return in_range[0]

func _move_for_action(action: int) -> FighterMoveData:
	match action:
		Action.LIGHT:
			return _fighter.character_data.light_attack
		Action.HEAVY:
			return _fighter.character_data.heavy_attack
		_ when action >= Action.TECHNIQUE_1:
			return _fighter.get_technique(action - Action.TECHNIQUE_1)
	return null

func _apply_action(action: int, intent: FighterIntent, issue_attack: bool) -> void:
	match action:
		Action.ADVANCE:
			intent.movement_axis = signf(_observed[0])
		Action.RETREAT:
			intent.movement_axis = -signf(_observed[0])
		Action.GUARD:
			intent.guard_held = true
		Action.LIGHT:
			if issue_attack:
				_combo_step = (_combo_step + 1) % 3
				if _combo_step == 1 and _fighter.character_data.straight_attack != null and _effective_tier() >= 2:
					intent.straight_pressed = true
				else:
					intent.light_pressed = true
		Action.HEAVY:
			if issue_attack:
				if _fighter.character_data.hook_attack != null and _effective_tier() >= 2 and randf() < 0.42:
					intent.hook_pressed = true
				else:
					intent.heavy_pressed = true
		_ when action >= Action.TECHNIQUE_1:
			if issue_attack:
				intent.technique_slot = action - Action.TECHNIQUE_1

func _sample_training_opponent(delta: float, intent: FighterIntent) -> void:

	if _block_timer > 0.0:
		_block_timer -= delta
		intent.guard_held = _block_timer > 0.0
		return

	var distance: float = _target.global_position.x - controlled_fighter.global_position.x
	var attack_range: float = 50.0
	if controlled_fighter.has_method("get_attack_reach"):
		attack_range = controlled_fighter.get_attack_reach()

	if abs(distance) > attack_range:
		intent.movement_axis = sign(distance)
		_action_timer = 0.0
		return

	_action_timer += delta
	if _action_timer < _next_action_time:
		return

	_action_timer = 0.0
	_schedule_next_action()
	if randf() <= attack_chance:
		intent.light_pressed = true
	else:
		_block_timer = randf_range(0.35, 0.80)
		intent.guard_held = true

func _schedule_next_action() -> void:
	_next_action_time = randf_range(minimum_action_interval, maximum_action_interval)
