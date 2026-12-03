extends Polygon2D

# Rest geometry comes from the painted guard in the jab sheet. Bone transforms
# are relative to that stance, so bending a joint never rebuilds muscle widths.
const SKIN := preload("res://img khairo/tecnicas/khairo_jab.png")
const DRAW_SCALE := 115.2 / 481.0
const ROWS := 48
const COLS := 4

var _bones: Array[Node2D]
var _inverse_rest: Array[Transform2D]
var _rest := PackedVector2Array()
var _weight := PackedFloat32Array()
var _vertices := PackedVector2Array()
var _stance := PackedVector2Array()
var _stance_weights := PackedFloat32Array()
var _character: Node2D
var _sole_marker: Marker2D
var _hem_pixel: Vector2
var _rest_hem: Vector2
var _rest_sole: Vector2

func bind(shin: Node2D, foot: Node2D, lead: bool, shorts: Sprite2D) -> void:
	texture = SKIN
	_bones = [shorts, get_parent() as Node2D, shin, foot]
	for bone in _bones:
		_inverse_rest.append(bone.global_transform.affine_inverse() * global_transform)
	var hem := Vector2(310, 192) if lead else Vector2(103, 185)
	var hip := to_local(shorts.to_global(hem - shorts.texture.get_size() * 0.5))
	var marker := foot.get_node("Sprite/SoleAnchor") as Marker2D
	var sole := to_local(marker.global_position)
	var pelvis_x := 295.0 if lead else 209.0
	var sole_x := 353.0 if lead else 136.0
	var bottom := 484.0 if lead else 487.0
	var left := 249.0 if lead else 99.0
	var right := 389.0 if lead else 248.0
	var texels := PackedVector2Array()
	var faces: Array[PackedInt32Array] = []
	# Build in the unrotated character axes, then express points in thigh space.
	var character := shorts.get_parent().get_parent() as Node2D
	_character = character.get_parent() as Node2D
	_sole_marker = marker
	_hem_pixel = hem - shorts.texture.get_size() * 0.5
	_rest_hem = _character.to_local(shorts.to_global(_hem_pixel))
	_rest_sole = _character.to_local(marker.global_position)
	var side_axis := global_transform.affine_inverse().basis_xform(character.global_transform.x)
	for row in ROWS + 1:
		var u := float(row) / ROWS
		var y := lerpf(296, 490, u)
		var t := (y - 296.0) / (bottom - 296.0)
		# Tuck the very top edge slightly inside the shorts hem without stretching the thigh.
		var pos_t := lerpf(-0.08, 0.0, smoothstep(0.0, 0.08, u)) + t
		_stance_weights.append(smoothstep(0.0, 0.94, t))
		var axis_x := lerpf(pelvis_x, sole_x, t)
		var center := hip.lerp(sole, pos_t)
		var knee := 340.0 if lead else 347.0
		var ankle := 448.0
		_weight.append(smoothstep(299, 323, y) + smoothstep(knee - 15, knee + 17, y) + smoothstep(ankle - 12, ankle + 15, y))
		# Give the thigh full athletic mass above the knee while keeping calf/ankle natural.
		var mass_scale := lerpf(1.34, 1.10, smoothstep(332.0, 355.0, y))
		mass_scale = lerpf(mass_scale, 1.0, smoothstep(365.0, 415.0, y))
		for col in COLS + 1:
			var x := lerpf(left, right, float(col) / COLS)
			texels.append(Vector2(x, y))
			_rest.append(center + side_axis * (x - axis_x) * DRAW_SCALE * mass_scale)
			_stance.append(_character.to_local(to_global(_rest[-1])))
		if row < ROWS:
			var stride_v := COLS + 1
			for col in COLS:
				var j := row * stride_v + col
				faces.append(PackedInt32Array([j, j + 1, j + stride_v + 1]))
				faces.append(PackedInt32Array([j, j + stride_v + 1, j + stride_v]))
	uv = texels
	_vertices.resize(_rest.size())
	polygon = _rest
	polygons = faces
	update_pose()

func update_pose() -> void:
	var transforms: Array[Transform2D] = []
	var world_to_skin := global_transform.affine_inverse()
	for i in _bones.size():
		transforms.append(world_to_skin * _bones[i].global_transform * _inverse_rest[i])
	var stride_v := COLS + 1
	for row in _weight.size():
		var first := mini(floori(_weight[row]), 2)
		var blend := _weight[row] - first
		var base_i := row * stride_v
		# Rotate each painted cross-section as a unit. Blending endpoints
		# independently narrows the knee as the femur and tibia rotate apart.
		var center := _rest[base_i + COLS / 2]
		var pivot := (transforms[first] * center).lerp(transforms[first + 1] * center, blend)
		var basis := transforms[first].interpolate_with(transforms[first + 1], blend)
		for i in range(base_i, base_i + stride_v):
			_vertices[i] = pivot + basis.basis_xform(_rest[i] - center)
	polygon = _vertices

# During footwork the painted leg follows hip and sole along a continuous curve.
# This keeps the knee outline intact even on the widest part of a step.
func update_stance() -> void:
	var skin_from_character := global_transform.affine_inverse() * _character.global_transform
	var hip_delta := _character.to_local(_bones[0].to_global(_hem_pixel)) - _rest_hem
	var sole_delta := _character.to_local(_sole_marker.global_position) - _rest_sole
	var leg_len := maxf(1.0, (_rest_sole - _rest_hem).length())
	var shear_angle := clampf(absf(sole_delta.x - hip_delta.x) / leg_len, 0.0, 0.65)
	var thickness_keep := 1.0 / maxf(0.76, cos(shear_angle))
	var stride_v := COLS + 1
	for row in _stance_weights.size():
		var t := _stance_weights[row]
		var shift := hip_delta.lerp(sole_delta, t)
		shift.x += maxf(0.0, -sole_delta.y) * sin(t * PI) * 0.65
		var base_i := row * stride_v
		var l_pt := _stance[base_i]
		var r_pt := _stance[base_i + COLS]
		var mid_x := (l_pt.x + r_pt.x) * 0.5
		var width_scale := lerpf(thickness_keep, 1.0, smoothstep(0.75, 0.95, t))
		for col in stride_v:
			var pt := _stance[base_i + col]
			var scaled_x := mid_x + (pt.x - mid_x) * width_scale
			_vertices[base_i + col] = skin_from_character * (Vector2(scaled_x, pt.y) + shift)
	polygon = _vertices
