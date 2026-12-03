extends Resource

@export var sheet: Texture2D
@export var regions: Array[Rect2i]
@export var anchors: PackedVector2Array

func present(sprite: Sprite2D, state: FighterFSM.State, progress: float, move: FighterMoveData, standing_height: float) -> bool:
	if move == null:
		return false
	var row: int
	match move.animation_name:
		&"attack_crouch_light": row = 0
		&"attack_air_kick": row = 1
		&"attack_air_light": row = 2
		_: return false
	var column: int
	match state:
		FighterFSM.State.ATTACK_STARTUP:
			column = 0 if progress < 0.82 else 1
		FighterFSM.State.ATTACK_ACTIVE:
			column = 1
		FighterFSM.State.ATTACK_RECOVERY:
			column = 1 if progress < 0.10 else 2
		_:
			return false
	var index := row * 3 + column
	var rect := regions[index]
	var reference_height := (regions[0].size.y + regions[1].size.y + regions[2].size.y) / 3.0
	var ratio := standing_height * 0.86 / reference_height
	sprite.texture = sheet
	sprite.region_rect = Rect2(rect)
	sprite.offset = -anchors[index]
	sprite.scale = Vector2.ONE * ratio
	sprite.position = Vector2.ZERO
	sprite.rotation = 0.0
	sprite.show()
	return true
