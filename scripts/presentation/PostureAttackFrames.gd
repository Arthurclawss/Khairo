extends Resource

@export var sheet: Texture2D
@export var regions: Array[Rect2i]
@export var anchors: PackedVector2Array
# Optional hair-to-waist measurement for sheets with varied framing or poses.
@export var torso_pixels: PackedFloat32Array
@export var torso_fraction := 0.34
@export var air_torso_fraction := 0.0
# Waist landmarks within the rising and falling frame rectangles, in pixels.
@export var air_waists: PackedVector2Array
## Fist or foot contact on column 1 of the crouch punch, air kick and air punch rows.
@export var contact_landmarks: PackedVector2Array

func present(sprite: Sprite2D, state: FighterFSM.State, progress: float, move: FighterMoveData, standing_height: float) -> bool:
	var row := _attack_row(move)
	if row < 0:
		return false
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
	if column == 1:
		var pose := _contact_pose(row, t)
		offset_pos = pose.origin
		tilt = pose.get_rotation()
	elif row == 0:
		offset_pos = Vector2(-4.0 * t, t) if column == 0 else Vector2(lerpf(6.0, 0.0, t), 0.0)
	elif row == 1:
		tilt = -0.08 * t if column == 0 else lerpf(0.05, 0.0, t)
		offset_pos = Vector2(-3.0 * t, -4.0 * t) if column == 0 else Vector2(lerpf(5.0, 0.0, t), 0.0)
	else:
		tilt = -0.07 * t if column == 0 else lerpf(0.04, 0.0, t)
		offset_pos = Vector2(-3.0 * t, -3.0 * t) if column == 0 else Vector2(lerpf(4.0, 0.0, t), 0.0)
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

func _contact_pose(row: int, progress: float) -> Transform2D:
	var snap := sin(progress * PI)
	match row:
		0: return Transform2D(0.0, Vector2(9.0, -1.0) * snap)
		1: return Transform2D(lerpf(-0.04, 0.05, progress), Vector2(9.0, -4.0) * snap)
	return Transform2D(0.07 * snap, Vector2(8.0, -3.0) * snap)

func contact_point(move: FighterMoveData, standing_height: float, progress: float) -> Vector2:
	var row := _attack_row(move)
	if row < 0 or contact_landmarks.size() != 3:
		return Vector2.INF
	var index := row * 3 + 1
	var landmark := (contact_landmarks[row] - anchors[index]) * _frame_scale(index, standing_height)
	return _contact_pose(row, progress) * landmark

func _attack_row(move: FighterMoveData) -> int:
	if move != null:
		match move.animation_name:
			&"attack_crouch_light": return 0
			&"attack_air_kick": return 1
			&"attack_air_light": return 2
	return -1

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

func present_jump(
	sprite: Sprite2D, velocity_y: float, air_lean: float, standing_height: float, guard_waist_x: float
) -> bool:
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
	if air_waists.size() == 2:
		var waist := air_waists[0 if index == 3 else 1]
		var pivot := (waist - anchors[index]) * ratio
		# Pin the waist horizontally and rotate around it, rather than the frame's foot anchor.
		sprite.position.x = guard_waist_x - pivot.rotated(sprite.rotation).x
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
