class_name FighterBase
extends CharacterBody2D

## Raiz reutilizável de qualquer lutador.
## Coordena componentes, mas entrada, atributos, golpes e apresentação são separados.

signal attack_connected(
	attacker: FighterBase,
	defender: FighterBase,
	move: FighterMoveData
)
signal facing_changed(new_facing: int)
signal defeated(fighter: FighterBase)

const DODGE_DURATION := 0.29
const DODGE_SAFE_START := 0.030
const DODGE_SAFE_END := 0.17
const DODGE_TRAVEL_TIME := 0.20
const DODGE_SPEED := 260.0
const DODGE_STAMINA_COST := 9.0
const CLINCH_ENTRY := preload("res://data/moves/clinch.tres")

@export var character_data: FighterCharacterData
@export var controller_scene: PackedScene
@export_range(1, 99, 1) var team_id: int = 1
@export_enum("Left:-1", "Right:1") var initial_facing: int = 1
@export var show_debug_state: bool = true
@export_range(0.5, 3.0, 0.05) var visual_scale: float = 1.0
@export var combat_bounds: Vector2
@export var technique_loadout: Array[FighterMoveData] = []

@onready var body_collider: CollisionShape2D = $BodyCollider
@onready var hurtbox: FighterHurtbox = $Hurtbox
@onready var hurtbox_collider: CollisionShape2D = $Hurtbox/HurtboxCollider
@onready var hitbox: FighterHitbox = $Hitbox
@onready var hitbox_collider: CollisionShape2D = $Hitbox/HitboxCollider
@onready var fsm: FighterFSM = $Components/FSM
@onready var resources: FighterResources = $Components/Resources
@onready var movement: FighterMovement = $Components/Movement
@onready var combat: FighterCombat = $Components/Combat
@onready var controller_slot: Node = $ControllerSlot
@onready var visual_root: Node2D = $VisualRoot
@onready var body_placeholder: Polygon2D = $VisualRoot/BodyPlaceholder
@onready var front_point: Marker2D = $Markers/FrontPoint
@onready var impact_point: Marker2D = $Markers/ImpactPoint
@onready var debug_label: Label = $DebugState

var controller: FighterController
var opponent: FighterBase
var facing: int = 1
var presentation: FighterPresentation
var input_enabled: bool = true
var clinch: FighterClinch
var _push_speed := 0.0
var _parry_cooldown := 0.0
var _opened_parry := false

var _intent := FighterIntent.new()
var _block_time: float = 0.0
var _hit_stun_remaining: float = 0.0
var _hit_stun_duration: float = 0.0
var _dodge_elapsed: float = 0.0
var _dodge_direction: float = 0.0
var _round_spawn: Vector2
var _lane_y: float = 0.0
var _button_attack: StringName
var _is_grounded: bool = true
var _is_crouching: bool = false
var _attack_started_crouched: bool = false
var _attack_started_airborne: bool = false
var _jump_requested_this_tick: bool = false
var _jump_squat_remaining: float = 0.0
var _jump_horizontal_axis: float = 0.0
const CLINCH_EXIT_DURATION := 0.13
var _clinch_exit_remaining := 0.0
var _landing_remaining: float = 0.0

func _ready() -> void:
	if character_data == null:
		push_error("FighterBase requires a FighterCharacterData resource.")
		set_physics_process(false)
		return
	if controller_scene == null:
		push_error("FighterBase requires a controller scene.")
		set_physics_process(false)
		return

	_round_spawn = position
	_lane_y = global_position.y
	facing = initial_facing
	_apply_facing()
	_setup_presentation()
	_configure_body()
	resources.configure(character_data)
	movement.configure(character_data)
	hurtbox.configure(self, team_id)
	hitbox.configure(team_id)

	controller = controller_scene.instantiate() as FighterController
	if controller == null:
		push_error("The configured controller scene must inherit FighterController.")
		set_physics_process(false)
		return
	controller_slot.add_child(controller)
	controller.setup(self)
	if is_instance_valid(opponent):
		controller.set_target(opponent)

	hitbox.target_detected.connect(_on_hitbox_target_detected)
	combat.phase_changed.connect(_on_attack_phase_changed)
	combat.move_finished.connect(_on_attack_finished)
	fsm.state_changed.connect(_on_state_changed)
	resources.health_depleted.connect(_on_health_depleted)

	_update_presentation()

