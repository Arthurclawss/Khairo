class_name FighterClinch
extends Node

signal ended(reason: StringName, starter: FighterBase, winner: FighterBase)

const BASIC_KNEE := preload("res://data/moves/joelhada_do_clinch.tres")
const HOLD_LIMIT := 2.5
const KNEE_STARTUP := 0.25
const LOCKOUT := 1.0
const MAX_CLINCH_DISTANCE := 112.0
const ENTRY_REACH_BONUS := 16.0
const HEIGHT_REACH_SCALE := 145.0
const ENTRY_LANE_TOLERANCE := 16.0

var holder: FighterBase
var captive: FighterBase
var elapsed := 0.0
var holder_presses: int = 0
var captive_presses: int = 0
var _lockout := 0.0
var knee_attacker: FighterBase
var _selected_knees: Dictionary[FighterBase, FighterMoveData] = {}
var _knee: FighterMoveData
var _windup := 0.0
var _resolving_knee := false

func _ready() -> void:
	# Both controllers submit their commands before escape and impact are resolved.
	process_physics_priority = 10

func can_attempt() -> bool:
	return holder == null and _lockout <= 0.0

func grab_reach(a: FighterBase) -> float:
	var base := a.get_move_reach(FighterBase.CLINCH_ENTRY)
	var height := a.character_data.height_factor if a.character_data != null else 1.0
	return base + ENTRY_REACH_BONUS + (height - 1.0) * HEIGHT_REACH_SCALE

func can_grab(a: FighterBase, b: FighterBase) -> bool:
	if a == b or a.team_id == b.team_id or not can_attempt() or not a.is_grounded() or not b.is_grounded():
		return false
	if absf(a.global_position.y - b.global_position.y) > ENTRY_LANE_TOLERANCE:
		return false
	var gap := (b.global_position.x - a.global_position.x) * a.facing
	return gap > 0.0 and gap <= grab_reach(a) and b.fsm.current_state in [
		FighterFSM.State.NEUTRAL, FighterFSM.State.CROUCHING,
		FighterFSM.State.BLOCKING, FighterFSM.State.CROUCH_BLOCKING,
		FighterFSM.State.ATTACK_RECOVERY,
	]

func grab(a: FighterBase, b: FighterBase) -> void:
	holder = a
	captive = b
	elapsed = 0.0
	holder_presses = 0
	captive_presses = 0
	_windup = 0.0
	_knee = null
	knee_attacker = null
	_selected_knees.clear()
	a.combat.cancel()
	a.hitbox.deactivate()
	for fighter in [a, b]:
		fighter.velocity = Vector2.ZERO
		fighter.receive_push(0.0)
	_place_pair(0.5)
	a.fsm.enter_clinch(true)
	b.fsm.enter_clinch(false)

func register_press(fighter: FighterBase) -> void:
	if _knee != null:
		return
	if fighter == holder:
		holder_presses += 1
	elif fighter == captive:
		captive_presses += 1

func ai_press_due(fighter: FighterBase, delta: float) -> bool:
	if _knee != null or (fighter != holder and fighter != captive):
		return false
	var rate := fighter.character_data.ai_clinch_presses_per_second
	var scheduled := floori(minf(HOLD_LIMIT, elapsed + delta) * rate + 0.00001)
	return presses_for(fighter) < scheduled

func presses_for(fighter: FighterBase) -> int:
	if fighter == holder:
		return holder_presses
	if fighter == captive:
		return captive_presses
	return 0

func time_remaining() -> float:
	return maxf(0.0, HOLD_LIMIT - elapsed)

func select_knee(fighter: FighterBase, move: FighterMoveData) -> void:
	if _knee == null and (fighter == holder or fighter == captive) and move != null and move.clinch_compatible:
		_selected_knees[fighter] = move

func knee_progress() -> float:
	return clampf(_windup / KNEE_STARTUP, 0.0, 1.0)

func _physics_process(delta: float) -> void:
	_lockout = maxf(0.0, _lockout - delta)
	if not is_instance_valid(holder) or not is_instance_valid(captive):
		if is_instance_valid(holder) or is_instance_valid(captive):
			release_pair(&"interrupted")
		return
	if holder.is_defeated() or captive.is_defeated() or not holder.fsm.in_clinch() or not captive.fsm.in_clinch():
		release_pair(&"interrupted")
		return
	if absf(holder.global_position.x - captive.global_position.x) > MAX_CLINCH_DISTANCE:
		release_pair(&"distance")
		return
	if _knee != null:
		_windup += delta
		if _windup + 0.00001 >= KNEE_STARTUP:
			_windup = KNEE_STARTUP
			var winner := knee_attacker
			var loser := captive if winner == holder else holder
			var move := _knee
			# Resolve contact while the loser is still held. Hit stun and KO
			# can request an interruption synchronously through the resolver.
			_resolving_knee = true
			winner.attack_connected.emit(winner, loser, move)
			_resolving_knee = false
			release_pair(&"knee")
		return

	elapsed = minf(HOLD_LIMIT, elapsed + delta)
	if elapsed + 0.00001 < HOLD_LIMIT:
		return
	if holder_presses == captive_presses:
		release_pair(&"timeout")
		return
	knee_attacker = holder if holder_presses > captive_presses else captive
	var selected := _selected_knees.get(knee_attacker) as FighterMoveData
	_knee = BASIC_KNEE
	if selected != null and knee_attacker.combat.pay_for_move(selected, knee_attacker.resources):
		_knee = selected
	if knee_attacker == captive:
		holder.fsm.request_state(FighterFSM.State.CLINCH_HELD)
	knee_attacker.fsm.request_state(FighterFSM.State.CLINCH_KNEE)

func release_pair(reason: StringName = &"interrupted") -> void:
	if _resolving_knee or (holder == null and captive == null):
		return
	var previous_holder := holder
	var winner := knee_attacker if reason == &"knee" else null
	var pair := [holder, captive]
	if is_instance_valid(holder) and is_instance_valid(captive) and reason != &"distance" and reason != &"interrupted":
		_place_pair(12.0)
	holder = null
	captive = null
	elapsed = 0.0
	holder_presses = 0
	captive_presses = 0
	_windup = 0.0
	_knee = null
	knee_attacker = null
	_selected_knees.clear()
	_lockout = LOCKOUT
	for fighter in pair:
		if not is_instance_valid(fighter):
			continue
		fighter.velocity = Vector2.ZERO
		if winner == null or fighter == winner:
			fighter.receive_push(0.0)
		fighter.combat.cancel()
		fighter.hitbox.deactivate()
		if fighter.fsm.in_clinch():
			fighter.fsm.cancel_to_neutral()
			if reason != &"interrupted" and not fighter.is_defeated():
				fighter.start_clinch_exit()
	if is_instance_valid(previous_holder):
		ended.emit(reason, previous_holder, winner)

func reset_for_round() -> void:
	release_pair()
	_lockout = 0.0

func _place_pair(clearance: float) -> void:
	var gap := (holder.character_data.body_size.x + captive.character_data.body_size.x) * 0.5 + clearance
	var middle := (holder.global_position.x + captive.global_position.x) * 0.5
	if holder.has_combat_bounds():
		middle = clampf(middle, holder.combat_bounds.x + gap * 0.5, holder.combat_bounds.y - gap * 0.5)
	holder.global_position.x = middle - gap * 0.5 * holder.facing
	captive.global_position.x = middle + gap * 0.5 * holder.facing
