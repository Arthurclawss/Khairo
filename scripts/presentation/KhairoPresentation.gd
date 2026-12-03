class_name KhairoPresentation
extends "res://scripts/presentation/RivalPresentation.gd"

const TechniqueSprite := preload("res://scripts/presentation/KhairoTechniqueSprite.gd")
const KICK_POSE_TEXTURE := preload("res://img khairo/sprites_back/khairo_kick_pose.png")
const KO_TEXTURE := preload("res://art/rivals/khairo_ko.png")
const KICK_SUPPORT_PIXEL := Vector2(154, 408)
const KICK_POSE_BASE_SCALE := Vector2(0.260, 0.260)
const KICK_CONTACT_ANGLE := 0.265

@onready var technique: TechniqueSprite = $TechniqueSprite
@onready var _kick_pose_sprite: Sprite2D = $KickPoseSprite

var _guard_material: ShaderMaterial

func _ready() -> void:
	super._ready()
	_guard_material = ShaderMaterial.new()
	_guard_material.shader = preload("res://scripts/presentation/KhairoGuardLegs.gdshader")
	var guard := regions[Pose.GUARD]
	var size_px := sheet.get_size()
	_guard_material.set_shader_parameter("guard_uv", Vector4(
		guard.position.x / size_px.x, guard.position.y / size_px.y,
		guard.size.x / size_px.x, guard.size.y / size_px.y
	))
	_guard_material.set_shader_parameter("texture_uv_pixel", Vector2.ONE / size_px)
	sprite.material = _guard_material
	_walk_skin.material = _guard_material.duplicate()
	_guard_material.set_shader_parameter("leg_volume", Vector2(0.26, 0.18))

func _draw_pose(pose: Pose, shift: float, lean: float, stretch: float) -> void:
	sprite.region_enabled = true
	super._draw_pose(pose, shift, lean, stretch)
	sprite.material = _guard_material if pose == Pose.GUARD else null

func present(delta: float, state: FighterFSM.State, velocity: Vector2, progress: float, move: FighterMoveData) -> void:
	if state != FighterFSM.State.NEUTRAL:
		sprite.material = null
	if state == FighterFSM.State.DEFEATED:
		_time += delta
		_walk_skin.hide()
		technique.hide()
		_kick_pose_sprite.hide()
		_ko_time += delta
		if delta <= 0.0:
			_draw_pose(Pose.DOWN, 0.0, 0.0, 1.0)
			sprite.position.y = 0.0
			sprite.show()
			return
		if _ko_time < 0.14:
			var p1 := _ko_time / 0.14
			var ease_p1 := 1.0 - (1.0 - p1) * (1.0 - p1)
			_draw_pose(Pose.HIT, -8.0 * ease_p1, -0.25 * ease_p1, 1.0)
			sprite.position.y = 0.0
		elif _ko_time < 0.32:
			var kneel := (_ko_time - 0.14) / 0.18
			var ease_k := kneel * kneel * (3.0 - 2.0 * kneel)
			if posture_attacks != null and posture_attacks.present_crouch(sprite, false, standing_height):
				sprite.rotation = lerpf(-0.08, 0.16, ease_k)
				sprite.position = Vector2(-8.0 - 2.0 * ease_k, 6.0 * ease_k)
			else:
				_draw_pose(Pose.HIT, -10.0, -0.35, 1.0)
		elif _ko_time < 0.54:
			var fall := (_ko_time - 0.32) / 0.22
			var ease_f := fall * fall
			_draw_pose(Pose.HIT, lerpf(-10.0, -22.0, fall), lerpf(0.0, -1.32, ease_f), 1.0)
			sprite.position.y = 0.0
		else:
			var settle := clampf((_ko_time - 0.54) / 0.12, 0.0, 1.0)
			var ko_size := KO_TEXTURE.get_size()
			var ko_scale := standing_height * 0.42 / maxf(ko_size.y, 1.0)
			sprite.texture = KO_TEXTURE
			sprite.material = null
			sprite.region_enabled = false
			sprite.offset = Vector2(-ko_size.x * 0.5, -ko_size.y + 8.0)
			sprite.scale = Vector2.ONE * ko_scale
			sprite.rotation = 0.0
			sprite.position = Vector2(-8.0, -3.5 * sin(settle * PI))
		sprite.show()
		return
	super.present(delta, state, velocity, progress, move)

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
		FighterFSM.State.ATTACK_ACTIVE:
			kick_blend = 1.0
			var drive := _smooth(t)
			pose_rot += lerpf(0.0, 0.035, drive)
		FighterFSM.State.ATTACK_RECOVERY:
			if t < 0.46:
				kick_blend = 1.0 - _smooth(clampf((t - 0.22) / 0.24, 0.0, 1.0))
				var retract := _smooth(t / 0.46)
				pose_rot += lerpf(0.035, -0.12, retract)

	_kick_pose_sprite.visible = kick_blend > 0.01
	_kick_pose_sprite.modulate = Color.WHITE
	var support := KICK_SUPPORT_PIXEL - KICK_POSE_TEXTURE.get_size() * 0.5
	_kick_pose_sprite.position = -(support * pose_scale).rotated(pose_rot)
	_kick_pose_sprite.rotation = pose_rot
	_kick_pose_sprite.scale = pose_scale
	return kick_blend