func _physics_process(delta: float) -> void:
	if controller == null or character_data == null:
		return

	if input_enabled and not is_defeated():
		controller.sample(delta, _intent)
		match _button_attack:
			&"attack":
				_intent.light_pressed = true
			&"straight":
				_intent.straight_pressed = true
			&"hook":
				_intent.hook_pressed = true
			&"kick":
				_intent.heavy_pressed = true
	else:
		_intent.clear()
	_button_attack = &""

	_update_facing()
	_jump_requested_this_tick = false
	_update_timed_states(delta)
	_handle_intent()
	var step_speed := 0.0
	var move := combat.current_move
	if move != null and move.step_distance != 0.0 and combat.current_phase == FighterCombat.Phase.STARTUP and combat.strike_index == 0:
		var remaining := (1.0 - combat.get_phase_progress()) * move.startup_duration
		step_speed = facing * move.step_distance / move.startup_duration * minf(1.0, remaining / delta)
	combat.physics_step(delta)

	var can_move := false
	if _is_grounded:
		can_move = fsm.current_state == FighterFSM.State.NEUTRAL or (_intent.guard_advance and fsm.is_blocking())
	else:
		can_move = fsm.current_state == FighterFSM.State.AIRBORNE

	var move_axis := _jump_horizontal_axis if _jump_requested_this_tick else _intent.movement_axis
	velocity = movement.calculate_velocity(
		velocity,
		move_axis,
		can_move,
		delta,
		_is_grounded,
		_jump_requested_this_tick
	)
	if fsm.current_state == FighterFSM.State.DODGE:
		var speed_ratio := maxf(0.0, 1.0 - _dodge_elapsed / DODGE_TRAVEL_TIME)
		velocity.x = _dodge_direction * DODGE_SPEED * speed_ratio
	if move != null and move.step_distance != 0.0:
		velocity.x = step_speed
	if not is_zero_approx(_push_speed):
		velocity.x = _push_speed
		_push_speed = move_toward(_push_speed, 0.0, 1700.0 * delta)
	if fsm.in_clinch():
		if clinch == null or (clinch.holder != self and clinch.captive != self):
			fsm.cancel_to_neutral()
		else:
			velocity = Vector2.ZERO
	if _jump_requested_this_tick:
		_is_grounded = false

	set_collision_layer_value(1, _is_grounded)
	set_collision_mask_value(1, _is_grounded)
	move_and_slide()
	if has_combat_bounds():
		global_position.x = clampf(global_position.x, combat_bounds.x, combat_bounds.y)

	if global_position.y >= _lane_y:
		global_position.y = _lane_y
		velocity.y = 0.0
		var landed := not _is_grounded
		_is_grounded = true
		set_collision_layer_value(1, true)
		set_collision_mask_value(1, true)
		if landed:
			_on_landed()
		_resolve_opponent_overlap()
	else:
		_is_grounded = false

	# Grab entries use the same reach test as the AI and the resolver.
	# A fixed strike rectangle would silently cap the taller fighter's reach.
	var active_move := combat.current_strike()
	if combat.current_phase == FighterCombat.Phase.ACTIVE and active_move != null and active_move.action_kind == FighterMoveData.ActionKind.GRAB:
		if clinch != null and is_instance_valid(opponent) and clinch.can_grab(self, opponent):
			attack_connected.emit(self, opponent, active_move)

	_sync_crouch_posture()
	if hitbox.active and active_move != null:
		_configure_hitbox(active_move)
	_update_presentation(delta)

