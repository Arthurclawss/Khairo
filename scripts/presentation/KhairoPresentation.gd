class_name KhairoPresentation
extends FighterPresentation

## Apresentacao cutout modular do Khairo.
## Cada membro possui seu proprio pivo; esta classe apenas traduz o estado da
## simulacao em pose visual e nunca controla hitboxes, dano ou movimento.

const BASE_ROOT_Y: float = -19.8
# Parametros da caminhada em passo de guarda (shuffle / footwork)
const WALK_STRIDE: float = 27.0
# Encurta a passada para o joelho trabalhar numa faixa anatomica (1.0 = passada comum).
const WALK_CYCLE_SCALE: float = 0.84
# Amplitude anatomica do joelho (flexao relativa: 0 = perna reta). Em guarda o
# joelho nunca estica por completo nem dobra alem do limite, mesmo no meio do passo.
const KNEE_FLEX_MIN: float = 0.31   # ~18 graus
const KNEE_FLEX_MAX: float = 0.92   # ~53 graus (pe no ar)
const KNEE_FLEX_PLANTED: float = 1.22  # ~70 graus: o pe de apoio nunca escorrega
const KNEE_SOFT_ZONE: float = 0.7   # unidades de arte em que o limite e suavizado
const WALK_ARM_SWING: float = 0.052
const WALK_FOREARM_SWING: float = 0.032
const WALK_RETURN_SPEED: float = 12.0
const KICK_POSE_TEXTURE: Texture2D = preload("res://img khairo/sprites_back/khairo_kick_pose.png")
const KICK_SUPPORT_PIXEL := Vector2(154, 408)
const KICK_POSE_BASE_SCALE := Vector2(0.255, 0.255)
const KICK_CONTACT_ANGLE := 0.265
const JUMP_POSE_TEXTURE: Texture2D = preload("res://img khairo/sprites_poses/khairo_jump_pose.png")
const CROUCH_POSE_TEXTURE: Texture2D = preload("res://img khairo/sprites_poses/khairo_crouch_pose.png")
const CROUCH_PUNCH_POSE_TEXTURE: Texture2D = preload("res://img khairo/sprites_poses/khairo_crouch_punch_pose.png")
const CROUCH_KICK_POSE_TEXTURE: Texture2D = preload("res://img khairo/sprites_poses/khairo_crouch_kick_pose.png")
const AIR_PUNCH_POSE_TEXTURE: Texture2D = preload("res://img khairo/sprites_poses/khairo_air_punch_pose.png")
const AIR_KICK_POSE_TEXTURE: Texture2D = preload("res://img khairo/sprites_poses/khairo_air_kick_pose.png")
const POSE_SPRITE_CONFIGS := {
	"jump": {
		"node_name": "JumpPoseSprite",
		"texture": JUMP_POSE_TEXTURE,
		"pos": Vector2(2.0, -50.0),
		"scale": Vector2(0.21, 0.21),
	},
	"crouch": {
		"node_name": "CrouchPoseSprite",
		"texture": CROUCH_POSE_TEXTURE,
		"pos": Vector2(0.0, -42.5),
		"scale": Vector2(0.185, 0.185),
	},
	"crouch_punch": {
		"node_name": "CrouchPunchPoseSprite",
		"texture": CROUCH_PUNCH_POSE_TEXTURE,
		"pos": Vector2(16.0, -41.9),
		"scale": Vector2(0.215, 0.215),
	},
	"crouch_kick": {
		"node_name": "CrouchKickPoseSprite",
		"texture": CROUCH_KICK_POSE_TEXTURE,
		"pos": Vector2(18.0, -38.0),
		"scale": Vector2(0.235, 0.235),
	},
	"air_punch": {
		"node_name": "AirPunchPoseSprite",
		"texture": AIR_PUNCH_POSE_TEXTURE,
		"pos": Vector2(14.0, -50.0),
		"scale": Vector2(0.21, 0.21),
	},
	"air_kick": {
		"node_name": "AirKickPoseSprite",
		"texture": AIR_KICK_POSE_TEXTURE,
		"pos": Vector2(22.0, -52.0),
		"scale": Vector2(0.275, 0.275),
	},
}


const POSE_GHOST_COUNT: int = 3
const POSE_GHOST_SAMPLE_INTERVAL: float = 0.024
const KICK_GHOST_COUNT: int = 3
const KICK_GHOST_SAMPLE_INTERVAL: float = 0.022
const PUNCH_GHOST_COUNT: int = 3
const PUNCH_GHOST_SAMPLE_INTERVAL: float = 0.018

const BACK_TEXTURES := {
	"head": preload("res://img khairo/sprites_back/khairo_back_head.png"),
	"torso": preload("res://img khairo/sprites_back/khairo_back_torso.png"),
	"shorts": preload("res://img khairo/sprites_back/khairo_back_shorts.png"),
	"rear_upper": preload("res://img khairo/sprites_back/khairo_back_rear_upper_arm.png"),
	"rear_fore": preload("res://img khairo/sprites_back/khairo_back_rear_forearm.png"),
	"lead_upper": preload("res://img khairo/sprites_back/khairo_back_lead_upper_arm.png"),
	"lead_fore": preload("res://img khairo/sprites_back/khairo_back_lead_forearm.png"),
	"rear_thigh": preload("res://img khairo/sprites_back/khairo_back_rear_thigh.png"),
	"rear_shin": preload("res://img khairo/sprites_back/khairo_back_rear_shin.png"),
	"lead_thigh": preload("res://img khairo/sprites_back/khairo_back_lead_thigh.png"),
	"lead_shin": preload("res://img khairo/sprites_back/khairo_back_lead_shin.png"),
}

@onready var art_root: Node2D = $ArtRoot
@onready var torso: Node2D = $ArtRoot/Torso
@onready var head: Node2D = $ArtRoot/Torso/Head
@onready var rear_upper_arm: Node2D = $ArtRoot/RearUpperArm
@onready var rear_forearm: Node2D = $ArtRoot/RearUpperArm/RearForearm
@onready var lead_upper_arm: Node2D = $ArtRoot/LeadUpperArm
@onready var lead_forearm: Node2D = $ArtRoot/LeadUpperArm/LeadForearm
@onready var rear_thigh: Node2D = $ArtRoot/RearThigh
@onready var rear_shin: Node2D = $ArtRoot/RearThigh/RearShin
@onready var rear_foot: Node2D = $ArtRoot/RearThigh/RearShin/RearFoot
@onready var lead_thigh: Node2D = $ArtRoot/LeadThigh
@onready var lead_shin: Node2D = $ArtRoot/LeadThigh/LeadShin
@onready var lead_foot: Node2D = $ArtRoot/LeadThigh/LeadShin/LeadFoot

@onready var torso_sprite: Sprite2D = $ArtRoot/Torso/TorsoSprite
@onready var shorts_sprite: Sprite2D = $ArtRoot/Torso/ShortsSprite
@onready var head_sprite: Sprite2D = $ArtRoot/Torso/Head/Sprite
@onready var rear_upper_sprite: Sprite2D = $ArtRoot/RearUpperArm/Sprite
@onready var rear_fore_sprite: Sprite2D = $ArtRoot/RearUpperArm/RearForearm/Sprite
@onready var lead_upper_sprite: Sprite2D = $ArtRoot/LeadUpperArm/Sprite
@onready var lead_fore_sprite: Sprite2D = $ArtRoot/LeadUpperArm/LeadForearm/Sprite
@onready var rear_thigh_sprite: Sprite2D = $ArtRoot/RearThigh/Sprite
@onready var rear_shin_sprite: Sprite2D = $ArtRoot/RearThigh/RearShin/Sprite
@onready var rear_foot_sprite: Sprite2D = $ArtRoot/RearThigh/RearShin/RearFoot/Sprite
@onready var lead_thigh_sprite: Sprite2D = $ArtRoot/LeadThigh/Sprite
@onready var lead_shin_sprite: Sprite2D = $ArtRoot/LeadThigh/LeadShin/Sprite
@onready var lead_foot_sprite: Sprite2D = $ArtRoot/LeadThigh/LeadShin/LeadFoot/Sprite

var _time: float = 0.0
var _rear_hip_offset: Vector2
var _lead_hip_offset: Vector2
var _is_back_view: bool = false
var _front_states: Dictionary = {}
var _kick_pose_sprite: Sprite2D
var _pose_sprites: Dictionary = {}
var _pose_ghosts: Array[Sprite2D] = []
var _pose_ghost_history: Array[Dictionary] = []
var _pose_ghost_timer: float = 0.0
var _crouch_blend: float = 0.0
var _jump_blend: float = 0.0
var _landing_squash: float = 0.0
var _was_airborne: bool = false
var _walk_blend: float = 0.0
var _walk_drop: float = 0.0
var _ko_time: float = 0.0
var _kick_ghosts: Array[Sprite2D] = []
var _kick_ghost_history: Array[Dictionary] = []
var _kick_ghost_timer: float = 0.0
var _punch_ghosts: Array[Dictionary] = []
var _punch_ghost_history: Array[Dictionary] = []
var _punch_ghost_timer: float = 0.0
var _tech_ghosts: Array[Sprite2D] = []
var _tech_ghost_history: Array[Dictionary] = []
var _tech_ghost_timer: float = 0.0

var _technique_sprite := preload("res://scripts/presentation/KhairoTechniqueSprite.gd").new()

const LegSkin := preload("res://scripts/presentation/KhairoLeg.gd")
var _shorts_front := Polygon2D.new()
var _standing_legs := {}
var _rear_skin := LegSkin.new()
var _lead_skin := LegSkin.new()

