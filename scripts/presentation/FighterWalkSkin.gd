extends Polygon2D

const KNEE_FLEX_MIN := 0.31       # ~18 graus: joelho nunca trava 100% reto
const KNEE_FLEX_MAX := 0.92       # ~53 graus com o pe no ar
const KNEE_FLEX_PLANTED := 1.22   # ~70 graus com o pe plantado no chao

var _rest_vertices := PackedVector2Array()
var _vertices := PackedVector2Array()
var _weights := PackedVector2Array()
var _depth := PackedFloat32Array()
var _foot_centers := PackedVector2Array()
var _hip_centers := PackedVector2Array()
var _body_height := 0.0

# Deform the continuous guard drawing. The mesh divides the lower body between
# the feet while the hip remains connected across both halves.
func bind(sheet: Texture2D, rect: Rect2i, anchor: Vector2, ratio: float) -> void:
	var pixels :=  PackedVector2Array()
	var faces: Array[PackedInt32Array] = []
	const COLS := 24
	const ROWS := 32
	for y in ROWS + 1:
		for x in COLS + 1:
			var u := float(x) / COLS
			var v := float(y) / ROWS
			_depth.append(v)
			var pixel := Vector2(rect.size) * Vector2(u, v)
			_rest_vertices.append((pixel - anchor) * ratio)
			pixels.append(Vector2(rect.position) + pixel)
			_weights.append(Vector2(smoothstep(0.49, 0.74, v), smoothstep(0.45, 0.55, u)))
			if x < COLS and y < ROWS:
				var i := y * (COLS + 1) + x
				faces.append(PackedInt32Array([i, i + 1, i + COLS + 2]))
				faces.append(PackedInt32Array([i, i + COLS + 2, i + COLS + 1]))
	_body_height = rect.size.y * ratio
	for side in [0.0, 1.0]:
		var hip := Vector2(rect.size) * Vector2(lerpf(0.39, 0.60, side), 0.52)
		var ankle := Vector2(rect.size) * Vector2(lerpf(0.20, 0.78, side), 0.94)
		_hip_centers.append((hip - anchor) * ratio)
		_foot_centers.append((ankle - anchor) * ratio)
	_vertices = _rest_vertices.duplicate()
	texture = sheet
	uv = pixels
	polygon = _vertices
	polygons = faces
	hide()

func _knee_reach(segment: float, flexion: float) -> float:
	return 2.0 * segment * cos(flexion * 0.5)

func _soft_limit(value: float, low: float, high: float, soft: float) -> float:
	var top := high - soft
	if value > top:
		return top + soft * (1.0 - exp(-(value - top) / soft))
	var bottom := low + soft
	if value < bottom:
		return bottom - soft * (1.0 - exp(-(bottom - value) / soft))
	return value

# Solve the bend at the knee from hip and ankle positions. Subtracting the
# guard solution keeps the painted leg in its original shape at rest.
func _knee(hip: Vector2, ankle: Vector2, segment: float, flex_max := KNEE_FLEX_PLANTED) -> Vector2:
	var axis := ankle - hip
	var soft := maxf(0.5, segment * 0.04)
	var reach := _soft_limit(axis.length(), _knee_reach(segment, flex_max), _knee_reach(segment, KNEE_FLEX_MIN), soft)
	reach = clampf(reach, 0.01, 2.0 * segment - 0.01)
	var bend := sqrt(maxf(0.0, segment * segment - reach * reach * 0.25))
	return (hip + ankle) * 0.5 + Vector2(axis.y, -axis.x).normalized() * bend

func draw_step(gait: FighterPresentation) -> void:
	var units := global_transform.x.length()
	var hips := gait.walk_hips / units
	var feet := [gait.rear_step / units, gait.lead_step / units]
	var pitches := [gait.rear_pitch, gait.lead_pitch]
	var knees := PackedVector2Array()
	for side in 2:
		var hip := _hip_centers[side]
		var ankle := _foot_centers[side]
		var segment := hip.distance_to(ankle) * 0.516
		var flex_max := lerpf(KNEE_FLEX_PLANTED, KNEE_FLEX_MAX, clampf(-feet[side].y / 2.5, 0.0, 1.0))
		knees.append(_knee(hip + hips, ankle + feet[side], segment, flex_max) - _knee(hip, ankle, segment, KNEE_FLEX_PLANTED))
	for i in _vertices.size():
		var vertex := _rest_vertices[i]
		var depth := _depth[i]
		var weight := _weights[i]
		var offset: Vector2
		if depth <= 0.49:
			# Counter-rotation is strongest at the shoulders and fades toward the shorts.
			var shoulder := 1.0 - smoothstep(0.24, 0.49, depth)
			offset = hips + Vector2(-gait.walk_twist * _body_height * 0.012, 0.0) * shoulder
		else:
			var knee := knees[0].lerp(knees[1], weight.y)
			var foot: Vector2 = feet[0].lerp(feet[1], weight.y)
			offset = hips.lerp(knee, weight.x).lerp(foot, smoothstep(0.74, 0.94, depth))
			var ankle := _foot_centers[0].lerp(_foot_centers[1], weight.y)
			var pitch := lerpf(pitches[0], pitches[1], weight.y)
			var lever := vertex - ankle
			offset += (lever.rotated(pitch) - lever) * smoothstep(0.90, 0.97, depth)
		_vertices[i] = vertex + offset
	polygon = _vertices