func reset_for_round() -> void:
	combat.reset_for_round()
	hitbox.deactivate()
	_intent.clear()
	_button_attack = &""
	velocity = Vector2.ZERO
	position = _round_spawn
	reset_physics_interpolation()
	facing = initial_facing
	_apply_facing()
	_is_grounded = true
	set_collision_layer_value(1, true)
	set_collision_mask_value(1, true)
	_push_speed = 0.0
	_parry_cooldown = 0.0
	_opened_parry = false
	_block_time = 0.0
	_hit_stun_remaining = 0.0
	_hit_stun_duration = 0.0
	_dodge_elapsed = 0.0
	_dodge_direction = 0.0
	_jump_requested_this_tick = false
	_jump_squat_remaining = 0.0
	_jump_horizontal_axis = 0.0
	_landing_remaining = 0.0
	_clinch_exit_remaining = 0.0
	_attack_started_crouched = false
	_attack_started_airborne = false
	resources.configure(character_data)
	fsm.reset_for_round()
	_sync_crouch_posture()
	controller.reset_for_round(opponent)
	_update_presentation()

func set_opponent(new_opponent: FighterBase) -> void:
	opponent = new_opponent
	if hitbox != null:
		hitbox.direct_target = new_opponent.hurtbox if new_opponent != null else null
	if controller != null:
		controller.set_target(opponent)

func get_attack_reach() -> float:
	var move := character_data.light_attack if character_data != null else null
	if move == null:
		return 45.0
	return _strike_bounds(move).end.x + character_data.body_size.x * 0.25

func get_move_reach(move: FighterMoveData) -> float:
	var target_width := opponent.character_data.body_size.x if is_instance_valid(opponent) else 0.0
	return _strike_bounds(move).end.x + target_width * 0.5

var technique_page := 0

func get_technique(slot: int) -> FighterMoveData:
	if slot >= 0 and slot < technique_loadout.size():
		return technique_loadout[slot]
	return character_data.technique if slot == 0 and technique_loadout.is_empty() else null

func has_combat_bounds() -> bool:
	return combat_bounds.x < combat_bounds.y

func get_block_time() -> float:
	return _block_time

func has_parry_window() -> bool:
	return is_blocking() and _opened_parry and _block_time <= ImpactResolver.PARRY_WINDOW

func receive_push(speed: float) -> void:
	_push_speed = speed

func start_clinch_exit() -> void:
	_clinch_exit_remaining = CLINCH_EXIT_DURATION
	fsm.request_state(FighterFSM.State.CLINCH_EXIT)

func is_blocking() -> bool:
	return fsm.is_blocking()

func is_standing_blocking() -> bool:
	return fsm.current_state == FighterFSM.State.BLOCKING

func is_crouch_blocking() -> bool:
	return fsm.current_state == FighterFSM.State.CROUCH_BLOCKING

func is_grounded() -> bool:
	return _is_grounded

func is_crouching() -> bool:
	return _is_crouching

func is_defeated() -> bool:
	return fsm.current_state == FighterFSM.State.DEFEATED

func can_dodge() -> bool:
	return _is_grounded and fsm.current_state == FighterFSM.State.NEUTRAL and resources.current_stamina >= DODGE_STAMINA_COST

func is_evading() -> bool:
	return fsm.current_state == FighterFSM.State.DODGE and _dodge_elapsed >= DODGE_SAFE_START and _dodge_elapsed < DODGE_SAFE_END

func present_impact(result: StringName, kind: FighterMoveData.ImpactKind) -> void:
	if presentation != null:
		presentation.react_to_impact(result, kind)
		_update_presentation()

func request_heavy_attack() -> void:
	request_button_attack(&"kick")

func request_button_attack(action: StringName) -> void:
	_button_attack = action

