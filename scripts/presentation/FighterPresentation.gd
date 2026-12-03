class_name FighterPresentation
extends Node2D

## Contrato visual de um lutador.
## A apresentação observa a simulação, mas nunca altera combate, colisões ou estados.

const PostureFrames := preload("res://scripts/presentation/PostureAttackFrames.gd")
@export var posture_attacks: PostureFrames

var character_data: FighterCharacterData
var strike_index: int = 0

# Phase and offsets use the distance actually covered on the ring floor.
var step_direction := 0
var step_phase := 0.0
var planting := false
var lead_step := Vector2.ZERO
var rear_step := Vector2.ZERO
# World-space offsets sampled by both the articulated rig and the sprite mesh.
var walk_hips := Vector2.ZERO
var walk_twist := 0.0
var lead_pitch := 0.0
var rear_pitch := 0.0
# Fator opcional do comprimento do ciclo; 1.0 mantem o comportamento comum dos rivais.
var cycle_scale := 1.0
var _last_walk_x := 0.0
var _walk_facing := 0.0
const PLANT_DURATION := 0.15
var _plant_lead := Vector2.ZERO
var _plant_rear := Vector2.ZERO
var _plant_time := 0.0
var _lead_carry := Vector2.ZERO
var _rear_carry := Vector2.ZERO
var _lift_blend := 0.0

func update_step(delta: float, state: FighterFSM.State, speed: float, stride: float) -> void:
	var expected := speed * delta
	var facing := signf(global_transform.x.x)
	var travel := clampf(global_position.x - _last_walk_x, minf(0, expected), maxf(0, expected)) * facing
	if delta > 0.0:
		_last_walk_x = global_position.x
	if state != FighterFSM.State.NEUTRAL or facing != _walk_facing:
		_walk_facing = facing
		step_direction = 0
		step_phase = 0.0
		planting = false
		lead_step = Vector2.ZERO
		rear_step = Vector2.ZERO
		_lead_carry = Vector2.ZERO
		_rear_carry = Vector2.ZERO
		_plant_time = 0.0
		_sample_body(1.0, 0.0, 0.0)
		if state != FighterFSM.State.NEUTRAL:
			return
	if delta <= 0:
		return
	var threshold := 12.0 if step_direction else 25.0
	if absf(travel) < threshold * delta:
		if not planting:
			_plant_lead = lead_step
			_plant_rear = rear_step
		planting = step_direction != 0
		_plant_time = maxf(0, _plant_time - delta)
		var remaining := smoothstep(0.0, PLANT_DURATION, _plant_time)
		lead_step = _plant_lead * remaining
		rear_step = _plant_rear * remaining
		_sample_body(_cycle_length(stride), 0.0, 0.0)
		if _plant_time <= 0:
			step_direction = 0
			step_phase = 0.0
			planting = false
		return
	var direction := int(signf(travel))
	if direction != step_direction or planting:
		step_phase = 0.235
		_lift_blend = 0.0
		_lead_carry = lead_step
		_rear_carry = rear_step
	step_direction = direction
	planting = false
	_plant_time = PLANT_DURATION
	var length := _cycle_length(stride)
	_lift_blend = minf(1.0, _lift_blend + absf(travel) / (length * 0.17))
	step_phase = fposmod(step_phase + absf(travel) / length, 1.0)
	var front := clampf(step_phase / 0.47, 0.0, 1.0)
	var back := clampf((step_phase - 0.5) / 0.47, 0.0, 1.0)
	var first := _foot_offset(front, length)
	var second := _foot_offset(back, length)
	# Start halfway into the first swing. The stance then opens and closes
	# around guard width instead of adding a full stride to it every cycle.
	first.x -= step_direction * length * 0.265
	second.x += step_direction * length * 0.235
	_lead_carry = _lead_carry.move_toward(Vector2.ZERO, absf(travel) * 1.5)
	_rear_carry = _rear_carry.move_toward(Vector2.ZERO, absf(travel) * 1.5)
	lead_step = (first if direction > 0 else second) + _lead_carry
	rear_step = (second if direction > 0 else first) + _rear_carry

	_sample_body(length, front if direction > 0 else back, back if direction > 0 else front)

func _cycle_length(stride: float) -> float:
	return clampf(stride * global_transform.x.length() * 1.14, 60.0, 78.0) * cycle_scale * (0.92 if step_direction < 0 else 1.0)

func _sample_body(length: float, lead_swing: float, rear_swing: float) -> void:
	var rise := maxf(0.0, -minf(lead_step.y, rear_step.y))
	# The pelvis follows the supporting leg. The shoulders counter the hip turn.
	walk_twist = (rear_step.y - lead_step.y) / maxf(1.0, length * 0.095)
	walk_hips = Vector2((lead_step.x + rear_step.x) * 0.12 - walk_twist * length * 0.028, -rise * 0.22)
	lead_pitch = _foot_pitch(lead_swing)
	rear_pitch = _foot_pitch(rear_swing)

func _foot_pitch(swing: float) -> float:
	return _lift_blend * step_direction * lerpf(0.17, -0.11, smoothstep(0.18, 0.78, swing)) * pow(sin(PI * swing), 2)

func _foot_offset(swing: float, length: float) -> Vector2:
	# During stance the horizontal offset cancels the body's world travel.
	var ease_travel := swing * swing * swing * (swing * (swing * 6.0 - 15.0) + 10.0)
	return Vector2(step_direction * length * (ease_travel - step_phase),
		-_lift_blend * length * 0.095 * pow(sin(PI * swing), 2) * (1.12 - 0.24 * swing))

func configure(data: FighterCharacterData) -> void:
	character_data = data

func react_to_impact(
	_result: StringName,
	_kind: FighterMoveData.ImpactKind = FighterMoveData.ImpactKind.PUNCH
) -> void:
	pass

func present(
	_delta: float,
	_state: FighterFSM.State,
	_velocity: Vector2,
	_phase_progress: float,
	_move: FighterMoveData
) -> void:
	pass

static func jump_compression(state: FighterFSM.State, progress: float) -> float:
	if state == FighterFSM.State.JUMP_SQUAT:
		return 0.38 * smoothstep(0.0, 0.72, progress)
	return 0.36 * (1.0 - smoothstep(0.0, 1.0, progress))
