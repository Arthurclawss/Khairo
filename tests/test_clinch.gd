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

	# Test 1: Timeout with holder_presses > captive_presses MUST resolve knee and return BOTH to NEUTRAL
	a.global_position.x = 400.0
	b.global_position.x = 445.0
	arena.clinch.grab(a, b)
	_check(a.fsm.in_clinch() and b.fsm.in_clinch(), "Clinch grab enters clinch state for both fighters")

	arena.clinch.register_press(a)
	arena.clinch.elapsed = FighterClinch.HOLD_LIMIT - 0.02
	arena.clinch.holder_idle_time = 0.0
	arena.clinch.captive_idle_time = 0.0

	for _i in 120:
		await physics_frame
		if not a.fsm.in_clinch() and not b.fsm.in_clinch() and a.fsm.current_state == FighterFSM.State.NEUTRAL and b.fsm.current_state == FighterFSM.State.NEUTRAL:
			break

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

	root.remove_child(arena)
	arena.queue_free()

	if _failures > 0:
		push_error("[CLINCH_TEST] FAIL: %d of %d checks" % [_failures, _checks])
		quit(1)
		return
	print("[CLINCH_TEST] PASS: %d checks" % _checks)
	quit(0)