func enter_hit_stun(duration: float, exact: bool = false) -> void:
	if is_defeated():
		return
	if fsm.in_clinch() and clinch != null:
		clinch.release_pair()
	combat.cancel()
	hitbox.deactivate()
	_attack_started_crouched = false
	_attack_started_airborne = false
	_hit_stun_duration = duration if exact else maxf(duration, character_data.default_hit_stun_duration)
	_hit_stun_remaining = _hit_stun_duration
	fsm.request_state(FighterFSM.State.HIT_STUN)

func enter_guard_break() -> void:
	enter_hit_stun(character_data.default_hit_stun_duration * 1.5)

func _handle_intent() -> void:
	match fsm.current_state:
		FighterFSM.State.CLINCH_HOLD, FighterFSM.State.CLINCH_HELD:
			if _intent.clinch_pressed:
				clinch.register_press(self)
			if _intent.technique_slot >= 0:
				clinch.select_knee(self, get_technique(_intent.technique_slot))
		FighterFSM.State.NEUTRAL:
			if _intent.jump_pressed and _is_grounded:
				_start_jump()
			elif _intent.dodge_pressed and can_dodge():
				_start_dodge()
			elif _intent.clinch_pressed and clinch != null and clinch.can_attempt():
				combat.try_start(CLINCH_ENTRY, resources)
			elif _intent.technique_slot >= 0 and not _intent.crouch_held:
				combat.try_start(get_technique(_intent.technique_slot), resources)
			elif _intent.straight_pressed and not _intent.crouch_held:
				var straight_move := character_data.straight_attack if character_data.straight_attack != null else character_data.light_attack
				combat.try_start(straight_move, resources)
			elif _intent.hook_pressed and not _intent.crouch_held:
				var hook_move := character_data.hook_attack if character_data.hook_attack != null else character_data.heavy_attack
				combat.try_start(hook_move, resources)
			elif _intent.heavy_pressed:
				_start_posture_attack(true)
			elif _intent.light_pressed:
				_start_posture_attack(false)
			elif _intent.crouch_held and _is_grounded:
				if _intent.guard_held:
					_block_time = 0.0
					fsm.request_state(FighterFSM.State.CROUCH_BLOCKING)
				else:
					fsm.request_state(FighterFSM.State.CROUCHING)
			elif _intent.guard_held:
				_block_time = 0.0
				fsm.request_state(FighterFSM.State.BLOCKING)
		FighterFSM.State.CROUCHING:
			if _intent.jump_pressed and _is_grounded:
				_start_jump()
			elif _intent.heavy_pressed:
				_start_posture_attack(true)
			elif _intent.light_pressed:
				_start_posture_attack(false)
			elif not _intent.crouch_held:
				if _intent.guard_held:
					_block_time = 0.0
					fsm.request_state(FighterFSM.State.BLOCKING)
				else:
					fsm.request_state(FighterFSM.State.NEUTRAL)
			elif _intent.guard_held:
				_block_time = 0.0
				fsm.request_state(FighterFSM.State.CROUCH_BLOCKING)
		FighterFSM.State.BLOCKING:
			if not _intent.guard_held:
				fsm.request_state(FighterFSM.State.CROUCHING if _intent.crouch_held else FighterFSM.State.NEUTRAL)
			elif _intent.crouch_held:
				fsm.request_state(FighterFSM.State.CROUCH_BLOCKING)
		FighterFSM.State.CROUCH_BLOCKING:
			if not _intent.guard_held:
				fsm.request_state(FighterFSM.State.CROUCHING if _intent.crouch_held else FighterFSM.State.NEUTRAL)
			elif not _intent.crouch_held:
				fsm.request_state(FighterFSM.State.BLOCKING)
		FighterFSM.State.AIRBORNE:
			if _intent.heavy_pressed:
				_start_posture_attack(true)
			elif _intent.light_pressed:
				_start_posture_attack(false)
		FighterFSM.State.LANDING:
			if _intent.jump_pressed and _is_grounded:
				_start_jump()
			elif _intent.heavy_pressed:
				_start_posture_attack(true)
			elif _intent.light_pressed:
				_start_posture_attack(false)
			elif _intent.crouch_held and _is_grounded:
				if _intent.guard_held:
					_block_time = 0.0
					fsm.request_state(FighterFSM.State.CROUCH_BLOCKING)
				else:
					fsm.request_state(FighterFSM.State.CROUCHING)
			elif _intent.guard_held:
				_block_time = 0.0
				fsm.request_state(FighterFSM.State.BLOCKING)

