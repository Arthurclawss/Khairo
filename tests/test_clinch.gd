extends SceneTree

var _checks := 0
var _failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error("[CLINCH_TEST] FAIL: %s" % label)
	else:
		print("[CLINCH_TEST] OK: %s" % label)

func _step_frames(arena: CombatArena, count: int) -> void:
	for _i in count:
		await physics_frame

func _run() -> void:
	var arena_scene := preload("res://scenes/CombatScene.tscn")
	var khairo_data := preload("res://data/characters/khairo.tres")
	var zairen_data := preload("res://data/characters/zairen.tres")

	var arena := arena_scene.instantiate() as CombatArena
	arena.configure_match(khairo_data, zairen_data, [])
	root.add_child(arena)
	await _step_frames(arena, 4)

	var a := arena.fighter
	var b := arena.opponent
	a.input_enabled = false
	b.input_enabled = false

	var impact_while_held: Array[bool] = []
	arena.impact_resolver.hit_connected.connect(func(winner: FighterBase, loser: FighterBase, outcome: StringName) -> void:
		if outcome == &"hit":
			impact_while_held.append(arena.clinch.knee_attacker == winner and arena.clinch.knee_progress() == 1.0
				and (loser == arena.clinch.holder or loser == arena.clinch.captive))
	)
	var captive_health := b.resources.current_health

	# Test 1: Timeout with holder_presses > captive_presses MUST resolve knee and return BOTH to NEUTRAL
	a.global_position.x = 400.0
	b.global_position.x = 445.0
	arena.clinch.grab(a, b)
	_check(a.fsm.in_clinch() and b.fsm.in_clinch(), "Clinch grab enters clinch state for both fighters")

	arena.clinch.register_press(a)
	arena.clinch.elapsed = FighterClinch.HOLD_LIMIT - 0.02

	for _i in 120:
		await physics_frame
		if not a.fsm.in_clinch() and not b.fsm.in_clinch() and a.fsm.current_state == FighterFSM.State.NEUTRAL and b.fsm.current_state == FighterFSM.State.NEUTRAL:
			break

	_check(impact_while_held == [true] and b.resources.current_health < captive_health,
		"The knee costs health at contact, before separating the pair")
	_check(arena.clinch.holder == null and arena.clinch.captive == null, "Clinch clears holder and captive after timeout knee")
	_check(a.fsm.current_state == FighterFSM.State.NEUTRAL, "Attacker returns to NEUTRAL after timeout clinch knee (state=%d)" % a.fsm.current_state)
	_check(b.fsm.current_state == FighterFSM.State.NEUTRAL, "Captive returns to NEUTRAL after timeout clinch knee (state=%d)" % b.fsm.current_state)
	_check(a.fsm.can_accept_commands() and b.fsm.can_accept_commands(), "Both fighters are controllable again after clinch")

	# Test 2: Distance separation immediately breaks clinch
	arena.clinch._lockout = 0.0
	a.global_position.x = 400.0
	b.global_position.x = 445.0
	arena.clinch.grab(a, b)
	b.global_position.x = 650.0
	await _step_frames(arena, 3)
	_check(arena.clinch.holder == null and not a.fsm.in_clinch() and not b.fsm.in_clinch(), "Distance separation releases clinch pair")

	# Test 3: Defeat/KO during clinch immediately releases clinch
	arena.clinch._lockout = 0.0
	a.global_position.x = 400.0
	b.global_position.x = 445.0
	arena.clinch.grab(a, b)
	b.resources.take_raw_damage(9999.0)
	await _step_frames(arena, 4)
	_check(arena.clinch.holder == null and not a.fsm.in_clinch(), "KO during clinch releases attacker cleanly")
	_check(a.fsm.current_state == FighterFSM.State.NEUTRAL, "Attacker returns to NEUTRAL after captive KO in clinch")

	# Test 4: Heavy/tall fighter has physical leverage advantage in clinch over light fighter
	var odrak_data := preload("res://data/characters/odrak.tres")
	var tazume_data := preload("res://data/characters/tazume.tres")
	var heavy_arena := arena_scene.instantiate() as CombatArena
	heavy_arena.configure_match(tazume_data, odrak_data, [])
	root.add_child(heavy_arena)
	await _step_frames(heavy_arena, 3)
	heavy_arena.fighter.input_enabled = false
	heavy_arena.opponent.input_enabled = false
	_check(
		heavy_arena.clinch.grab_reach(heavy_arena.opponent) > heavy_arena.clinch.grab_reach(heavy_arena.fighter),
		"Taller fighter (Odrak) has longer clinch grab reach than shorter fighter (Tazume)"
	)
	heavy_arena.clinch.grab(heavy_arena.fighter, heavy_arena.opponent)
	heavy_arena.clinch.register_press(heavy_arena.fighter)
	heavy_arena.clinch.register_press(heavy_arena.opponent)
	_check(
		heavy_arena.clinch.presses_for(heavy_arena.opponent) == heavy_arena.clinch.presses_for(heavy_arena.fighter),
		"Height improves entry reach but does not change the contest score"
	)
	_check(
		tazume_data.movement_speed > odrak_data.movement_speed and tazume_data.stamina_recovery_rate > odrak_data.stamina_recovery_rate and odrak_data.power_multiplier > tazume_data.power_multiplier and odrak_data.max_health > tazume_data.max_health,
		"Lighter fighter is faster/recovers mana faster while heavy fighter has more HP and hits harder"
	)
	heavy_arena.fighter.resources.take_raw_damage(heavy_arena.fighter.resources.current_health - 1.0)
	heavy_arena.clinch.register_press(heavy_arena.opponent)
	heavy_arena.clinch.elapsed = FighterClinch.HOLD_LIMIT - 0.02
	await _step_frames(heavy_arena, 24)
	_check(heavy_arena.fighter.is_defeated() and heavy_arena.clinch.holder == null and heavy_arena.clinch.captive == null,
		"A captive who wins can knock out the starter without leaving the clinch locked")
	root.remove_child(heavy_arena)
	heavy_arena.free()

	root.remove_child(arena)
	arena.free()

	for direction in [1.0, -1.0]:
		for body in [odrak_data, tazume_data]:
			var fight := arena_scene.instantiate() as CombatArena
			fight.configure_match(body, khairo_data, [])
			fight.get_node("Fighter").position.x = 570.0
			fight.get_node("Opponent").position.x = 570.0 + direction * 112.0
			root.add_child(fight)
			fight.opponent.input_enabled = false
			await _step_frames(fight, 3)
			Input.action_press(&"clinch")
			await _step_frames(fight, 2)
			Input.action_release(&"clinch")
			await _step_frames(fight, 24)
			_check((fight.clinch.holder == fight.fighter) == (body == odrak_data),
				"Clinch input at 112 px respects attacker height, facing %s, %s" % [direction, body.display_name])
			fight.free()
			await physics_frame

	await _test_ai_press_rates(arena_scene, khairo_data)
	await _test_hud_and_player_presses(arena_scene, khairo_data, tazume_data)

	if _failures > 0:
		push_error("[CLINCH_TEST] FAIL: %d of %d checks" % [_failures, _checks])
		quit(1)
		return
	print("[CLINCH_TEST] PASS: %d checks" % _checks)
	quit(0)


