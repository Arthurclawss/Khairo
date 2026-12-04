extends FighterPresentation

const StrikeAnimation := preload("res://scripts/presentation/RivalStrikeAnimation.gd")
@export var strikes: StrikeAnimation

const READY_ATLAS := preload("res://img khairo/trainer/treinador_atlas.png")
const CLINCH_ATLAS := preload("res://img khairo/tecnicas/treinador_clinch.png")
const PUNCH_ATLAS := preload("res://img khairo/trainer/treinador_soco.png")
const TEEP_ATLAS := preload("res://img khairo/trainer/treinador_teep.png")
const GUARD_ATLAS := preload("res://img khairo/trainer/treinador_defesa.png")
const UPPER_IMPACT_ATLAS := preload("res://img khairo/trainer/treinador_impacto_soco_chute.png")
const LOW_AIR_IMPACT_ATLAS := preload("res://img khairo/trainer/treinador_impacto_baixo_aereo.png")
const KO_ATLAS := preload("res://img khairo/trainer/treinador_ko.png")

const GUARD_TRANSITION := 0.13
const BLOCK_RECOIL := 0.14
const FRAME_BLEND := 0.038
const OUTGOING_ALPHA := 0.35

const READY := &"ready"
const PUNCH: Array[StringName] = [&"punch_load", &"punch_extend", &"punch_contact", &"punch_retract"]
const TEEP: Array[StringName] = [&"teep_chamber", &"teep_extend", &"teep_contact", &"teep_retract"]
const HIT_FRAMES := {
	FighterMoveData.ImpactKind.PUNCH: [&"take_punch", &"recover_punch"],
	FighterMoveData.ImpactKind.KICK: [&"take_kick", &"recover_kick"],
	FighterMoveData.ImpactKind.LOW: [&"take_low", &"recover_low"],
	FighterMoveData.ImpactKind.AERIAL: [&"take_air", &"recover_air"],
}

# Cada região tem seu próprio ponto de apoio no chão, medido no atlas.
const FRAMES := {
	&"reach": [CLINCH_ATLAS, Rect2(0, 0, 512, 512), Vector2(199,486), Vector2(0.42,0.42)],
	&"tie": [CLINCH_ATLAS, Rect2(512, 0, 512, 512), Vector2(195,485), Vector2(0.42,0.42)],
	&"knee": [CLINCH_ATLAS, Rect2(1024, 0, 512, 512), Vector2(180,486), Vector2(0.42,0.42)],
	&"held": [CLINCH_ATLAS, Rect2(0, 512, 512, 512), Vector2(210,489), Vector2(0.42,0.42)],
	&"release": [CLINCH_ATLAS, Rect2(512, 512, 512, 512), Vector2(195,489), Vector2(0.42,0.42)],
	&"reset": [CLINCH_ATLAS, Rect2(1024, 512, 512, 512), Vector2(195,489), Vector2(0.42,0.42)],
	&"ko": [KO_ATLAS, Rect2(0, 0, 921, 382), Vector2(460, 376), Vector2(0.212, 0.212)],
	READY: [READY_ATLAS, Rect2(0, 0, 627, 610), Vector2(250, 595), Vector2(0.332, 0.332)],
	&"punch_load": [PUNCH_ATLAS, Rect2(0, 0, 627, 627), Vector2(253, 603), Vector2(0.332, 0.332)],
	&"punch_extend": [PUNCH_ATLAS, Rect2(627, 0, 627, 627), Vector2(255, 602), Vector2(0.332, 0.332)],
	&"punch_contact": [PUNCH_ATLAS, Rect2(0, 627, 627, 627), Vector2(251, 608), Vector2(0.332, 0.332)],
	&"punch_retract": [PUNCH_ATLAS, Rect2(627, 627, 627, 627), Vector2(256, 608), Vector2(0.332, 0.332)],
	&"teep_chamber": [TEEP_ATLAS, Rect2(0, 0, 627, 627), Vector2(224, 613), Vector2(0.317, 0.324)],
	&"teep_extend": [TEEP_ATLAS, Rect2(627, 0, 627, 627), Vector2(181, 613), Vector2(0.310, 0.324)],
	&"teep_contact": [TEEP_ATLAS, Rect2(0, 627, 627, 627), Vector2(192, 615), Vector2(0.301, 0.324)],
	&"teep_retract": [TEEP_ATLAS, Rect2(627, 627, 627, 627), Vector2(187, 613), Vector2(0.317, 0.324)],
	&"guard_raise": [GUARD_ATLAS, Rect2(0, 0, 627, 627), Vector2(258, 594), Vector2(0.332, 0.332)],
	&"guard_hold": [GUARD_ATLAS, Rect2(627, 0, 627, 627), Vector2(258, 595), Vector2(0.332, 0.332)],
	&"guard_brace": [GUARD_ATLAS, Rect2(0, 627, 627, 627), Vector2(269, 605), Vector2(0.332, 0.332)],
	&"guard_lower": [GUARD_ATLAS, Rect2(627, 627, 627, 627), Vector2(268, 605), Vector2(0.332, 0.332)],
	&"take_punch": [UPPER_IMPACT_ATLAS, Rect2(0, 0, 627, 627), Vector2(250, 596), Vector2(0.332, 0.332)],
	&"recover_punch": [UPPER_IMPACT_ATLAS, Rect2(627, 0, 627, 627), Vector2(267, 596), Vector2(0.332, 0.332)],
	&"take_kick": [UPPER_IMPACT_ATLAS, Rect2(0, 627, 627, 627), Vector2(234, 610), Vector2(0.332, 0.332)],
	&"recover_kick": [UPPER_IMPACT_ATLAS, Rect2(627, 627, 627, 627), Vector2(258, 609), Vector2(0.332, 0.332)],
	&"take_low": [LOW_AIR_IMPACT_ATLAS, Rect2(0, 0, 627, 627), Vector2(250, 595), Vector2(0.332, 0.332)],
	&"recover_low": [LOW_AIR_IMPACT_ATLAS, Rect2(627, 0, 627, 627), Vector2(264, 595), Vector2(0.332, 0.332)],
	&"take_air": [LOW_AIR_IMPACT_ATLAS, Rect2(0, 627, 627, 627), Vector2(259, 602), Vector2(0.332, 0.332)],
	&"recover_air": [LOW_AIR_IMPACT_ATLAS, Rect2(627, 627, 627, 627), Vector2(263, 602), Vector2(0.332, 0.332)],
}

