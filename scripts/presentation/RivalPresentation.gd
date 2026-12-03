extends FighterPresentation

const StrikeAnimation := preload("res://scripts/presentation/RivalStrikeAnimation.gd")
@export var strikes: StrikeAnimation

enum Pose { GUARD, ADVANCE, RETREAT, BLOCK, PUNCH, SIGNATURE, HIT, DOWN }

@export var sheet: Texture2D
@export var regions: Array[Rect2i]
@export var anchors: PackedVector2Array
@export var standing_height := 172.0
@export var stride := 46.0

@onready var sprite: Sprite2D = $Sprite
var _time := 0.0
var _ko_time := 0.0
var _walk_skin := preload("res://scripts/presentation/FighterWalkSkin.gd").new()
var _ratio := 1.0

func _ready() -> void:
	cycle_scale = 0.84
	sprite.texture = sheet
	sprite.centered = false
	sprite.region_enabled = true
	sprite.region_filter_clip_enabled = true
	_ratio = standing_height / regions[Pose.GUARD].size.y
	_last_walk_x = global_position.x
	_walk_skin.name = "WalkingBody"
	add_child(_walk_skin)
	_walk_skin.bind(sheet, regions[Pose.GUARD], anchors[Pose.GUARD], _ratio)
	_draw_pose(Pose.GUARD, 0.0, 0.0, 1.0)

func present(delta: float, state: FighterFSM.State, velocity: Vector2, progress: float, move: FighterMoveData) -> void:
	_time += delta
	update_step(delta, state, velocity.x, stride)
	var walking := state == FighterFSM.State.NEUTRAL and step_direction != 0
	var crouching := state in [FighterFSM.State.CROUCHING, FighterFSM.State.CROUCH_BLOCKING]
	var jump_prep := state in [FighterFSM.State.JUMP_SQUAT, FighterFSM.State.LANDING]
	var airborne := state == FighterFSM.State.AIRBORNE
	var crouch_attack := &""
	var air_attack := &""
	if state in [FighterFSM.State.ATTACK_STARTUP, FighterFSM.State.ATTACK_ACTIVE, FighterFSM.State.ATTACK_RECOVERY] and move != null:
		if move.animation_name == &"attack_crouch_light":
			crouch_attack = &"crouch_punch"
		elif move.animation_name == &"attack_crouch_kick":
			crouch_attack = &"crouch_kick"
		elif move.animation_name == &"attack_air_light":
			air_attack = &"air_punch"
		elif move.animation_name == &"attack_air_kick":
			air_attack = &"air_kick"
	if walking or crouching or jump_prep or airborne or crouch_attack != &"" or air_attack != &"":
		_walk_skin.visible = true
		sprite.visible = false
		if walking:
			_walk_skin.draw_step(self)
		elif airborne or air_attack != &"":
			var atk_p := progress if state == FighterFSM.State.ATTACK_STARTUP else (1.0 if state == FighterFSM.State.ATTACK_ACTIVE else 1.0 - progress)
			_walk_skin.draw_air(velocity.y, air_attack, atk_p)
		elif jump_prep:
			_walk_skin.draw_crouch(0.55 if state == FighterFSM.State.JUMP_SQUAT else 0.45, false)
		else:
			var atk_p := progress if state == FighterFSM.State.ATTACK_STARTUP else (1.0 if state == FighterFSM.State.ATTACK_ACTIVE else 1.0 - progress)
			_walk_skin.draw_crouch(1.0, state == FighterFSM.State.CROUCH_BLOCKING, crouch_attack, atk_p)
		return
	_walk_skin.visible = false
	sprite.visible = true
	if strikes.present(sprite, state, progress, move, strike_index, standing_height):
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
			if delta <= 0.0 or delta >= 0.08 or _ko_time >= 0.24:
				pose = Pose.DOWN
			elif _ko_time < 0.10:
				pose = Pose.HIT
				lean = -0.18 * (_ko_time / 0.10)
			else:
				var fall := (_ko_time - 0.10) / 0.14
				pose = Pose.HIT
				lean = lerpf(-0.18, -1.05, fall)
				shift = lerpf(0.0, -14.0, fall)
		FighterFSM.State.JUMP_SQUAT, FighterFSM.State.LANDING:
			pose = Pose.BLOCK
		FighterFSM.State.AIRBORNE:
			pose = Pose.RETREAT
	_draw_pose(pose, shift, lean, stretch)

func _draw_pose(pose: Pose, shift: float, lean: float, stretch: float) -> void:
	sprite.texture = sheet
	sprite.region_rect = Rect2(regions[pose])
	sprite.offset = -anchors[pose]
	sprite.position.x = shift
	sprite.rotation = lean
	sprite.scale = Vector2(_ratio, _ratio * stretch)
