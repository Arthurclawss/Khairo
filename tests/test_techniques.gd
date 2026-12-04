extends SceneTree

const DATA := preload("res://data/campaign/khairo_campaign.tres")
var arena: CombatArena
var player: FighterBase
var rival: FighterBase
var hits: Array[StringName] = []
var victim_stamina: Array[float] = []
var failures := 0
var checks := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await _punches()
	await _quick_jabs()
	await _side_kick_range()
	await _painted_contact()
	await _techniques()
	await _mixed_signatures()
	await _grappling()
	await _clinch_lifecycle()
	arena.free()
	await physics_frame
	await _academy()
	print("[TECHNIQUES] %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))

func scene(distance := 67.0, attacker: FighterCharacterData = DATA.player) -> void:
	if arena != null:
		arena.free()
	arena = DATA.default_arena.instantiate()
	arena.configure_match(attacker, DATA.trainer, [], 1.28, 2.35 if attacker == DATA.player else 1.55)
	arena.get_node("Fighter").position.x = 480
	arena.get_node("Opponent").position.x = 480 + distance
	arena.log_combat = false
	root.add_child(arena)
	player = arena.fighter
	rival = arena.opponent
	(rival.controller as AIFighterController).set_external_action(AIFighterController.Action.WAIT)
	arena.impact_resolver.hit_connected.connect(func(_a: FighterBase, defender: FighterBase, result: StringName) -> void:
		hits.append(result)
		victim_stamina.append(defender.resources.current_stamina)
	)
	hits.clear()
	victim_stamina.clear()
	await frames(3)

func frames(count: int) -> void:
	for tick in count:
		await physics_frame

func press(action: StringName) -> void:
	Input.action_press(action)
	await frames(2)
	Input.action_release(action)

func move_named(id: String) -> FighterMoveData:
	return load("res://data/moves/%s.tres" % id)

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)

func _punches() -> void:
	var moves := {&"attack": DATA.player.light_attack, &"straight": DATA.player.straight_attack, &"hook": DATA.player.hook_attack}
	var tips := {&"attack": Vector2(425, 108), &"straight": Vector2(462, 112), &"hook": Vector2(265, 143)}
	var buttons := {&"attack": "JabButton", &"straight": "StraightButton", &"hook": "HookButton"}
	var key := InputEventKey.new()
	key.physical_keycode = KEY_L
	check(InputMap.event_is_action(key, &"hook"), "Physical L triggers the basic hook")
	for button: StringName in moves:
		await scene(75 if button == &"hook" else 93)
		var move: FighterMoveData = moves[button]
		await press(button)
		check(player.combat.current_move == move, "Independent input " + move.display_name)
		var sprite := player.presentation.get_node("TechniqueSprite") as Sprite2D
		var atlas := Image.load_from_file(sprite.texture.resource_path)
		var seen := {}
		for tick in 45:
			if sprite.visible and not seen.has(sprite.region_rect):
				seen[sprite.region_rect] = true
				var cell := atlas.get_region(Rect2i(sprite.region_rect))
				var top := _silhouette_row(cell, false)
				var sole := _silhouette_row(cell, true)
				var height := (sole - top + 1) * absf(sprite.global_scale.y)
				var floor_y := sprite.to_global(sprite.offset + Vector2(0, sole)).y
				check(absf(height - 271.0) < 2.0 and absf(floor_y - player.global_position.y) < 1.5, "Standing size and floor in each frame of " + move.display_name)
			if player.combat.current_phase == FighterCombat.Phase.ACTIVE and not seen.has("contact"):
				var tip: Vector2 = tips[button]
				var world_tip := sprite.to_global(sprite.offset + tip)
				var hit_rect := Rect2(-move.hitbox_size * 0.5, move.hitbox_size)
				check(hit_rect.has_point(player.hitbox_collider.to_local(world_tip)), "Fist inside active collision: " + move.display_name)
				seen["contact"] = true
			await frames(1)
		check(seen.erase("contact") and seen.size() == 6, "Six unique punch frames " + move.display_name)
		check(hits == [&"hit"] and rival.resources.current_health == rival.resources.max_health - move.damage, "One contact " + move.display_name)
		check(not sprite.visible and player.presentation.sprite.visible, "Guard resumes after punch")
		var hud_button := arena.hud.get_node(buttons[button]) as Button
		check(hud_button.is_visible_in_tree() and hud_button.text.contains(move.display_name.to_upper()), "Visible named button for " + move.display_name)
		hud_button.pressed.emit()
		await frames(2)
		check(player.combat.current_move == move, "On-screen button " + move.display_name)
	await scene(170)
	await press(&"straight")
	await frames(40)
	check(hits.is_empty(), "A straight can miss")
	await scene(-75)
	await press(&"hook")
	await frames(40)
	check(hits == [&"hit"], "Hook connects when facing left")
	await scene(120)
	await press(&"hook")
	await frames(40)
	check(hits.is_empty(), "The basic hook is a close-range punch")

