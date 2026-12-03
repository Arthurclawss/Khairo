class_name FighterClinch
extends Node

signal ended(reason: StringName, holder: FighterBase)

const BASIC_KNEE := preload("res://data/moves/joelhada_do_clinch.tres")
const HOLD_LIMIT := 2.5
const IDLE_GRACE := 0.45
const IDLE_LOSS_TIME := 0.55
const ACTIVE_PRESS_WINDOW := 0.35
const KNEE_STARTUP := 0.25
const LOCKOUT := 1.0
const ESCAPE_COST := 10.0
const MAX_CLINCH_DISTANCE := 88.0

var holder: FighterBase
var captive: FighterBase
var elapsed := 0.0
var holder_presses: int = 0
var captive_presses: int = 0
var holder_idle_time: float = 0.0
var captive_idle_time: float = 0.0
var _lockout := 0.0
var _knee: FighterMoveData
var _windup := 0.0
var _escape := false

func _ready() -> void:
	# Both controllers submit their commands before escape and impact are resolved.
	process_physics_priority = 10

func can_attempt() -> bool:
	return holder == null and _lockout <= 0.0

func can_grab(a: FighterBase, b: FighterBase) -> bool:
	if not can_attempt() or not a.is_grounded() or not b.is_grounded():
		return false
	var gap := (b.global_position.x - a.global_position.x) * a.facing
	return gap > 0.0 and gap <= a.get_move_reach(FighterBase.CLINCH_ENTRY) and b.fsm.current_state in [
		FighterFSM.State.NEUTRAL, FighterFSM.State.CROUCHING,
		FighterFSM.State.BLOCKING, FighterFSM.State.CROUCH_BLOCKING,
	]

func grab(a: FighterBase, b: FighterBase) -> void:
	holder = a
	captive = b
	elapsed = 0.0
	holder_presses = 0
	captive_presses = 0
	holder_idle_time = 0.0
	captive_idle_time = 0.0
	_windup = 0.0
	_knee = null
	_escape = false
	a.combat.cancel()
	a.hitbox.deactivate()
	for fighter in [a, b]:
		fighter.velocity = Vector2.ZERO
		fighter.receive_push(0.0)
	_place_pair(0.5)
	a.fsm.enter_clinch(true)
	b.fsm.enter_clinch(false)

func register_press(fighter: FighterBase) -> void:
	if _knee != null or _escape:
		return
	if fighter == holder:
		holder_presses += 1
		holder_idle_time = 0.0
	elif fighter == captive:
		captive_presses += 1
		captive_idle_time = 0.0

func _phys_leverage(fighter: FighterBase) -> float:
	if fighter == null or fighter.character_data == null:
		return 1.0
	var d := fighter.character_data
	return d.weight_factor * 0.50 + d.height_factor * 0.25 + d.clinch_power * 0.25

func clinch_score(fighter: FighterBase) -> float:
	if fighter == holder:
		var adv := maxf(0.0, (_phys_leverage(holder) - _phys_leverage(captive)) * 1.8)
		return float(holder_presses) + adv
	if fighter == captive:
		var adv := maxf(0.0, (_phys_leverage(captive) - _phys_leverage(holder)) * 1.8)
		return float(captive_presses) + adv
	return 0.0

func presses_for(fighter: FighterBase) -> int:
	if fighter == holder:
		return holder_presses
	if fighter == captive:
		return captive_presses
	return 0

func time_remaining() -> float:
	return maxf(0.0, HOLD_LIMIT - elapsed)

func request_knee(move: FighterMoveData) -> void:
	if holder == null or _knee != null or move == null or not move.clinch_compatible:
		return
	if HOLD_LIMIT - elapsed < KNEE_STARTUP or not holder.combat.pay_for_move(move, holder.resources):
		return
	_knee = move
	_windup = 0.0
	holder.fsm.request_state(FighterFSM.State.CLINCH_KNEE)

func request_escape() -> void:
	if captive != null and not _escape:
		_escape = captive.resources.consume_stamina(ESCAPE_COST)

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
	elapsed += delta
	holder_idle_time += delta
	captive_idle_time += delta
	if _escape:
		release_pair(&"escape")
		return
	if _knee != null:
		_windup += delta
		if _windup + 0.00001 >= KNEE_STARTUP:
			var a := holder
			var b := captive
			var move := _knee
			release_pair(&"knee")
			a.attack_connected.emit(a, b, move)
		return
	if elapsed >= HOLD_LIMIT + KNEE_STARTUP + 0.3:
		release_pair(&"timeout")
		return
	if elapsed >= IDLE_GRACE:
		if holder_presses > 0 and holder_idle_time <= ACTIVE_PRESS_WINDOW and captive_idle_time >= IDLE_LOSS_TIME:
			_resolve_struggle(true)
			return
		if captive_presses > 0 and captive_idle_time <= ACTIVE_PRESS_WINDOW and holder_idle_time >= IDLE_LOSS_TIME:
			_resolve_struggle(false)
			return
	if elapsed >= HOLD_LIMIT:
		var h_score := clinch_score(holder)
		var c_score := clinch_score(captive)
		if h_score > c_score + 0.1:
			_resolve_struggle(true)
		elif c_score > h_score + 0.1:
			_resolve_struggle(false)
		else:
			release_pair(&"timeout")

func _resolve_struggle(holder_won: bool) -> void:
	if holder_won:
		_knee = BASIC_KNEE
		_windup = 0.0
		holder.fsm.request_state(FighterFSM.State.CLINCH_KNEE)
	else:
		release_pair(&"escape")

func release_pair(reason: StringName = &"interrupted") -> void:
	var previous_holder := holder
	var pair := [holder, captive]
	if is_instance_valid(holder) and is_instance_valid(captive) and reason != &"distance" and reason != &"interrupted":
		_place_pair(12.0)
	holder = null
	captive = null
	elapsed = 0.0
	holder_presses = 0
	captive_presses = 0
	holder_idle_time = 0.0
	captive_idle_time = 0.0
	_windup = 0.0
	_knee = null
	_escape = false
	_lockout = LOCKOUT
	for fighter in pair:
		if not is_instance_valid(fighter):
			continue
		fighter.velocity = Vector2.ZERO
		fighter.receive_push(0.0)
		fighter.combat.cancel()
		fighter.hitbox.deactivate()
		if fighter.fsm.in_clinch():
			fighter.fsm.cancel_to_neutral()
			if reason != &"interrupted" and not fighter.is_defeated():
				fighter.start_clinch_exit()
	if is_instance_valid(previous_holder):
		ended.emit(reason, previous_holder)

func _place_pair(clearance: float) -> void:
	var gap := (holder.character_data.body_size.x + captive.character_data.body_size.x) * 0.5 + clearance
	var middle := (holder.global_position.x + captive.global_position.x) * 0.5
	if holder.has_combat_bounds():
		middle = clampf(middle, holder.combat_bounds.x + gap * 0.5, holder.combat_bounds.y - gap * 0.5)
	holder.global_position.x = middle - gap * 0.5 * holder.facing
	captive.global_position.x = middle + gap * 0.5 * holder.facing
