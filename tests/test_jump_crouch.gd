extends SceneTree

var _failures: int = 0
var _checks: int = 0

class ScriptedController:
	extends FighterController

	var next_intent := FighterIntent.new()

	func sample(_delta: float, intent: FighterIntent) -> void:
		intent.movement_axis = next_intent.movement_axis
		intent.jump_pressed = next_intent.jump_pressed
		intent.crouch_held = next_intent.crouch_held
		intent.guard_held = next_intent.guard_held
		intent.light_pressed = next_intent.light_pressed
		intent.heavy_pressed = next_intent.heavy_pressed
		intent.technique_pressed = next_intent.technique_pressed
		intent.dodge_pressed = next_intent.dodge_pressed

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	_test_fsm_crouch_and_air_transitions()
	_test_movement_jump_and_gravity()
	await _test_khairo_crouch_and_air_presentation()
	await _test_fighter_jump_crouch_combat_integration()

	if _failures == 0:
		print("[JUMP_CROUCH_TEST] PASS: %d checks" % _checks)
	else:
		push_error("[JUMP_CROUCH_TEST] FAIL: %d of %d checks failed" % [_failures, _checks])
	quit(1 if _failures > 0 else 0)

func _test_fsm_crouch_and_air_transitions() -> void:
	var fsm := FighterFSM.new()
	_check(fsm.request_state(FighterFSM.State.CROUCHING), "Neutral enters crouching")
	_check(fsm.is_crouching(), "Crouching reports is_crouching")
	_check(fsm.request_state(FighterFSM.State.CROUCH_BLOCKING), "Crouching enters crouch blocking")
	_check(fsm.is_blocking() and fsm.is_crouching(), "Crouch blocking is both blocking and crouching")
	_check(fsm.request_state(FighterFSM.State.CROUCHING), "Crouch blocking returns to crouching")
	_check(fsm.request_state(FighterFSM.State.JUMP_SQUAT), "Crouching enters jump squat")
	_check(fsm.request_state(FighterFSM.State.AIRBORNE), "Jump squat launches into airborne")
	_check(fsm.request_state(FighterFSM.State.ATTACK_STARTUP), "Airborne can start air attack")
	_check(fsm.request_state(FighterFSM.State.ATTACK_ACTIVE), "Air attack startup enters active")
	fsm.cancel_to_neutral()
	_check(fsm.current_state == FighterFSM.State.NEUTRAL, "cancel_to_neutral resets airborne attack on land")
	fsm.free()

func _test_movement_jump_and_gravity() -> void:
	var data := FighterCharacterData.new()
	var movement := FighterMovement.new()
	movement.configure(data)

	var vel := movement.calculate_velocity(Vector2.ZERO, 1.0, true, 0.016, true, true)
	_check(vel.y < -500.0, "Jump sets strong upward velocity")
	_check(vel.x > 0.0, "Jump preserves directional horizontal velocity")

	var vel_after_gravity := movement.calculate_velocity(vel, 0.0, true, 0.2, false, false)
	_check(vel_after_gravity.y > vel.y, "Gravity pulls airborne velocity downward")

	var air_attack_vel := movement.calculate_velocity(Vector2(180.0, -200.0), -1.0, false, 0.05, false, false)
	_check(is_equal_approx(air_attack_vel.x, 180.0), "Air attack preserves horizontal jump momentum")
	_check(air_attack_vel.y > -200.0, "Gravity still applies during air attack")
	movement.free()