func _ready() -> void:
	cycle_scale = WALK_CYCLE_SCALE
	_last_walk_x = global_position.x
	_build_shorts_openings()
	_rear_skin.z_index = 1
	_lead_skin.z_index = 1
	rear_thigh.add_child(_rear_skin)
	lead_thigh.add_child(_lead_skin)
	for guide in [rear_thigh_sprite, rear_shin_sprite, rear_foot_sprite, lead_thigh_sprite, lead_shin_sprite, lead_foot_sprite]:
		guide.hide()
	_technique_sprite.name = "TechniqueSprite"
	add_child(_technique_sprite)
	_rear_hip_offset = (rear_thigh.position - torso.position).rotated(-torso.rotation)
	_lead_hip_offset = (lead_thigh.position - torso.position).rotated(-torso.rotation)
	art_root.position.y = BASE_ROOT_Y
	torso.rotation = deg_to_rad(-5)
	rear_thigh.position = torso.position + _rear_hip_offset.rotated(torso.rotation)
	lead_thigh.position = torso.position + _lead_hip_offset.rotated(torso.rotation)
	_place_sole(rear_thigh, rear_shin, rear_foot, Vector2(-22, 0))
	_place_sole(lead_thigh, lead_shin, lead_foot, Vector2(30, 0))
	_rear_skin.bind(rear_shin, rear_foot, false, shorts_sprite)
	_lead_skin.bind(lead_shin, lead_foot, true, shorts_sprite)
	_standing_legs = {"rear_thigh": rear_thigh.rotation, "rear_shin": rear_shin.rotation,
		"lead_thigh": lead_thigh.rotation, "lead_shin": lead_shin.rotation}
	_kick_pose_sprite = Sprite2D.new()
	_kick_pose_sprite.name = "KickPoseSprite"
	_kick_pose_sprite.texture = KICK_POSE_TEXTURE
	_kick_pose_sprite.scale = KICK_POSE_BASE_SCALE
	_kick_pose_sprite.z_index = 4
	_kick_pose_sprite.visible = false
	add_child(_kick_pose_sprite)
	for key in POSE_SPRITE_CONFIGS:
		var cfg: Dictionary = POSE_SPRITE_CONFIGS[key]
		var sprite := Sprite2D.new()
		sprite.name = cfg["node_name"]
		sprite.texture = cfg["texture"]
		sprite.position = cfg["pos"]
		sprite.scale = cfg["scale"]
		sprite.z_index = 4
		sprite.visible = false
		add_child(sprite)
		_pose_sprites[key] = sprite
	for i in POSE_GHOST_COUNT:
		var pghost := Sprite2D.new()
		pghost.name = "PoseGhost%d" % i
		pghost.z_index = 3
		pghost.visible = false
		add_child(pghost)
		_pose_ghosts.append(pghost)
	for i in KICK_GHOST_COUNT:
		var ghost := Sprite2D.new()
		ghost.name = "KickGhost%d" % i
		ghost.texture = KICK_POSE_TEXTURE
		ghost.z_index = 3
		ghost.visible = false
		add_child(ghost)
		_kick_ghosts.append(ghost)
	for i in KICK_GHOST_COUNT:
		var tghost := Sprite2D.new()
		tghost.name = "TechGhost%d" % i
		tghost.centered = false
		tghost.region_enabled = true
		tghost.region_filter_clip_enabled = true
		tghost.z_index = 0
		tghost.visible = false
		add_child(tghost)
		_tech_ghosts.append(tghost)
	for i in PUNCH_GHOST_COUNT:
		var upper_ghost := Sprite2D.new()
		upper_ghost.name = "PunchUpperGhost%d" % i
		upper_ghost.texture = rear_upper_sprite.texture
		upper_ghost.z_index = 1
		upper_ghost.visible = false
		add_child(upper_ghost)

		var fore_ghost := Sprite2D.new()
		fore_ghost.name = "PunchForeGhost%d" % i
		fore_ghost.texture = rear_fore_sprite.texture
		fore_ghost.z_index = 1
		fore_ghost.visible = false
		add_child(fore_ghost)

		_punch_ghosts.append({
			"upper": upper_ghost,
			"fore": fore_ghost,
		})
	for entry in [
		["head", head_sprite],
		["torso", torso_sprite],
		["shorts", shorts_sprite],
		["rear_upper", rear_upper_sprite],
		["rear_fore", rear_fore_sprite],
		["lead_upper", lead_upper_sprite],
		["lead_fore", lead_fore_sprite],
		["rear_thigh", rear_thigh_sprite],
		["rear_shin", rear_shin_sprite],
		["rear_foot", rear_foot_sprite],
		["lead_thigh", lead_thigh_sprite],
		["lead_shin", lead_shin_sprite],
		["lead_foot", lead_foot_sprite],
	]:
		var s: Sprite2D = entry[1]
		_front_states[entry[0]] = {
			"node": s,
			"texture": s.texture,
			"pos": s.position,
			"rot": s.rotation,
			"scale": s.scale,
			"flip_h": s.flip_h,
			"visible": s.visible,
		}

func present(
	delta: float,
	state: FighterFSM.State,
	velocity: Vector2,
	phase_progress: float,
	move: FighterMoveData
) -> void:
	_time += delta
	update_step(delta, state, velocity.x, WALK_STRIDE)
	if _technique_sprite.select_pose(state, phase_progress, move, strike_index):
		for child in get_children():
			if child is CanvasItem and child != _technique_sprite and not (child is Sprite2D and child in _tech_ghosts):
				child.hide()
		_pose_ghost_history.clear()
		_punch_ghost_history.clear()
		_kick_ghost_history.clear()
		_update_tech_ghosts(delta, state, phase_progress, move, true)
		return
	_update_tech_ghosts(delta, state, phase_progress, move, false)
	if state != FighterFSM.State.DEFEATED:
		_ko_time = 0.0
	var pose := _guard_pose()
	var use_back := false
	var is_side_kick_phase := false
	var is_punch_phase := false

	match state:
		FighterFSM.State.NEUTRAL:
			_apply_guard_shuffle(pose, delta)
		FighterFSM.State.CROUCHING:
			pose = _crouch_pose()
		FighterFSM.State.BLOCKING:
			pose = _block_pose()
		FighterFSM.State.CROUCH_BLOCKING:
			pose = _crouch_block_pose()
		FighterFSM.State.JUMP_SQUAT:
			pose = _jump_squat_pose()
		FighterFSM.State.AIRBORNE:
			if velocity.y > 200.0:
				pose = _jump_fall_pose(velocity)
			elif velocity.y < -450.0:
				pose = _jump_takeoff_pose()
			else:
				pose = _airborne_pose(velocity)
		FighterFSM.State.LANDING:
			pose = _landing_pose()
		FighterFSM.State.ATTACK_STARTUP, FighterFSM.State.ATTACK_ACTIVE, FighterFSM.State.ATTACK_RECOVERY:
			if _is_side_kick(move):
				is_side_kick_phase = true
				match state:
					FighterFSM.State.ATTACK_STARTUP:
						pose = _side_kick_startup_pose(phase_progress)
					FighterFSM.State.ATTACK_ACTIVE:
						pose = _side_kick_active_pose(phase_progress)
					_:
						pose = _side_kick_recovery_pose(phase_progress)
			elif _is_kick(move):
				match state:
					FighterFSM.State.ATTACK_STARTUP:
						pose = _kick_startup_pose(phase_progress)
					FighterFSM.State.ATTACK_ACTIVE:
						pose = _kick_active_pose(phase_progress)
					_:
						pose = _kick_recovery_pose(phase_progress)
			elif _is_crouch_kick(move):
				pose = _crouch_kick_pose(state, phase_progress)
			elif _is_air_kick(move):
				pose = _air_kick_pose(state, phase_progress)
			elif _is_crouch_punch(move):
				is_punch_phase = true
				pose = _crouch_punch_pose(state, phase_progress)
			elif _is_air_punch(move):
				is_punch_phase = true
				pose = _air_punch_pose(state, phase_progress)
			else:
				is_punch_phase = true
				match state:
					FighterFSM.State.ATTACK_STARTUP:
						pose = _punch_startup_pose(phase_progress)
					FighterFSM.State.ATTACK_ACTIVE:
						pose = _punch_active_pose(phase_progress)
					_:
						pose = _punch_recovery_pose(phase_progress)
		FighterFSM.State.HIT_STUN, FighterFSM.State.KNOCKDOWN:
			pose = _hit_pose()
		FighterFSM.State.DEFEATED:
			_ko_time += delta
			pose = _defeated_pose()

	_set_back_view(use_back)
	_update_motion_blends(delta, state, velocity, move)
	var kick_blend := _apply_side_kick_visuals(state, phase_progress, is_side_kick_phase)
	var ghost_source := _apply_extra_pose_visuals(state, velocity, phase_progress, move, kick_blend)
	_apply_punch_visuals(state, phase_progress, is_punch_phase)
	if not is_punch_phase:
		art_root.scale = Vector2.ONE
	_update_kick_ghosts(delta, kick_blend, is_side_kick_phase)
	_update_pose_ghosts(delta, ghost_source)
	# Golpes seguem o relogio do combate; filtrar outra vez atrasaria o contato.
	var attacking := state in [FighterFSM.State.ATTACK_STARTUP, FighterFSM.State.ATTACK_ACTIVE, FighterFSM.State.ATTACK_RECOVERY]
	art_root.position.y -= _walk_drop
	_apply_pose(pose, 0.0 if attacking else delta)
	var standing_punch := is_punch_phase and not _is_air_punch(move) and not _is_crouch_punch(move)
	var jump_support := state in [FighterFSM.State.JUMP_SQUAT, FighterFSM.State.LANDING]
	if state == FighterFSM.State.NEUTRAL or standing_punch or jump_support:
		var units := global_transform.x.length()
		var rear_target := Vector2(-22, 0) + rear_step / units
		var lead_target := Vector2(30, 0) + lead_step / units
		var target_drop := 0.0
		if step_direction != 0 or standing_punch or jump_support:
			var rear_drop := _required_drop(rear_thigh, rear_shin, rear_foot, rear_target, rear_pitch)
			var lead_drop := _required_drop(lead_thigh, lead_shin, lead_foot, lead_target, lead_pitch)
			target_drop = maxf(0.0, maxf(rear_drop, lead_drop))
		if _landing_squash > 0.001:
			target_drop = maxf(target_drop, _landing_squash * 4.2)
		_walk_drop = maxf(target_drop, lerpf(_walk_drop, target_drop, 1.0 if delta <= 0.0 else 1.0 - exp(-delta * WALK_RETURN_SPEED)))
		art_root.position.y += _walk_drop
		_place_sole(rear_thigh, rear_shin, rear_foot, rear_target, rear_pitch, _flex_limit_for(rear_step.y))
		_place_sole(lead_thigh, lead_shin, lead_foot, lead_target, lead_pitch, _flex_limit_for(lead_step.y))
	else:
		_walk_drop = 0.0
	_rear_skin.update_pose()
	_lead_skin.update_pose()
	if not is_punch_phase and _landing_squash > 0.001:
		var sq := _landing_squash * 0.05
		art_root.scale = Vector2(1.0 + sq, 1.0 - sq)
	_update_punch_ghosts(delta, state, phase_progress, is_punch_phase)

