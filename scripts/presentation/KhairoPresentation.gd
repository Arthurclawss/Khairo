class_name KhairoPresentation
extends FighterPresentation

## Apresentacao cutout modular do Khairo.
## Cada membro possui seu proprio pivo; esta classe apenas traduz o estado da
## simulacao em pose visual e nunca controla hitboxes, dano ou movimento.

const BASE_ROOT_Y: float = -25.0
const KICK_POSE_TEXTURE: Texture2D = preload("res://img khairo/sprites_back/khairo_kick_pose.png")
const KICK_POSE_BASE_POS: Vector2 = Vector2(10.0, -58.7)
const KICK_POSE_BASE_SCALE: Vector2 = Vector2(0.29, 0.29)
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
var _kick_ghosts: Array[Sprite2D] = []
var _kick_ghost_history: Array[Dictionary] = []
var _kick_ghost_timer: float = 0.0
var _punch_ghosts: Array[Dictionary] = []
var _punch_ghost_history: Array[Dictionary] = []
var _punch_ghost_timer: float = 0.0

func _ready() -> void:
	_rear_hip_offset = (rear_thigh.position - torso.position).rotated(-torso.rotation)
	_lead_hip_offset = (lead_thigh.position - torso.position).rotated(-torso.rotation)
	_kick_pose_sprite = Sprite2D.new()
	_kick_pose_sprite.name = "KickPoseSprite"
	_kick_pose_sprite.texture = KICK_POSE_TEXTURE
	_kick_pose_sprite.position = KICK_POSE_BASE_POS
	_kick_pose_sprite.scale = KICK_POSE_BASE_SCALE
	_kick_pose_sprite.z_index = 4
	_kick_pose_sprite.visible = false
	add_child(_kick_pose_sprite)
	for i in KICK_GHOST_COUNT:
		var ghost := Sprite2D.new()
		ghost.name = "KickGhost%d" % i
		ghost.texture = KICK_POSE_TEXTURE
		ghost.z_index = 3
		ghost.visible = false
		add_child(ghost)
		_kick_ghosts.append(ghost)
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
	var pose := _guard_pose()
	var use_back := false
	var is_side_kick_phase := false
	var is_punch_phase := false

	match state:
		FighterFSM.State.NEUTRAL:
			if absf(velocity.x) > 1.0:
				pose = _walk_pose()
		FighterFSM.State.BLOCKING:
			pose = _block_pose()
		FighterFSM.State.ATTACK_STARTUP:
			if _is_side_kick(move):
				is_side_kick_phase = true
				pose = _side_kick_startup_pose(phase_progress)
			elif _is_kick(move):
				pose = _kick_startup_pose(phase_progress)
			else:
				is_punch_phase = true
				pose = _punch_startup_pose(phase_progress)
		FighterFSM.State.ATTACK_ACTIVE:
			if _is_side_kick(move):
				is_side_kick_phase = true
				pose = _side_kick_active_pose(phase_progress)
			elif _is_kick(move):
				pose = _kick_active_pose(phase_progress)
			else:
				is_punch_phase = true
				pose = _punch_active_pose(phase_progress)
		FighterFSM.State.ATTACK_RECOVERY:
			if _is_side_kick(move):
				is_side_kick_phase = true
				pose = _side_kick_recovery_pose(phase_progress)
			elif _is_kick(move):
				pose = _kick_recovery_pose(phase_progress)
			else:
				is_punch_phase = true
				pose = _punch_recovery_pose(phase_progress)
		FighterFSM.State.HIT_STUN, FighterFSM.State.KNOCKDOWN:
			pose = _hit_pose()
		FighterFSM.State.DEFEATED:
			pose = _defeated_pose()

	_set_back_view(use_back)
	var kick_blend := _apply_side_kick_visuals(state, phase_progress, is_side_kick_phase)
	_apply_punch_visuals(state, phase_progress, is_punch_phase)
	_update_kick_ghosts(delta, kick_blend, is_side_kick_phase)
	# Golpes seguem o relogio do combate; filtrar outra vez atrasaria o contato.
	var attacking := state in [FighterFSM.State.ATTACK_STARTUP, FighterFSM.State.ATTACK_ACTIVE, FighterFSM.State.ATTACK_RECOVERY]
	_apply_pose(pose, 0.0 if attacking else delta)
	_update_punch_ghosts(delta, state, phase_progress, is_punch_phase)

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
		"rear_thigh": deg_to_rad(15.0),
		"rear_shin": deg_to_rad(-19.0),
		"rear_foot": deg_to_rad(4.0),
		"lead_thigh": deg_to_rad(-15.0),
		"lead_shin": deg_to_rad(19.0),
	}

