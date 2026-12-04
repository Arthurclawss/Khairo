class_name FighterHitbox
extends Area2D

signal target_detected(hurtbox: FighterHurtbox)

var active: bool = false
var team_id: int = 0
var attack_id: int = 0
var direct_target: FighterHurtbox
var _hit_targets: Dictionary = {}
@onready var collider: CollisionShape2D = $HitboxCollider

func _ready() -> void:
	# Resolve at the updated attack and target positions, after both fighters move.
	process_physics_priority = 5

func configure(owner_team_id: int) -> void:
	team_id = owner_team_id

func activate(new_attack_id: int) -> void:
	attack_id = new_attack_id
	active = true
	_hit_targets.clear()

func deactivate() -> void:
	active = false
	_hit_targets.clear()

func _physics_process(_delta: float) -> void:
	if active:
		_scan_overlaps()

func _scan_overlaps() -> void:
	if not active:
		return
	if direct_target != null and is_instance_valid(direct_target):
		_try_register(direct_target)
	for area in get_overlapping_areas():
		_try_register(area)

func _try_register(area: Area2D) -> void:
	if not active or collider.disabled:
		return
	var hurtbox := area as FighterHurtbox
	if hurtbox == null or hurtbox.team_id == team_id or not hurtbox.monitorable or (hurtbox.collision_layer & collision_mask) == 0:
		return
	var target_id := hurtbox.get_instance_id()
	if _hit_targets.has(target_id):
		return
	# Overlap notifications can still refer to the shape of the preceding strike.
	var target_shape := hurtbox.collider
	if target_shape.disabled or not collider.shape.collide(collider.global_transform, target_shape.shape, target_shape.global_transform):
		return
	_hit_targets[target_id] = attack_id
	target_detected.emit(hurtbox)