func _silhouette_row(cell: Image, from_bottom: bool) -> int:
	for i in cell.get_height():
		var y := cell.get_height() - 1 - i if from_bottom else i
		for x in cell.get_width():
			if cell.get_pixel(x, y).a8 > 90:
				return y
	return -1

func _quick_jabs() -> void:
	var zairen := preload("res://data/characters/zairen.tres")
	check(DATA.player.light_attack == preload("res://data/moves/jab_basico.tres")
		and zairen.light_attack == preload("res://data/moves/opponent_basic_attack.tres"),
		"Khairo and Zairen keep their original jabs")
	for id in ["varkai", "tazume", "nazuri", "odrak", "treinador"]:
		var attacker := load("res://data/characters/%s.tres" % id) as FighterCharacterData
		await scene(85.0, attacker)
		var attack_frames: Array[int] = []
		player.combat.move_started.connect(func(_move: FighterMoveData) -> void:
			attack_frames.append(Engine.get_physics_frames())
		)
		player.combat.phase_changed.connect(func(phase: FighterCombat.Phase, _move: FighterMoveData) -> void:
			if phase == FighterCombat.Phase.ACTIVE:
				attack_frames.append(Engine.get_physics_frames())
		)
		player.combat.move_completed.connect(func(_move: FighterMoveData) -> void:
			attack_frames.append(Engine.get_physics_frames())
		)
		await press(&"attack")
		await frames(25)
		check(attack_frames.size() == 3 and attack_frames[1] - attack_frames[0] <= 6
			and attack_frames[2] - attack_frames[0] <= 20 and hits == [&"hit"],
			"%s's jab reaches contact quickly, deals one hit and returns to guard" % attacker.display_name)

func _side_kick_range() -> void:
	var kicks: Array[FighterMoveData] = [DATA.player.heavy_attack, move_named("chute_de_interceptacao")]
	for move in kicks:
		var reach := move.hitbox_offset.x + (move.hitbox_size.x + DATA.trainer.body_size.x) * 0.5
		for direction in [-1, 1]:
			for margin: float in [-4.0, 4.0]:
				await scene(direction * (reach + margin))
				player.technique_loadout.assign([move])
				await press(&"technique_1")
				await frames(45)
				var landed := hits == [&"hit"] and rival.resources.current_health == rival.resources.max_health - move.damage
				var missed := hits.is_empty() and rival.resources.current_health == rival.resources.max_health
				check(landed if margin < 0 else missed, "%s facing %d, range %+.0f" % [move.display_name, direction, margin])

func _painted_contact() -> void:
	var varkai := preload("res://data/characters/varkai.tres")
	for direction in [-1, 1]:
		await scene(direction * 134.0, varkai)
		var jab := player.character_data.light_attack
		var old_reach := absf(jab.hitbox_offset.x) + (jab.hitbox_size.x + rival.character_data.body_size.x) * 0.5
		check(old_reach < 134.0, "Rival jab fixture is outside the old hitbox")
		await press(&"attack")
		await frames(34)
		check(hits == [&"hit"] and is_equal_approx(rival.resources.current_health,
			rival.resources.max_health - jab.damage * varkai.power_multiplier),
			"Rival's extended jab deals damage exactly once facing %d" % direction)

		for id in ["air_punch", "air_kick"]:
			await scene(direction * 122.0)
			var move := move_named(id)
			player.position.y -= 62.0
			player._is_grounded = false
			player.fsm.request_state(FighterFSM.State.AIRBORNE)
			await press(&"attack" if id == "air_punch" else &"kick")
			var rect_matches := true
			var saw_active := false
			for _tick in 30:
				if player.combat.current_phase == FighterCombat.Phase.ACTIVE:
					saw_active = true
					var view := player.presentation as KhairoPresentation
					var point: Vector2 = view.posture_attacks.contact_landmarks[2 if id == "air_punch" else 1]
					var local_tip := player.hitbox_collider.to_local(view.technique.to_global(view.technique.offset + point))
					rect_matches = rect_matches and player.hitbox_collider.shape.get_rect().has_point(local_tip)
				await physics_frame
			check(saw_active and rect_matches and hits == [&"hit"] and is_equal_approx(rival.resources.current_health,
				rival.resources.max_health - move.damage), "%s connects with its painted limb facing %d" % [id, direction])

	await scene(102.0)
	# A narrow high strike grazes the opponent's visible head above the pushbox.
	var high := DATA.player.light_attack.duplicate() as FighterMoveData
	high.hitbox_offset = Vector2(87.0, -224.0)
	high.hitbox_size = Vector2(48.0, 18.0)
	player.combat.try_start(high, player.resources)
	await frames(40)
	check(hits == [&"hit"], "Visible head above the movement box takes damage")

