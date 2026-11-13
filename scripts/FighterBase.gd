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

@export var character_data: FighterCharacterData
@export var controller_scene: PackedScene
@export_range(1, 99, 1) var team_id: int = 1
@export_enum("Left:-1", "Right:1") var initial_facing: int = 1
@export var show_debug_state: bool = true
@export_range(0.5, 3.0, 0.05) var visual_scale: float = 1.0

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

var _intent := FighterIntent.new()
var _block_time: float = 0.0
var _hit_stun_remaining: float = 0.0
var _lane_y: float = 0.0
var _heavy_attack_requested: bool = false

func _ready() -> void:
	if character_data == null:
		push_error("FighterBase requires a FighterCharacterData resource.")
		set_physics_process(false)
		return
	if controller_scene == null:
		push_error("FighterBase requires a controller scene.")
		set_physics_process(false)
		return

	_lane_y = global_position.y
	facing = initial_facing
	_configure_body()
	_setup_presentation()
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

	_apply_facing()
	_update_presentation()

func _physics_process(delta: float) -> void:
	if controller == null or character_data == null:
		return

	controller.sample(delta, _intent)
	if _heavy_attack_requested:
		_intent.heavy_pressed = true
		_heavy_attack_requested = false
	_update_facing()
	_update_timed_states(delta)
	_handle_intent()
	combat.physics_step(delta)

	var can_move := fsm.current_state == FighterFSM.State.NEUTRAL
	velocity = movement.calculate_velocity(velocity, _intent.movement_axis, can_move, delta)
	move_and_slide()
	global_position.y = _lane_y
	_update_presentation(delta)

func set_opponent(new_opponent: FighterBase) -> void:
	opponent = new_opponent
	if controller != null:
		controller.set_target(opponent)

func get_attack_reach() -> float:
	var move := character_data.light_attack if character_data != null else null
	if move == null:
		return 45.0
	return absf(move.hitbox_offset.x) + move.hitbox_size.x * 0.5 + character_data.body_size.x * 0.25

func get_block_time() -> float:
	return _block_time

func is_blocking() -> bool:
	return fsm.is_blocking()

func is_defeated() -> bool:
	return fsm.current_state == FighterFSM.State.DEFEATED

func request_heavy_attack() -> void:
	## Permite que HUDs de mouse/toque usem o mesmo fluxo do controle físico.
	_heavy_attack_requested = true

func enter_hit_stun(duration: float) -> void:
	if is_defeated():
		return
	combat.cancel()
	hitbox.deactivate()
	_hit_stun_remaining = maxf(duration, character_data.default_hit_stun_duration)
	fsm.request_state(FighterFSM.State.HIT_STUN)

func enter_guard_break() -> void:
	enter_hit_stun(character_data.default_hit_stun_duration * 1.5)

func _handle_intent() -> void:
	match fsm.current_state:
		FighterFSM.State.NEUTRAL:
			if _intent.heavy_pressed:
				_start_heavy_attack()
			elif _intent.light_pressed:
				_start_light_attack()
			elif _intent.guard_held:
				_block_time = 0.0
				fsm.request_state(FighterFSM.State.BLOCKING)
		FighterFSM.State.BLOCKING:
			if not _intent.guard_held:
				fsm.request_state(FighterFSM.State.NEUTRAL)

func _start_light_attack() -> void:
	if character_data.light_attack == null:
		return
	combat.try_start(character_data.light_attack, resources)

func _start_heavy_attack() -> void:
	if character_data.heavy_attack == null:
		return
	combat.try_start(character_data.heavy_attack, resources)

func _update_timed_states(delta: float) -> void:
	if fsm.current_state == FighterFSM.State.BLOCKING:
		_block_time += delta
	elif fsm.current_state == FighterFSM.State.HIT_STUN:
		_hit_stun_remaining -= delta
		if _hit_stun_remaining <= 0.0:
			fsm.request_state(FighterFSM.State.NEUTRAL)

func _update_facing() -> void:
	if not is_instance_valid(opponent) or fsm.is_attacking() or is_defeated():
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
	visual_root.scale = Vector2(float(facing) * visual_scale, visual_scale)
	front_point.position.x = absf(front_point.position.x) * facing
	impact_point.position.x = absf(impact_point.position.x) * facing

func _configure_body() -> void:
	var half_width := character_data.body_size.x * 0.5
	var body_top := -character_data.body_size.y
	var body_center_y := body_top * 0.5

	var body_shape := body_collider.shape as RectangleShape2D
	var hurt_shape := hurtbox_collider.shape as RectangleShape2D
	if body_shape != null:
		body_shape.size = character_data.body_size
	if hurt_shape != null:
		hurt_shape.size = character_data.body_size
	body_collider.position.y = body_center_y
	hurtbox_collider.position.y = body_center_y
	body_placeholder.polygon = PackedVector2Array([
		Vector2(-half_width, body_top),
		Vector2(half_width, body_top),
		Vector2(half_width, 0.0),
		Vector2(-half_width, 0.0),
	])
	body_placeholder.color = character_data.base_color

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

func _configure_hitbox(move: FighterMoveData) -> void:
	var shape := hitbox_collider.shape as RectangleShape2D
	if shape != null:
		shape.size = move.hitbox_size
	hitbox_collider.position = Vector2(
		absf(move.hitbox_offset.x) * facing,
		move.hitbox_offset.y
	)

func _on_attack_phase_changed(
	phase: FighterCombat.Phase,
	move: FighterMoveData
) -> void:
	match phase:
		FighterCombat.Phase.STARTUP:
			fsm.request_state(FighterFSM.State.ATTACK_STARTUP)
		FighterCombat.Phase.ACTIVE:
			fsm.request_state(FighterFSM.State.ATTACK_ACTIVE)
			_configure_hitbox(move)
			hitbox.activate(combat.attack_id)
		FighterCombat.Phase.RECOVERY:
			hitbox.deactivate()
			fsm.request_state(FighterFSM.State.ATTACK_RECOVERY)

func _on_attack_finished(_move: FighterMoveData) -> void:
	hitbox.deactivate()
	if fsm.is_attacking():
		fsm.request_state(FighterFSM.State.NEUTRAL)

func _on_hitbox_target_detected(target_hurtbox: FighterHurtbox) -> void:
	var defender := target_hurtbox.fighter as FighterBase
	if defender == null or defender == self or combat.current_move == null:
		return
	attack_connected.emit(self, defender, combat.current_move)

func _on_state_changed(_old_state: FighterFSM.State, _new_state: FighterFSM.State) -> void:
	_update_presentation()

func _on_health_depleted() -> void:
	combat.cancel()
	hitbox.deactivate()
	fsm.enter_defeated()
	velocity = Vector2.ZERO
	defeated.emit(self)

func _update_presentation(delta: float = 0.0) -> void:
	if character_data == null:
		return
	if presentation != null:
		presentation.present(
			delta,
			fsm.current_state,
			velocity,
			combat.get_phase_progress(),
			combat.current_move
		)
	else:
		match fsm.current_state:
			FighterFSM.State.NEUTRAL:
				body_placeholder.color = character_data.base_color
			FighterFSM.State.BLOCKING:
				body_placeholder.color = character_data.base_color.darkened(0.45)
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