func _apply_guard_shuffle(pose: Dictionary, delta: float) -> void:
	var walk_target := 1.0 if step_direction != 0 else 0.0
	var w := 1.0 if delta <= 0.0 else 1.0 - exp(-delta * WALK_RETURN_SPEED)
	_walk_blend = lerpf(_walk_blend, walk_target, w)
	var rhythm := walk_twist
	var shift := walk_hips / global_transform.x.length()
	var lean := 0.023 * float(step_direction) * _walk_blend
	pose["root_x"] += shift.x
	pose["root_y"] += shift.y
	pose["torso"] += lean - 0.025 * rhythm
	pose["head"] -= lean * 0.72 - 0.016 * rhythm
	pose["lead_upper"] += WALK_ARM_SWING * rhythm
	pose["rear_upper"] -= WALK_ARM_SWING * rhythm
	pose["lead_fore"] -= WALK_FOREARM_SWING * rhythm
	pose["rear_fore"] += WALK_FOREARM_SWING * rhythm

func _guard_pose() -> Dictionary:
	var breath := sin(_time * 3.1)
	return {
		"root_x": 0.0,
		"root_y": BASE_ROOT_Y + breath * 0.7,
		"torso": deg_to_rad(-5.0 + breath * 0.8),
		"head": deg_to_rad(6.0 - breath * 0.4),
		# Os sprites permanecem neutros; apenas os pivôs montam a guarda.
		"rear_upper": deg_to_rad(15.0),
		"rear_fore": deg_to_rad(-140.0),
		"lead_upper": deg_to_rad(-18.0),
		"lead_fore": deg_to_rad(158.0),
		"rear_thigh": _standing_legs.rear_thigh,
		"rear_shin": _standing_legs.rear_shin,
		"rear_foot": -_standing_legs.rear_thigh - _standing_legs.rear_shin,
		"lead_thigh": _standing_legs.lead_thigh,
		"lead_shin": _standing_legs.lead_shin,
	}

func _flex_limit_for(foot_lift: float) -> float:
	# Pe no chao aceita mais flexao (nao pode deslizar); pe levantado respeita o limite anatomico.
	return lerpf(KNEE_FLEX_PLANTED, KNEE_FLEX_MAX, clampf(-foot_lift / 2.5, 0.0, 1.0))

func _knee_reach(upper: float, lower: float, flexion: float) -> float:
	# Distancia quadril-tornozelo para uma flexao de joelho (lei dos cossenos).
	return sqrt(upper * upper + lower * lower + 2.0 * upper * lower * cos(flexion))

# Limite suave: segue o valor ate a borda e so entao comprime, sem quinas visiveis
# na curva do joelho (derivada continua).
func _soft_limit(value: float, low: float, high: float, soft: float) -> float:
	var top := high - soft
	if value > top:
		return top + soft * (1.0 - exp(-(value - top) / soft))
	var bottom := low + soft
	if value < bottom:
		return bottom - soft * (1.0 - exp(-(bottom - value) / soft))
	return value

func _required_drop(thigh: Node2D, shin: Node2D, foot: Node2D, target: Vector2, pitch: float) -> float:
	var marker := foot.get_node("Sprite/SoleAnchor") as Marker2D
	var offset := art_root.to_local(to_global(target)) - foot.to_local(marker.global_position).rotated(pitch) - thigh.position
	# O quadril desce so o necessario para o joelho continuar semiflexionado.
	var reach := _knee_reach(shin.position.length(), foot.position.length(), KNEE_FLEX_MIN) - KNEE_SOFT_ZONE
	return offset.y - sqrt(maxf(0, reach * reach - offset.x * offset.x))

func _place_sole(thigh: Node2D, shin: Node2D, foot: Node2D, sole_target: Vector2, pitch := 0.0, flex_max := KNEE_FLEX_PLANTED) -> void:
	var marker := foot.get_node("Sprite/SoleAnchor") as Marker2D
	var ankle := art_root.to_local(to_global(sole_target)) - foot.to_local(marker.global_position).rotated(pitch)
	var offset := ankle - thigh.position
	var upper := shin.position.length()
	var lower := foot.position.length()
	var reach := _soft_limit(offset.length(), _knee_reach(upper, lower, flex_max), _knee_reach(upper, lower, KNEE_FLEX_MIN), KNEE_SOFT_ZONE)
	reach = clampf(reach, absf(upper - lower) + 0.01, upper + lower - 0.01)
	var bend := acos(clampf((upper * upper + reach * reach - lower * lower) / (2 * upper * reach), -1, 1))
	thigh.rotation = offset.angle() - PI / 2 - bend
	var raw_shin := PI - acos(clampf((upper * upper + lower * lower - reach * reach) / (2 * upper * lower), -1, 1))
	shin.rotation = clampf(raw_shin, KNEE_FLEX_MIN, flex_max)
	foot.rotation = pitch - thigh.rotation - shin.rotation

func _block_pose() -> Dictionary:
	var pose := _guard_pose()
	pose["torso"] = deg_to_rad(-8.0)
	pose["head"] = deg_to_rad(9.0)
	pose["rear_upper"] = deg_to_rad(10.0)
	pose["rear_fore"] = deg_to_rad(-150.0)
	pose["lead_upper"] = deg_to_rad(-12.0)
	pose["lead_fore"] = deg_to_rad(170.0)
	return pose

func _crouch_pose() -> Dictionary:
	var pose := _guard_pose()
	var breath := sin(_time * 3.8)
	pose["torso"] = deg_to_rad(18.0 + breath * 0.6)
	pose["head"] = deg_to_rad(-12.0)
	pose["rear_upper"] = deg_to_rad(12.0)
	pose["rear_fore"] = deg_to_rad(-142.0)
	pose["lead_upper"] = deg_to_rad(-24.0)
	pose["lead_fore"] = deg_to_rad(154.0)
	pose["rear_thigh"] = deg_to_rad(60.0)
	pose["rear_shin"] = deg_to_rad(-88.0)
	pose["rear_foot"] = deg_to_rad(28.0)
	pose["lead_thigh"] = deg_to_rad(-62.0)
	pose["lead_shin"] = deg_to_rad(92.0)
	return _anchor_lead_sole(pose)

func _crouch_block_pose() -> Dictionary:
	var pose := _crouch_pose()
	pose["torso"] = deg_to_rad(14.0)
	pose["head"] = deg_to_rad(-6.0)
	pose["rear_upper"] = deg_to_rad(4.0)
	pose["rear_fore"] = deg_to_rad(-154.0)
	pose["lead_upper"] = deg_to_rad(-16.0)
	pose["lead_fore"] = deg_to_rad(168.0)
	return _anchor_lead_sole(pose)

func _jump_squat_pose() -> Dictionary:
	var pose := _guard_pose()
	pose["torso"] = deg_to_rad(12.0)
	pose["head"] = deg_to_rad(-8.0)
	pose["rear_upper"] = deg_to_rad(24.0)
	pose["rear_fore"] = deg_to_rad(-136.0)
	pose["lead_upper"] = deg_to_rad(-28.0)
	pose["lead_fore"] = deg_to_rad(148.0)
	pose["root_y"] += 3.2
	return pose

func _jump_takeoff_pose() -> Dictionary:
	var pose := _guard_pose()
	pose["root_y"] = BASE_ROOT_Y - 3.0
	pose["torso"] = deg_to_rad(8.0)
	pose["head"] = deg_to_rad(-4.0)
	pose["rear_upper"] = deg_to_rad(10.0)
	pose["rear_fore"] = deg_to_rad(-145.0)
	pose["lead_upper"] = deg_to_rad(-28.0)
	pose["lead_fore"] = deg_to_rad(155.0)
	pose["rear_thigh"] = deg_to_rad(-25.0)
	pose["rear_shin"] = deg_to_rad(42.0)
	pose["rear_foot"] = deg_to_rad(14.0)
	pose["lead_thigh"] = deg_to_rad(-36.0)
	pose["lead_shin"] = deg_to_rad(56.0)
	pose["lead_foot"] = deg_to_rad(-8.0)
	return pose

func _jump_fall_pose(velocity: Vector2) -> Dictionary:
	var pose := _guard_pose()
	var fall_t := clampf((velocity.y - 180.0) / 500.0, 0.0, 1.0)
	pose["root_y"] = BASE_ROOT_Y - 1.0
	pose["torso"] = deg_to_rad(lerpf(6.0, 2.0, fall_t))
	pose["head"] = deg_to_rad(lerpf(-4.0, 2.0, fall_t))
	pose["rear_upper"] = deg_to_rad(22.0)
	pose["rear_fore"] = deg_to_rad(-134.0)
	pose["lead_upper"] = deg_to_rad(-26.0)
	pose["lead_fore"] = deg_to_rad(150.0)
	for side in ["rear", "lead"]:
		var thigh: String = side + "_thigh"
		var shin: String = side + "_shin"
		pose[thigh] = lerpf(deg_to_rad(-32.0), pose[thigh], fall_t)
		pose[shin] = lerpf(deg_to_rad(55.0), pose[shin], fall_t)
		pose[side + "_foot"] = -pose[thigh] - pose[shin]
	return pose