func _techniques() -> void:
	for id in ["teep_de_contencao", "circular_ao_corpo", "joelhada_de_entrada", "joelhada_ao_tronco", "cotovelada_ascendente", "cotovelada_horizontal", "direto_de_interceptacao", "sequencia_de_pressao"]:
		await scene()
		var move := move_named(id)
		player.technique_loadout.assign([move])
		var initial := rival.position.x
		var start := player.position.x
		await press(&"technique_1")
		check(player.combat.current_move == move and player.presentation.get_node("TechniqueSprite").visible, "Playable with dedicated art: " + id)
		await frames(46)
		var expected := 2 if move.followup_delay > 0 else 1
		check(hits.count(&"hit") == expected and rival.resources.current_health == rival.resources.max_health - move.damage * expected, "Hit count and damage: " + id)
		if move.knockback > 0:
			check(rival.position.x - initial > 40, "Teep pushes across the ring")
		if move.clean_stamina_damage > 0:
			check(not victim_stamina.is_empty() and victim_stamina.back() == rival.resources.max_stamina - move.clean_stamina_damage, "Trunk knee drains stamina on clean contact")
		if move.step_distance > 0:
			check(player.position.x >= start, "Committed step stops against target")
	for id in ["retirada_curta", "avanco_de_pressao", "joelhada_de_entrada", "direto_de_interceptacao"]:
		await scene(260)
		var move := move_named(id)
		player.technique_loadout.assign([move])
		var start := player.position.x
		await press(&"technique_1")
		await frames(40)
		check(absf(player.position.x - start - move.step_distance) < 2.0 and hits.is_empty(), "Signed startup travel: " + id)
	for id in ["circular_ao_corpo", "joelhada_ao_tronco", "sequencia_de_pressao"]:
		await scene()
		var move := move_named(id)
		(rival.controller as AIFighterController).set_external_action(AIFighterController.Action.GUARD)
		await frames(12)
		player.technique_loadout.assign([move])
		await press(&"technique_1")
		await frames(43)
		var count := 2 if move.followup_delay > 0 else 1
		check(hits.count(&"blocked") == count and victim_stamina.back() == rival.resources.max_stamina - count * (DATA.trainer.block_stamina_cost + move.guard_stamina_extra), "Blocked stamina cost: " + id)
	await scene()
	player.technique_loadout.assign([move_named("sequencia_de_pressao")])
	await press(&"technique_1")
	await frames(12)
	(rival.controller as AIFighterController).set_external_action(AIFighterController.Action.GUARD)
	await frames(36)
	check(hits.size() == 2 and hits[0] == &"hit" and hits[1] in [&"parry", &"blocked"], "Defender can react between punches")
	await scene()
	player.technique_loadout.assign([move_named("sequencia_de_pressao")])
	await press(&"technique_1")
	await frames(14)
	player.enter_hit_stun(0.4)
	await frames(35)
	check(hits == [&"hit"] and not player.hitbox.active, "Interruption cancels the second strike")

func _mixed_signatures() -> void:
	for id in ["pressao_da_feira", "compasso_do_cais"]:
		await scene()
		var move := move_named(id)
		var contacts: Array[StringName] = []
		player.attack_connected.connect(func(_a: FighterBase, _b: FighterBase, strike: FighterMoveData) -> void:
			contacts.append(strike.move_id)
		)
		player.technique_loadout.assign([move])
		await press(&"technique_1")
		await frames(70)
		check(contacts == [move.move_id, move.followup_strike.move_id] and hits == [&"hit", &"hit"], id + " resolves two distinct hits from a single slot")
		check(is_equal_approx(rival.resources.max_health - rival.resources.current_health, move.damage + move.followup_strike.damage), id + " applies each strike's damage")