func _start_dodge() -> void:
	if not resources.consume_stamina(DODGE_STAMINA_COST):
		return
	_dodge_elapsed = 0.0
	_dodge_direction = -float(facing)
	fsm.request_state(FighterFSM.State.DODGE)

func _start_jump() -> void:
	if character_data.jump_squat_duration > 0.0:
		if not fsm.request_state(FighterFSM.State.JUMP_SQUAT):
			return
		_jump_squat_remaining = character_data.jump_squat_duration
		_jump_horizontal_axis = _intent.movement_axis
	else:
		if not fsm.request_state(FighterFSM.State.AIRBORNE):
			return
		_jump_horizontal_axis = _intent.movement_axis
		_jump_requested_this_tick = true
	_attack_started_crouched = false
	_attack_started_airborne = false

func _start_posture_attack(is_heavy: bool) -> void:
	var move: FighterMoveData = null
	var started_crouched := false
	var started_airborne := false

	if not _is_grounded or _jump_requested_this_tick:
		move = character_data.air_heavy_attack if is_heavy else character_data.air_light_attack
		if move == null:
			move = character_data.heavy_attack if is_heavy else character_data.light_attack
		started_airborne = move != null
	elif fsm.is_crouching() or _intent.crouch_held:
		if not is_heavy:
			move = character_data.crouch_light_attack
			started_crouched = move != null
	else:
		move = character_data.heavy_attack if is_heavy else character_data.light_attack

	if move == null:
		return
	if combat.try_start(move, resources):
		_attack_started_crouched = started_crouched
		_attack_started_airborne = started_airborne

func _on_landed() -> void:
	if fsm.is_attacking() and combat.current_move != null and combat.current_move.cancel_on_land:
		combat.cancel()
		hitbox.deactivate()
		_attack_started_airborne = false
		_attack_started_crouched = false
		fsm.cancel_to_neutral()
		if _intent.crouch_held:
			fsm.request_state(FighterFSM.State.CROUCHING)
		elif character_data.landing_recovery_duration > 0.0:
			_landing_remaining = character_data.landing_recovery_duration
			fsm.request_state(FighterFSM.State.LANDING)
	elif fsm.current_state == FighterFSM.State.AIRBORNE:
		if _intent.crouch_held:
			fsm.request_state(FighterFSM.State.CROUCHING)
		elif character_data.landing_recovery_duration > 0.0 and fsm.request_state(FighterFSM.State.LANDING):
			_landing_remaining = character_data.landing_recovery_duration
		else:
			fsm.request_state(FighterFSM.State.NEUTRAL)
	_update_facing()
	if is_instance_valid(opponent):
		opponent._update_facing()

func _resolve_opponent_overlap() -> void:
	if not is_instance_valid(opponent) or opponent.is_defeated() or not opponent.is_grounded():
		return
	var min_separation := (character_data.body_size.x + opponent.character_data.body_size.x) * 0.5
	var dx := global_position.x - opponent.global_position.x
	if absf(dx) >= min_separation:
		return
	var push_dir := float(sign(dx))
	if absf(dx) < 12.0 and absf(velocity.x) > 20.0:
		push_dir = signf(velocity.x)
	elif is_zero_approx(push_dir):
		push_dir = float(-facing)
	var separated_x := opponent.global_position.x + push_dir * min_separation
	if has_combat_bounds() and not is_equal_approx(
		separated_x, clampf(separated_x, combat_bounds.x, combat_bounds.y)
	):
		global_position.x = clampf(separated_x, combat_bounds.x, combat_bounds.y)
		opponent.global_position.x = global_position.x - push_dir * min_separation
		return
	global_position.x = separated_x

