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
		if _profile != null and _profile.style == RivalAIProfile.Style.AMBUSH and tier >= 4:
			press_interval *= 0.72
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
	if _policy == null and _try_tactical_read(target, legal, intent):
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
	if _fighter.fsm.current_state != FighterFSM.State.NEUTRAL:
		return false
	var style := _profile.style
	var distance := absf(target.global_position.x - _fighter.global_position.x)
	var target_phase := int(_observed[5])
	var threat := target_phase in [FighterCombat.Phase.STARTUP, FighterCombat.Phase.ACTIVE]
	var stamina := _fighter.resources.current_stamina / maxf(_fighter.resources.max_stamina, 1.0)
	var keeps_range := style in [RivalAIProfile.Style.RANGE, RivalAIProfile.Style.COUNTER]
	var entering := _observed[1] < -18.0
	var exposed := target_phase == FighterCombat.Phase.RECOVERY

	if keeps_range and (entering or exposed or not target.is_grounded()):
		var intercept := _style_strike(legal, distance, true)
		if intercept >= 0:
			_commit_read(intercept, intent)
			return true

	if keeps_range and distance < _profile.preferred_distance.x:
		if _can_retreat():
			var retreat := _footwork_action(legal, &"retirada_curta")
			var use_short_step := style == RivalAIProfile.Style.COUNTER and retreat >= 0 and (entering or threat)
			_commit_read(retreat if use_short_step else Action.RETREAT, intent)
		else:
			_commit_read(Action.GUARD if threat else _choose_by_style(legal), intent)
		return true

	var seeks_clinch := style == RivalAIProfile.Style.CLINCH
	var elbows_at_clinch := style == RivalAIProfile.Style.AMBUSH and exposed
	if (seeks_clinch or elbows_at_clinch) and not threat and stamina >= 0.24 and _fighter.clinch != null:
		if _fighter.clinch.can_grab(_fighter, target) and randf() < (0.72 if seeks_clinch else 0.20):
			intent.clinch_pressed = true
			return true

	if threat and distance <= _profile.preferred_distance.y + 30.0:
		_commit_read(Action.GUARD, intent)
		var incoming := target.combat.current_strike()
		intent.crouch_held = incoming != null and incoming.hit_height == FighterMoveData.HitHeight.LOW
		return true
	return false

func _commit_read(action: int, intent: FighterIntent) -> void:
	_held_action = action
	_apply_action(action, intent, true)

func _can_retreat() -> bool:
	if not _fighter.has_combat_bounds():
		return true
	var clearance := _fighter.global_position.x - _fighter.combat_bounds.x if _observed[0] > 0.0 else _fighter.combat_bounds.y - _fighter.global_position.x
	return clearance > 14.0

func _style_strike(legal: PackedInt32Array, distance: float, intercept_only := false) -> int:
	var candidates: Array[int] = []
	var stopping_kicks: Array[int] = []
	var style := _profile.style
	for action in legal:
		var move := _move_for_action(action)
		if move == null or move.action_kind != FighterMoveData.ActionKind.STRIKE:
			continue
		if distance > _fighter.get_move_reach(move) + move.step_distance:
			continue
		var id := String(move.visual_id())
		var teep := id.begins_with("teep") or id in ["treinador_teep", "side_kick", "chute_de_interceptacao"]
		var kick := teep or move.get_impact_kind(false) == FighterMoveData.ImpactKind.KICK
		var weight := 0
		match style:
			RivalAIProfile.Style.RANGE:
				if kick:
					weight = 8 if teep and intercept_only else (6 if id in ["chute_alto", "circular_ao_corpo"] else 3)
			RivalAIProfile.Style.COUNTER:
				if teep or id in ["direto_de_interceptacao", "contra_golpe", "opponent_basic_attack", "treinador_jab", "jab_basico"]:
					weight = 6 if teep and intercept_only else 3
			RivalAIProfile.Style.PRESSURE:
				if move.hit_height == FighterMoveData.HitHeight.LOW or id == "chute_baixo":
					weight = 9
				elif not kick and not id.begins_with("joelh") and not id.begins_with("cotovel"):
					weight = 6 if id == "sequencia_de_pressao" else 3
			RivalAIProfile.Style.CLINCH:
				if id.begins_with("joelh"):
					weight = 7
			RivalAIProfile.Style.AMBUSH:
				if id.begins_with("cotovel"):
					weight = 9
		if weight > 0 and move == _fighter.character_data.signature_move:
			weight += roundi(2.0 + 6.0 * _profile.signature_preference)
		if weight > 0 and action == Action.HEAVY:
			weight += roundi(_profile.heavy_preference * 3.0)
		for repetition in weight:
			candidates.append(action)
			if teep:
				stopping_kicks.append(action)
	if intercept_only and not stopping_kicks.is_empty():
		return stopping_kicks.pick_random()
	return candidates.pick_random() if not candidates.is_empty() else -1