func _grappling() -> void:
	await scene()
	await press(&"clinch")
	await frames(23)
	check(arena.clinch.holder == player and rival.fsm.in_clinch(), "H at close range captures")
	check(player.resources.current_stamina == player.resources.max_stamina - 15, "Entry costs 15")
	# Even an unanswered lead must wait for the clock.
	for _i in range(4):
		await press(&"clinch")
		await frames(10)
	check(arena.clinch.holder == player and hits == [&"grab"], "An early lead does not end the clinch")
	await frames(115)
	check(arena.clinch.holder == null and hits == [&"grab", &"hit"] and rival.resources.current_health == rival.resources.max_health - 8, "Holder wins at the deadline and lands one knee")
	check(not arena.clinch.can_attempt(), "Regrab is locked")
	await scene()
	player.technique_loadout.assign([move_named("joelhada_ao_tronco")])
	await press(&"clinch")
	await frames(21)
	await press(&"technique_1")
	check(hits == [&"grab"], "Selecting a knee cannot bypass the contest")
	await press(&"clinch")
	await frames(165)
	check(rival.resources.current_health == rival.resources.max_health - 12 and rival.resources.current_stamina == rival.resources.max_stamina - 8, "Equipped knee substitutes its own damage")
	await scene()
	Input.action_press(&"block")
	await frames(18)
	rival.combat.try_start(FighterBase.CLINCH_ENTRY, rival.resources)
	await frames(22)
	Input.action_release(&"block")
	check(arena.clinch.captive == player, "Held guard can be grabbed")
	for _i in range(4):
		await press(&"clinch")
		await frames(10)
	check(arena.clinch.captive == player and hits == [&"grab"], "Captured player stays in the contest until the deadline")
	await frames(115)
	check(arena.clinch.holder == null and hits == [&"grab", &"hit"] and rival.resources.current_health == rival.resources.max_health - 8,
		"Captured player wins on H and delivers one knee to the starter")
	await scene()
	rival.combat.try_start(FighterBase.CLINCH_ENTRY, rival.resources)
	await frames(16)
	Input.action_press(&"block")
	await frames(7)
	Input.action_release(&"block")
	check(hits == [&"parry"] and rival.fsm.current_state == FighterFSM.State.HIT_STUN, "Entry can be parried")
	await frames(1)
	Input.action_press(&"block")
	await frames(2)
	check(player.is_blocking() and not player.has_parry_window(), "Repeated block cannot immediately reopen parry")
	Input.action_release(&"block")
	await scene(125)
	await press(&"clinch")
	await frames(29)
	check(hits.is_empty() and player.combat.current_phase == FighterCombat.Phase.RECOVERY, "Whiff has recovery")
	await scene()
	await press(&"clinch")
	await frames(175)
	check(arena.clinch.holder == null and hits == [&"grab"], "Clinch times out without damage")
	await scene()
	await press(&"clinch")
	await frames(22)
	for _i in range(4):
		arena.clinch.register_press(player)
		if _i < 2:
			arena.clinch.register_press(rival)
		await frames(30)
	await frames(60)
	check(arena.clinch.holder == null and hits == [&"grab", &"hit"] and rival.resources.current_health == rival.resources.max_health - 8, "More presses wins clinch pressure at timeout")
	await scene()
	player.resources.current_stamina = 14
	await press(&"clinch")
	check(player.combat.current_move == null, "An exhausted fighter cannot attempt a grab")
	await scene()
	await press(&"clinch")
	await frames(23)
	arena.clinch.register_press(player)
	arena.clinch.register_press(rival)
	await frames(165)
	check(arena.clinch.holder == null and hits == [&"grab"], "A tied score separates both fighters without damage")
	await scene()
	player.position.x = player.combat_bounds.y - 65
	rival.position.x = player.combat_bounds.y
	await frames(4)
	await press(&"clinch")
	await frames(20)
	check(arena.clinch.holder == player, "Grab against the wall")
	rival.resources.take_raw_damage(999)
	check(arena.clinch.holder == null and rival.position.x <= player.combat_bounds.y and rival.position.x - player.position.x >= 64, "KO separates within bounds")

