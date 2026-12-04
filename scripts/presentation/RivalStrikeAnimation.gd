extends Resource

@export var sheet: Texture2D
@export var regions: Array[Rect2i]
@export var anchors: PackedVector2Array
@export var chamber_time := 0.52
@export var extension := 4.0
## Authored hand or foot landmarks in the contact frame rectangles.
@export var contact_landmarks: Dictionary[int, Vector2] = {}

func present(sprite: Sprite2D, state: FighterFSM.State, t: float, move: FighterMoveData, strike: int, height: float) -> bool:
	var frame := 0
	var weight := 0.0
	if state == FighterFSM.State.CLINCH_HOLD:
		frame = 12
	elif state == FighterFSM.State.CLINCH_KNEE:
		frame = 12 if t < 0.55 else 14
		weight = sin(PI * t)
	elif state in [FighterFSM.State.ATTACK_STARTUP, FighterFSM.State.ATTACK_ACTIVE, FighterFSM.State.ATTACK_RECOVERY]:
		if move == null or move.action_kind == FighterMoveData.ActionKind.FOOTWORK:
			return false
		var contact := maxi(1, _contact(move, strike))
		var chamber := 0
		var retract := 11
		if contact in [5, 6, 7]:
			chamber = 4
			retract = 4
		elif contact in [9, 10]:
			chamber = 8
		elif contact in [13, 14]:
			chamber = 15
			retract = 15
		elif contact == 12:
			chamber = 11
		else:
			chamber = 8 if contact == 3 else 11
		match state:
			FighterFSM.State.ATTACK_STARTUP:
				frame = 0 if t < chamber_time * 0.34 else chamber
				weight = -0.35 * sin(PI * t) + 0.65 * smoothstep(chamber_time, 1.0, t)
			FighterFSM.State.ATTACK_ACTIVE:
				frame = contact
				weight = _active_weight(t)
			FighterFSM.State.ATTACK_RECOVERY:
				frame = contact if t < chamber_time * 0.26 else (retract if t < 0.48 + chamber_time * 0.5 else 0)
				weight = 1.0 - smoothstep(0.0, 0.88, t)
	else:
		return false
	var rect := regions[frame]
	var scale_factor := height / rect.size.y
	sprite.texture = sheet
	sprite.region_rect = Rect2(rect)
	sprite.offset = -anchors[frame]
	sprite.scale = Vector2.ONE * scale_factor
	sprite.position = Vector2(weight * extension, 0.0)
	sprite.rotation = weight * 0.016
	return true

func _active_weight(progress: float) -> float:
	return 0.65 + 0.35 * sin(PI * 0.5 * progress)

func contact_point(move: FighterMoveData, strike: int, height: float, progress: float) -> Vector2:
	var frame := _contact(move, strike)
	if not contact_landmarks.has(frame):
		return Vector2.INF
	var landmark := (contact_landmarks[frame] - anchors[frame]) * (height / regions[frame].size.y)
	var weight := _active_weight(progress)
	return Transform2D(weight * 0.016, Vector2(weight * extension, 0.0)) * landmark

func _contact(move: FighterMoveData, strike: int) -> int:
	match move.visual_id():
		&"jab_basico", &"treinador_jab", &"opponent_basic_attack", &"crouch_punch": return 1
		&"direto_basico", &"direto_de_ruptura", &"direto_de_interceptacao", &"contra_golpe", &"air_punch": return 2
		&"cruzado_basico", &"cruzado_curto": return 3
		&"sequencia_de_pressao": return 1 if strike == 0 else 3
		&"teep_de_contencao", &"teep_traseiro", &"treinador_teep", &"side_kick", &"chute_de_interceptacao": return 5
		&"circular_ao_corpo", &"air_kick": return 6
		&"chute_baixo": return 7
		&"cotovelo_de_entrada", &"cotovelada_horizontal": return 9
		&"cotovelada_ascendente": return 10
		&"clinch": return 12
		&"joelhada_de_entrada", &"joelhada_de_pressao": return 13
		&"joelhada_ao_tronco", &"joelhada_do_clinch": return 14
	return -1