@onready var sprite: Sprite2D = $Sprite
@onready var previous_sprite: Sprite2D = $PreviousPose

var _frame: StringName
var _guard: float
var _guard_recoil: float
var _impact_kind := FighterMoveData.ImpactKind.PUNCH
var _blend_remaining: float
var _lean: float
var _shift: Vector2
var _ko_time: float = 0.0

@onready var _walk_skin := preload("res://scripts/presentation/FighterWalkSkin.gd").new()

func _ready() -> void:
	_walk_skin.name = "WalkingBody"
	add_child(_walk_skin)
	# Region is cropped to the ready silhouette for correct hip and ankle weights.
	_walk_skin.bind(READY_ATLAS, Rect2i(60, 3, 387, 596), Vector2(190, 592), 0.332, Vector4(0.35, 0.69, 0.09, 0.76))
	_last_walk_x = global_position.x
	_set_frame(READY, true)

func guard_height() -> float:
	return 194.0

func strike_contact(move: FighterMoveData, strike: int, progress: float) -> Vector2:
	var contact := super.strike_contact(move, strike, progress)
	if contact.is_finite() or strikes == null or move.move_id in [&"treinador_jab", &"treinador_teep", &"jab_basico"]:
		return contact
	return strikes.contact_point(move, strike, guard_height(), progress)

func react_to_impact(
	result: StringName,
	kind: FighterMoveData.ImpactKind = FighterMoveData.ImpactKind.PUNCH
) -> void:
	if result == &"blocked" or result == &"parry":
		_guard_recoil = BLOCK_RECOIL
	elif result == &"hit" or result == &"guard_break":
		_impact_kind = kind if HIT_FRAMES.has(kind) else FighterMoveData.ImpactKind.PUNCH
		_guard = 0.0
		_guard_recoil = 0.0