func _walk_pose() -> Dictionary:
	var pose := _guard_pose()
	var stride := sin(_time * 8.0)
	pose["root_y"] = BASE_ROOT_Y - absf(cos(_time * 8.0)) * 1.2
	pose["rear_thigh"] = deg_to_rad(15.0 + stride * 8.0)
	pose["rear_shin"] = deg_to_rad(-19.0 - stride * 7.0)
	pose["lead_thigh"] = deg_to_rad(-15.0 - stride * 8.0)
	pose["lead_shin"] = deg_to_rad(19.0 + stride * 7.0)
	return pose

func _block_pose() -> Dictionary:
	var pose := _guard_pose()
	pose["torso"] = deg_to_rad(-8.0)
	pose["head"] = deg_to_rad(9.0)
	pose["rear_upper"] = deg_to_rad(10.0)
	pose["rear_fore"] = deg_to_rad(-150.0)
	pose["lead_upper"] = deg_to_rad(-12.0)
	pose["lead_fore"] = deg_to_rad(170.0)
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
	pose["torso"] = lerpf(pose["torso"], deg_to_rad(6.0), drive_amount)
	pose["head"] = lerpf(pose["head"], deg_to_rad(-2.0), drive_amount)
	# Ombro traseiro avanca com o tronco + extensao do soco
	pose["rear_upper"] = lerpf(pose["rear_upper"], deg_to_rad(-80.0), drive_amount)
	pose["rear_fore"] = lerpf(pose["rear_fore"], deg_to_rad(0.0), drive_amount)
	# Ombro dianteiro acompanha a rotacao e protege o rosto
	pose["lead_upper"] = lerpf(pose["lead_upper"], deg_to_rad(-10.0), drive_amount)
	pose["lead_fore"] = lerpf(pose["lead_fore"], deg_to_rad(158.0), drive_amount)
	# Quadril empurra: perna traseira estica, dianteira planta
	pose["rear_thigh"] = lerpf(pose["rear_thigh"], deg_to_rad(8.0), drive_amount)
	pose["rear_shin"] = lerpf(pose["rear_shin"], deg_to_rad(-12.0), drive_amount)
	pose["lead_thigh"] = lerpf(pose["lead_thigh"], deg_to_rad(-20.0), drive_amount)
	pose["lead_shin"] = lerpf(pose["lead_shin"], deg_to_rad(24.0), drive_amount)
	return pose

func _punch_active_pose(progress: float) -> Dictionary:
	var pose := _guard_pose()
	# Sustenta a rotacao do tronco com ombros e quadril alinhados.
	var amount := _smooth(progress)
	pose["root_x"] = lerpf(4.0, 4.5, amount)
	pose["torso"] = lerpf(deg_to_rad(6.0), deg_to_rad(7.0), amount)
	pose["head"] = deg_to_rad(-2.0)
	# Ombros seguem o tronco
	pose["rear_upper"] = lerpf(deg_to_rad(-80.0), deg_to_rad(-82.0), amount)
	pose["rear_fore"] = lerpf(deg_to_rad(0.0), deg_to_rad(2.0), amount)
	pose["lead_upper"] = deg_to_rad(-10.0)
	pose["lead_fore"] = deg_to_rad(158.0)
	# Pernas sustentam a posicao do drive
	pose["rear_thigh"] = deg_to_rad(8.0)
	pose["rear_shin"] = deg_to_rad(-12.0)
	pose["lead_thigh"] = deg_to_rad(-20.0)
	pose["lead_shin"] = deg_to_rad(24.0)
	return pose

