extends SceneTree

var _failures: int = 0
var _checks: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	_test_state_machine()
	_test_resources()
	_test_combat_phases()
	await _test_khairo_sprite_states()
	await _test_integrated_scene()

	if _failures == 0:
		print("[TEST] PASS: %d checks" % _checks)
	else:
		push_error("[TEST] FAIL: %d of %d checks failed" % [_failures, _checks])
	quit(1 if _failures > 0 else 0)

func _test_state_machine() -> void:
	var fsm := FighterFSM.new()
	_check(fsm.current_state == FighterFSM.State.NEUTRAL, "FSM starts neutral")
	_check(fsm.request_state(FighterFSM.State.ATTACK_STARTUP), "Neutral enters startup")
	_check(fsm.request_state(FighterFSM.State.ATTACK_ACTIVE), "Startup enters active")
	_check(fsm.request_state(FighterFSM.State.ATTACK_RECOVERY), "Active enters recovery")
	_check(fsm.request_state(FighterFSM.State.NEUTRAL), "Recovery returns neutral")
	_check(not fsm.request_state(FighterFSM.State.ATTACK_ACTIVE), "Neutral rejects active")
	_check(fsm.request_state(FighterFSM.State.HIT_STUN), "Damage enters hit stun")
	_check(not fsm.request_state(FighterFSM.State.BLOCKING), "Hit stun rejects guard")
	_check(fsm.request_state(FighterFSM.State.NEUTRAL), "Hit stun returns neutral")
	fsm.free()

func _test_resources() -> void:
	var data := FighterCharacterData.new()
	var resources := FighterResources.new()
	resources.configure(data)
	_check(resources.consume_stamina(12.0), "Attack spends available stamina")
	_check(is_equal_approx(resources.current_stamina, 88.0), "Stamina cost is exact")
	resources.take_raw_damage(15.0)
	_check(is_equal_approx(resources.current_health, 85.0), "Raw damage is exact")

	resources.configure(data)
	var guard_broken := resources.take_block_damage(15.0)
	_check(not guard_broken, "Guard holds with enough stamina")
	_check(is_equal_approx(resources.current_stamina, 92.0), "Guard stamina cost is exact")
	_check(is_equal_approx(resources.current_health, 96.25), "Chip damage is exact")
	resources.free()

func _test_combat_phases() -> void:
	var data := FighterCharacterData.new()
	var resources := FighterResources.new()
	resources.configure(data)
	var combat := FighterCombat.new()
	var move := FighterMoveData.new()
	move.startup_duration = 0.1
	move.active_duration = 0.1
	move.recovery_duration = 0.1

	_check(combat.try_start(move, resources), "Combat starts configured move")
	_check(combat.current_phase == FighterCombat.Phase.STARTUP, "Move starts in startup")
	combat.physics_step(0.101)
	_check(combat.current_phase == FighterCombat.Phase.ACTIVE, "Startup advances to active")
	combat.physics_step(0.101)
	_check(combat.current_phase == FighterCombat.Phase.RECOVERY, "Active advances to recovery")
	combat.physics_step(0.101)
	_check(combat.current_phase == FighterCombat.Phase.NONE, "Recovery finishes move")
	resources.free()
	combat.free()

