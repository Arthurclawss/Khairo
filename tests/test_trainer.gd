extends SceneTree

const DATA: CampaignData = preload("res://data/campaign/khairo_campaign.tres")
const SCENE: PackedScene = preload("res://scenes/Campaign.tscn")

var _checks: int = 0
var _failures: int = 0
var _campaign: Campaign

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var test_path := OS.get_environment("KHAIRO_TEST_SAVE")
	if test_path.is_empty():
		test_path = "user://trainer-test-%d.json" % OS.get_process_id()
	_campaign = SCENE.instantiate() as Campaign
	_campaign.save_path = test_path
	root.add_child(_campaign)
	await process_frame
	_test_animation()
	await _test_dodge()
	await _test_pause_and_spar()
	await _test_fundamentals()
	await _test_technique()
	_test_legacy_save(test_path + ".legacy")
	if FileAccess.file_exists(test_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path))
	_campaign.queue_free()
	await process_frame
	if _failures == 0:
		print("[TRAINER] PASS: %d checks" % _checks)
	else:
		push_error("[TRAINER] FAIL: %d of %d checks" % [_failures, _checks])
	quit(0 if _failures == 0 else 1)

func _test_animation() -> void:
	var anchor := Node2D.new()
	anchor.scale = Vector2(1.28, 1.28)
	root.add_child(anchor)
	var view := DATA.trainer.presentation_scene.instantiate() as FighterPresentation
	anchor.add_child(view)
	var sprite := view.get_node("Sprite") as Sprite2D
	var previous := view.get_node("PreviousPose") as Sprite2D
	var skin := view.get_node("WalkingBody") as Polygon2D
	for speed in [161.0, -161.0]:
		var poses := {}
		for tick in 40:
			anchor.position.x += speed / 60.0
			view.present(1.0 / 60, FighterFSM.State.NEUTRAL, Vector2(speed, 0), 0, null)
			poses[skin.polygon] = true
		_check(poses.size() > 24 and skin.is_visible_in_tree(), "O treinador transfere o peso continuamente")
		_check(view.step_direction == int(signf(speed)), "O pé que conduz acompanha a direção")
		_check(not previous.visible, "A passada tem um único contorno")
	view.present(1.0 / 60, FighterFSM.State.NEUTRAL, Vector2(-161, 0), 0, null)
	_check(view.planting and skin.visible, "Ao parar, termina de apoiar o pé")
	for tick in 9:
		view.present(1.0 / 60, FighterFSM.State.NEUTRAL, Vector2(-161, 0), 0, null)
	_check(sprite.visible and not skin.visible, "Sem deslocamento, volta à guarda")
	anchor.scale.x = -1.28
	anchor.position.x -= 161.0 / 60
	view.present(1.0 / 60, FighterFSM.State.NEUTRAL, Vector2(-161, 0), 0, null)
	_check(view.step_direction == 1 and skin.visible, "Avanço segue a orientação do lutador")
	anchor.scale.x = 1.28
	anchor.position.x = 0.0

	for move in [DATA.trainer.light_attack, DATA.trainer.heavy_attack]:
		var poses := {}
		view.present(1.0 / 60.0, FighterFSM.State.ATTACK_STARTUP, Vector2.ZERO, 0.25, move)
		poses[sprite.region_rect] = true
		view.present(1.0 / 60.0, FighterFSM.State.ATTACK_STARTUP, Vector2.ZERO, 0.76, move)
		poses[sprite.region_rect] = true
		view.present(0.0, FighterFSM.State.ATTACK_ACTIVE, Vector2.ZERO, 0.0, move)
		poses[sprite.region_rect] = true
		_check(not previous.visible, "Contato fica nítido no primeiro quadro ativo")
		var tip := Vector2(537, 146) if move == DATA.trainer.light_attack else Vector2(586, 241)
		var contact := sprite.to_global(sprite.offset + tip)
		var bounds := Rect2(move.hitbox_offset - move.hitbox_size * 0.5, move.hitbox_size)
		_check(bounds.has_point(contact), "A extremidade do golpe coincide com a área de acerto")
		view.present(1.0 / 60.0, FighterFSM.State.ATTACK_RECOVERY, Vector2.ZERO, 0.42, move)
		poses[sprite.region_rect] = true
		_check(poses.size() == 4, "O golpe passa por preparação, extensão, contato e recolhimento")

	view.present(0.018, FighterFSM.State.BLOCKING, Vector2.ZERO, 0.0, null)
	var raise_region := sprite.region_rect
	view.present(0.16, FighterFSM.State.BLOCKING, Vector2.ZERO, 0.0, null)
	var hold_region := sprite.region_rect
	view.react_to_impact(&"blocked")
	view.present(0.016, FighterFSM.State.BLOCKING, Vector2.ZERO, 0.0, null)
	var brace_region := sprite.region_rect
	view.present(0.02, FighterFSM.State.NEUTRAL, Vector2.ZERO, 0.0, null)
	var lower_region := sprite.region_rect
	var guard_frames := {raise_region: true, hold_region: true, brace_region: true, lower_region: true}
	_check(guard_frames.size() == 4, "A defesa usa quatro poses distintas")
	view.present(0.2, FighterFSM.State.NEUTRAL, Vector2.ZERO, 0.0, null)
	_check(sprite.texture.resource_path.ends_with("treinador_atlas.png"), "A guarda volta à postura de espera")
	view.present(0.08, FighterFSM.State.DODGE, Vector2.ZERO, 0.4, null)
	_check(sprite.region_rect == brace_region, "A esquiva reaproveita a pose de inclinação")

	var landed_frames := {}
	for kind in [
		FighterMoveData.ImpactKind.PUNCH, FighterMoveData.ImpactKind.KICK,
		FighterMoveData.ImpactKind.LOW, FighterMoveData.ImpactKind.AERIAL,
	]:
		view.react_to_impact(&"hit", kind)
		view.present(0.0, FighterFSM.State.HIT_STUN, Vector2.ZERO, 0.0, null)
		var landed := sprite.region_rect
		landed_frames[[sprite.texture.resource_path, landed]] = true
		view.present(0.16, FighterFSM.State.HIT_STUN, Vector2.ZERO, 0.5, null)
		_check(sprite.region_rect != landed, "O impacto tem um quadro próprio de recuperação")
	_check(landed_frames.size() == 4, "Soco, chute, golpe baixo e aéreo usam poses de impacto distintas")
	anchor.queue_free()

