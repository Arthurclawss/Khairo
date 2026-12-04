extends FighterPresentation

const WalkSkin := preload("res://scripts/presentation/FighterWalkSkin.gd")
const StrikeAnimation := preload("res://scripts/presentation/RivalStrikeAnimation.gd")
@export var strikes: StrikeAnimation

enum Pose { GUARD, ADVANCE, RETREAT, BLOCK, PUNCH, SIGNATURE, HIT, DOWN }

@export var sheet: Texture2D
@export var regions: Array[Rect2i]
@export var anchors: PackedVector2Array
@export var standing_height := 172.0
@export_range(0.0, 0.05, 0.001) var walk_knee_flex := 0.0
@export var walk_stride_per_leg := 0.0
@export var walk_inward_stance := 0.0
@export var walk_joint_x := Vector4(0.39, 0.60, 0.20, 0.78)
@export var air_tuck := 1.0
@export var air_lean := 1.0

@onready var sprite: Sprite2D = $Sprite
var _time := 0.0
var _ko_time := 0.0
var _crouch_blend := 0.0
@onready var _walk_skin := WalkSkin.new()
var _blocking_walk_skin: WalkSkin
var _ratio := 1.0

func _ready() -> void:
	sprite.texture = sheet
	sprite.centered = false
	sprite.region_enabled = true
	sprite.region_filter_clip_enabled = true
	_ratio = standing_height / regions[Pose.GUARD].size.y
	_last_walk_x = global_position.x
	_walk_skin.name = "WalkingBody"
	add_child(_walk_skin)
	_walk_skin.bind(sheet, regions[Pose.GUARD], anchors[Pose.GUARD], _ratio, walk_joint_x)
	walk_cycle_local = _walk_skin.guard_leg_length() * walk_stride_per_leg
	_draw_pose(Pose.GUARD, 0.0, 0.0, 1.0)

func configure(data: FighterCharacterData) -> void:
	super.configure(data)
	if data.ai_profile == null or data.ai_profile.style != RivalAIProfile.Style.CLINCH:
		return
	_blocking_walk_skin = WalkSkin.new()
	_blocking_walk_skin.name = "BlockingWalk"
	add_child(_blocking_walk_skin)
	_blocking_walk_skin.bind(sheet, regions[Pose.BLOCK], anchors[Pose.BLOCK], _ratio, walk_joint_x)

func guard_height() -> float:
	return standing_height

func strike_contact(move: FighterMoveData, strike: int, progress: float) -> Vector2:
	var contact := super.strike_contact(move, strike, progress)
	if contact.is_finite() or strikes == null:
		return contact
	return strikes.contact_point(move, strike, standing_height, progress)

