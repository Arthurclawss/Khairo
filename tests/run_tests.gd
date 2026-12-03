extends SceneTree

var _failures: int = 0
var _checks: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	_test_state_machine()
	_test_resources()
	_test_combat_phases()
	await _test_khairo_rig_ordering()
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

func _test_khairo_rig_ordering() -> void:
	var packed := load("res://scenes/presentation/KhairoPresentation.tscn") as PackedScene
	_check(packed != null, "Khairo presentation scene loads for rig validation")
	if packed == null:
		return

	var rig := packed.instantiate() as KhairoPresentation
	root.add_child(rig)
	await process_frame
	rig.present(0.0, FighterFSM.State.NEUTRAL, Vector2.ZERO, 0.0, null)

	var art_root := rig.get_node_or_null("ArtRoot") as Node2D
	_check(art_root != null, "Khairo rig contains ArtRoot")
	if art_root == null:
		rig.queue_free()
		await process_frame
		return

	var required_paths := [
		"Torso", "Torso/Head", "RearUpperArm", "RearUpperArm/RearForearm",
		"LeadUpperArm", "LeadUpperArm/LeadForearm", "RearThigh",
		"RearThigh/RearShin", "RearThigh/RearShin/RearFoot", "LeadThigh",
		"LeadThigh/LeadShin", "LeadThigh/LeadShin/LeadFoot",
	]
	var all_required_parts_exist := true
	for path: String in required_paths:
		var part_exists := art_root.get_node_or_null(path) != null
		_check(part_exists, "Rig part exists: " + path)
		all_required_parts_exist = all_required_parts_exist and part_exists
	if not all_required_parts_exist:
		rig.queue_free()
		await process_frame
		return

	var torso := art_root.get_node("Torso") as Node2D
	var rear_upper := art_root.get_node("RearUpperArm") as Node2D
	var rear_fore := rear_upper.get_node("RearForearm") as Node2D
	var lead_upper := art_root.get_node("LeadUpperArm") as Node2D
	var lead_fore := lead_upper.get_node("LeadForearm") as Node2D
	var rear_thigh := art_root.get_node("RearThigh") as Node2D
	var rear_shin := rear_thigh.get_node("RearShin") as Node2D
	var rear_foot := rear_shin.get_node("RearFoot") as Node2D
	var lead_thigh := art_root.get_node("LeadThigh") as Node2D
	var lead_shin := lead_thigh.get_node("LeadShin") as Node2D
	var lead_foot := lead_shin.get_node("LeadFoot") as Node2D
	var all_sprites := art_root.find_children("*", "Sprite2D", true, false)
	var textures_seen := {}
	var all_sprite_resources_valid := all_sprites.size() == 13
	var visible_parts := 0
	for child in all_sprites:
		var sprite := child as Sprite2D
		all_sprite_resources_valid = all_sprite_resources_valid and sprite.texture != null
		if sprite.visible:
			visible_parts += 1
		if sprite.texture != null:
			textures_seen[sprite.texture.resource_path] = true
	_check(all_sprite_resources_valid and visible_parts == 7 and rear_thigh.find_children("*", "Polygon2D", true, false).size() == 1 and lead_thigh.find_children("*", "Polygon2D", true, false).size() == 1, "Upper-body sprites and two connected leg skins are displayed")
	_check(textures_seen.size() == 13, "Each anatomical piece uses one unique texture")
	var every_sprite_above_arena := true
	for child in all_sprites:
		every_sprite_above_arena = every_sprite_above_arena and _effective_z(child as CanvasItem, art_root) > 0
	_check(every_sprite_above_arena, "No fighter artwork can render behind the arena background")

	_check(rear_fore.get_parent() == rear_upper, "Rear arm follows shoulder to elbow hierarchy")
	_check(lead_fore.get_parent() == lead_upper, "Lead arm follows shoulder to elbow hierarchy")
	_check(rear_shin.get_parent() == rear_thigh and rear_foot.get_parent() == rear_shin, "Rear leg follows hip to knee to foot hierarchy")
	_check(lead_shin.get_parent() == lead_thigh and lead_foot.get_parent() == lead_shin, "Lead leg follows hip to knee to foot hierarchy")
	_check(_joint_is_connected(rig, "ArtRoot/RearUpperArm/Sprite/ShoulderAnchor", "ArtRoot/RearUpperArm"), "Rear shoulder artwork meets its pivot")
	_check(_joint_is_connected(rig, "ArtRoot/RearUpperArm/Sprite/ElbowAnchor", "ArtRoot/RearUpperArm/RearForearm"), "Rear upper arm meets its elbow pivot")
	_check(_joint_is_connected(rig, "ArtRoot/LeadUpperArm/Sprite/ShoulderAnchor", "ArtRoot/LeadUpperArm"), "Lead shoulder artwork meets its pivot")
	_check(_joint_is_connected(rig, "ArtRoot/LeadUpperArm/Sprite/ElbowAnchor", "ArtRoot/LeadUpperArm/LeadForearm"), "Lead upper arm meets its elbow pivot")
	_check(_joint_is_connected(rig, "ArtRoot/RearThigh/Sprite/HipAnchor", "ArtRoot/RearThigh"), "Rear thigh artwork meets its hip pivot")
	_check(_joint_is_connected(rig, "ArtRoot/RearThigh/Sprite/KneeAnchor", "ArtRoot/RearThigh/RearShin"), "Rear thigh meets its knee pivot")
	_check(_joint_is_connected(rig, "ArtRoot/RearThigh/RearShin/Sprite/KneeAnchor", "ArtRoot/RearThigh/RearShin"), "Rear shin artwork meets its knee pivot")
	_check(_joint_is_connected(rig, "ArtRoot/RearThigh/RearShin/Sprite/AnkleAnchor", "ArtRoot/RearThigh/RearShin/RearFoot"), "Rear shin meets its ankle pivot")
	_check(_joint_is_connected(rig, "ArtRoot/LeadThigh/Sprite/HipAnchor", "ArtRoot/LeadThigh"), "Lead thigh artwork meets its hip pivot")
	_check(_joint_is_connected(rig, "ArtRoot/LeadThigh/Sprite/KneeAnchor", "ArtRoot/LeadThigh/LeadShin"), "Lead thigh meets its knee pivot")
	_check(_joint_is_connected(rig, "ArtRoot/LeadThigh/LeadShin/Sprite/KneeAnchor", "ArtRoot/LeadThigh/LeadShin"), "Lead shin artwork meets its knee pivot")
	_check(_joint_is_connected(rig, "ArtRoot/LeadThigh/LeadShin/Sprite/AnkleAnchor", "ArtRoot/LeadThigh/LeadShin/LeadFoot"), "Lead shin meets its ankle pivot")

	var torso_sprite := torso.get_node("TorsoSprite") as Sprite2D
	var shorts_sprite := torso.get_node("ShortsSprite") as Sprite2D
	var head_node := torso.get_node("Head") as Node2D
	_check(torso_sprite.get_index() < shorts_sprite.get_index() and shorts_sprite.get_index() < head_node.get_index(), "Torso, shorts, and head keep deterministic draw order")
	_check(_effective_z(rear_thigh, art_root) == 1 and _effective_z(rear_upper, art_root) == 1, "Rear leg and upper arm occupy the back layer")
	_check(_effective_z(lead_thigh, art_root) == 2, "Lead leg stays behind torso and shorts")
	_check(_effective_z(torso_sprite, art_root) == 3, "Torso occupies the central layer")
	_check(_effective_z(head_node, art_root) == 4 and _effective_z(lead_upper, art_root) == 2, "Head stays in front while both shoulder seams remain behind the torso")
	_check(_effective_z(shorts_sprite, art_root) < _effective_z(rear_thigh.find_children("*", "Polygon2D", true, false)[0], art_root) and _effective_z(shorts_sprite.get_node("FrontPanel"), art_root) == 5, "Thighs sit between the shorts lining and front hems")
	_check(_effective_z(rear_fore, art_root) == 6 and _effective_z(lead_fore, art_root) == 6, "Both guarded fists render above the torso")

	var rear_elbow := rear_fore.global_position
	var lead_elbow := lead_fore.global_position
	var rear_fist_anchor := rear_fore.get_node("Sprite/FistAnchor") as Marker2D
	var lead_fist_anchor := lead_fore.get_node("Sprite/FistAnchor") as Marker2D
	var rear_sole_anchor := rear_foot.get_node("Sprite/SoleAnchor") as Marker2D
	var lead_sole_anchor := lead_foot.get_node("Sprite/SoleAnchor") as Marker2D
	var rear_hand := rear_fist_anchor.global_position
	var lead_hand := lead_fist_anchor.global_position
	_check(rear_elbow.x < rear_upper.global_position.x and lead_elbow.x > lead_upper.global_position.x, "Guard elbows stay outside the shoulders")
	_check(rear_hand.x > rear_elbow.x and rear_hand.y < rear_elbow.y, "Rear fist folds inward and upward")
	_check(lead_hand.x < lead_elbow.x and lead_hand.y < lead_elbow.y, "Lead fist folds inward and upward")
	_check(absf(rear_hand.x - torso.global_position.x) < 28.0 and absf(lead_hand.x - torso.global_position.x) < 28.0, "Guard fists protect the torso instead of spreading sideways")
	_check(head_node.global_position.y < rear_hand.y and rear_hand.y < torso.global_position.y, "Rear fist stays between face and chest")
	_check(head_node.global_position.y < lead_hand.y and lead_hand.y < torso.global_position.y, "Lead fist stays between face and chest")
	_check(rear_shin.global_position.y > rear_thigh.global_position.y and lead_shin.global_position.y > lead_thigh.global_position.y, "Both knees stay below their hips")
	_check(rear_foot.global_position.y > rear_shin.global_position.y and lead_foot.global_position.y > lead_shin.global_position.y, "Both ankles stay below their knees")
	_check(rear_foot.global_position.x < torso.global_position.x and lead_foot.global_position.x > torso.global_position.x, "Feet remain on opposite sides of the body")
	_check(absf(rear_sole_anchor.global_position.y - lead_sole_anchor.global_position.y) <= 2.0, "Both soles share the same ground line")
	_check(absf(rear_sole_anchor.global_position.y) <= 2.0 and absf(lead_sole_anchor.global_position.y) <= 2.0, "Guard soles rest on the fighter origin")
	_check(absf(lead_foot.global_position.x - rear_foot.global_position.x) > 18.0, "Combat stance keeps the feet separated")

	var guard_rear_hand := rear_hand
	var guard_lead_hand := lead_hand
	var guard_rear_foot := rear_sole_anchor.global_position
	var guard_ground_y := (rear_sole_anchor.global_position.y + lead_sole_anchor.global_position.y) * 0.5
	rig.present(0.0, FighterFSM.State.ATTACK_STARTUP, Vector2.ZERO, 0.32, null)
	var loaded_rear_hand := rear_fist_anchor.global_position
	var loaded_lead_hand := lead_fist_anchor.global_position
	_check(loaded_lead_hand.y < lead_elbow.y, "Lead hand protects the face during punch startup")
	_check(loaded_rear_hand.distance_to(head_node.global_position) < 45.0, "Rear fist loads close to the head instead of dropping")

	rig.present(0.0, FighterFSM.State.ATTACK_STARTUP, Vector2.ZERO, 1.0, null)
	var startup_end_hand := rear_fist_anchor.global_position
	_check(startup_end_hand.x > guard_rear_hand.x + 24.0, "Rear fist reaches the target by the end of startup")

	rig.present(0.0, FighterFSM.State.ATTACK_ACTIVE, Vector2.ZERO, 0.0, null)
	var first_active_hand := rear_fist_anchor.global_position
	_check(first_active_hand.x > guard_rear_hand.x + 25.0, "Fist is already extended on the first active frame")
	_check(first_active_hand.distance_to(startup_end_hand) < 0.75, "Startup and active punch poses are continuous")

	rig.present(0.0, FighterFSM.State.ATTACK_ACTIVE, Vector2.ZERO, 1.0, null)
	var active_rear_elbow := rear_fore.global_position
	var active_rear_hand := rear_fist_anchor.global_position
	var active_lead_elbow := lead_fore.global_position
	var active_lead_hand := lead_fist_anchor.global_position
	_check(active_rear_hand.x > guard_rear_hand.x + 25.0, "Muay Thai straight drives the rear fist forward")
	_check(active_rear_hand.distance_to(first_active_hand) <= 8.0, "Active frames hold the extended punch line")
	_check(active_rear_elbow.x > rear_upper.global_position.x, "Rear elbow follows the fist on the punch line")
	_check(absf(active_rear_hand.y - rear_upper.global_position.y) < 5.0, "Punch wrist stays aligned with the rear shoulder")
	_check(active_lead_hand.x < active_lead_elbow.x and active_lead_hand.y < active_lead_elbow.y, "Lead hand remains in guard during the straight")
	_check(art_root.position.x >= 3.5, "Straight transfers body weight toward the opponent")
	_check(absf(rear_sole_anchor.global_position.y - guard_ground_y) <= 2.0 and absf(lead_sole_anchor.global_position.y - guard_ground_y) <= 2.0, "Both feet remain planted during the straight")

	rig.present(0.0, FighterFSM.State.ATTACK_RECOVERY, Vector2.ZERO, 1.0, null)
	var recovered_rear_hand := rear_fist_anchor.global_position
	var recovered_lead_hand := lead_fist_anchor.global_position
	_check(recovered_rear_hand.distance_to(guard_rear_hand) < 0.75, "Rear hand returns immediately to guard")
	_check(recovered_lead_hand.distance_to(guard_lead_hand) < 0.75, "Lead hand remains stable after recovery")
	_check(absf(art_root.position.x) < 0.1, "Fighter returns to balanced stance after punching")

	var kick_move := FighterMoveData.new()
	kick_move.animation_name = &"attack_kick"
	rig.present(0.0, FighterFSM.State.ATTACK_STARTUP, Vector2.ZERO, 1.0, kick_move)
	var kick_startup_foot := rear_sole_anchor.global_position
	rig.present(0.0, FighterFSM.State.ATTACK_ACTIVE, Vector2.ZERO, 0.0, kick_move)
	var kick_active_foot := rear_sole_anchor.global_position
	_check(kick_active_foot.x > guard_rear_foot.x + 35.0, "Teep extends the rear foot toward the opponent")
	_check(kick_active_foot.y < guard_ground_y - 25.0, "Teep lifts the striking foot above the ground")
	_check(kick_active_foot.distance_to(kick_startup_foot) < 0.75, "Kick reaches extension before the active phase")
	_check(lead_sole_anchor.global_position.y <= guard_ground_y + 2.0, "Lead support foot stays planted during the rear kick")
	_check(rear_fist_anchor.global_position.y < torso.global_position.y and lead_fist_anchor.global_position.y < torso.global_position.y, "Both hands stay high during the kick")
	rig.present(0.0, FighterFSM.State.ATTACK_RECOVERY, Vector2.ZERO, 1.0, kick_move)
	_check(rear_sole_anchor.global_position.distance_to(guard_rear_foot) < 0.75, "Rear foot returns to stance after kick recovery")

	# Move the rig as gameplay does before sampling the animation tick.
	for facing in [1.0, -1.0]:
		rig.scale = Vector2(facing * 2.35, 2.35)
		for direction in [1.0, -1.0]:
			var previous_plant := Vector2.ZERO
			var previous_phase := -1.0
			var largest_slip := 0.0
			var contacts := 0
			var max_width_change := 0.0
			var max_height_change := 0.0
			var standing_height := art_root.global_position.y
			for tick in 48:
				var travel: float = 2.5 * facing * direction
				rig.position.x += travel
				rig.present(1.0 / 60, FighterFSM.State.NEUTRAL, Vector2(travel * 60, 0), 0, null)
				var width_change := absf(rig.lead_step.x - rig.rear_step.x)
				max_width_change = maxf(max_width_change, width_change)
				max_height_change = maxf(max_height_change, absf(art_root.global_position.y - standing_height))
				var plant := rear_sole_anchor if direction > 0.0 else lead_sole_anchor
				if tick > 15 and rig.step_phase < 0.5 and rig.step_phase > previous_phase:
					largest_slip = maxf(largest_slip, previous_plant.distance_to(plant.global_position))
					contacts += 1
				previous_phase = rig.step_phase
				previous_plant = plant.global_position
			_check(max_width_change < 48.0 and max_height_change < 22.0, "Guard steps keep a compact stance and level pelvis")
			_check(contacts > 0 and largest_slip < 0.2, "Support foot stays planted through advance and retreat")
			for tick in 10:
				rig.present(1.0 / 60, FighterFSM.State.NEUTRAL, Vector2(150, 0), 0, null)
			_check(rig.step_direction == 0 and rig.lead_step.is_zero_approx() and rig.rear_step.is_zero_approx(), "Blocked steps settle back into stance")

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
	_check(fighter.presentation is KhairoPresentation, "Khairo modular presentation is injected")
	if fighter.presentation != null:
		var art_root := fighter.presentation.get_node_or_null("ArtRoot")
		var parts := art_root.find_children("*", "Sprite2D", true, false) if art_root != null else []
		_check(parts.size() == 13, "Khairo presentation has 13 independent art pieces")
		var arena_background := arena.get_node("ArenaBackground") as CanvasItem
		var ground := arena.get_node("Ground") as CanvasItem
		var arena_z := maxi(_effective_z(arena_background, arena), _effective_z(ground, arena))
		var art_stays_above_arena := true
		for child in parts:
			art_stays_above_arena = art_stays_above_arena and _effective_z(child as CanvasItem, arena) > arena_z
		_check(art_stays_above_arena, "All Khairo limbs render above arena and ground in CombatScene")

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
	var poses := [FighterFSM.State.NEUTRAL, FighterFSM.State.BLOCKING, FighterFSM.State.LANDING]
	var markers: Array[Node2D] = [rig.rear_thigh, rig.rear_shin, rig.rear_foot,
		rig.lead_thigh, rig.lead_shin, rig.lead_foot, rig.torso, rig.head]
	for state in poses:
		var reference := PackedVector2Array()
		var mesh_reference: Array[PackedVector2Array] = []
		var matches := true
		for direction in [1, -1, 1, -1, 1]:
			fighter.facing = direction
			fighter._apply_facing()
			# Inspector and effects can read these decomposed properties between turns.
			var rotation := fighter.visual_root.rotation
			var visual_size := fighter.visual_root.scale.length()
			matches = matches and is_finite(rotation) and visual_size > 0.0
			rig.present(0.0, state, Vector2.ZERO, 0.0, null)
			for j in markers.size():
				var point := fighter.to_local(markers[j].global_position)
				point.x *= direction
				if reference.size() > j:
					matches = matches and point.distance_to(reference[j]) < 0.05
				else:
					reference.append(point)
			for skin in [rig._rear_skin, rig._lead_skin]:
				var vertices: PackedVector2Array = skin.polygon
				var reference_index := 0 if skin == rig._rear_skin else 1
				if mesh_reference.size() > reference_index:
					for j in vertices.size():
						matches = matches and vertices[j].distance_to(mesh_reference[reference_index][j]) < 0.05
				else:
					mesh_reference.append(vertices)
		_check(matches, "Khairo's joint and leg geometry remain symmetric when repeatedly switching sides: " + FighterFSM.State.keys()[state])
	fighter.facing = original
	fighter._apply_facing()

func hitbox_has_illegal_self_hit(fighter: FighterBase) -> bool:
	return fighter.hitbox.team_id != fighter.hurtbox.team_id

func _joint_is_connected(rig: Node, anchor_path: String, pivot_path: String, tolerance: float = 0.75) -> bool:
	var anchor := rig.get_node_or_null(anchor_path) as Marker2D
	var pivot := rig.get_node_or_null(pivot_path) as Node2D
	if anchor == null or pivot == null:
		return false
	return anchor.global_position.distance_to(pivot.global_position) <= tolerance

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