func _landing_pose() -> Dictionary:
	var pose := _guard_pose()
	pose["torso"] = deg_to_rad(14.0)
	pose["head"] = deg_to_rad(-8.0)
	pose["rear_upper"] = deg_to_rad(18.0)
	pose["rear_fore"] = deg_to_rad(-140.0)
	pose["lead_upper"] = deg_to_rad(-24.0)
	pose["lead_fore"] = deg_to_rad(154.0)
	pose["root_y"] += 3.8
	return pose

func _airborne_pose(velocity: Vector2) -> Dictionary:
	var pose := _guard_pose()
	var rising := clampf(-velocity.y / 740.0, 0.0, 1.0)
	var falling := clampf(velocity.y / 520.0, 0.0, 1.0)
	pose["root_y"] = BASE_ROOT_Y - 2.0
	pose["torso"] = deg_to_rad(lerpf(4.0, 10.0, rising))
	pose["head"] = deg_to_rad(-6.0)
	pose["rear_upper"] = deg_to_rad(18.0)
	pose["rear_fore"] = deg_to_rad(-142.0)
	pose["lead_upper"] = deg_to_rad(-22.0)
	pose["lead_fore"] = deg_to_rad(156.0)
	pose["rear_thigh"] = deg_to_rad(lerpf(lerpf(-28.0, -48.0, rising), -14.0, falling))
	pose["rear_shin"] = deg_to_rad(lerpf(lerpf(56.0, 88.0, rising), 28.0, falling))
	pose["rear_foot"] = deg_to_rad(-10.0)
	pose["lead_thigh"] = deg_to_rad(lerpf(lerpf(-40.0, -62.0, rising), -20.0, falling))
	pose["lead_shin"] = deg_to_rad(lerpf(lerpf(68.0, 96.0, rising), 34.0, falling))
	pose["lead_foot"] = deg_to_rad(-12.0)
	return pose

func _crouch_punch_pose(state: FighterFSM.State, progress: float) -> Dictionary:
	var base := _crouch_pose()
	var extended := _crouch_pose()
	extended["root_x"] = 4.5
	extended["torso"] = deg_to_rad(22.0)
	extended["head"] = deg_to_rad(-14.0)
	extended["rear_upper"] = deg_to_rad(-82.0)
	extended["rear_fore"] = deg_to_rad(0.0)
	extended["lead_upper"] = deg_to_rad(-16.0)
	extended["lead_fore"] = deg_to_rad(158.0)
	extended = _anchor_lead_sole(extended)
	extended["root_x"] += 4.5
	return _three_phase_blend(base, extended, state, progress)

func _crouch_kick_pose(state: FighterFSM.State, progress: float) -> Dictionary:
	var base := _crouch_pose()
	var sweep := _crouch_pose()
	sweep["torso"] = deg_to_rad(-20.0)
	sweep["head"] = deg_to_rad(12.0)
	sweep["rear_upper"] = deg_to_rad(32.0)
	sweep["rear_fore"] = deg_to_rad(-98.0)
	sweep["lead_upper"] = deg_to_rad(-18.0)
	sweep["lead_fore"] = deg_to_rad(158.0)
	sweep["rear_thigh"] = deg_to_rad(-68.0)
	sweep["rear_shin"] = deg_to_rad(-6.0)
	sweep["rear_foot"] = deg_to_rad(-10.0)
	sweep["lead_thigh"] = deg_to_rad(-58.0)
	sweep["lead_shin"] = deg_to_rad(88.0)
	sweep = _anchor_lead_sole(sweep)
	sweep["root_x"] += 5.0
	return _three_phase_blend(base, sweep, state, progress)

func _air_punch_pose(state: FighterFSM.State, progress: float) -> Dictionary:
	var base := _airborne_pose(Vector2.ZERO)
	var strike := _airborne_pose(Vector2.ZERO)
	strike["torso"] = deg_to_rad(16.0)
	strike["head"] = deg_to_rad(-10.0)
	strike["rear_upper"] = deg_to_rad(-62.0)
	strike["rear_fore"] = deg_to_rad(0.0)
	strike["lead_upper"] = deg_to_rad(-14.0)
	strike["lead_fore"] = deg_to_rad(158.0)
	return _three_phase_blend(base, strike, state, progress)

func _air_kick_pose(state: FighterFSM.State, progress: float) -> Dictionary:
	var base := _airborne_pose(Vector2.ZERO)
	var kick := _airborne_pose(Vector2.ZERO)
	kick["torso"] = deg_to_rad(-16.0)
	kick["head"] = deg_to_rad(10.0)
	kick["rear_upper"] = deg_to_rad(36.0)
	kick["rear_fore"] = deg_to_rad(-88.0)
	kick["lead_upper"] = deg_to_rad(-20.0)
	kick["lead_fore"] = deg_to_rad(156.0)
	kick["rear_thigh"] = deg_to_rad(-66.0)
	kick["rear_shin"] = deg_to_rad(-4.0)
	kick["rear_foot"] = deg_to_rad(-12.0)
	kick["lead_thigh"] = deg_to_rad(-54.0)
	kick["lead_shin"] = deg_to_rad(90.0)
	return _three_phase_blend(base, kick, state, progress)

func _three_phase_blend(
	rest_pose: Dictionary,
	strike_pose: Dictionary,
	state: FighterFSM.State,
	progress: float
) -> Dictionary:
	match state:
		FighterFSM.State.ATTACK_STARTUP:
			return _pose_lerp(rest_pose, strike_pose, _ease_out_cubic(progress))
		FighterFSM.State.ATTACK_ACTIVE:
			return strike_pose
		_:
			return _pose_lerp(strike_pose, rest_pose, _ease_out_cubic(progress))

func _pose_lerp(from: Dictionary, to: Dictionary, weight: float) -> Dictionary:
	var result := from.duplicate()
	var amount := clampf(weight, 0.0, 1.0)
	for key in to:
		var start: float = from.get(key, to[key])
		result[key] = lerpf(start, float(to[key]), amount)
	return result

func _anchor_lead_sole(pose: Dictionary) -> Dictionary:
	var guard := _guard_pose()
	var guard_hip := _lead_hip_offset.rotated(guard["torso"])
	var hip := _lead_hip_offset.rotated(pose["torso"])
	var guard_ankle := lead_shin.position.rotated(guard["lead_thigh"]) + lead_foot.position.rotated(guard["lead_thigh"] + guard["lead_shin"])
	var ankle := lead_shin.position.rotated(pose["lead_thigh"]) + lead_foot.position.rotated(pose["lead_thigh"] + pose["lead_shin"])
	pose["root_x"] = (guard_hip.x + guard_ankle.x) - (hip.x + ankle.x)
	pose["root_y"] = guard["root_y"] + (guard_hip.y + guard_ankle.y) - (hip.y + ankle.y)
	pose["lead_foot"] = -pose["lead_thigh"] - pose["lead_shin"]
	return pose

func _punch_startup_pose(progress: float) -> Dictionary:
	var pose := _guard_pose()
	var normalized := clampf(progress, 0.0, 1.0)
	var load_amount := _smooth(minf(normalized / 0.28, 1.0))
	var drive_amount := _ease_out_cubic(clampf((normalized - 0.28) / 0.72, 0.0, 1.0))
	# Transferencia de peso: recua sutilmente na carga e projeta no eixo durante o direto.
	pose["root_x"] = lerpf(0.0, -1.5, load_amount)
	# Tronco gira para tras (~3° a mais que a guarda) para carregar
	pose["torso"] = lerpf(pose["torso"], deg_to_rad(-8.0), load_amount)
	pose["head"] = lerpf(pose["head"], deg_to_rad(8.0), load_amount)
	# Ombros acompanham o tronco para tras (offset ~+3° cada)
	pose["rear_upper"] = lerpf(pose["rear_upper"], deg_to_rad(18.0), load_amount)
	pose["rear_fore"] = lerpf(pose["rear_fore"], deg_to_rad(-145.0), load_amount)
	pose["lead_upper"] = lerpf(pose["lead_upper"], deg_to_rad(-22.0), load_amount)
	pose["lead_fore"] = lerpf(pose["lead_fore"], deg_to_rad(155.0), load_amount)
	# Quadril carrega: perna traseira flexiona, dianteira firma
	pose["rear_thigh"] = lerpf(pose["rear_thigh"], deg_to_rad(20.0), load_amount)
	pose["rear_shin"] = lerpf(pose["rear_shin"], deg_to_rad(-25.0), load_amount)
	pose["lead_thigh"] = lerpf(pose["lead_thigh"], deg_to_rad(-12.0), load_amount)
	pose["lead_shin"] = lerpf(pose["lead_shin"], deg_to_rad(16.0), load_amount)

	# Tronco gira para frente no eixo (sutil, ~6°). Ombros e quadril
	# acompanham a rotacao para que o corpo se mova como uma unidade.
	pose["root_x"] = lerpf(pose["root_x"], 4.0, drive_amount)
	pose["root_y"] += 0.9 * drive_amount
	pose["torso"] = lerpf(pose["torso"], deg_to_rad(6.0), drive_amount)
	pose["head"] = lerpf(pose["head"], deg_to_rad(-2.0), drive_amount)
	# Ombro traseiro avanca com o tronco + extensao do soco
	pose["rear_upper"] = lerpf(pose["rear_upper"], deg_to_rad(-89.0), drive_amount)
	pose["rear_fore"] = lerpf(pose["rear_fore"], deg_to_rad(0.0), drive_amount)
	# Ombro dianteiro acompanha a rotacao e protege o rosto
	pose["lead_upper"] = lerpf(pose["lead_upper"], deg_to_rad(-18.0), drive_amount)
	pose["lead_fore"] = lerpf(pose["lead_fore"], deg_to_rad(158.0), drive_amount)
	# Quadril empurra: perna traseira estica, dianteira planta
	pose["rear_thigh"] = lerpf(pose["rear_thigh"], deg_to_rad(8.0), drive_amount)
	pose["rear_shin"] = lerpf(pose["rear_shin"], deg_to_rad(-12.0), drive_amount)
	pose["lead_thigh"] = lerpf(pose["lead_thigh"], deg_to_rad(-30.0), drive_amount)
	pose["lead_shin"] = lerpf(pose["lead_shin"], deg_to_rad(34.0), drive_amount)
	return pose

