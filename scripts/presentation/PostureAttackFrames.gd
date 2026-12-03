extends Resource

@export var sheet: Texture2D
@export var regions: Array[Rect2i]
@export var anchors: PackedVector2Array
# Optional hair-to-waist measurement for sheets with varied framing or poses.
@export var torso_pixels: PackedFloat32Array
@export var torso_fraction := 0.34
@export var air_torso_fraction := 0.0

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
	var ratio := _frame_scale(index, standing_height)
	var t := clampf(progress, 0.0, 1.0)
	var offset_pos := Vector2.ZERO
	var tilt := 0.0
	if row == 0:
		match column:
			0:
				offset_pos = Vector2(-4.0 * t, 1.0 * t)
			1:
				var snap := sin(t * PI)
				offset_pos = Vector2(9.0 * snap, -1.0 * snap)
			2:
				offset_pos = Vector2(lerpf(6.0, 0.0, t), 0.0)
	elif row == 1:
		match column:
			0:
				tilt = -0.08 * t
				offset_pos = Vector2(-3.0 * t, -4.0 * t)
			1:
				var snap := sin(t * PI)
				tilt = lerpf(-0.04, 0.05, t)
				offset_pos = Vector2(9.0 * snap, -4.0 * snap)
			2:
				tilt = lerpf(0.05, 0.0, t)
				offset_pos = Vector2(lerpf(5.0, 0.0, t), 0.0)
	elif row == 2:
		match column:
			0:
				tilt = -0.07 * t
				offset_pos = Vector2(-3.0 * t, -3.0 * t)
			1:
				var snap := sin(t * PI)
				tilt = 0.07 * snap
				offset_pos = Vector2(8.0 * snap, -3.0 * snap)
			2:
				tilt = lerpf(0.04, 0.0, t)
				offset_pos = Vector2(lerpf(4.0, 0.0, t), 0.0)
	sprite.texture = sheet
	sprite.material = null
	sprite.region_enabled = true
	sprite.region_rect = Rect2(rect)
	sprite.offset = -anchors[index]
	sprite.scale = Vector2.ONE * ratio
	sprite.position = offset_pos
	sprite.rotation = tilt
	sprite.show()
	return true

func present_crouch(sprite: Sprite2D, blocking: bool, standing_height: float) -> bool:
	if sheet == null or regions.size() < 3 or anchors.size() < 3:
		return false
	var index := 2 if blocking else 0
	var rect := regions[index]
	var ratio := _frame_scale(index, standing_height)
	sprite.texture = sheet
	sprite.material = null
	sprite.region_enabled = true
	sprite.region_rect = Rect2(rect)
	sprite.offset = -anchors[index]
	sprite.scale = Vector2.ONE * ratio
	sprite.position = Vector2.ZERO
	sprite.rotation = 0.0
	sprite.flip_h = false
	sprite.show()
	return true

func present_jump(sprite: Sprite2D, velocity_y: float, _air_tuck: float, air_lean: float, standing_height: float) -> bool:
	if sheet == null or regions.size() < 9 or anchors.size() < 9:
		return false
	var index := 3 if velocity_y < 80.0 else 8
	var rect := regions[index]
	var ratio := _frame_scale(index, standing_height)
	var vel_t := clampf(velocity_y / 700.0, -1.0, 1.0)
	sprite.texture = sheet
	sprite.material = null
	sprite.region_enabled = true
	sprite.region_rect = Rect2(rect)
	sprite.offset = -anchors[index]
	sprite.scale = Vector2.ONE * ratio
	sprite.position = Vector2.ZERO
	sprite.rotation = vel_t * 0.08 * air_lean
	sprite.flip_h = false
	sprite.show()
	return true

func _frame_scale(index: int, standing_height: float) -> float:
	if torso_pixels.size() == regions.size() and torso_pixels[index] > 0.0:
		var fraction := air_torso_fraction if index >= 3 and air_torso_fraction > 0.0 else torso_fraction
		return standing_height * fraction / torso_pixels[index]
	var row := index / 3
	var first := row * 3
	var reference_height := (regions[first].size.y + regions[first + 1].size.y + regions[first + 2].size.y) / 3.0
	return standing_height * (0.72 if row == 0 else 0.84) / maxf(reference_height, 1.0)