func _choose_by_style(legal: PackedInt32Array) -> int:
	if Action.ADVANCE not in legal:
		var keep_guard := _held_action == Action.GUARD and Action.GUARD in legal and randf() < 0.35
		return Action.GUARD if keep_guard else Action.WAIT

	var distance := absf(_observed[0])
	var target_phase := int(_observed[5])
	var target_attacking := target_phase in [FighterCombat.Phase.STARTUP, FighterCombat.Phase.ACTIVE]
	var exposed := target_phase == FighterCombat.Phase.RECOVERY
	var style := _profile.style
	var keeps_range := style in [RivalAIProfile.Style.RANGE, RivalAIProfile.Style.COUNTER]
	if keeps_range and distance < _profile.preferred_distance.x and _can_retreat():
		return Action.RETREAT
	if target_attacking and distance <= _profile.preferred_distance.y + 24.0:
		return Action.GUARD
	if distance > _profile.preferred_distance.y:
		if style == RivalAIProfile.Style.AMBUSH and (_observed[1] < -12.0 or randf() < 0.65):
			return Action.WAIT
		return Action.ADVANCE

	if style == RivalAIProfile.Style.AMBUSH and not exposed and randf() < 0.25:
		var feint := _footwork_action(legal, &"finta_de_jab")
		if feint >= 0:
			return feint
	var strike := _style_strike(legal, distance)
	if strike >= 0 and (style != RivalAIProfile.Style.COUNTER or exposed or randf() < 0.32):
		return strike
	if style == RivalAIProfile.Style.AMBUSH:
		return Action.WAIT
	if keeps_range:
		return Action.WAIT
	if style == RivalAIProfile.Style.CLINCH:
		return Action.ADVANCE
	return Action.LIGHT if Action.LIGHT in legal else Action.ADVANCE

func _footwork_action(legal: PackedInt32Array, id: StringName) -> int:
	for action in legal:
		var move := _move_for_action(action)
		if move != null and move.move_id == id:
			return action
	return -1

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
			if _policy == null and _external_action < 0 and _profile != null and _profile.style in [RivalAIProfile.Style.RANGE, RivalAIProfile.Style.COUNTER]:
				var gap := _target.global_position.x - _fighter.global_position.x
				var closing_speed := maxf(0.0, _fighter.velocity.x * signf(gap))
				var stopping := closing_speed * closing_speed / maxf(1.0, 2.0 * _fighter.character_data.deceleration)
				if absf(gap) <= _profile.preferred_distance.y - 8.0 + stopping:
					return
			intent.movement_axis = signf(_observed[0])
		Action.RETREAT:
			if _can_retreat():
				intent.movement_axis = -signf(_observed[0])
		Action.GUARD:
			intent.guard_held = true
			if _policy == null and _external_action < 0 and _profile != null and _profile.style == RivalAIProfile.Style.CLINCH:
				var gap := _target.global_position.x - _fighter.global_position.x
				if absf(gap) > _profile.preferred_distance.y:
					intent.guard_advance = true
					intent.movement_axis = signf(gap) * 0.52
		Action.LIGHT:
			if issue_attack:
				intent.light_pressed = true
		Action.HEAVY:
			if issue_attack:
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