func _test_dodge() -> void:
	var fight := DATA.default_arena.instantiate() as CombatArena
	var player := DATA.player.duplicate() as FighterCharacterData
	var incoming := player.light_attack.duplicate() as FighterMoveData
	incoming.startup_duration = DATA.basic_jab.startup_duration
	incoming.hitbox_offset = Vector2(86.0, -105.0)
	incoming.hitbox_size = Vector2(90.0, 55.0)
	player.light_attack = incoming
	var trainer := DATA.trainer.duplicate() as FighterCharacterData
	trainer.ai_profile = trainer.ai_profile.duplicate() as RivalAIProfile
	trainer.ai_profile.dodge_chance = 1.0
	trainer.ai_profile.preferred_distance = Vector2(60.0, 65.0)
	trainer.movement_speed = 0.0
	fight.configure_match(player, trainer, [])
	var fighter := fight.get_node("Fighter") as FighterBase
	var coach := fight.get_node("Opponent") as FighterBase
	fighter.position.x = 460.0
	coach.position.x = 564.0
	fighter.input_enabled = false
	root.add_child(fight)
	var outcomes: Array[StringName] = []
	fight.impact_resolver.hit_connected.connect(func(_a: FighterBase, d: FighterBase, result: StringName) -> void:
		if d == coach:
			outcomes.append(result)
	)
	var start_position := coach.position.x
	var start_health := coach.resources.current_health
	var start_stamina := coach.resources.current_stamina
	await _frames(3)
	_check(fighter.combat.try_start(incoming, fighter.resources), "O ataque de teste começa")
	await _frames(18)
	_check(&"evaded" in outcomes, "A IA pode escapar de um golpe que entrou na sua área de dano")
	_check(coach.resources.current_health == start_health, "Esquiva dentro da janela evita dano")
	_check(coach.resources.current_stamina == start_stamina - FighterBase.DODGE_STAMINA_COST, "Esquiva custa estamina")
	_check(coach.position.x > start_position + 10.0, "Treinador dá um passo para trás")
	_check(coach.fsm.current_state == FighterFSM.State.DODGE and not coach.is_evading(), "Recuperação da esquiva fica vulnerável")
	_check(fight.impact_resolver.resolve_impact(fighter, coach, incoming) == &"hit", "Um golpe pode punir o fim da esquiva")
	fight.queue_free()
	await process_frame

