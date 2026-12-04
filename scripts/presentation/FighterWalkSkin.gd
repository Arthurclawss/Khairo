extends Polygon2D

const KNEE_FLEX_MIN := 0.31       # ~18 graus: joelho nunca trava 100% reto
const KNEE_FLEX_MAX := 0.92       # ~53 graus com o pe no ar
const WALK_BOUNCE := 1.04
const WALK_LEAN := 0.055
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
func bind(sheet: Texture2D, rect: Rect2i, anchor: Vector2, ratio: float, joint_x := Vector4(0.39, 0.60, 0.20, 0.78)) -> void:
	var pixels :=  PackedVector2Array()
	var faces: Array[PackedInt32Array] = []
	var custom_joints := joint_x != Vector4(0.39, 0.60, 0.20, 0.78)
	var hip_mid := (joint_x.x + joint_x.y) * 0.5
	var ankle_mid := (joint_x.z + joint_x.w) * 0.5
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
			var leg_split := lerpf(hip_mid, ankle_mid, smoothstep(0.52, 0.94, v)) if custom_joints else 0.5
			_weights.append(Vector2(smoothstep(0.49, 0.74, v), smoothstep(leg_split - 0.05, leg_split + 0.05, u)))
			if x < COLS and y < ROWS:
				var i := y * (COLS + 1) + x
				faces.append(PackedInt32Array([i, i + 1, i + COLS + 2]))
				faces.append(PackedInt32Array([i, i + COLS + 2, i + COLS + 1]))
	_body_height = rect.size.y * ratio
	for side in [0.0, 1.0]:
		var hip := Vector2(rect.size) * Vector2(lerpf(joint_x.x, joint_x.y, side), 0.52)
		var ankle := Vector2(rect.size) * Vector2(lerpf(joint_x.z, joint_x.w, side), 0.94)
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

func guard_leg_length() -> float:
	var rear := _hip_centers[0].distance_to(_foot_centers[0])
	var lead := _hip_centers[1].distance_to(_foot_centers[1])
	return (rear + lead) * 0.5

func guard_waist_x() -> float:
	return (_hip_centers[0].x + _hip_centers[1].x) * 0.5

func draw_step(gait: FighterPresentation, knee_flex := 0.0, inward_stance := 0.0) -> void:
	var units := global_transform.x.length()
	var hips := gait.walk_hips / units
	hips.y *= WALK_BOUNCE
	# Lower the hips when the new support foot takes weight, without shifting the sole.
	var loading := 0.82 + 0.18 * cos(2.0 * TAU * (gait.step_phase - 0.48))
	hips.y += _body_height * knee_flex * loading * gait.walk_load
	var lean_bias := WALK_LEAN * gait.walk_drive
	var stance_shift := Vector2(_body_height * inward_stance * gait.walk_load, 0.0)
	var feet := [gait.rear_step / units + stance_shift, gait.lead_step / units - stance_shift]
	var pitches := [gait.rear_pitch, gait.lead_pitch]
	var knees := PackedVector2Array()
	for side in 2:
		var hip := _hip_centers[side]
		var ankle := _foot_centers[side]
		var segment := hip.distance_to(ankle) * 0.516
		var flex_max := lerpf(KNEE_FLEX_PLANTED, KNEE_FLEX_MAX, clampf(-feet[side].y / 2.5, 0.0, 1.0))
		knees.append(_knee(hip + hips, ankle + feet[side], segment, flex_max) - _knee(hip, ankle, segment, KNEE_FLEX_PLANTED))
	var hip_pivot := (_hip_centers[0] + _hip_centers[1]) * 0.5
	for i in _vertices.size():
		var vertex := _rest_vertices[i]
		var depth := _depth[i]
		var weight := _weights[i]
		var offset: Vector2
		if depth <= 0.49:
			# Counter-rotation is strongest at the shoulders and fades toward the shorts.
			var shoulder := 1.0 - smoothstep(0.24, 0.49, depth)
			offset = hips + Vector2(-gait.walk_twist * _body_height * 0.012, 0.0) * shoulder
			if not is_zero_approx(lean_bias):
				var rel := vertex - hip_pivot
				offset += (rel.rotated(lean_bias) - rel) * (1.0 - smoothstep(0.42, 0.52, depth))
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
# while stance widens naturally and knees stay within anatomical flexion.
func draw_crouch(blend: float, blocking: bool) -> void:
	var amount := clampf(blend, 0.0, 1.0)
	var hip_drop := Vector2(-0.015, 0.135) * _body_height * amount
	var rear_wide := Vector2(-0.045, 0.0) * _body_height * amount
	var lead_wide := Vector2(0.055, 0.0) * _body_height * amount
	var lean := (0.07 if blocking else 0.14) * amount
	_draw_posture(hip_drop, lean, rear_wide, lead_wide, 0.86)

func draw_air(velocity_y: float, style_tuck: float = 1.0, style_lean: float = 1.0) -> void:
	# Dynamic 3-phase air arc: explosive rise, tucked apex, and landing-ready leg extension.
	var gather := smoothstep(-780.0, -260.0, velocity_y) * (1.0 - smoothstep(90.0, 680.0, velocity_y))
	var descend := smoothstep(120.0, 680.0, velocity_y)
	var rear_off := Vector2(0.024, -0.068) * _body_height * gather * style_tuck + Vector2(-0.012, 0.014) * _body_height * descend
	var lead_off := Vector2(0.020, -0.098) * _body_height * gather * style_tuck + Vector2(0.016, 0.008) * _body_height * descend
	var hip_off := Vector2(-0.014, -0.018) * _body_height * gather * style_tuck + Vector2(0.0, 0.012) * _body_height * descend
	var lean := (0.105 * gather - 0.03 * descend) * style_lean
	_draw_posture(hip_off, lean, rear_off, lead_off, lerpf(1.06, 0.62, descend))

func _draw_posture(hips: Vector2, lean: float, rear_offset: Vector2, lead_offset: Vector2, flex_limit: float) -> void:
	var feet := [rear_offset, lead_offset]
	var knees := PackedVector2Array()
	for side in 2:
		var hip := _hip_centers[side]
		var ankle := _foot_centers[side]
		var segment := hip.distance_to(ankle) * 0.516
		knees.append(_knee(hip + hips, ankle + feet[side], segment, flex_limit) - _knee(hip, ankle, segment))
	var hip_pivot := (_hip_centers[0] + _hip_centers[1]) * 0.5
	for i in _vertices.size():
		var vertex := _rest_vertices[i]
		var depth := _depth[i]
		var weight := _weights[i]
		var relative := vertex - hip_pivot
		var upper_fade := 1.0 - smoothstep(0.45, 0.54, depth)
		var knee := knees[0].lerp(knees[1], weight.y)
		var foot := rear_offset.lerp(lead_offset, weight.y)
		var leg_offset := hips.lerp(knee, weight.x).lerp(foot, smoothstep(0.74, 0.94, depth))
		_vertices[i] = vertex + leg_offset + (relative.rotated(lean) - relative) * upper_fade
	polygon = _vertices