func _punch_active_pose(progress: float) -> Dictionary:
	var pose := _guard_pose()
	# Sustenta a rotacao do tronco com ombros e quadril alinhados.
	var amount := _smooth(progress)
	pose["root_x"] = lerpf(4.0, 4.5, amount)
	pose["root_y"] += 0.9
	pose["torso"] = lerpf(deg_to_rad(6.0), deg_to_rad(7.0), amount)
	pose["head"] = deg_to_rad(-2.0)
	# Ombros seguem o tronco
	pose["rear_upper"] = lerpf(deg_to_rad(-89.0), deg_to_rad(-91.0), amount)
	pose["rear_fore"] = lerpf(deg_to_rad(0.0), deg_to_rad(2.0), amount)
	pose["lead_upper"] = deg_to_rad(-18.0)
	pose["lead_fore"] = deg_to_rad(158.0)
	# Pernas sustentam a posicao do drive
	pose["rear_thigh"] = deg_to_rad(8.0)
	pose["rear_shin"] = deg_to_rad(-12.0)
	pose["lead_thigh"] = deg_to_rad(-30.0)
	pose["lead_shin"] = deg_to_rad(34.0)
	return pose

func _punch_recovery_pose(progress: float) -> Dictionary:
	var guard := _guard_pose()
	var pose := guard.duplicate()
	var amount := _ease_out_cubic(progress)
	pose["root_x"] = lerpf(4.5, 0.0, amount)
	pose["root_y"] += 0.9 * (1.0 - amount)
	pose["torso"] = lerpf(deg_to_rad(7.0), guard["torso"], amount)
	pose["head"] = lerpf(deg_to_rad(-2.0), guard["head"], amount)
	# Ombros e pernas voltam a guarda junto com o tronco
	pose["rear_upper"] = lerpf(deg_to_rad(-91.0), guard["rear_upper"], amount)
	pose["rear_fore"] = lerpf(deg_to_rad(2.0), guard["rear_fore"], amount)
	pose["lead_upper"] = guard["lead_upper"]
	pose["lead_fore"] = lerpf(deg_to_rad(158.0), guard["lead_fore"], amount)
	pose["rear_thigh"] = lerpf(deg_to_rad(8.0), guard["rear_thigh"], amount)
	pose["rear_shin"] = lerpf(deg_to_rad(-12.0), guard["rear_shin"], amount)
	pose["lead_thigh"] = lerpf(deg_to_rad(-30.0), guard["lead_thigh"], amount)
	pose["lead_shin"] = lerpf(deg_to_rad(34.0), guard["lead_shin"], amount)
	return pose

# ─── Teep traseiro (original) ────────────────────────────────────────────────
# Carga curta, joelho conduz, quadril empurra e recolhe antes de pousar.
# As poses nas fronteiras sao compartilhadas entre as fases.
func _kick_startup_pose(progress: float) -> Dictionary:
	var t := clampf(progress, 0.0, 1.0)
	if t < 0.22:
		return _kick_blend(_guard_pose(), _kick_key_pose(&"load"), t / 0.22)
	if t < 0.62:
		return _kick_blend(_kick_key_pose(&"load"), _kick_key_pose(&"chamber"), (t - 0.22) / 0.40)
	return _kick_blend(_kick_key_pose(&"chamber"), _kick_key_pose(&"contact"), (t - 0.62) / 0.38)

func _kick_active_pose(progress: float) -> Dictionary:
	return _kick_blend(_kick_key_pose(&"contact"), _kick_key_pose(&"push"), progress)

func _kick_recovery_pose(progress: float) -> Dictionary:
	var t := clampf(progress, 0.0, 1.0)
	if t < 0.42:
		return _kick_blend(_kick_key_pose(&"push"), _kick_key_pose(&"recoil"), t / 0.42)
	if t < 0.86:
		return _kick_blend(_kick_key_pose(&"recoil"), _kick_key_pose(&"land"), (t - 0.42) / 0.44)
	return _kick_blend(_kick_key_pose(&"land"), _guard_pose(), (t - 0.86) / 0.14)

func _kick_key_pose(key: StringName) -> Dictionary:
	var pose := _guard_pose()
	# Angulos locais: tronco, cabeca, braco/antebraco traseiro, dianteiro,
	# coxa/canela traseira, coxa/canela de apoio, tornozelo de ataque.
	var angles: Array
	match key:
		&"load":
			angles = [-8, 8, 18, -146, -14, 163, 22, -30, -19, 29, 8]
		&"chamber":
			angles = [-12, 10, 8, -148, -10, 166, -72, 104, -9, 17, -12]
		&"contact":
			angles = [-10, 9, 24, -140, -12, 166, -88, 5, -22, 22, -20]
		&"push":
			angles = [-12, 10, 28, -138, -10, 164, -90, 2, -25, 25, -22]
		&"recoil":
			angles = [-9, 8, 14, -146, -12, 164, -68, 98, -14, 20, -10]
		_: # Pouso com joelho macio, seguido de assentamento na guarda.
			angles = [-6, 7, 16, -142, -17, 160, 12, -14, -17, 23, 2]
	var keys := ["torso", "head", "rear_upper", "rear_fore", "lead_upper", "lead_fore", "rear_thigh", "rear_shin", "lead_thigh", "lead_shin", "rear_foot"]
	for i in keys.size():
		pose[keys[i]] = deg_to_rad(float(angles[i]))
	return pose

# ─── Chute lateral de Muay Thai ──────────────────────────────────────────────
# Mecânica: rotação ampla do quadril, torso inclina para longe do chute,
# perna de ataque estende totalmente com impacto pelo calcanhar/lâmina do pé,
# braço traseiro abre para contrabalançar.
func _side_kick_startup_pose(progress: float) -> Dictionary:
	var t := clampf(progress, 0.0, 1.0)
	if t < 0.18:
		# Guarda → Carga: transferir peso, preparar rotação do quadril
		return _kick_blend(_guard_pose(), _side_kick_key_pose(&"load"), t / 0.18)
	if t < 0.48:
		# Carga → Câmara: joelho sobe alto, quadril começa a girar
		return _kick_blend(_side_kick_key_pose(&"load"), _side_kick_key_pose(&"chamber"), (t - 0.18) / 0.30)
	# Câmara → Contato: extensão explosiva, quadril gira completamente
	return _kick_blend(_side_kick_key_pose(&"chamber"), _side_kick_key_pose(&"contact"), (t - 0.48) / 0.52)

func _side_kick_active_pose(progress: float) -> Dictionary:
	# Contato → Empurrão: sustenta extensão total com penetração
	return _kick_blend(_side_kick_key_pose(&"contact"), _side_kick_key_pose(&"push"), progress)

func _side_kick_recovery_pose(progress: float) -> Dictionary:
	var t := clampf(progress, 0.0, 1.0)
	if t < 0.38:
		# Empurrão → Recolhimento: perna volta a câmara
		return _kick_blend(_side_kick_key_pose(&"push"), _side_kick_key_pose(&"recoil"), t / 0.38)
	if t < 0.82:
		# Recolhimento → Pouso: pé volta ao chão
		return _kick_blend(_side_kick_key_pose(&"recoil"), _side_kick_key_pose(&"land"), (t - 0.38) / 0.44)
	# Pouso → Guarda: assentar peso e voltar à posição neutra
	return _kick_blend(_side_kick_key_pose(&"land"), _guard_pose(), (t - 0.82) / 0.18)

func _side_kick_key_pose(key: StringName) -> Dictionary:
	var pose := _guard_pose()
	# Ordem dos ângulos:
	# torso, head, rear_upper, rear_fore, lead_upper, lead_fore,
	# rear_thigh, rear_shin, lead_thigh, lead_shin, rear_foot
	var angles: Array
	match key:
		&"load":
			# Perna da frente firma no chão; perna de trás prepara o arco.
			angles = [-8, 8, 20, -135, -18, 158, 22, -28, -15, 19, 6]
		&"chamber":
			# Joelho sobe em arco; quadril começa a virar e braço traseiro abre.
			angles = [-14, 12, 28, -95, -20, 158, -55, 85, -15, 18, -10]
		&"contact":
			# Arco completo no alvo (altura do peito/ombro): perna de trás estendida,
			# perna da frente plantada firme, braço de trás contrabalançando para baixo/trás.
			angles = [-22, 16, 42, -58, -22, 158, -102, 5, -16, 18, -18]
		&"push":
			# Penetração no impacto mantendo a base firme no chão.
			angles = [-24, 18, 46, -52, -22, 158, -106, 3, -16, 18, -20]
		&"recoil":
			# Perna de trás recolhe pelo mesmo arco enquanto o quadril retorna.
			angles = [-12, 10, 26, -105, -20, 158, -52, 82, -15, 18, -10]
		_: # land — Pouso suave na guarda.
			angles = [-7, 7, 16, -138, -18, 158, 12, -16, -15, 19, 3]
	var keys := ["torso", "head", "rear_upper", "rear_fore", "lead_upper", "lead_fore", "rear_thigh", "rear_shin", "lead_thigh", "lead_shin", "rear_foot"]
	for i in keys.size():
		pose[keys[i]] = deg_to_rad(float(angles[i]))
	return pose