func _test_ai_press_rates(arena_scene: PackedScene, player_data: FighterCharacterData) -> void:
	var rates := {"tazume": 4.0, "khairo": 5.0, "varkai": 5.5, "zairen": 6.0,
		"nazuri": 6.5, "treinador": 7.0, "odrak": 8.0}
	for id: String in rates:
		var rival_data := load("res://data/characters/%s.tres" % id) as FighterCharacterData
		var fight := arena_scene.instantiate() as CombatArena
		fight.configure_match(player_data, rival_data, [])
		fight.log_combat = false
		root.add_child(fight)
		var player := fight.fighter
		var rival := fight.opponent
		player.input_enabled = false
		(rival.controller as AIFighterController)._decision_time = 99.0
		var counts: Array[int] = []
		fight.impact_resolver.hit_connected.connect(func(winner: FighterBase, _loser: FighterBase, outcome: StringName) -> void:
			if outcome == &"hit" and winner == rival and fight.clinch.knee_attacker == rival:
				counts.append(fight.clinch.presses_for(rival))
		)
		player.position.x = 400.0
		rival.position.x = 478.0
		fight.clinch.grab(player, rival)
		await _step_frames(fight, 61)
		var rate: float = rates[id]
		_check(fight.clinch.presses_for(rival) == floori(rate),
			"%s: first second follows the configured cadence" % rival_data.display_name)
		await _step_frames(fight, 110)
		_check(counts == [floori(rate * FighterClinch.HOLD_LIMIT)] and fight.clinch.holder == null,
			"%s: full contest gives one knee at %.1f presses per second" % [rival_data.display_name, rate])
		fight.free()
		await process_frame