func _test_khairo_sprite_states() -> void:
	var packed := preload("res://scenes/presentation/KhairoPresentation.tscn")
	var rig := packed.instantiate() as KhairoPresentation
	root.add_child(rig)
	var painted := {}
	for state in [FighterFSM.State.NEUTRAL, FighterFSM.State.BLOCKING, FighterFSM.State.DODGE,
			FighterFSM.State.HIT_STUN, FighterFSM.State.DEFEATED]:
		rig.present(0.0, state, Vector2.ZERO, 0.5, null)
		_check(rig.sprite.visible and rig.sprite.texture == rig.sheet, "Khairo uses full painted frame for " + FighterFSM.State.keys()[state])
		painted[rig.sprite.region_rect] = true
	_check(painted.size() == 5, "Guard, block, dodge, impact and defeat have unique frames")
	var skin := rig.get_node("WalkingBody") as Polygon2D
	var poses := {}
	for direction in [-1.0, 1.0]:
		for tick in 33:
			rig.position.x += 2.5 * direction
			rig.present(1.0 / 60.0, FighterFSM.State.NEUTRAL, Vector2(150.0 * direction, 0.0), 0.0, null)
			poses[skin.polygon] = true
		_check(skin.visible and not rig.sprite.visible and rig.step_direction == int(direction),
			"Khairo moves using the same painted mesh as the other fighters")
	_check(poses.size() > 30, "Painted walk progresses continuously")
	for tick in 10:
		rig.present(1.0 / 60.0, FighterFSM.State.NEUTRAL, Vector2.ZERO, 0.0, null)
	_check(rig.sprite.visible and not skin.visible, "Walking settles into the painted guard")
	rig.queue_free()
	await process_frame

func _test_integrated_scene() -> void:
	var packed_scene := load("res://scenes/CombatScene.tscn") as PackedScene
	_check(packed_scene != null, "Combat scene loads")
	if packed_scene == null:
		return

	var arena := packed_scene.instantiate()
	root.add_child(arena)
	await process_frame

	var fighter := arena.get_node("Fighter") as FighterBase
	var opponent := arena.get_node("Opponent") as FighterBase
	_check(fighter != null and opponent != null, "Both participants use FighterBase")
	if fighter == null or opponent == null:
		arena.queue_free()
		return
	_check(fighter.controller is PlayerFighterController, "Player controller is injected")
	_check(opponent.controller is AIFighterController, "AI controller is injected")
	_check(fighter.character_data != opponent.character_data, "Participants have separate data")
	_check(fighter.character_data.heavy_attack != null, "Khairo has a configured kick move")
	_check(fighter.character_data.heavy_attack.animation_name == &"attack_kick_side", "Standing kick selects the side-kick animation")
	var kick_button := arena.get_node_or_null("UI/KickButton") as Button
	_check(kick_button != null and kick_button.visible, "Combat HUD exposes a visible kick button")
	_check(fighter.presentation is KhairoPresentation, "Combat arena injects Khairo's painted presentation")
	if fighter.presentation != null:
		_check(not fighter.presentation.has_node("ArtRoot"), "The modular base does not load into the combat arena")
		var sprite := fighter.presentation.get_node("Sprite") as Sprite2D
		var arena_background := arena.get_node("ArenaBackground") as CanvasItem
		var ground := arena.get_node("Ground") as CanvasItem
		var arena_z := maxi(_effective_z(arena_background, arena), _effective_z(ground, arena))
		_check(_effective_z(sprite, arena) > arena_z, "Khairo frames render above the arena")

		fighter.presentation.present(0.0, FighterFSM.State.ATTACK_ACTIVE, Vector2.ZERO, 1.0, fighter.character_data.light_attack)
		var jab_sprite := fighter.presentation.get_node("TechniqueSprite") as Sprite2D
		var knuckles := jab_sprite.to_global(jab_sprite.offset + Vector2(425, 108))
		var move := fighter.character_data.light_attack
		var hitbox_center := fighter.to_global(Vector2(absf(move.hitbox_offset.x) * fighter.facing, move.hitbox_offset.y))
		var half_hitbox := move.hitbox_size * 0.5
		var fist_delta := knuckles - hitbox_center
		_check(jab_sprite.visible and absf(fist_delta.x) <= half_hitbox.x and absf(fist_delta.y) <= half_hitbox.y, "Active jab overlaps the configured combat hitbox")
		_test_side_kick_contact(fighter)
		_test_khairo_mirror(fighter)
		fighter.presentation.present(0.0, FighterFSM.State.NEUTRAL, Vector2.ZERO, 0.0, null)

	fighter.request_heavy_attack()
	await physics_frame
	await physics_frame
	_check(fighter.combat.current_move == fighter.character_data.heavy_attack, "HUD kick request starts the configured heavy move")

	var ai := opponent.controller as AIFighterController
	ai.attack_chance = 1.0
	ai.minimum_action_interval = 0.1
	ai.maximum_action_interval = 0.1
	var initial_opponent_x := opponent.global_position.x
	for _frame in range(420):
		await physics_frame

	_check(opponent.global_position.x < initial_opponent_x, "AI approaches its target")
	_check(fighter.resources.current_health < fighter.resources.max_health, "Integrated hit applies damage")
	_check(not hitbox_has_illegal_self_hit(fighter), "Fighter cannot hit its own team")
	arena.queue_free()
	await process_frame