func present(
	delta: float,
	state: FighterFSM.State,
	velocity: Vector2,
	phase_progress: float,
	move: FighterMoveData
) -> void:
	_update_blend(delta)
	sprite.z_index = 5 if state in [FighterFSM.State.CLINCH_HOLD, FighterFSM.State.CLINCH_KNEE] else 0
	_guard_recoil = maxf(0.0, _guard_recoil - delta)
	update_step(delta, state, velocity.x)

	var guarding := state in [FighterFSM.State.BLOCKING, FighterFSM.State.CROUCH_BLOCKING]
	_guard = move_toward(_guard, 1.0 if guarding else 0.0, delta / GUARD_TRANSITION)

	var walking := state == FighterFSM.State.NEUTRAL and _guard == 0.0 and step_direction != 0
	var crouching := state in [FighterFSM.State.CROUCHING, FighterFSM.State.CROUCH_BLOCKING]
	var jump_prep := state in [FighterFSM.State.JUMP_SQUAT, FighterFSM.State.LANDING]
	var airborne := state == FighterFSM.State.AIRBORNE
	if posture_attacks != null and posture_attacks.present(sprite, state, phase_progress, move, 194.0):
		_walk_skin.hide()
		_frame = &""
		previous_sprite.hide()
		_blend_remaining = 0.0
		return
	if crouching and posture_attacks != null and posture_attacks.present_crouch(sprite, state == FighterFSM.State.CROUCH_BLOCKING, 194.0):
		_walk_skin.visible = false
		previous_sprite.hide()
		_blend_remaining = 0.0
		_frame = &""
		return
	if airborne and posture_attacks != null and posture_attacks.present_jump(
		sprite, velocity.y, 1.0, 194.0, _walk_skin.guard_waist_x()
	):
		_walk_skin.visible = false
		previous_sprite.hide()
		_blend_remaining = 0.0
		_frame = &""
		return
	_walk_skin.visible = walking or crouching or jump_prep or airborne
	sprite.visible = not _walk_skin.visible
	if _walk_skin.visible:
		_set_frame(READY, true)
		previous_sprite.hide()
		_blend_remaining = 0.0
		if walking:
			_walk_skin.draw_step(self)
		elif airborne:
			_walk_skin.draw_air(velocity.y)
		elif jump_prep:
			_walk_skin.draw_crouch(jump_compression(state, phase_progress), false)
		else:
			_walk_skin.draw_crouch(1.0, state == FighterFSM.State.CROUCH_BLOCKING)
		return
	var native_attack := move == null or move.move_id in [&"treinador_jab", &"treinador_teep", &"jab_basico", &"clinch"]
	if not native_attack and state in [FighterFSM.State.ATTACK_STARTUP, FighterFSM.State.ATTACK_ACTIVE, FighterFSM.State.ATTACK_RECOVERY]:
		if strikes.present(sprite, state, phase_progress, move, strike_index, 194.0):
			_frame = &""
			_blend_remaining = 0.0
			previous_sprite.hide()
			return
	if state != FighterFSM.State.DEFEATED:
		_ko_time = 0.0
	var frame := READY
	var lean := 0.0
	var shift := Vector2.ZERO
	var snap_to_pose := false
	match state:
		FighterFSM.State.CLINCH_HOLD:
			frame = &"tie"
			shift.x = -12.0
			snap_to_pose = true
		FighterFSM.State.CLINCH_HELD:
			frame = &"held"
			shift.x = -12.0
			snap_to_pose = true
		FighterFSM.State.CLINCH_KNEE:
			frame = &"tie" if phase_progress < 0.6 else &"knee"
			shift.x = -10.0
			snap_to_pose = true
		FighterFSM.State.CLINCH_EXIT:
			frame = &"release" if phase_progress < 0.66 else &"reset"
		FighterFSM.State.NEUTRAL:
			if _guard > 0.0:
				frame = &"guard_lower"
				shift.x = -2.0 * _guard
		FighterFSM.State.BLOCKING, FighterFSM.State.CROUCH_BLOCKING:
			frame = &"guard_hold" if _guard >= 0.58 else &"guard_raise"
			if _guard_recoil > 0.0:
				frame = &"guard_brace"
				shift.x = -3.0 * (_guard_recoil / BLOCK_RECOIL)
		FighterFSM.State.CROUCHING:
			frame = &"guard_hold"
		FighterFSM.State.DODGE:
			if phase_progress < 0.16:
				frame = &"guard_raise"
			elif phase_progress < 0.68:
				frame = &"guard_brace"
				lean = -0.14
			else:
				frame = &"guard_lower"
		FighterFSM.State.ATTACK_STARTUP, FighterFSM.State.ATTACK_ACTIVE, FighterFSM.State.ATTACK_RECOVERY:
			var is_teep := move != null and move.animation_name in [&"attack_kick", &"attack_kick_side"]
			frame = _attack_frame(state, phase_progress, TEEP if is_teep else PUNCH)
			snap_to_pose = state == FighterFSM.State.ATTACK_ACTIVE
			if state == FighterFSM.State.ATTACK_STARTUP and phase_progress < 0.48:
				lean = -0.045 * (phase_progress / 0.48)
			elif state == FighterFSM.State.ATTACK_RECOVERY and not is_teep:
				shift.x = 2.0 * (1.0 - phase_progress)
		FighterFSM.State.HIT_STUN, FighterFSM.State.KNOCKDOWN:
			var recovering := phase_progress >= 0.38
			frame = HIT_FRAMES[_impact_kind][1 if recovering else 0]
			snap_to_pose = not recovering
		FighterFSM.State.DEFEATED:
			_ko_time += delta
			if _ko_time < 0.14:
				var p1 := _ko_time / 0.14
				var ease_p1 := 1.0 - (1.0 - p1) * (1.0 - p1)
				frame = HIT_FRAMES[_impact_kind][0]
				lean = -0.22 * ease_p1
				shift = Vector2(-6.0 * ease_p1, 0.0)
			elif _ko_time < 0.32:
				var kneel := (_ko_time - 0.14) / 0.18
				var ease_k := kneel * kneel * (3.0 - 2.0 * kneel)
				if posture_attacks != null and posture_attacks.present_crouch(sprite, false, 194.0):
					_walk_skin.visible = false
					previous_sprite.hide()
					_blend_remaining = 0.0
					_lean = lerpf(-0.06, 0.14, ease_k)
					_shift = Vector2(-6.0, 5.0 * ease_k)
					sprite.rotation = _lean
					sprite.position = _shift
					return
				frame = &"take_low"
				lean = -0.22
				shift = Vector2(-8.0, 4.0)
			elif _ko_time < 0.56:
				var fall := (_ko_time - 0.32) / 0.24
				var ease_fall := fall * fall
				frame = &"take_low"
				lean = lerpf(0.0, -1.32, ease_fall)
				shift = Vector2(lerpf(-6.0, -18.0, fall), lerpf(4.0, -22.0, fall))
			else:
				var settle := clampf((_ko_time - 0.56) / 0.12, 0.0, 1.0)
				frame = &"ko"
				lean = 0.0
				shift = Vector2(-10.0, -3.5 * sin(settle * PI))

	if move != null and move.action_kind == FighterMoveData.ActionKind.GRAB:
		frame = &"reach" if state != FighterFSM.State.ATTACK_RECOVERY else &"reset"
	_set_frame(frame, snap_to_pose)
	var response := clampf(delta * 28.0, 0.0, 1.0)
	_lean = lerpf(_lean, lean, response)
	_shift = _shift.lerp(shift, response)
	if snap_to_pose:
		_lean = 0.0
		_shift = shift
	sprite.rotation = _lean
	sprite.position = _shift