func _test_pause_and_spar() -> void:
	_press_button("%Start")
	await _frames(3)
	var prologue := _campaign.arena
	prologue.fighter.resources.take_raw_damage(22.0)
	var health := prologue.fighter.resources.current_health
	var position := prologue.opponent.position
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	Input.parse_input_event(escape)
	Input.flush_buffered_events()
	await process_frame
	var release := escape.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	Input.flush_buffered_events()
	_check(_campaign.get_node("%PauseMenu").visible, "Esc abre o menu de pausa durante o prólogo")
	if _campaign.get_node("%PauseMenu").visible:
		_press_button("%PauseResume")
	_check(not _campaign.get_node("%PauseMenu").visible, "Continuar fecha o menu de pausa")
	_check(_campaign.arena == prologue, "Retoma a mesma luta interrompida")
	_check(prologue.opponent.position.is_equal_approx(position), "A luta pausada preserva a posição do rival")
	_check(is_equal_approx(prologue.fighter.resources.current_health, health), "A luta pausada preserva a vida")
	await _finish_two_rounds(prologue.fighter)
	_press_button("%Continue")
	var next_encounter := _campaign.progress.next_encounter()
	var level := _campaign.progress.level()
	_press_button("%Practice")
	_press_button("%Sparring")
	await _frames(5)
	_check(_campaign.arena != prologue, "Mano a mano usa um duelo independente")
	_check(_campaign.arena.opponent.character_data.character_id == &"treinador", "Carrega o Treinador no combate livre")
	_check(_campaign.arena.opponent.presentation != null, "Carrega a arte do Treinador")
	_check(not _campaign.arena.fighter.resources.practice_mode, "Mano a mano pode terminar em nocaute")
	var sparring := _campaign.arena
	sparring.opponent.resources.take_raw_damage(1000.0)
	_check(sparring.player_rounds == 1 and not _campaign.get_node("%Result").visible
		and not _campaign.progress.trainer_defeated, "Primeiro round do mano a mano não libera recompensa")
	await _wait_for_second_round(sparring)
	sparring.opponent.resources.take_raw_damage(1000.0)
	_check(_campaign.get_node("%Result").visible and sparring.player_rounds == 2, "Vitória por 2 × 0 no mano a mano mostra resultado")
	_check(_campaign.progress.level() == level and _campaign.progress.next_encounter() == next_encounter, "Treino não altera a campanha")
	_press_button("%Continue")
	_press_button("%CloseAcademy")

func _finish_two_rounds(loser: FighterBase) -> void:
	loser.resources.take_raw_damage(1000.0)
	await _wait_for_second_round(loser.get_parent() as CombatArena)
	loser.resources.take_raw_damage(1000.0)

func _wait_for_second_round(fight: CombatArena) -> void:
	for _tick in 180:
		if fight.round_number == 2 and fight.fighter.input_enabled:
			return
		await physics_frame
	_check(false, "Segundo round deveria liberar os controles")

func _test_fundamentals() -> void:
	_press_button("%Practice")
	_press_button("%StartLesson")
	var lesson := _campaign.arena
	_check(lesson.fighter.resources.practice_mode and lesson.opponent.resources.practice_mode, "Aula impede nocaute")
	_check(not lesson.best_of_three and not lesson.hud.get_node("RoundScore").visible, "Aula mantém exercícios sem placar de rounds")
	var impacts := {}
	var sprite := lesson.opponent.presentation.get_node("Sprite") as Sprite2D
	lesson.impact_resolver.hit_connected.connect(func(attacker: FighterBase, defender: FighterBase, result: StringName) -> void:
		if defender == lesson.opponent and result == &"hit":
			impacts[attacker.combat.current_move.move_id] = [sprite.texture.resource_path.get_file(), sprite.region_rect.position]
	)
	lesson.opponent.resources.take_raw_damage(1000.0)
	_check(lesson.opponent.resources.current_health == 1.0, "Alvo aguenta repetir o exercício")
	await _approach_trainer(lesson)
	var steps: Array[Array] = [
		[&"attack", &""], [&"straight", &""], [&"hook", &""],
		[&"attack", &"crouch"],
		[&"attack", &"jump"], [&"kick", &"jump"],
	]
	for index in steps.size():
		var prompt := lesson.hud.get_node("ObjectiveLabel") as Label
		_check(prompt.text.begins_with("%d/7" % (index + 1)), "Aula mostra o passo %d" % (index + 1))
		await _approach_trainer(lesson)
		await _strike(steps[index][0], steps[index][1])
	var moves := lesson.fighter.character_data
	var expected := [
		[moves.light_attack, "treinador_impacto_soco_chute.png", Vector2.ZERO],
		[moves.straight_attack, "treinador_impacto_soco_chute.png", Vector2.ZERO],
		[moves.hook_attack, "treinador_impacto_soco_chute.png", Vector2.ZERO],
		[moves.crouch_light_attack, "treinador_impacto_baixo_aereo.png", Vector2.ZERO],
		[moves.air_light_attack, "treinador_impacto_baixo_aereo.png", Vector2(0, 627)],
		[moves.air_heavy_attack, "treinador_impacto_baixo_aereo.png", Vector2(0, 627)],
	]
	for item in expected:
		var move: FighterMoveData = item[0]
		_check(impacts.get(move.move_id, []) == [item[1], item[2]], "%s usa a reação de impacto correta" % move.display_name)
	_check((lesson.hud.get_node("ObjectiveLabel") as Label).text.begins_with("7/7"), "Aula chega ao exercício de defesa")
	Input.action_press(&"block")
	await _frames(145)
	Input.action_release(&"block")
	_check(_campaign.get_node("%Result").visible, "Bloqueio real conclui a aula de fundamentos")
	if _campaign.get_node("%Result").visible:
		_press_button("%Continue")
	else:
		_press_button("%ArenaAcademy")
	_press_button("%CloseAcademy")

