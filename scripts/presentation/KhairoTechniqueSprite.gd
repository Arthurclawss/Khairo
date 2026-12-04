extends Sprite2D

const LEGS := preload("res://img khairo/tecnicas/khairo_pernas.png")
const ELBOWS := preload("res://img khairo/tecnicas/khairo_cotovelos.png")
const STEPS := preload("res://img khairo/tecnicas/khairo_passos.png")
const GRAB := preload("res://img khairo/tecnicas/khairo_clinch.png")
const JAB := preload("res://img khairo/tecnicas/khairo_jab.png")
const CROSS := preload("res://img khairo/tecnicas/khairo_direto.png")
const HOOK := preload("res://img khairo/tecnicas/khairo_cruzado.png")
# Visible height of the standing rig from hair to sole, before arena scaling.
const STANDING_HEIGHT := 115.2
# Per-frame first visible row and first row below the soles, in cell coordinates.
const PUNCH_BOUNDS := {
	JAB: [242, [7, 7, 7, 7, 7, 7], [488, 488, 488, 488, 488, 488]],
	CROSS: [246, [11, 12, 14, 12, 12, 11], [491, 491, 491, 492, 492, 491]],
	HOOK: [206, [12, 13, 12, 11, 11, 11], [491, 491, 491, 492, 491, 491]],
}
const PUNCH_ATLASES := {
	&"jab_basico": JAB, &"direto_basico": CROSS, &"direto_de_ruptura": CROSS,
	&"cruzado_basico": HOOK, &"cruzado_curto": HOOK, &"contra_golpe": CROSS,
}

# Median visible height for each row of these full-body sheets.
const ROW_HEIGHTS := {
	LEGS: [395.0, 398.0, 396.0],
	ELBOWS: [383.0, 380.0, 381.0],
	STEPS: [387.0, 387.0, 386.0],
	GRAB: [391.0, 385.0, 400.0],
}

# Atlas, row and floor anchors measured in each cell.
const POSES := {
	&"joelhada_de_entrada": [LEGS, 0, [Vector2(188,413), Vector2(155,412), Vector2(170,414)]],
	&"joelhada_ao_tronco": [LEGS, 1, [Vector2(164,409), Vector2(160,406), Vector2(155,409)]],
	&"circular_ao_corpo": [LEGS, 2, [Vector2(162,406), Vector2(130,405), Vector2(150,406)]],
	&"cotovelada_horizontal": [ELBOWS, 0, [Vector2(190,400), Vector2(175,400), Vector2(168,400)]],
	&"cotovelada_ascendente": [ELBOWS, 1, [Vector2(182,397), Vector2(173,397), Vector2(170,397)]],
	&"direto_de_interceptacao": [ELBOWS, 2, [Vector2(181,398), Vector2(156,398), Vector2(185,399)]],
	&"retirada_curta": [STEPS, 0, [Vector2(185,405), Vector2(180,403), Vector2(205,403)]],
	&"avanco_de_pressao": [STEPS, 1, [Vector2(185,405), Vector2(186,404), Vector2(206,404)]],
	&"sequencia_de_pressao": [STEPS, 2, [Vector2(175,404), Vector2(171,405), Vector2(185,405)]],
	&"clinch": [GRAB, 0, [Vector2(169,408), Vector2(160,408), Vector2(166,408)]],
	&"preso": [GRAB, 1, [Vector2(170,402), Vector2(176,402), Vector2(153,402)]],
	&"teep_de_contencao": [GRAB, 2, [Vector2(145,408), Vector2(119,408), Vector2(160,408)]],
}

func _ready() -> void:
	centered = false
	region_enabled = true
	region_filter_clip_enabled = true
	hide()

func select_pose(state: FighterFSM.State, progress: float, move: FighterMoveData, strike: int) -> bool:
	hide()
	z_index = 5 if state in [FighterFSM.State.CLINCH_HOLD, FighterFSM.State.CLINCH_KNEE] else 1
	var id := move.visual_id() if move != null else &""
	var column := 0
	match state:
		FighterFSM.State.CLINCH_HOLD:
			id = &"clinch"
			column = 2
		FighterFSM.State.CLINCH_HELD, FighterFSM.State.CLINCH_EXIT:
			id = &"preso"
			column = int(progress >= 0.26) if state == FighterFSM.State.CLINCH_HELD else 2
		FighterFSM.State.CLINCH_KNEE:
			id = &"joelhada_ao_tronco"
			column = 0 if progress < 0.65 else 1
		FighterFSM.State.ATTACK_STARTUP, FighterFSM.State.ATTACK_ACTIVE, FighterFSM.State.ATTACK_RECOVERY:
			if PUNCH_ATLASES.has(id):
				_punch_frame(state, progress, PUNCH_ATLASES[id])
				return true
			if id == &"cotovelo_de_entrada":
				id = &"cotovelada_horizontal"
			elif id == &"teep_traseiro":
				id = &"teep_de_contencao"
			elif id == &"joelhada_de_pressao":
				id = &"joelhada_de_entrada"
			if state == FighterFSM.State.ATTACK_ACTIVE:
				column = 1
			elif state == FighterFSM.State.ATTACK_RECOVERY:
				column = 2
			if id == &"cotovelada_horizontal":
				column = [1, 2, 0][column]
			elif id == &"sequencia_de_pressao":
				column = [strike, strike + 1, 0][column]
			elif id == &"clinch" and column == 2:
				column = 0
		_:
			return false
	if not POSES.has(id):
		return false
	var data: Array = POSES[id]
	var anchor: Vector2 = data[2][column]
	var ratio: float = STANDING_HEIGHT / float(ROW_HEIGHTS[data[0]][data[1]])
	if state in [FighterFSM.State.CLINCH_HELD, FighterFSM.State.CLINCH_HOLD, FighterFSM.State.CLINCH_KNEE, FighterFSM.State.CLINCH_EXIT]:
		anchor.x += 27.0
		ratio *= 0.86
	elif id == &"clinch":
		ratio *= 0.86
	_draw_cell(data[0], Vector2i(column, data[1]), 418, anchor, ratio)
	return true

func _punch_frame(state: FighterFSM.State, progress: float, atlas: Texture2D) -> void:
	var index := 3
	if state == FighterFSM.State.ATTACK_STARTUP:
		index = mini(2, int(progress * 3.0))
	elif state == FighterFSM.State.ATTACK_RECOVERY:
		index = 4 if progress < 0.65 else 5
	var bounds: Array = PUNCH_BOUNDS[atlas]
	var top: int = bounds[1][index]
	var bottom: int = bounds[2][index]
	var anchor := Vector2(bounds[0], bottom - 1)
	_draw_cell(atlas, Vector2i(index % 3, int(index >= 3)), 512, anchor, STANDING_HEIGHT / (bottom - top))

func _draw_cell(atlas: Texture2D, cell: Vector2i, size_px: int, anchor: Vector2, ratio: float) -> void:
	texture = atlas
	region_rect = Rect2(Vector2(cell * size_px), Vector2.ONE * size_px)
	offset = -anchor
	scale = Vector2.ONE * ratio
	show()