# Articulated crouch at 1:1 torso proportion (no scale.y squash): hips drop
# while knees fold forward and feet widen naturally on (0, 0).
func draw_crouch(blend: float, blocking: bool, attack_kind: StringName = &"", progress: float = 0.0) -> void:
	var amount := clampf(blend, 0.0, 1.0)
	var strike := sin(clampf(progress, 0.0, 1.0) * PI)
	var hips := Vector2(-0.01, 0.09) * _body_height * amount
	var lean := (0.05 if blocking else 0.12) * amount
	if attack_kind == &"crouch_punch":
		hips.x += 0.05 * _body_height * strike
		lean += 0.12 * strike
	elif attack_kind == &"crouch_kick":
		hips.x += 0.02 * _body_height * strike
		lean -= 0.12 * strike
	var feet := [Vector2.ZERO, Vector2.ZERO]
	if attack_kind == &"crouch_kick":
		feet[1] = Vector2(0.18 * _body_height * strike, -0.015 * _body_height * strike)
	var knees := PackedVector2Array()
	for side in 2:
		var hip := _hip_centers[side]
		var ankle := _foot_centers[side]
		var segment := hip.distance_to(ankle) * 0.52
		knees.append(_knee(hip + hips, ankle + feet[side], segment, 1.18) - _knee(hip, ankle, segment, KNEE_FLEX_PLANTED))
	var hip_pivot := (_hip_centers[0] + _hip_centers[1]) * 0.5
	for i in _vertices.size():
		var vertex := _rest_vertices[i]
		var depth := _depth[i]
		var weight := _weights[i]
		var upper_fade := 1.0 - smoothstep(0.45, 0.54, depth)
		var rel := vertex - hip_pivot
		var rot := (rel.rotated(lean) - rel) * upper_fade
		var punch_reach := Vector2.ZERO
		if attack_kind == &"crouch_punch" and upper_fade > 0.01 and weight.y > 0.45 and depth > 0.18:
			punch_reach.x = 0.11 * _body_height * strike * smoothstep(0.45, 0.85, weight.y) * upper_fade
		var knee := knees[0].lerp(knees[1], weight.y)
		var foot: Vector2 = feet[0].lerp(feet[1], weight.y)
		var leg_offset := hips.lerp(knee, weight.x).lerp(foot, smoothstep(0.74, 0.94, depth))
		_vertices[i] = vertex + leg_offset + rot + punch_reach
	polygon = _vertices

# Articulated airborne phases: rising tuck, apex/falling extension, and air attacks.
func draw_air(velocity_y: float, attack_kind: StringName = &"", progress: float = 0.0) -> void:
	var rising := clampf(-velocity_y / 650.0, -0.5, 1.0)
	var tuck := smoothstep(-0.3, 0.9, rising)
	var strike := sin(clampf(progress, 0.0, 1.0) * PI)
	var lean := lerpf(-0.04, 0.12, tuck)
	var hips := Vector2(0.0, lerpf(0.02, -0.03, tuck)) * _body_height
	var feet := [
		Vector2(-0.04, lerpf(-0.03, -0.16, tuck)) * _body_height,
		Vector2(0.06, lerpf(-0.04, -0.19, tuck)) * _body_height,
	]
	if attack_kind == &"air_kick":
		lean -= 0.16 * strike
		feet[1] = Vector2(0.24 * _body_height * strike, -0.10 * _body_height)
	elif attack_kind == &"air_punch":
		lean += 0.10 * strike
	var knees := PackedVector2Array()
	for side in 2:
		var hip := _hip_centers[side]
		var ankle := _foot_centers[side]
		var segment := hip.distance_to(ankle) * 0.53
		knees.append(_knee(hip + hips, ankle + feet[side], segment, 1.48) - _knee(hip, ankle, segment, KNEE_FLEX_PLANTED))
	var hip_pivot := (_hip_centers[0] + _hip_centers[1]) * 0.5
	for i in _vertices.size():
		var vertex := _rest_vertices[i]
		var depth := _depth[i]
		var weight := _weights[i]
		var upper_fade := 1.0 - smoothstep(0.45, 0.54, depth)
		var rel := vertex - hip_pivot
		var rot := (rel.rotated(lean) - rel) * upper_fade
		var punch_reach := Vector2.ZERO
		if attack_kind == &"air_punch" and upper_fade > 0.01 and weight.y > 0.45 and depth > 0.18:
			punch_reach.x = 0.12 * _body_height * strike * smoothstep(0.45, 0.85, weight.y) * upper_fade
		var knee := knees[0].lerp(knees[1], weight.y)
		var foot: Vector2 = feet[0].lerp(feet[1], weight.y)
		var leg_offset := hips.lerp(knee, weight.x).lerp(foot, smoothstep(0.74, 0.94, depth))
		_vertices[i] = vertex + leg_offset + rot + punch_reach
	polygon = _vertices