func _punch_recovery_pose(progress: float) -> Dictionary:
	var guard := _guard_pose()
	var pose := guard.duplicate()
	var amount := _ease_out_cubic(progress)
	pose["root_x"] = lerpf(4.5, 0.0, amount)
	pose["torso"] = lerpf(deg_to_rad(7.0), guard["torso"], amount)
	pose["head"] = lerpf(deg_to_rad(-2.0), guard["head"], amount)
	# Ombros e pernas voltam a guarda junto com o tronco
	pose["rear_upper"] = lerpf(deg_to_rad(-82.0), guard["rear_upper"], amount)
	pose["rear_fore"] = lerpf(deg_to_rad(2.0), guard["rear_fore"], amount)
	pose["lead_upper"] = lerpf(deg_to_rad(-10.0), guard["lead_upper"], amount)
	pose["lead_fore"] = lerpf(deg_to_rad(158.0), guard["lead_fore"], amount)
	pose["rear_thigh"] = lerpf(deg_to_rad(8.0), guard["rear_thigh"], amount)
	pose["rear_shin"] = lerpf(deg_to_rad(-12.0), guard["rear_shin"], amount)
	pose["lead_thigh"] = lerpf(deg_to_rad(-20.0), guard["lead_thigh"], amount)
	pose["lead_shin"] = lerpf(deg_to_rad(24.0), guard["lead_shin"], amount)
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
	# Compensa o deslocamento da cadeia de apoio no quadril: sola fixa no
	# mesmo ponto da guarda, sem deslizar nem afundar durante a extensao.
	var guard := _guard_pose()
	var guard_hip := _lead_hip_offset.rotated(guard["torso"])
	var hip := _lead_hip_offset.rotated(pose["torso"])
	var guard_ankle := lead_shin.position.rotated(guard["lead_thigh"]) + lead_foot.position.rotated(guard["lead_thigh"] + guard["lead_shin"])
	var ankle := lead_shin.position.rotated(pose["lead_thigh"]) + lead_foot.position.rotated(pose["lead_thigh"] + pose["lead_shin"])
	pose["root_x"] = (guard_hip.x + guard_ankle.x) - (hip.x + ankle.x)
	pose["root_y"] = guard["root_y"] + (guard_hip.y + guard_ankle.y) - (hip.y + ankle.y)
	pose["lead_foot"] = -pose["lead_thigh"] - pose["lead_shin"]
	return pose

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
	pose["root_y"] = BASE_ROOT_Y + 7.0
	pose["torso"] = deg_to_rad(-72.0)
	pose["head"] = deg_to_rad(-18.0)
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
	var pose_pos := KICK_POSE_BASE_POS
	var pose_rot := 0.0
	var pose_scale := KICK_POSE_BASE_SCALE

	if is_side_kick_phase:
		var t := clampf(phase_progress, 0.0, 1.0)
		match state:
			FighterFSM.State.ATTACK_STARTUP:
				if t >= 0.40:
					kick_blend = _smooth((t - 0.40) / 0.22)
					var whip := _ease_out_cubic((t - 0.40) / 0.60)
					pose_pos += Vector2(lerpf(-9.0, 0.0, whip), lerpf(4.0, 0.0, whip))
					pose_rot = lerpf(-0.16, 0.0, whip)
					pose_scale *= Vector2(lerpf(0.90, 1.02, whip), lerpf(1.04, 0.99, whip))
			FighterFSM.State.ATTACK_ACTIVE:
				kick_blend = 1.0
				var impact := sin(t * PI)
				var drive := _smooth(t)
				pose_pos += Vector2(lerpf(0.0, 4.5, drive), -1.0 * impact)
				pose_rot = lerpf(0.0, 0.035, drive)
				pose_scale *= Vector2(1.02 + 0.04 * impact, 0.99 - 0.02 * impact)
			FighterFSM.State.ATTACK_RECOVERY:
				if t < 0.46:
					kick_blend = 1.0 - _smooth(clampf((t - 0.22) / 0.24, 0.0, 1.0))
					var retract := _smooth(t / 0.46)
					pose_pos += Vector2(lerpf(4.5, -7.0, retract), lerpf(0.0, 3.0, retract))
					pose_rot = lerpf(0.035, -0.12, retract)
					pose_scale *= Vector2(lerpf(1.0, 0.93, retract), lerpf(1.0, 1.03, retract))

	var art_alpha := 1.0 - kick_blend
	art_root.visible = art_alpha > 0.01
	art_root.modulate.a = art_alpha

	_kick_pose_sprite.visible = kick_blend > 0.01
	_kick_pose_sprite.modulate = Color(1.0, 1.0, 1.0, kick_blend)
	_kick_pose_sprite.position = pose_pos
	_kick_pose_sprite.rotation = pose_rot
	_kick_pose_sprite.scale = pose_scale
	return kick_blend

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

func _set_back_view(enabled: bool) -> void:
	if enabled == _is_back_view:
		return
	_is_back_view = enabled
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

func _is_any_kick(move: FighterMoveData) -> bool:
	return _is_kick(move) or _is_side_kick(move)