func _test_khairo_crouch_and_air_presentation() -> void:
	var packed := load("res://scenes/presentation/KhairoPresentation.tscn") as PackedScene
	_check(packed != null, "KhairoPresentation loads")
	if packed == null:
		return

	var rig := packed.instantiate() as KhairoPresentation
	root.add_child(rig)
	await process_frame

	rig.present(0.0, FighterFSM.State.NEUTRAL, Vector2.ZERO, 0.0, null)
	var art_root := rig.get_node("ArtRoot") as Node2D
	var jump_sprite := rig.get_node_or_null("JumpPoseSprite") as Sprite2D
	var crouch_sprite := rig.get_node_or_null("CrouchPoseSprite") as Sprite2D
	var crouch_punch_sprite := rig.get_node_or_null("CrouchPunchPoseSprite") as Sprite2D
	var crouch_kick_sprite := rig.get_node_or_null("CrouchKickPoseSprite") as Sprite2D
	var air_punch_sprite := rig.get_node_or_null("AirPunchPoseSprite") as Sprite2D
	var air_kick_sprite := rig.get_node_or_null("AirKickPoseSprite") as Sprite2D
	_check(art_root.visible and jump_sprite != null and not jump_sprite.visible, "Neutral shows ArtRoot and hides jump pose sprite")
	_check(
		crouch_sprite != null and crouch_punch_sprite != null and crouch_kick_sprite != null
		and air_punch_sprite != null and air_kick_sprite != null,
		"All 6 pose sprites exist on KhairoPresentation"
	)

	var head := rig.get_node("ArtRoot/Torso/Head") as Node2D
	var stand_head_y := head.global_position.y

	rig.present(0.0, FighterFSM.State.CROUCHING, Vector2.ZERO, 0.0, null)
	var crouch_head_y := head.global_position.y
	_check(crouch_head_y > stand_head_y + 10.0, "Crouch lowers Khairo head position visibly")
	_check(crouch_sprite != null and crouch_sprite.visible and not art_root.visible, "Crouch shows CrouchPoseSprite and hides ArtRoot")

	rig.present(0.0, FighterFSM.State.AIRBORNE, Vector2(0.0, -400.0), 0.0, null)
	var rear_thigh := rig.get_node("ArtRoot/RearThigh") as Node2D
	_check(rear_thigh.rotation < 0.0, "Airborne pose tucks rear thigh upward")
	_check(jump_sprite != null and jump_sprite.visible and not art_root.visible, "Airborne shows JumpPoseSprite and hides ArtRoot")

	var continuous := true
	for speed in [-680, -510, -330, -150, 0, 180, 295, 410, 535, 650]:
		for tick in 3:
			rig.present(1.0 / 60, FighterFSM.State.AIRBORNE, Vector2(0, speed), 0, null)
			continuous = continuous and rig.rear_shin.rotation > 0 and rig.lead_shin.rotation > 0
	for tick in 20:
		var state := FighterFSM.State.LANDING if tick < 6 else FighterFSM.State.NEUTRAL
		rig.present(1.0 / 60, state, Vector2.ZERO, 0, null)
		for shin in [rig.rear_shin, rig.lead_shin]:
			continuous = continuous and shin.rotation > 0 and shin.rotation < deg_to_rad(76)
	_check(continuous, "Both knees retain anatomical flexion through takeoff, descent, landing and idle")
	_check(art_root.visible and not jump_sprite.visible, "Grounded guard fully replaces the aerial pose")

	var crouch_punch := load("res://data/moves/crouch_punch.tres") as FighterMoveData
	var crouch_kick := load("res://data/moves/crouch_kick.tres") as FighterMoveData
	var air_punch := load("res://data/moves/air_punch.tres") as FighterMoveData
	var air_kick := load("res://data/moves/air_kick.tres") as FighterMoveData
	var rear_sole := rig.get_node("ArtRoot/RearThigh/RearShin/RearFoot/Sprite/SoleAnchor") as Marker2D

	rig.present(0.0, FighterFSM.State.ATTACK_ACTIVE, Vector2.ZERO, 0.5, crouch_punch)
	_check(crouch_punch_sprite != null and crouch_punch_sprite.visible and not art_root.visible, "Crouch punch shows CrouchPunchPoseSprite")

	rig.present(0.0, FighterFSM.State.ATTACK_ACTIVE, Vector2.ZERO, 0.5, crouch_kick)
	var sweep_sole_pos := rear_sole.global_position
	_check(sweep_sole_pos.x > 10.0, "Crouch kick extends striking foot forward")
	_check(crouch_kick_sprite != null and crouch_kick_sprite.visible and not art_root.visible, "Crouch kick shows CrouchKickPoseSprite")

	rig.present(0.0, FighterFSM.State.ATTACK_ACTIVE, Vector2.ZERO, 0.5, air_punch)
	_check(air_punch_sprite != null and air_punch_sprite.visible and not art_root.visible, "Air punch shows AirPunchPoseSprite")

	rig.present(0.0, FighterFSM.State.ATTACK_ACTIVE, Vector2.ZERO, 0.5, air_kick)
	var air_kick_sole_pos := rear_sole.global_position
	_check(air_kick_sole_pos.x > 10.0, "Air kick extends striking foot forward")
	_check(air_kick_sprite != null and air_kick_sprite.visible and not art_root.visible, "Air kick shows AirKickPoseSprite")

	rig.present(0.0, FighterFSM.State.NEUTRAL, Vector2.ZERO, 0.0, null)
	_check(art_root.visible and not air_kick_sprite.visible and not crouch_sprite.visible, "Returning to neutral restores ArtRoot and hides pose sprites")

	# Fluid transition checks with positive delta
	rig.present(0.016, FighterFSM.State.CROUCHING, Vector2.ZERO, 0.0, null)
	_check(crouch_sprite.visible and crouch_sprite.modulate.a < 1.0 and art_root.visible, "Crouch transition cross-fades smoothly over positive delta")
	for _i in range(10):
		rig.present(0.016, FighterFSM.State.CROUCHING, Vector2.ZERO, 0.0, null)
	_check(is_equal_approx(crouch_sprite.modulate.a, 1.0), "Crouch blend completes smoothly")

	rig.present(0.016, FighterFSM.State.ATTACK_STARTUP, Vector2.ZERO, 0.55, crouch_kick)
	_check(crouch_sprite.visible and crouch_kick_sprite.visible, "Crouch kick startup cross-fades between crouch and sweep sprites")

	rig.present(0.0, FighterFSM.State.AIRBORNE, Vector2(0.0, -400.0), 0.0, null)
	rig.present(0.016, FighterFSM.State.NEUTRAL, Vector2.ZERO, 0.0, null)
	_check(art_root.scale.x > 1.01 and art_root.scale.y < 0.99, "Landing from airborne triggers squash follow-through")

	rig.queue_free()
	await process_frame