func _kick_blend(from: Dictionary, to: Dictionary, progress: float) -> Dictionary:
	var pose := from.duplicate()
	var amount := _smooth(progress)
	for key in to:
		var start: float = from.get(key, -from["rear_thigh"] - from["rear_shin"] if key == "rear_foot" else to[key])
		pose[key] = lerpf(start, to[key], amount)
	return _anchor_lead_sole(pose)

func _hit_pose() -> Dictionary:
	var pose := _guard_pose()
	pose["torso"] = deg_to_rad(-17.0)
	pose["head"] = deg_to_rad(-14.0)
	pose["rear_upper"] = deg_to_rad(48.0)
	pose["rear_fore"] = deg_to_rad(-112.0)
	pose["lead_upper"] = deg_to_rad(-48.0)
	pose["lead_fore"] = deg_to_rad(122.0)
	return pose

func _defeated_pose() -> Dictionary:
	var pose := _hit_pose()
	if _ko_time < 0.14:
		var stagger := _ko_time / 0.14
		pose["torso"] = deg_to_rad(lerpf(-17.0, -24.0, stagger))
		return pose
	var fall := clampf((_ko_time - 0.14) / 0.18, 0.0, 1.0)
	var ease_fall := fall * fall
	pose["root_x"] = lerpf(0.0, -14.0, ease_fall)
	pose["root_y"] = BASE_ROOT_Y + lerpf(0.0, 26.0, ease_fall)
	pose["torso"] = deg_to_rad(lerpf(-24.0, -86.0, ease_fall))
	pose["head"] = deg_to_rad(lerpf(-14.0, -6.0, ease_fall))
	pose["rear_upper"] = deg_to_rad(lerpf(48.0, 72.0, ease_fall))
	pose["rear_fore"] = deg_to_rad(lerpf(-112.0, -30.0, ease_fall))
	pose["lead_upper"] = deg_to_rad(lerpf(-48.0, -80.0, ease_fall))
	pose["lead_fore"] = deg_to_rad(lerpf(122.0, 32.0, ease_fall))
	pose["rear_thigh"] = deg_to_rad(lerpf(15.0, -72.0, ease_fall))
	pose["rear_shin"] = deg_to_rad(lerpf(-19.0, 18.0, ease_fall))
	pose["lead_thigh"] = deg_to_rad(lerpf(-15.0, -80.0, ease_fall))
	pose["lead_shin"] = deg_to_rad(lerpf(19.0, 14.0, ease_fall))
	return pose

func _apply_pose(pose: Dictionary, delta: float) -> void:
	var weight := 1.0 if delta <= 0.0 else 1.0 - exp(-delta * 18.0)
	art_root.position.x = lerpf(art_root.position.x, pose["root_x"], weight)
	art_root.position.y = lerpf(art_root.position.y, pose["root_y"], weight)
	_set_rotation(torso, pose["torso"], weight)
	rear_thigh.position = torso.position + _rear_hip_offset.rotated(torso.rotation)
	lead_thigh.position = torso.position + _lead_hip_offset.rotated(torso.rotation)
	_set_rotation(head, pose["head"], weight)
	_set_rotation(rear_upper_arm, pose["rear_upper"], weight)
	_set_rotation(rear_forearm, pose["rear_fore"], weight)
	_set_rotation(lead_upper_arm, pose["lead_upper"], weight)
	_set_rotation(lead_forearm, pose["lead_fore"], weight)
	_set_rotation(rear_thigh, pose["rear_thigh"], weight)
	_set_rotation(rear_shin, pose["rear_shin"], weight)
	_set_rotation(lead_thigh, pose["lead_thigh"], weight)
	_set_rotation(lead_shin, pose["lead_shin"], weight)
	var rear_foot_target: float = pose.get("rear_foot", -rear_thigh.rotation - rear_shin.rotation)
	var lead_foot_target: float = pose.get("lead_foot", -lead_thigh.rotation - lead_shin.rotation)
	rear_foot.rotation = lerp_angle(rear_foot.rotation, rear_foot_target, weight)
	lead_foot.rotation = lerp_angle(lead_foot.rotation, lead_foot_target, weight)

func _set_rotation(node: Node2D, target: float, weight: float) -> void:
	node.rotation = lerp_angle(node.rotation, target, weight)

func _smooth(value: float) -> float:
	var clamped := clampf(value, 0.0, 1.0)
	return clamped * clamped * (3.0 - 2.0 * clamped)

func _ease_out_cubic(value: float) -> float:
	var clamped := clampf(value, 0.0, 1.0)
	var inv := 1.0 - clamped
	return 1.0 - inv * inv * inv

func _apply_side_kick_visuals(
	state: FighterFSM.State,
	phase_progress: float,
	is_side_kick_phase: bool
) -> float:
	var kick_blend := 0.0
	var pose_rot := KICK_CONTACT_ANGLE
	var pose_scale := KICK_POSE_BASE_SCALE

	if is_side_kick_phase:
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

	var art_alpha := 1.0 - kick_blend
	art_root.visible = art_alpha > 0.01
	art_root.modulate.a = art_alpha

	_kick_pose_sprite.visible = kick_blend > 0.01
	_kick_pose_sprite.modulate = Color(1.0, 1.0, 1.0, kick_blend)
	var support := KICK_SUPPORT_PIXEL - KICK_POSE_TEXTURE.get_size() * 0.5
	_kick_pose_sprite.position = -(support * pose_scale).rotated(pose_rot)
	_kick_pose_sprite.rotation = pose_rot
	_kick_pose_sprite.scale = pose_scale
	return kick_blend

func _update_motion_blends(
	delta: float,
	state: FighterFSM.State,
	velocity: Vector2,
	move: FighterMoveData
) -> void:
	var is_crouch_move := (_is_crouch_punch(move) or _is_crouch_kick(move)) and state in [
		FighterFSM.State.ATTACK_STARTUP,
		FighterFSM.State.ATTACK_ACTIVE,
		FighterFSM.State.ATTACK_RECOVERY,
	]
	var is_air_move := (_is_air_punch(move) or _is_air_kick(move)) and state in [
		FighterFSM.State.ATTACK_STARTUP,
		FighterFSM.State.ATTACK_ACTIVE,
		FighterFSM.State.ATTACK_RECOVERY,
	]
	var crouch_target := 1.0 if (state == FighterFSM.State.CROUCHING or state == FighterFSM.State.CROUCH_BLOCKING or is_crouch_move) else 0.0
	var jump_target := 0.0
	if is_air_move:
		jump_target = 1.0
	elif state == FighterFSM.State.AIRBORNE:
		if velocity.y > 260.0:
			# Cross-fade back to articulated ArtRoot legs reaching for the ground before landing
			jump_target = 1.0 - smoothstep(260.0, 520.0, velocity.y)
		else:
			jump_target = 1.0

	if delta <= 0.0:
		_crouch_blend = crouch_target
		_jump_blend = jump_target
		_landing_squash = 0.0
		_was_airborne = jump_target > 0.5
		return

	var grounded_now := jump_target < 0.5 and state in [
		FighterFSM.State.NEUTRAL,
		FighterFSM.State.LANDING,
		FighterFSM.State.CROUCHING,
		FighterFSM.State.BLOCKING,
		FighterFSM.State.CROUCH_BLOCKING,
	]
	if _was_airborne and grounded_now:
		_landing_squash = 1.0
	else:
		_landing_squash = maxf(_landing_squash - delta * 7.5, 0.0)
	_was_airborne = (state == FighterFSM.State.AIRBORNE or is_air_move)

	_crouch_blend = move_toward(_crouch_blend, crouch_target, delta * 12.0)
	_jump_blend = move_toward(_jump_blend, jump_target, delta * 11.0)

