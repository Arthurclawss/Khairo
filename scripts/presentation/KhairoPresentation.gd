class_name KhairoPresentation
extends "res://scripts/presentation/RivalPresentation.gd"

const TechniqueSprite := preload("res://scripts/presentation/KhairoTechniqueSprite.gd")
const KICK_POSE_TEXTURE := preload("res://img khairo/sprites_back/khairo_kick_pose.png")
const KICK_SUPPORT_PIXEL := Vector2(154, 408)
const KICK_POSE_BASE_SCALE := Vector2(0.255, 0.255)
const KICK_CONTACT_ANGLE := 0.265

@onready var technique: TechniqueSprite = $TechniqueSprite
@onready var _kick_pose_sprite: Sprite2D = $KickPoseSprite

func _present_custom(state: FighterFSM.State, progress: float, move: FighterMoveData) -> bool:
	_kick_pose_sprite.hide()
	if move != null and move.animation_name == &"attack_kick_side":
		if _apply_side_kick_visuals(state, progress) > 0.01:
			technique.hide()
			return true
	if technique.select_pose(state, progress, move, strike_index):
		return true
	return posture_attacks != null and posture_attacks.present(technique, state, progress, move, standing_height)

func _smooth(t: float) -> float:
	return smoothstep(0.0, 1.0, t)

func _ease_out_cubic(t: float) -> float:
	return 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), 3.0)

func _apply_side_kick_visuals(
	state: FighterFSM.State,
	phase_progress: float
) -> float:
	var kick_blend := 0.0
	var pose_rot := KICK_CONTACT_ANGLE
	var pose_scale := KICK_POSE_BASE_SCALE

	var t := clampf(phase_progress, 0.0, 1.0)
	match state:
		FighterFSM.State.ATTACK_STARTUP:
			if t >= 0.40:
				kick_blend = _smooth((t - 0.40) / 0.22)
				var whip := _ease_out_cubic((t - 0.40) / 0.60)
				pose_rot += lerpf(-0.16, 0.0, whip)
				pose_scale *= Vector2(lerpf(0.90, 1.02, whip), lerpf(1.04, 0.99, whip))
		FighterFSM.State.ATTACK_ACTIVE:
			kick_blend = 1.0
			var impact := sin(t * PI)
			var drive := _smooth(t)
			pose_rot += lerpf(0.0, 0.035, drive)
			pose_scale *= Vector2(1.02 + 0.04 * impact, 0.99 - 0.02 * impact)
		FighterFSM.State.ATTACK_RECOVERY:
			if t < 0.46:
				kick_blend = 1.0 - _smooth(clampf((t - 0.22) / 0.24, 0.0, 1.0))
				var retract := _smooth(t / 0.46)
				pose_rot += lerpf(0.035, -0.12, retract)
				pose_scale *= Vector2(lerpf(1.02, 0.93, retract), lerpf(0.99, 1.03, retract))

	_kick_pose_sprite.visible = kick_blend > 0.01
	_kick_pose_sprite.modulate = Color.WHITE
	var support := KICK_SUPPORT_PIXEL - KICK_POSE_TEXTURE.get_size() * 0.5
	_kick_pose_sprite.position = -(support * pose_scale).rotated(pose_rot)
	_kick_pose_sprite.rotation = pose_rot
	_kick_pose_sprite.scale = pose_scale
	return kick_blend