func _attack_frame(state: FighterFSM.State, progress: float, poses: Array[StringName]) -> StringName:
	match state:
		FighterFSM.State.ATTACK_STARTUP:
			if progress < 0.13:
				return READY
			return poses[0] if progress < 0.62 else poses[1]
		FighterFSM.State.ATTACK_ACTIVE:
			return poses[2]
		FighterFSM.State.ATTACK_RECOVERY:
			if progress < 0.17:
				return poses[2]
			if progress < 0.76:
				return poses[3]
	return READY

func _set_frame(frame: StringName, instant: bool) -> void:
	if frame == _frame:
		return
	var data: Array = FRAMES[frame]
	if not instant and not _frame.is_empty():
		previous_sprite.texture = sprite.texture
		previous_sprite.region_rect = sprite.region_rect
		previous_sprite.offset = sprite.offset
		previous_sprite.scale = sprite.scale
		previous_sprite.rotation = sprite.rotation
		previous_sprite.position = sprite.position
		previous_sprite.show()
		_blend_remaining = FRAME_BLEND
	else:
		previous_sprite.hide()
		_blend_remaining = 0.0
	_frame = frame
	sprite.texture = data[0]
	sprite.region_rect = data[1]
	sprite.offset = -data[2]
	sprite.scale = data[3]
	_update_blend(0.0)

func _update_blend(delta: float) -> void:
	_blend_remaining = maxf(0.0, _blend_remaining - delta)
	var outgoing := OUTGOING_ALPHA * (_blend_remaining / FRAME_BLEND)
	previous_sprite.modulate.a = outgoing
	if _blend_remaining <= 0.0:
		previous_sprite.hide()