func _clinch_lifecycle() -> void:
	for ending in ["pressure", "timeout", "separation", "hit", "ko"]:
		await scene()
		await press(&"clinch")
		await frames(23)
		check(arena.clinch.holder == player and arena.clinch.captive == rival, ending + ": captures both fighters")
		match ending:
			"pressure":
				# Keep both sides engaged, then win by one at the deadline.
				arena.clinch.register_press(player)
				for interval in 26:
					if arena.clinch.elapsed >= FighterClinch.HOLD_LIMIT or arena.clinch.holder == null:
						break
					arena.clinch.register_press(player)
					arena.clinch.register_press(rival)
					await frames(6)
				check(player.fsm.current_state == FighterFSM.State.CLINCH_KNEE, "Timeout winner commits a single knee")
				await frames(55)
				check(hits == [&"grab", &"hit"], "Committed knee resolves exactly once")
			"timeout":
				await frames(165)
			"separation":
				rival.position.x += 65
				var separated_x := rival.position.x
				await frames(12)
				check(absf(rival.position.x - separated_x) < 1.0, "Separation does not pull the target back")
			"hit":
				player.enter_hit_stun(0.2, true)
				check(player.fsm.current_state == FighterFSM.State.HIT_STUN, "Interruption preserves hit reaction")
				await frames(18)
			"ko":
				rival.resources.take_raw_damage(999)
				await frames(12)
				check(rival.is_defeated(), "Release preserves KO")
		check(arena.clinch.holder == null and arena.clinch.captive == null and arena.clinch.knee_progress() == 0.0, ending + ": pair and windup cleared")
		for actor in [player, rival]:
			if actor.is_defeated():
				continue
			check(actor.fsm.current_state == FighterFSM.State.NEUTRAL and actor.combat.current_move == null and not actor.hitbox.active, ending + ": fighter back in controllable idle")
		if ending != "ko":
			(rival.controller as AIFighterController).set_external_action(AIFighterController.Action.ADVANCE)
			var initial_gap := rival.position.x - player.position.x
			Input.action_press(&"move_left")
			var player_x := player.position.x
			var rival_x := rival.position.x
			await frames(5)
			Input.action_release(&"move_left")
			check(player.position.x < player_x and rival.position.x < rival_x and initial_gap > 0, ending + ": both controllers can move again")

func _academy() -> void:
	var campaign := (load("res://scenes/Campaign.tscn") as PackedScene).instantiate() as Campaign
	campaign.save_path = OS.get_environment("KHAIRO_TEST_SAVE") + ".academy"
	root.add_child(campaign)
	(campaign.get_node("%Practice") as Button).pressed.emit()
	var picker := campaign.get_node("%LessonPicker") as OptionButton
	picker.select(picker.item_count - 1)
	(campaign.get_node("%StartLesson") as Button).pressed.emit()
	var drill := campaign.arena
	drill.fighter.position.x = drill.opponent.position.x - 66
	await frames(5)
	await press(&"clinch")
	await frames(22)
	for _i in range(4):
		await press(&"clinch")
		await frames(10)
	for tick in 255:
		if drill.clinch.captive == drill.fighter:
			break
		await physics_frame
	check(drill.clinch.captive == drill.fighter, "Trainer demonstrates grab in reversal drill")
	for _i in range(4):
		await press(&"clinch")
		await frames(10)
	await frames(125)
	check((drill.hud.get_node("ObjectiveLabel") as Label).text.contains("Maestria"),
		"Winning as the captive unlocks the mastery exercise")
	for _bout in 2:
		await frames(65)
		await press(&"clinch")
		await frames(22)
		for _tap in 4:
			await press(&"clinch")
			await frames(10)
		await frames(125)
	check(campaign.get_node("%Result").visible, "Two more clinch wins complete the mastery exercise")
	(campaign.get_node("%Continue") as Button).pressed.emit()
	campaign.progress.resolve_encounter(0, true)
	campaign._show_academy()
	for index in picker.item_count:
		var lesson := picker.get_item_metadata(index) as FighterMoveData
		if lesson != null and lesson.move_id == &"retirada_curta":
			picker.select(index)
			break
	(campaign.get_node("%StartLesson") as Button).pressed.emit()
	await press(&"technique_1")
	await frames(250)
	await press(&"technique_1")
	await frames(36)
	check(campaign.get_node("%Result").visible and campaign.progress.equip(0, "retirada_curta"), "Displacement drill teaches an equipable retreat")
	if FileAccess.file_exists(campaign.save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(campaign.save_path))
	campaign.free()