func present(delta: float, state: FighterFSM.State, velocity: Vector2, progress: float, move: FighterMoveData) -> void:
	_time += delta
	if _blocking_walk_skin != null:
		_blocking_walk_skin.hide()
	var moving_guard := state == FighterFSM.State.BLOCKING and _blocking_walk_skin != null and absf(velocity.x) > 12.0
	var step_state := FighterFSM.State.NEUTRAL if moving_guard else state
	update_step(delta, step_state, velocity.x)
	if _present_custom(state, progress, move):
		sprite.hide()
		_walk_skin.hide()
		return
	var walking := step_state == FighterFSM.State.NEUTRAL and step_direction != 0
	var crouching := state in [FighterFSM.State.CROUCHING, FighterFSM.State.CROUCH_BLOCKING]
	var jump_prep := state in [FighterFSM.State.JUMP_SQUAT, FighterFSM.State.LANDING]
	var airborne := state == FighterFSM.State.AIRBORNE
	if posture_attacks != null and posture_attacks.present(sprite, state, progress, move, standing_height):
		_walk_skin.hide()
		return
	if crouching and posture_attacks != null and posture_attacks.present_crouch(sprite, state == FighterFSM.State.CROUCH_BLOCKING, standing_height):
		_walk_skin.hide()
		return
	if airborne and posture_attacks != null and posture_attacks.present_jump(
		sprite, velocity.y, air_lean, standing_height, _walk_skin.guard_waist_x()
	):
		_walk_skin.hide()
		return
	if moving_guard and walking:
		sprite.hide()
		_walk_skin.hide()
		_blocking_walk_skin.draw_step(self, walk_knee_flex, walk_inward_stance)
		_blocking_walk_skin.show()
		return
	_walk_skin.visible = (walking and not moving_guard) or crouching or jump_prep or airborne
	sprite.visible = not _walk_skin.visible
	if _walk_skin.visible:
		if walking:
			_walk_skin.draw_step(self, walk_knee_flex, walk_inward_stance)
		elif airborne:
			_walk_skin.draw_air(velocity.y, air_tuck, air_lean)
		elif jump_prep:
			_walk_skin.draw_crouch(jump_compression(state, progress), false)
		else:
			_walk_skin.draw_crouch(1.0, state == FighterFSM.State.CROUCH_BLOCKING)
		return
	if strikes != null and strikes.present(sprite, state, progress, move, strike_index, standing_height):
		return
	if state != FighterFSM.State.DEFEATED:
		_ko_time = 0.0
	var pose := Pose.GUARD
	var lean := 0.0
	var shift := 0.0
	var stretch := 1.0
	match state:
		FighterFSM.State.NEUTRAL:
			stretch += 0.004 * sin(_time * 3.0)
		FighterFSM.State.BLOCKING, FighterFSM.State.CLINCH_HOLD:
			pose = Pose.BLOCK
		FighterFSM.State.ATTACK_STARTUP, FighterFSM.State.ATTACK_ACTIVE, FighterFSM.State.ATTACK_RECOVERY:
			if move != null and move.action_kind == FighterMoveData.ActionKind.FOOTWORK:
				pose = Pose.RETREAT if move.step_distance < 0 else Pose.ADVANCE
			elif state == FighterFSM.State.ATTACK_ACTIVE:
				pose = Pose.SIGNATURE if move != null and move.animation_name == &"attack_kick_side" else Pose.PUNCH
		FighterFSM.State.HIT_STUN, FighterFSM.State.CLINCH_HELD:
			pose = Pose.HIT
			lean = -0.055 * (1.0 - progress)
		FighterFSM.State.DODGE, FighterFSM.State.CLINCH_EXIT:
			pose = Pose.RETREAT
			lean = -0.10 * sin(progress * PI)
		FighterFSM.State.KNOCKDOWN:
			pose = Pose.DOWN
		FighterFSM.State.DEFEATED:
			_ko_time += delta
			if delta <= 0.0 or _ko_time >= 0.44:
				pose = Pose.DOWN
				var settle := clampf((_ko_time - 0.44) / 0.12, 0.0, 1.0)
				sprite.position.y = -3.0 * sin(settle * PI) if _ko_time >= 0.44 and delta > 0.0 else 0.0
			elif _ko_time < 0.14:
				var p1 := _ko_time / 0.14
				var ease_p1 := 1.0 - (1.0 - p1) * (1.0 - p1)
				pose = Pose.HIT
				lean = -0.26 * ease_p1
				shift = -6.0 * ease_p1
				sprite.position.y = 0.0
			else:
				var fall := (_ko_time - 0.14) / 0.30
				var ease_fall := fall * fall
				pose = Pose.HIT
				lean = lerpf(-0.26, -1.35, ease_fall)
				shift = lerpf(-6.0, -22.0, fall)
				sprite.position.y = 0.0
		FighterFSM.State.JUMP_SQUAT, FighterFSM.State.LANDING:
			pose = Pose.BLOCK
		FighterFSM.State.AIRBORNE:
			pose = Pose.RETREAT
	_draw_pose(pose, shift, lean, stretch)

func _present_custom(_state: FighterFSM.State, _progress: float, _move: FighterMoveData) -> bool:
	return false

func _draw_pose(pose: Pose, shift: float, lean: float, stretch: float) -> void:
	sprite.texture = sheet
	sprite.region_rect = Rect2(regions[pose])
	sprite.offset = -anchors[pose]
	sprite.position.x = shift
	sprite.rotation = lean
	sprite.scale = Vector2(_ratio, _ratio * stretch)