func _update_timed_states(delta: float) -> void:
	_parry_cooldown = maxf(0.0, _parry_cooldown - delta)
	if fsm.is_blocking():
		_block_time += delta
	elif fsm.current_state == FighterFSM.State.DODGE:
		_dodge_elapsed += delta
		if _dodge_elapsed >= DODGE_DURATION:
			fsm.request_state(FighterFSM.State.NEUTRAL)
	elif fsm.current_state == FighterFSM.State.JUMP_SQUAT:
		if not is_zero_approx(_intent.movement_axis):
			_jump_horizontal_axis = _intent.movement_axis
		_jump_squat_remaining -= delta
		if _jump_squat_remaining <= 0.0:
			if fsm.request_state(FighterFSM.State.AIRBORNE):
				_jump_requested_this_tick = true
	elif fsm.current_state == FighterFSM.State.CLINCH_EXIT:
		_clinch_exit_remaining -= delta
		if _clinch_exit_remaining <= 0.0:
			fsm.request_state(FighterFSM.State.NEUTRAL)
	elif fsm.current_state == FighterFSM.State.LANDING:
		_landing_remaining -= delta
		if _landing_remaining <= 0.0:
			fsm.request_state(FighterFSM.State.CROUCHING if _intent.crouch_held else FighterFSM.State.NEUTRAL)
	elif fsm.current_state == FighterFSM.State.HIT_STUN:
		_hit_stun_remaining -= delta
		if _hit_stun_remaining <= 0.0:
			if not _is_grounded:
				fsm.request_state(FighterFSM.State.AIRBORNE)
			else:
				fsm.request_state(FighterFSM.State.NEUTRAL)
				if _intent.crouch_held:
					fsm.request_state(FighterFSM.State.CROUCHING)

func _update_facing() -> void:
	if not is_instance_valid(opponent) or not _is_grounded or fsm.is_attacking() or is_defeated():
		return
	if fsm.current_state == FighterFSM.State.DODGE:
		return
	var horizontal_distance := opponent.global_position.x - global_position.x
	if is_zero_approx(horizontal_distance):
		return
	var desired_facing := int(sign(horizontal_distance))
	if desired_facing != facing:
		facing = desired_facing
		_apply_facing()
		facing_changed.emit(facing)

func _apply_facing() -> void:
	# Reflect the whole rig at its origin. Node2D can decompose a negative X
	# scale as a half-turn plus a negative Y scale.
	visual_root.transform = Transform2D(
		Vector2(facing * visual_scale, 0.0),
		Vector2(0.0, visual_scale),
		visual_root.position
	)
	front_point.position.x = absf(front_point.position.x) * facing
	impact_point.position.x = absf(impact_point.position.x) * facing

func _configure_body() -> void:
	_apply_body_dimensions(character_data.body_size.y)
	body_placeholder.color = character_data.base_color

func _sync_crouch_posture() -> void:
	var should_crouch := _is_grounded and (
		fsm.is_crouching()
		or (fsm.is_attacking() and _attack_started_crouched)
	)
	if should_crouch == _is_crouching:
		return
	_is_crouching = should_crouch
	var target_height := (
		character_data.body_size.y * character_data.crouch_height_ratio
		if _is_crouching
		else character_data.body_size.y
	)
	_apply_body_dimensions(target_height)

func _apply_body_dimensions(height: float) -> void:
	var width := character_data.body_size.x
	var half_width := width * 0.5
	var body_top := -height
	var body_center_y := body_top * 0.5

	var body_shape := body_collider.shape as RectangleShape2D
	var hurt_shape := hurtbox_collider.shape as RectangleShape2D
	if body_shape != null:
		body_shape.size = Vector2(width, height)
	if hurt_shape != null:
		var guard_height := character_data.body_size.y
		if presentation != null:
			guard_height = maxf(guard_height, presentation.guard_height() * visual_scale)
		var hurt_height := guard_height * (height / character_data.body_size.y)
		hurt_shape.size = Vector2(width, hurt_height)
		hurtbox_collider.position.y = -hurt_height * 0.5
	body_collider.position.y = body_center_y
	body_placeholder.polygon = PackedVector2Array([
		Vector2(-half_width, body_top),
		Vector2(half_width, body_top),
		Vector2(half_width, 0.0),
		Vector2(-half_width, 0.0),
	])