func _apply_extra_pose_visuals(
	state: FighterFSM.State,
	velocity: Vector2,
	phase_progress: float,
	move: FighterMoveData,
	kick_blend: float
) -> Sprite2D:
	for key in _pose_sprites:
		var sprite: Sprite2D = _pose_sprites[key]
		sprite.visible = false

	var active_blend := 0.0
	var ghost_source: Sprite2D = null
	var t := clampf(phase_progress, 0.0, 1.0)
	var sq := _landing_squash * 0.08
	var squash_vec := Vector2(1.0 + sq, 1.0 - sq)

	if _is_crouch_punch(move) and state in [FighterFSM.State.ATTACK_STARTUP, FighterFSM.State.ATTACK_ACTIVE, FighterFSM.State.ATTACK_RECOVERY]:
		var res := _apply_attack_pose_sprite("crouch_punch", "crouch", state, t)
		active_blend = res["blend"]
		ghost_source = res["ghost_source"]
	elif _is_crouch_kick(move) and state in [FighterFSM.State.ATTACK_STARTUP, FighterFSM.State.ATTACK_ACTIVE, FighterFSM.State.ATTACK_RECOVERY]:
		var res := _apply_attack_pose_sprite("crouch_kick", "crouch", state, t)
		active_blend = res["blend"]
		ghost_source = res["ghost_source"]
	elif _is_air_punch(move) and state in [FighterFSM.State.ATTACK_STARTUP, FighterFSM.State.ATTACK_ACTIVE, FighterFSM.State.ATTACK_RECOVERY]:
		var res := _apply_attack_pose_sprite("air_punch", "jump", state, t)
		active_blend = res["blend"]
		ghost_source = res["ghost_source"]
	elif _is_air_kick(move) and state in [FighterFSM.State.ATTACK_STARTUP, FighterFSM.State.ATTACK_ACTIVE, FighterFSM.State.ATTACK_RECOVERY]:
		var res := _apply_attack_pose_sprite("air_kick", "jump", state, t)
		active_blend = res["blend"]
		ghost_source = res["ghost_source"]
	elif _crouch_blend > 0.01 and _jump_blend <= 0.01:
		var crouch_sprite: Sprite2D = _pose_sprites["crouch"]
		var cfg: Dictionary = POSE_SPRITE_CONFIGS["crouch"]
		var breath := sin(_time * 3.8) * 0.45
		var drop := lerpf(-6.0, 0.0, _smooth(_crouch_blend))
		crouch_sprite.visible = true
		crouch_sprite.modulate = Color(1.0, 1.0, 1.0, _crouch_blend)
		crouch_sprite.position = cfg["pos"] + Vector2(-1.5 if state == FighterFSM.State.CROUCH_BLOCKING else 0.0, breath + drop + sq * 12.0)
		crouch_sprite.rotation = lerpf(-0.04, 0.0, _crouch_blend)
		crouch_sprite.scale = cfg["scale"] * squash_vec * (Vector2(0.98, 0.99) if state == FighterFSM.State.CROUCH_BLOCKING else Vector2.ONE)
		active_blend = _crouch_blend
	elif _jump_blend > 0.01:
		var jump_sprite: Sprite2D = _pose_sprites["jump"]
		var cfg: Dictionary = POSE_SPRITE_CONFIGS["jump"]
		var speed_stretch := clampf(absf(velocity.y) / 950.0, 0.0, 0.07)
		var hover := sin(_time * 7.5) * 0.6 if absf(velocity.y) < 120.0 else 0.0
		jump_sprite.visible = true
		jump_sprite.modulate = Color(1.0, 1.0, 1.0, _jump_blend)
		jump_sprite.position = cfg["pos"] + Vector2(0.0, hover + lerpf(5.0, 0.0, _jump_blend))
		jump_sprite.rotation = clampf(velocity.y / 3800.0, -0.09, 0.11)
		jump_sprite.scale = cfg["scale"] * Vector2(1.0 - speed_stretch * 0.45, 1.0 + speed_stretch)
		active_blend = _jump_blend
		if state == FighterFSM.State.AIRBORNE and velocity.y < -260.0:
			ghost_source = jump_sprite

	var combined_blend := maxf(kick_blend, active_blend)
	var art_alpha := 1.0 - combined_blend
	art_root.visible = art_alpha > 0.01
	art_root.modulate.a = art_alpha
	return ghost_source

func _apply_attack_pose_sprite(
	attack_key: String,
	rest_key: String,
	state: FighterFSM.State,
	t: float
) -> Dictionary:
	var attack_sprite: Sprite2D = _pose_sprites[attack_key]
	var rest_sprite: Sprite2D = _pose_sprites[rest_key]
	var attack_cfg: Dictionary = POSE_SPRITE_CONFIGS[attack_key]
	var rest_cfg: Dictionary = POSE_SPRITE_CONFIGS[rest_key]

	var pos: Vector2 = attack_cfg["pos"]
	var rot: float = 0.0
	var scl: Vector2 = attack_cfg["scale"]
	var rest_pos: Vector2 = rest_cfg["pos"]
	var rest_rot: float = 0.0
	var rest_scl: Vector2 = rest_cfg["scale"]
	var attack_alpha := 1.0

	match state:
		FighterFSM.State.ATTACK_STARTUP:
			if t < 0.28:
				attack_alpha = 0.0
				var windup := _smooth(t / 0.28)
				rest_pos += Vector2(lerpf(0.0, -5.0, windup), lerpf(0.0, 2.0, windup))
				rest_rot = lerpf(0.0, -0.08, windup)
				rest_scl *= Vector2(lerpf(1.0, 0.95, windup), lerpf(1.0, 1.04, windup))
			elif t < 0.80:
				var p := (t - 0.28) / 0.52
				attack_alpha = _smooth(p)
				var whip := _ease_out_cubic(p)
				rest_pos += Vector2(lerpf(-5.0, 2.0, whip), lerpf(2.0, 0.0, whip))
				rest_rot = lerpf(-0.08, 0.04, whip)
				pos += Vector2(lerpf(-11.0, 2.0, whip), lerpf(3.0, 0.0, whip))
				rot = lerpf(-0.10, 0.01, whip)
				scl *= Vector2(lerpf(0.92, 1.03, whip), lerpf(1.04, 0.98, whip))
			else:
				var settle := _ease_out_cubic((t - 0.80) / 0.20)
				pos += Vector2(lerpf(2.0, 4.0, settle), 0.0)
				scl *= Vector2(lerpf(1.03, 1.02, settle), lerpf(0.98, 0.99, settle))
		FighterFSM.State.ATTACK_ACTIVE:
			var impact := sin(t * PI)
			pos += Vector2(lerpf(2.0, 6.0, _smooth(t)), -1.2 * impact)
			rot = lerpf(0.0, 0.025, _smooth(t))
			scl *= Vector2(1.02 + 0.045 * impact, 0.99 - 0.025 * impact)
		FighterFSM.State.ATTACK_RECOVERY:
			if t < 0.25:
				var hold := _smooth(t / 0.25)
				pos += Vector2(lerpf(6.0, 2.0, hold), lerpf(0.0, 1.0, hold))
				rot = lerpf(0.025, 0.0, hold)
			elif t < 0.72:
				var p := (t - 0.25) / 0.47
				attack_alpha = 1.0 - _smooth(p)
				var retract := _smooth(p)
				pos += Vector2(lerpf(2.0, -8.0, retract), lerpf(1.0, 2.5, retract))
				rot = lerpf(0.0, -0.07, retract)
				scl *= Vector2(lerpf(1.0, 0.93, retract), lerpf(1.0, 1.03, retract))
				rest_pos += Vector2(lerpf(2.0, -2.0, retract), 0.0)
				rest_rot = lerpf(0.03, -0.03, retract)
			else:
				attack_alpha = 0.0
				var settle := _smooth((t - 0.72) / 0.28)
				rest_pos += Vector2(lerpf(-2.0, 0.0, settle), 0.0)
				rest_rot = lerpf(-0.03, 0.0, settle)

	var rest_alpha := 1.0 - attack_alpha
	if rest_alpha > 0.01:
		rest_sprite.visible = true
		rest_sprite.modulate = Color(1.0, 1.0, 1.0, rest_alpha)
		rest_sprite.position = rest_pos
		rest_sprite.rotation = rest_rot
		rest_sprite.scale = rest_scl

	if attack_alpha > 0.01:
		attack_sprite.visible = true
		attack_sprite.modulate = Color(1.0, 1.0, 1.0, attack_alpha)
		attack_sprite.position = pos
		attack_sprite.rotation = rot
		attack_sprite.scale = scl

	return {
		"blend": 1.0,
		"ghost_source": attack_sprite if attack_alpha > 0.25 else null,
	}

func _update_pose_ghosts(delta: float, source_sprite: Sprite2D) -> void:
	for i in range(_pose_ghost_history.size() - 1, -1, -1):
		var entry: Dictionary = _pose_ghost_history[i]
		entry["alpha"] = float(entry["alpha"]) - delta * 4.4
		if float(entry["alpha"]) <= 0.01:
			_pose_ghost_history.remove_at(i)

	if source_sprite != null and source_sprite.visible and delta > 0.0:
		_pose_ghost_timer += delta
		if _pose_ghost_history.is_empty() or _pose_ghost_timer >= POSE_GHOST_SAMPLE_INTERVAL:
			_pose_ghost_timer = 0.0
			_pose_ghost_history.push_front({
				"texture": source_sprite.texture,
				"pos": source_sprite.position,
				"rot": source_sprite.rotation,
				"scale": source_sprite.scale * Vector2(1.03, 0.98),
				"alpha": 0.36 * source_sprite.modulate.a,
			})
			if _pose_ghost_history.size() > POSE_GHOST_COUNT + 1:
				_pose_ghost_history.resize(POSE_GHOST_COUNT + 1)
	else:
		_pose_ghost_timer = 0.0

	for i in _pose_ghosts.size():
		var ghost := _pose_ghosts[i]
		var hist_index := i + 1
		if hist_index < _pose_ghost_history.size():
			var snap: Dictionary = _pose_ghost_history[hist_index]
			ghost.texture = snap["texture"]
			ghost.visible = true
			ghost.position = snap["pos"]
			ghost.rotation = snap["rot"]
			ghost.scale = snap["scale"]
			ghost.modulate = Color(1.0, 0.94, 0.88, float(snap["alpha"]))
		else:
			ghost.visible = false

func _update_kick_ghosts(delta: float, kick_blend: float, is_side_kick_phase: bool) -> void:
	for i in range(_kick_ghost_history.size() - 1, -1, -1):
		var entry: Dictionary = _kick_ghost_history[i]
		entry["alpha"] = float(entry["alpha"]) - delta * 3.8
		if float(entry["alpha"]) <= 0.01:
			_kick_ghost_history.remove_at(i)

	if is_side_kick_phase and kick_blend > 0.15:
		_kick_ghost_timer += delta
		if _kick_ghost_history.is_empty() or _kick_ghost_timer >= KICK_GHOST_SAMPLE_INTERVAL:
			_kick_ghost_timer = 0.0
			_kick_ghost_history.push_front({
				"pos": _kick_pose_sprite.position,
				"rot": _kick_pose_sprite.rotation,
				"scale": _kick_pose_sprite.scale * Vector2(1.04, 0.98),
				"alpha": 0.42 * kick_blend,
			})
			if _kick_ghost_history.size() > KICK_GHOST_COUNT + 1:
				_kick_ghost_history.resize(KICK_GHOST_COUNT + 1)
	else:
		_kick_ghost_timer = 0.0

	for i in _kick_ghosts.size():
		var ghost := _kick_ghosts[i]
		var hist_index := i + 1
		if hist_index < _kick_ghost_history.size():
			var snap: Dictionary = _kick_ghost_history[hist_index]
			ghost.visible = true
			ghost.position = snap["pos"]
			ghost.rotation = snap["rot"]
			ghost.scale = snap["scale"]
			ghost.modulate = Color(1.0, 0.93, 0.86, float(snap["alpha"]))
		else:
			ghost.visible = false