func _test_technique() -> void:
	_press_button("%Start")
	await _finish_two_rounds(_campaign.arena.opponent)
	_press_button("%Continue")
	_check(_campaign.progress.reward_techniques().size() == 5, "Vencer Varkai libera suas aulas")
	_check(not _campaign.progress.equip(1, "cruzado_curto"), "A técnica exige a aula")
	_press_button("%Practice")
	var picker := _campaign.get_node("%LessonPicker") as OptionButton
	for index in picker.item_count:
		var move := picker.get_item_metadata(index) as FighterMoveData
		if move != null and move.move_id == &"cruzado_curto":
			picker.select(index)
	_press_button("%StartLesson")
	var lesson := _campaign.arena
	_check(lesson.fighter.get_technique(0).move_id == &"cruzado_curto", "A aula equipa temporariamente o golpe")
	await _approach_trainer(lesson)
	await _strike(&"technique_1", &"", 180)
	_check(not _campaign.get_node("%Result").visible, "O primeiro acerto mantém a aula em andamento")
	await _strike(&"technique_1")
	_check(_campaign.get_node("%Result").visible, "Dois acertos completam a aula da técnica")
	_check(_campaign.progress.equip(1, "cruzado_curto"), "Concluir a aula libera a técnica")
	var reloaded := CampaignProgress.new(DATA)
	_check(reloaded.load_save(_campaign.save_path) == OK and reloaded.equip(1, "cruzado_curto"), "Aprendizado é salvo")

func _test_legacy_save(path: String) -> void:
	var legacy := {
		"version": 1, "cleared": ["prologo", "primeiro_duelo"], "equipped": ["cruzado_curto", "teep_de_contencao"],
		"health_upgrades": 0, "stamina_upgrades": 0, "technique_upgrades": {"cruzado_curto": 1},
	}
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(legacy))
	file.close()
	var migrated := CampaignProgress.new(DATA)
	_check(migrated.load_save(path) == OK, "Lê save anterior à academia")
	_check(migrated.loadout_for_bout()[0].move_id == &"cruzado_curto", "Migração mantém a técnica antiga equipada")
	_check(migrated.loadout_for_bout()[0].stamina_cost == 15.0, "Migração mantém o treino antigo")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _strike(action: StringName, posture: StringName = &"", recovery: int = 68) -> void:
	if not posture.is_empty():
		Input.action_press(posture)
		if posture == &"jump":
			for _tick in 25:
				await physics_frame
				if not _campaign.arena.fighter.is_grounded():
					break
		else:
			await _frames(3)
	Input.action_press(action)
	await _frames(2)
	Input.action_release(action)
	if not posture.is_empty():
		Input.action_release(posture)
	await _frames(recovery)

func _approach_trainer(lesson: CombatArena) -> void:
	Input.action_press(&"move_right")
	for _tick in 75:
		await physics_frame
		if lesson.opponent.position.x - lesson.fighter.position.x <= 76.0:
			break
	Input.action_release(&"move_right")
	await _frames(10)

func _frames(count: int) -> void:
	for _tick in count:
		await physics_frame

func _press_button(path: NodePath) -> void:
	(_campaign.get_node(path) as Button).pressed.emit()

func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error("[TRAINER] " + description)
