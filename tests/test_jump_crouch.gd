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
	await _test_jump_alignment_for_roster()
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
	var skin := rig.get_node("WalkingBody") as Polygon2D
	var attack_sprite := rig.get_node("TechniqueSprite") as Sprite2D
	_check(rig.sprite.visible and not skin.visible and not attack_sprite.visible, "Neutral shows Khairo's painted guard")

	rig.present(0.0, FighterFSM.State.CROUCHING, Vector2.ZERO, 0.0, null)
	var expected_crouch := Rect2(rig.posture_attacks.regions[0])
	_check(rig.sprite.visible and not skin.visible and rig.sprite.region_rect == expected_crouch, "Crouch uses the dedicated crouch sprite")
	rig.present(0.0, FighterFSM.State.AIRBORNE, Vector2.ZERO, 0.0, null)
	var apex_rect := rig.sprite.region_rect
	_check(rig.sprite.visible and not skin.visible and apex_rect != expected_crouch, "Jump and crouch use distinct visuals")
	rig.present(0.0, FighterFSM.State.AIRBORNE, Vector2(0.0, 720.0), 0.0, null)
	_check(rig.sprite.region_rect != apex_rect or not is_zero_approx(rig.sprite.rotation), "Khairo extends toward the floor during descent")
	rig.present(0.0, FighterFSM.State.LANDING, Vector2.ZERO, 0.0, null)
	var compressed := skin.polygon
	rig.present(0.0, FighterFSM.State.LANDING, Vector2.ZERO, 1.0, null)
	_check(skin.visible and skin.polygon != compressed, "Landing releases compression into guard")

	var moves := ["crouch_punch", "air_kick", "air_punch"]
	for row in moves.size():
		var move := load("res://data/moves/%s.tres" % moves[row]) as FighterMoveData
		for column in 3:
			var state: FighterFSM.State = [FighterFSM.State.ATTACK_STARTUP, FighterFSM.State.ATTACK_ACTIVE, FighterFSM.State.ATTACK_RECOVERY][column]
			rig.present(0.0, state, Vector2.ZERO, 0.5, move)
			var frame := Rect2(rig.posture_attacks.regions[row * 3 + column])
			_check(attack_sprite.visible and not skin.visible and not rig.sprite.visible and attack_sprite.region_rect == frame,
				"%s selects frame %d" % [moves[row], column])

	var kick := preload("res://data/moves/air_kick.tres")
	rig.present(0.0, FighterFSM.State.ATTACK_ACTIVE, Vector2.ZERO, 0.5, kick)
	_check(attack_sprite.region_rect.size.x * attack_sprite.scale.x < rig.standing_height * 0.93,
		"Khairo's aerial kick uses a reduced contact scale")
	_check((attack_sprite.offset.y + attack_sprite.region_rect.size.y) * attack_sprite.scale.y <= 0.01,
		"Khairo's aerial contact stays above the foot origin")

	rig.present(0.0, FighterFSM.State.NEUTRAL, Vector2.ZERO, 0.0, null)
	_check(rig.sprite.visible and not skin.visible and not attack_sprite.visible, "Returning to neutral restores painted guard")
	rig.queue_free()
	await process_frame

func _test_jump_alignment_for_roster() -> void:
	var fighter_scene := preload("res://scenes/characters/FighterBase.tscn")
	for id in ["varkai", "tazume", "nazuri", "odrak", "zairen", "treinador"]:
		var data := load("res://data/characters/%s.tres" % id) as FighterCharacterData
		for direction in [-1, 1]:
			var fighter := fighter_scene.instantiate() as FighterBase
			fighter.character_data = data
			fighter.controller_scene = preload("res://scenes/controllers/PlayerController.tscn")
			fighter.initial_facing = direction
			fighter.position = Vector2(400.0, 565.0)
			fighter.visual_scale = 1.55
			root.add_child(fighter)
			fighter.controller.queue_free()
			var controls := ScriptedController.new()
			fighter.controller = controls
			fighter.controller_slot.add_child(controls)
			var rig := fighter.presentation
			var sprite := rig.get_node("Sprite") as Sprite2D
			var skin := rig.get_node("WalkingBody") as Polygon2D
			var guard_texture := sprite.texture
			var guard_rect := sprite.region_rect
			var waist_x: float = skin.guard_waist_x()
			var world_waist_x := rig.to_global(Vector2(waist_x, 0.0)).x

			controls.next_intent.jump_pressed = true
			await physics_frame
			await physics_frame
			controls.next_intent.jump_pressed = false
			var rose := false
			var fell := false
			var landed := false
			var centered := true
			for _tick in 120:
				centered = centered and is_equal_approx(fighter.position.x, 400.0)
				match fighter.fsm.current_state:
					FighterFSM.State.AIRBORNE:
						var rising_frame := fighter.velocity.y < 80.0
						rose = rose or fighter.velocity.y < -100.0
						fell = fell or fighter.velocity.y > 100.0
						var waist: Vector2 = rig.posture_attacks.air_waists[0 if rising_frame else 1]
						var rendered_x := sprite.to_global(sprite.offset + waist).x
						centered = centered and sprite.visible and absf(rendered_x - world_waist_x) < 0.1
					FighterFSM.State.LANDING:
						landed = true
					FighterFSM.State.NEUTRAL:
						if landed:
							break
				await physics_frame
			var label := "%s, lado %d" % [data.display_name, direction]
			_check(rose and fell and landed and centered, "%s: salto vertical mantém corpo e sprite alinhados" % label)
			_check(sprite.visible and sprite.texture == guard_texture and sprite.region_rect == guard_rect,
				"%s: volta à guarda após aterrissar" % label)
			fighter.queue_free()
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

	# 2) A heavy input from a crouch does not launch a sweep.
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
	_check(not p1.combat.is_attacking(), "Crouch heavy has no attack")
	_check(is_equal_approx(p2.resources.current_health, p2_hp_before_high), "Crouch heavy cannot damage the other fighter")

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
	p1.global_position = Vector2(380.0, start_y)
	p2.global_position = Vector2(420.0, start_y)
	await physics_frame
	p1_ctrl.next_intent.jump_pressed = true
	p1_ctrl.next_intent.movement_axis = 1.0
	await physics_frame
	p1_ctrl.next_intent.jump_pressed = false
	for frame_idx in range(60):
		if frame_idx == 25:
			p1_ctrl.next_intent.movement_axis = 0.0
		await physics_frame
	_check(p1.is_grounded() and is_equal_approx(p1.global_position.y, start_y), "Cross-up jump lands cleanly on ground without stacking on opponent")
	_check(absf(p1.global_position.x - p2.global_position.x) >= 60.0, "Landing resolves horizontal overlap with opponent")
	_check(p1.global_position.x > p2.global_position.x and p1.facing == -1 and p2.facing == 1, "Cross-up jump switches sides and flips both fighters' facing (p1=%.1f f=%d, p2=%.1f f=%d)" % [p1.global_position.x, p1.facing, p2.global_position.x, p2.facing])
	var tazume_data := preload("res://data/characters/tazume.tres")
	var odrak_data := preload("res://data/characters/odrak.tres")
	var light_move := FighterMovement.new()
	light_move.configure(tazume_data)
	var heavy_move := FighterMovement.new()
	heavy_move.configure(odrak_data)
	_check(light_move._air_max_horizontal_speed > heavy_move._air_max_horizontal_speed, "Smaller/lighter fighter gets higher horizontal air mobility")
	light_move.free()
	heavy_move.free()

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