func _test_side_kick_contact(fighter: FighterBase) -> void:
	var sprite := fighter.presentation.get_node("KickPoseSprite") as Sprite2D
	var original_facing := fighter.facing
	var kicks: Array[FighterMoveData] = [fighter.character_data.heavy_attack, preload("res://data/moves/chute_de_interceptacao.tres")]
	# Landmarks in the side-kick texture: heel, blade of the foot and supporting sole.
	var heel := Vector2(324, 102) - sprite.texture.get_size() * 0.5
	var blade := Vector2(344, 80) - sprite.texture.get_size() * 0.5
	var sole := Vector2(154, 408) - sprite.texture.get_size() * 0.5
	for move in kicks:
		for direction in [-1, 1]:
			fighter.facing = direction
			fighter._apply_facing()
			fighter._configure_hitbox(move)
			var hitbox_rect := fighter.hitbox_collider.shape.get_rect()
			for progress: float in [0.0, 0.5, 1.0]:
				fighter.presentation.present(0.0, FighterFSM.State.ATTACK_ACTIVE, Vector2.ZERO, progress, move)
				var actual_heel := fighter.hitbox_collider.to_local(sprite.to_global(heel))
				var actual_blade := fighter.hitbox_collider.to_local(sprite.to_global(blade))
				var context := "%s facing %d at %.1f" % [move.display_name, direction, progress]
				_check(sprite.is_visible_in_tree() and hitbox_rect.has_point(actual_heel) and hitbox_rect.has_point(actual_blade), "Visible foot meets hitbox: " + context)
				_check(absf(sprite.to_global(sole).y - fighter.global_position.y) < 0.5, "Support foot stays grounded: " + context)
	fighter.facing = original_facing
	fighter._apply_facing()

func _test_khairo_mirror(fighter: FighterBase) -> void:
	var rig := fighter.presentation as KhairoPresentation
	var original := fighter.facing
	for state in [FighterFSM.State.NEUTRAL, FighterFSM.State.BLOCKING]:
		var reference := Vector2.ZERO
		var matches := true
		for direction in [1, -1, 1, -1, 1]:
			fighter.facing = direction
			fighter._apply_facing()
			rig.present(0.0, state, Vector2.ZERO, 0.0, null)
			var point := fighter.to_local(rig.sprite.to_global(rig.sprite.offset + Vector2(10.0, 30.0)))
			point.x *= direction
			if reference == Vector2.ZERO:
				reference = point
			matches = matches and rig.sprite.visible and point.distance_to(reference) < 0.05
		_check(matches, "Khairo's painted frame mirrors without changing size")
	fighter.facing = original
	fighter._apply_facing()

func hitbox_has_illegal_self_hit(fighter: FighterBase) -> bool:
	return fighter.hitbox.team_id != fighter.hurtbox.team_id

func _effective_z(item: CanvasItem, stop_at: Node) -> int:
	var total := item.z_index
	var ancestor := item.get_parent()
	while ancestor is CanvasItem and ancestor != stop_at:
		var canvas_ancestor := ancestor as CanvasItem
		if not item.z_as_relative:
			break
		total += canvas_ancestor.z_index
		item = canvas_ancestor
		ancestor = ancestor.get_parent()
	return total

func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("[TEST] OK: ", description)
		return
	_failures += 1
	push_error("[TEST] FAILED: " + description)