func _test_fighter_jump_crouch_combat_integration() -> void:
	var fighter_scene := load("res://scenes/characters/FighterBase.tscn") as PackedScene
	var khairo_data := load("res://data/characters/khairo.tres") as FighterCharacterData
	var opponent_data := load("res://data/characters/training_opponent.tres") as FighterCharacterData
	var resolver := ImpactResolver.new()
	root.add_child(resolver)

	var p1 := fighter_scene.instantiate() as FighterBase
	var p2 := fighter_scene.instantiate() as FighterBase
	var ctrl_script := load("res://scripts/controllers/PlayerController.gd")
	var p1_ctrl := ScriptedController.new()
	var p2_ctrl := ScriptedController.new()
	var packed_p1_ctrl := PackedScene.new()
	var packed_p2_ctrl := PackedScene.new()
	# Dummy controller scenes replaced immediately after setup
	p1.character_data = khairo_data
	p2.character_data = opponent_data
	p1.controller_scene = load("res://scenes/controllers/PlayerController.tscn")
	p2.controller_scene = load("res://scenes/controllers/PlayerController.tscn")
	p1.team_id = 1
	p2.team_id = 2
	p1.initial_facing = 1
	p2.initial_facing = -1
	p1.position = Vector2(300.0, 565.0)
	p2.position = Vector2(390.0, 565.0)
	root.add_child(p1)
	root.add_child(p2)
	await physics_frame

	# Swap in deterministic scripted controllers
	p1.controller.queue_free()
	p2.controller.queue_free()
	p1.controller = p1_ctrl
	p2.controller = p2_ctrl
	p1.controller_slot.add_child(p1_ctrl)
	p2.controller_slot.add_child(p2_ctrl)
	p1_ctrl.setup(p1)
	p2_ctrl.setup(p2)
	p1.set_opponent(p2)
	p2.set_opponent(p1)
	p1.attack_connected.connect(func(att: FighterBase, def: FighterBase, mv: FighterMoveData) -> void:
		resolver.resolve_impact(att, def, mv)
	)
	p2.attack_connected.connect(func(att: FighterBase, def: FighterBase, mv: FighterMoveData) -> void:
		resolver.resolve_impact(att, def, mv)
	)

	# 1) Test crouch shrinks hurtbox & ducks under HIGH punch (direto_de_ruptura)
	var standing_height := (p2.hurtbox_collider.shape as RectangleShape2D).size.y
	p2_ctrl.next_intent.crouch_held = true
	await physics_frame
	await physics_frame
	var crouching_height := (p2.hurtbox_collider.shape as RectangleShape2D).size.y
	_check(p2.is_crouching(), "Holding crouch enters crouching state")
	_check(crouching_height < standing_height * 0.7, "Crouching shrinks hurtbox height")

	var p2_hp_before_high := p2.resources.current_health
	p1_ctrl.next_intent.light_pressed = true
	await physics_frame
	p1_ctrl.next_intent.light_pressed = false
	for _i in range(30):
		await physics_frame
	_check(is_equal_approx(p2.resources.current_health, p2_hp_before_high), "Crouching ducks under HIGH punch")

	# 2) Test crouch heavy attack (Rasteira - LOW) breaks standing guard!
	p2_ctrl.next_intent.crouch_held = false
	p2_ctrl.next_intent.guard_held = true
	await physics_frame
	await physics_frame
	_check(p2.is_standing_blocking(), "Defender enters standing block")

	p1_ctrl.next_intent.crouch_held = true
	p1_ctrl.next_intent.heavy_pressed = true
	await physics_frame
	p1_ctrl.next_intent.heavy_pressed = false
	for _i in range(45):
		await physics_frame
	_check(p1.combat.current_move == null or p1.combat.current_move == khairo_data.crouch_heavy_attack, "Crouch heavy selects Rasteira")
	_check(p2.resources.current_health < p2_hp_before_high, "LOW crouch kick hits through standing guard")

	# Reset positions, health, and wait for stun recovery
	p1_ctrl.next_intent.clear()
	p2_ctrl.next_intent.clear()
	for _i in range(45):
		await physics_frame
	p2.resources.configure(opponent_data)
	p1.resources.configure(khairo_data)

	# 3) Test jump, air attack (OVERHEAD) hits through crouch guard, and cancels on land!
	p2_ctrl.next_intent.crouch_held = true
	p2_ctrl.next_intent.guard_held = true
	await physics_frame
	await physics_frame
	_check(p2.is_crouch_blocking(), "Defender enters crouch block")

	var start_y := p1.global_position.y
	p1_ctrl.next_intent.jump_pressed = true
	p1_ctrl.next_intent.movement_axis = 0.25
	await physics_frame
	p1_ctrl.next_intent.jump_pressed = false
	_check(p1.fsm.current_state == FighterFSM.State.JUMP_SQUAT, "Jump starts with pre-jump squat anticipation")
	await physics_frame
	await physics_frame
	await physics_frame
	_check(not p1.is_grounded(), "Jump leaves the ground")
	_check(p1.global_position.y < start_y, "Jump moves fighter upward")
	_check(p1.fsm.current_state == FighterFSM.State.AIRBORNE, "Jump enters AIRBORNE FSM state")

	# Trigger air heavy kick on descent so active frames reach crouching hurtbox before landing
	for _i in range(25):
		await physics_frame
	p1_ctrl.next_intent.movement_axis = 0.0
	p1_ctrl.next_intent.heavy_pressed = true
	await physics_frame
	p1_ctrl.next_intent.heavy_pressed = false
	await physics_frame
	_check(p1.combat.current_move == khairo_data.air_heavy_attack, "Air heavy selects air_kick move")

	# Let jump finish and land
	for _i in range(45):
		await physics_frame
	_check(p1.is_grounded(), "Fighter lands back on lane_y")
	_check(is_equal_approx(p1.global_position.y, start_y), "Landing clamps cleanly to lane_y")
	_check(not p1.fsm.is_attacking(), "Air attack cancels/finishes cleanly upon landing")
	_check(p2.resources.current_health < opponent_data.max_health, "OVERHEAD air attack hits through crouch guard")

	# 4) Test jumping over opponent does not get stuck on top of opponent
	p2_ctrl.next_intent.clear()
	p1.global_position = Vector2(350.0, start_y)
	p2.global_position = Vector2(420.0, start_y)
	await physics_frame
	p1_ctrl.next_intent.jump_pressed = true
	p1_ctrl.next_intent.movement_axis = 1.0
	await physics_frame
	p1_ctrl.next_intent.jump_pressed = false
	for _i in range(60):
		await physics_frame
	_check(p1.is_grounded() and is_equal_approx(p1.global_position.y, start_y), "Cross-up jump lands cleanly on ground without stacking on opponent")
	_check(absf(p1.global_position.x - p2.global_position.x) >= 60.0, "Landing resolves horizontal overlap with opponent")

	p1.queue_free()
	p2.queue_free()
	resolver.queue_free()
	await process_frame

func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("[JUMP_CROUCH_TEST] OK: ", description)
		return
	_failures += 1
	push_error("[JUMP_CROUCH_TEST] FAILED: " + description)