func _setup_presentation() -> void:
	body_placeholder.visible = true
	if character_data.presentation_scene == null:
		return
	var candidate := character_data.presentation_scene.instantiate() as FighterPresentation
	if candidate == null:
		push_error("Character presentation scene must inherit FighterPresentation.")
		return
	presentation = candidate
	visual_root.add_child(presentation)
	presentation.configure(character_data)
	body_placeholder.visible = false

func _strike_bounds(move: FighterMoveData, strike: int = 0, progress: float = 0.5) -> Rect2:
	var center := Vector2(absf(move.hitbox_offset.x), move.hitbox_offset.y)
	var bounds := Rect2(center - move.hitbox_size * 0.5, move.hitbox_size)
	if presentation == null or move.action_kind != FighterMoveData.ActionKind.STRIKE:
		return bounds
	var contact := presentation.strike_contact(move, strike, progress) * visual_scale
	if not contact.is_finite() or contact.x <= 0.0:
		return bounds
	# Keep useful close contact behind the limb, with a small margin around the contact point.
	var left := maxf(0.0, minf(bounds.position.x, contact.x - move.hitbox_size.x * 0.75))
	var right := contact.x + clampf(move.hitbox_size.x * 0.18, 6.0, 16.0)
	return Rect2(left, contact.y - move.hitbox_size.y * 0.5, right - left, move.hitbox_size.y)

func _configure_hitbox(move: FighterMoveData) -> void:
	var bounds := _strike_bounds(move, combat.strike_index, combat.get_phase_progress())
	var shape := hitbox_collider.shape as RectangleShape2D
	if shape != null:
		shape.size = bounds.size
	var center := bounds.get_center()
	hitbox_collider.position = Vector2(center.x * facing, center.y)

func _on_attack_phase_changed(
	phase: FighterCombat.Phase,
	move: FighterMoveData
) -> void:
	match phase:
		FighterCombat.Phase.STARTUP:
			hitbox.deactivate()
			fsm.request_state(FighterFSM.State.ATTACK_STARTUP)
		FighterCombat.Phase.ACTIVE:
			fsm.request_state(FighterFSM.State.ATTACK_ACTIVE)
			if move.action_kind == FighterMoveData.ActionKind.STRIKE:
				hitbox.activate(combat.attack_id)
		FighterCombat.Phase.RECOVERY:
			hitbox.deactivate()
			fsm.request_state(FighterFSM.State.ATTACK_RECOVERY)

func _on_attack_finished(_move: FighterMoveData) -> void:
	hitbox.deactivate()
	_attack_started_crouched = false
	_attack_started_airborne = false
	if fsm.is_attacking():
		if not _is_grounded:
			fsm.request_state(FighterFSM.State.AIRBORNE)
		elif _intent.crouch_held:
			fsm.request_state(FighterFSM.State.CROUCHING)
		else:
			fsm.request_state(FighterFSM.State.NEUTRAL)

func _on_hitbox_target_detected(target_hurtbox: FighterHurtbox) -> void:
	var defender := target_hurtbox.fighter as FighterBase
	if defender == null or defender == self or combat.current_move == null:
		return
	attack_connected.emit(self, defender, combat.current_strike())