func _update_tech_ghosts(
	delta: float,
	state: FighterFSM.State,
	phase_progress: float,
	move: FighterMoveData,
	tech_active: bool
) -> void:
	for i in range(_tech_ghost_history.size() - 1, -1, -1):
		var entry: Dictionary = _tech_ghost_history[i]
		entry["alpha"] = float(entry["alpha"]) - delta * 3.8
		if float(entry["alpha"]) <= 0.01:
			_tech_ghost_history.remove_at(i)

	var t := clampf(phase_progress, 0.0, 1.0)
	var is_punch := tech_active and move != null and _technique_sprite.PUNCH_ATLASES.has(move.move_id)
	var emit := is_punch and (
		(state == FighterFSM.State.ATTACK_STARTUP and t >= 0.45)
		or state == FighterFSM.State.ATTACK_ACTIVE
		or (state == FighterFSM.State.ATTACK_RECOVERY and t <= 0.55)
	)
	if is_punch and state == FighterFSM.State.ATTACK_ACTIVE:
		var impact := sin(t * PI)
		_technique_sprite.scale *= Vector2(1.0 + 0.03 * impact, 1.0 - 0.02 * impact)

	if emit and delta > 0.0:
		_tech_ghost_timer += delta
		if _tech_ghost_history.is_empty() or _tech_ghost_timer >= PUNCH_GHOST_SAMPLE_INTERVAL:
			_tech_ghost_timer = 0.0
			_tech_ghost_history.push_front({
				"texture": _technique_sprite.texture,
				"region_rect": _technique_sprite.region_rect,
				"offset": _technique_sprite.offset,
				"scale": _technique_sprite.scale * Vector2(1.03, 0.98),
				"pos": _technique_sprite.position,
				"alpha": 0.42,
			})
			if _tech_ghost_history.size() > KICK_GHOST_COUNT + 1:
				_tech_ghost_history.resize(KICK_GHOST_COUNT + 1)
	else:
		_tech_ghost_timer = 0.0

	for i in _tech_ghosts.size():
		var ghost := _tech_ghosts[i]
		var hist_index := i + 1
		if hist_index < _tech_ghost_history.size():
			var snap: Dictionary = _tech_ghost_history[hist_index]
			ghost.texture = snap["texture"]
			ghost.region_rect = snap["region_rect"]
			ghost.offset = snap["offset"]
			ghost.position = snap["pos"]
			ghost.scale = snap["scale"]
			ghost.modulate = Color(1.0, 0.93, 0.86, float(snap["alpha"]))
			ghost.visible = true
		else:
			ghost.visible = false

func _apply_punch_visuals(
	state: FighterFSM.State,
	phase_progress: float,
	is_punch_phase: bool
) -> void:
	if not is_punch_phase:
		art_root.scale = Vector2.ONE
		return
	var t := clampf(phase_progress, 0.0, 1.0)
	match state:
		FighterFSM.State.ATTACK_STARTUP:
			var snap := _ease_out_cubic(clampf((t - 0.28) / 0.72, 0.0, 1.0))
			art_root.scale = Vector2(lerpf(0.98, 1.02, snap), lerpf(1.02, 0.99, snap))
		FighterFSM.State.ATTACK_ACTIVE:
			var impact := sin(t * PI)
			art_root.scale = Vector2(1.02 + 0.03 * impact, 0.99 - 0.02 * impact)
		FighterFSM.State.ATTACK_RECOVERY:
			var retract := _ease_out_cubic(t)
			art_root.scale = Vector2(lerpf(1.02, 1.0, retract), lerpf(0.99, 1.0, retract))
		_:
			art_root.scale = Vector2.ONE

func _update_punch_ghosts(
	delta: float,
	state: FighterFSM.State,
	phase_progress: float,
	is_punch_phase: bool
) -> void:
	for i in range(_punch_ghost_history.size() - 1, -1, -1):
		var entry: Dictionary = _punch_ghost_history[i]
		entry["alpha"] = float(entry["alpha"]) - delta * 5.2
		if float(entry["alpha"]) <= 0.01:
			_punch_ghost_history.remove_at(i)

	var t := clampf(phase_progress, 0.0, 1.0)
	var emit_trail := is_punch_phase and (
		(state == FighterFSM.State.ATTACK_STARTUP and t >= 0.28)
		or state == FighterFSM.State.ATTACK_ACTIVE
		or (state == FighterFSM.State.ATTACK_RECOVERY and t <= 0.42)
	)
	if emit_trail:
		_punch_ghost_timer += delta
		if _punch_ghost_history.is_empty() or _punch_ghost_timer >= PUNCH_GHOST_SAMPLE_INTERVAL:
			_punch_ghost_timer = 0.0
			_punch_ghost_history.push_front({
				"upper_pos": to_local(rear_upper_sprite.global_position),
				"upper_rot": rear_upper_sprite.global_rotation - global_rotation,
				"upper_scale": rear_upper_sprite.scale * art_root.scale * Vector2(1.05, 0.96),
				"fore_pos": to_local(rear_fore_sprite.global_position),
				"fore_rot": rear_fore_sprite.global_rotation - global_rotation,
				"fore_scale": rear_fore_sprite.scale * art_root.scale * Vector2(1.06, 0.96),
				"alpha": 0.40,
			})
			if _punch_ghost_history.size() > PUNCH_GHOST_COUNT + 1:
				_punch_ghost_history.resize(PUNCH_GHOST_COUNT + 1)
	else:
		_punch_ghost_timer = 0.0

	for i in _punch_ghosts.size():
		var pair: Dictionary = _punch_ghosts[i]
		var upper_ghost: Sprite2D = pair["upper"]
		var fore_ghost: Sprite2D = pair["fore"]
		var hist_index := i + 1
		if hist_index < _punch_ghost_history.size():
			var snap: Dictionary = _punch_ghost_history[hist_index]
			var tint := Color(1.0, 0.94, 0.88, float(snap["alpha"]))
			upper_ghost.visible = true
			upper_ghost.position = snap["upper_pos"]
			upper_ghost.rotation = snap["upper_rot"]
			upper_ghost.scale = snap["upper_scale"]
			upper_ghost.modulate = tint

			fore_ghost.visible = true
			fore_ghost.position = snap["fore_pos"]
			fore_ghost.rotation = snap["fore_rot"]
			fore_ghost.scale = snap["fore_scale"]
			fore_ghost.modulate = tint
		else:
			upper_ghost.visible = false
			fore_ghost.visible = false

# Trace the two gold hems in the original 412 x 257 drawing. The dark lining
# behind them remains visible at the sides of each thigh.
func _build_shorts_openings() -> void:
	var edge := PackedVector2Array([
		Vector2(0, 0), Vector2(412, 0), Vector2(412, 174), Vector2(393, 174),
		Vector2(360, 187), Vector2(321, 207), Vector2(280, 219), Vector2(231, 240),
		Vector2(211, 194), Vector2(201, 237), Vector2(191, 218), Vector2(159, 199),
		Vector2(120, 185), Vector2(79, 178), Vector2(50, 179), Vector2(19, 179), Vector2(0, 186)])
	_shorts_front.name = "FrontPanel"
	_shorts_front.texture = shorts_sprite.texture
	_shorts_front.uv = edge
	_shorts_front.polygon = edge
	_shorts_front.position = -shorts_sprite.texture.get_size() * 0.5
	shorts_sprite.z_index = -2
	_shorts_front.z_index = 4
	shorts_sprite.add_child(_shorts_front)

func _set_back_view(enabled: bool) -> void:
	if enabled == _is_back_view:
		return
	_is_back_view = enabled
	_shorts_front.visible = not enabled
	shorts_sprite.z_index = 2 if enabled else -2
	if not enabled:
		for key in ["torso", "shorts"]:
			var st: Dictionary = _front_states[key]
			var s: Sprite2D = st["node"]
			s.texture = st["texture"]
			s.position = st["pos"]
			s.rotation = st["rot"]
			s.scale = st["scale"]
			s.flip_h = st["flip_h"]
			s.visible = st["visible"]
		return

	torso_sprite.texture = BACK_TEXTURES["torso"]
	torso_sprite.position = Vector2(0.0, -14.5)
	torso_sprite.rotation = 0.0
	torso_sprite.scale = Vector2(0.145, 0.168)
	torso_sprite.flip_h = false

	shorts_sprite.texture = BACK_TEXTURES["shorts"]
	shorts_sprite.position = Vector2(0.0, 10.85)
	shorts_sprite.rotation = 0.0
	shorts_sprite.scale = Vector2(0.148, 0.135)
	shorts_sprite.flip_h = false

func _is_kick(move: FighterMoveData) -> bool:
	return move != null and move.animation_name == &"attack_kick"

func _is_side_kick(move: FighterMoveData) -> bool:
	return move != null and move.animation_name == &"attack_kick_side"

func _is_crouch_punch(move: FighterMoveData) -> bool:
	return move != null and move.animation_name == &"attack_crouch_light"

func _is_crouch_kick(move: FighterMoveData) -> bool:
	return move != null and move.animation_name == &"attack_crouch_kick"

func _is_air_punch(move: FighterMoveData) -> bool:
	return move != null and move.animation_name == &"attack_air_light"

func _is_air_kick(move: FighterMoveData) -> bool:
	return move != null and move.animation_name == &"attack_air_kick"

func _is_any_kick(move: FighterMoveData) -> bool:
	return _is_kick(move) or _is_side_kick(move) or _is_crouch_kick(move) or _is_air_kick(move)