func _test_hud_and_player_presses(
	arena_scene: PackedScene, player_data: FighterCharacterData, rival_data: FighterCharacterData
) -> void:
	var fight := arena_scene.instantiate() as CombatArena
	fight.configure_match(player_data, rival_data, [])
	fight.log_combat = false
	root.add_child(fight)
	var player := fight.fighter
	var rival := fight.opponent
	var hud := fight.hud
	var player_bar := hud.get_node("%ClinchPlayerBar") as ProgressBar
	var rival_bar := hud.get_node("%ClinchRivalBar") as ProgressBar
	_check(not hud.clinch_panel.visible, "Contest bars are hidden outside a clinch")
	player.position.x = 400.0
	rival.position.x = 478.0
	fight.clinch.grab(rival, player)
	_send_h_key(true)
	await _step_frames(fight, 5)
	_send_h_key(true, true)
	await _step_frames(fight, 5)
	_check(fight.clinch.presses_for(player) == 1, "Holding H and keyboard repeat count as one tap")
	_send_h_key(false)
	for _tap in 12:
		_send_h_key(true)
		await _step_frames(fight, 2)
		_send_h_key(false)
		await _step_frames(fight, 3)
	await process_frame
	await process_frame
	_check(hud.clinch_panel.visible and player_bar.value == 13.0
		and rival_bar.value > 0.0 and rival_bar.value == fight.clinch.presses_for(rival)
		and player_bar.max_value == rival_bar.max_value,
		"Both bars use the same scale and show actual taps even when the AI started the clinch")
	var results: Array[FighterBase] = []
	fight.clinch.ended.connect(func(reason: StringName, _starter: FighterBase, winner: FighterBase) -> void:
		if reason == &"knee":
			results.append(winner)
	)
	var health := rival.resources.current_health
	await _step_frames(fight, 102)
	_check(results == [player] and rival.resources.current_health < health and not hud.clinch_panel.visible,
		"More H taps win as the captive, land one knee and close the contest HUD")

	(rival.controller as AIFighterController).set_external_action(AIFighterController.Action.WAIT)
	fight.clinch.reset_for_round()
	fight.clinch.grab(player, rival)
	await _step_frames(fight, 8)
	_check(hud.clinch_panel.visible and player_bar.value == 0.0 and rival_bar.value == 0.0,
		"A second contest starts with two empty bars")
	await _step_frames(fight, 150)
	_check(results == [player] and fight.clinch.holder == null and not hud.clinch_panel.visible,
		"A tie separates the fighters without another knee")
	fight.free()
	await process_frame

func _send_h_key(pressed: bool, echo: bool = false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_I
	event.pressed = pressed
	event.echo = echo
	Input.parse_input_event(event)
	Input.flush_buffered_events()