func _on_state_changed(_old_state: FighterFSM.State, _new_state: FighterFSM.State) -> void:
	if fsm.is_blocking() and _old_state not in [FighterFSM.State.BLOCKING, FighterFSM.State.CROUCH_BLOCKING]:
		_block_time = 0.0
		_opened_parry = _intent.guard_can_parry and _parry_cooldown <= 0.0
		if _opened_parry:
			_parry_cooldown = 0.45
	_sync_crouch_posture()
	if _old_state == FighterFSM.State.CLINCH_EXIT:
		_clinch_exit_remaining = 0.0
	# The physics tick presents these transitions with its actual delta.
	if _new_state in [FighterFSM.State.JUMP_SQUAT, FighterFSM.State.AIRBORNE, FighterFSM.State.LANDING] or _old_state == FighterFSM.State.LANDING:
		return
	_update_presentation()

func _on_health_depleted() -> void:
	if clinch != null and fsm.in_clinch():
		clinch.release_pair()
	combat.cancel()
	hitbox.deactivate()
	_attack_started_crouched = false
	_attack_started_airborne = false
	fsm.enter_defeated()
	if _is_grounded:
		velocity = Vector2.ZERO
	else:
		velocity.x = 0.0
	defeated.emit(self)

func _presentation_progress() -> float:
	match fsm.current_state:
		FighterFSM.State.JUMP_SQUAT:
			return 1.0 - clampf(_jump_squat_remaining / maxf(0.001, character_data.jump_squat_duration), 0.0, 1.0)
		FighterFSM.State.LANDING:
			return 1.0 - clampf(_landing_remaining / maxf(0.001, character_data.landing_recovery_duration), 0.0, 1.0)
		FighterFSM.State.CLINCH_HELD:
			return clampf(clinch.elapsed / FighterClinch.HOLD_LIMIT, 0.0, 1.0)
		FighterFSM.State.CLINCH_EXIT:
			return clampf(1.0 - _clinch_exit_remaining / CLINCH_EXIT_DURATION, 0.0, 1.0)
		FighterFSM.State.CLINCH_KNEE:
			return clinch.knee_progress()
		FighterFSM.State.DODGE:
			return clampf(_dodge_elapsed / DODGE_DURATION, 0.0, 1.0)
		FighterFSM.State.HIT_STUN:
			if _hit_stun_duration > 0.0:
				return clampf(1.0 - _hit_stun_remaining / _hit_stun_duration, 0.0, 1.0)
	return combat.get_phase_progress()

func _update_presentation(delta: float = 0.0) -> void:
	if character_data == null:
		return
	if presentation != null:
		presentation.strike_index = combat.strike_index
		presentation.present(
			delta,
			fsm.current_state,
			velocity,
			_presentation_progress(),
			combat.current_strike()
		)
	else:
		match fsm.current_state:
			FighterFSM.State.NEUTRAL:
				body_placeholder.color = character_data.base_color
			FighterFSM.State.CROUCHING:
				body_placeholder.color = character_data.base_color.darkened(0.18)
			FighterFSM.State.BLOCKING, FighterFSM.State.CROUCH_BLOCKING:
				body_placeholder.color = character_data.base_color.darkened(0.45)
			FighterFSM.State.AIRBORNE:
				body_placeholder.color = character_data.base_color.lightened(0.18)
			FighterFSM.State.ATTACK_STARTUP:
				body_placeholder.color = Color(0.95, 0.72, 0.12, 1.0)
			FighterFSM.State.ATTACK_ACTIVE:
				body_placeholder.color = Color.WHITE
			FighterFSM.State.ATTACK_RECOVERY:
				body_placeholder.color = character_data.base_color.lerp(Color.GRAY, 0.55)
			FighterFSM.State.HIT_STUN, FighterFSM.State.KNOCKDOWN:
				body_placeholder.color = Color(1.0, 0.1, 0.1, 1.0)
			FighterFSM.State.DEFEATED:
				body_placeholder.color = character_data.base_color.darkened(0.75)
			_:
				body_placeholder.color = character_data.base_color

	debug_label.visible = show_debug_state
	if show_debug_state:
		var state_name: String = FighterFSM.State.keys()[fsm.current_state]
		debug_label.text = "%s\n%s" % [character_data.display_name, state_name]
