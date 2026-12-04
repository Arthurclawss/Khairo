extends SceneTree

const DATA: CampaignData = preload("res://data/campaign/khairo_campaign.tres")
const SCENE: PackedScene = preload("res://scenes/Campaign.tscn")

var _failures: int = 0
var _checks: int = 0
var _save_path: String

func _initialize() -> void:
	_save_path = OS.get_environment("KHAIRO_TEST_SAVE")
	if _save_path.is_empty():
		_save_path = "user://campaign-test-%d.json" % OS.get_process_id()
	_run.call_deferred()

func _run() -> void:
	_check(DATA.encounters[3].rival.character_id == &"zairen", "Zairen enfrenta Khairo na semifinal")
	_check(DATA.encounters[5].rival == DATA.encounters[0].rival, "O irmão do prólogo retorna na revanche")
	_test_progress()
	_test_policy()
	await _test_rival_styles()
	_test_style_choices()
	await _test_odrak_pressure()
	await _test_stage_presentations()
	await _test_policy_in_arena()
	await _test_campaign_scene()
	await _test_pause_exit()
	await _test_free_match_resource_parity()
	await _test_deciding_round()
	await _test_cutscenes()
	if FileAccess.file_exists(_save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_save_path))
	if _failures > 0:
		push_error("[CAMPAIGN] FAIL: %d of %d checks" % [_failures, _checks])
	else:
		print("[CAMPAIGN] PASS: %d checks" % _checks)
	quit(1 if _failures > 0 else 0)

func _test_progress() -> void:
	var progress := CampaignProgress.new(DATA)
	_check(progress.level() == 1 and progress.slot_count() == 2, "Começa no nível 1 com dois espaços")
	_check(progress.known_techniques().size() == 2, "Começa com duas técnicas")
	_check(not progress.equip(0, "cruzado_curto"), "Bloqueia equipar técnica ainda desconhecida")
	_check(not progress.resolve_encounter(2, true), "Bloqueia pular encontros")
	_check(progress.resolve_encounter(0, false), "Aceita derrota no prólogo")
	_check(progress.level() == 1, "Prólogo não concede nível")
	_check(not progress.resolve_encounter(1, false), "Derrota no torneio mantém a fase disponível")
	_check(progress.resolve_encounter(1, true), "Primeira vitória concede progresso")
	_check(not progress.resolve_encounter(1, true), "Uma vitória já registrada não é contada de novo")
	_check(progress.level() == 2 and progress.available_points() == 1, "Vitória dá nível e ponto")
	_check(progress.reward_techniques().size() == 5, "Prólogo e primeira vitória liberam duas aulas Fimeu e três aulas de pressão")
	_check(not progress.equip(1, "cruzado_curto"), "Bloqueia equipar recompensa antes da aula")
	_check(progress.learn_technique("cruzado_curto"), "Treinador ensina a técnica desbloqueada")
	_check(progress.known_techniques().size() == 4, "O especial da vitória e a técnica da aula entram no repertório")
	_check(progress.equip(1, "cruzado_curto"), "Equipa a recompensa da fase")
	_check(progress.equip(0, "cruzado_curto") and progress.equipped[1].is_empty(), "Carga não duplica técnica")
	_check(progress.train(&"technique", "cruzado_curto"), "Treino melhora técnica equipada")
	var trained := progress.loadout_for_bout()[0]
	_check(is_equal_approx(trained.stamina_cost, 15.0), "Treino reduz custo em um")
	_check(is_equal_approx(DATA.encounters[1].reward.stamina_cost, 16.0), "Treino preserva o recurso compartilhado")
	_check(not progress.train(&"health"), "Impede gastar o mesmo ponto duas vezes")
	_check(progress.resolve_encounter(2, true), "Vitória sobre Tazume avança a campanha")
	_check(progress.train(&"health"), "Treino de vida usa o novo ponto")
	_check(progress.resolve_encounter(3, true) and progress.slot_count() == 3, "Nível 4 abre o terceiro espaço")
	_check(progress.train(&"stamina"), "Treino de estamina usa o novo ponto")
	var fighter := progress.player_for_bout()
	_check(fighter.max_health == 105.0 and fighter.max_stamina == 105.0, "Melhorias entram na luta")
	_check(progress.learn_technique("cotovelo_de_entrada"), "Aprende a técnica do terceiro rival")
	_check(progress.equip(2, "cotovelo_de_entrada"), "Terceiro espaço aceita técnica")
	_check(progress.save(_save_path) == OK and progress.save(_save_path) == OK, "Salva e atualiza o arquivo de progresso")
	var reloaded := CampaignProgress.new(DATA)
	_check(reloaded.load_save(_save_path) == OK, "Reabre o progresso do disco")
	_check(reloaded.next_encounter() == 4 and reloaded.level() == 4, "Restaura encontro e nível")
	_check(reloaded.equipped == progress.equipped, "Restaura técnicas e espaços")
	_check(reloaded.technique_upgrades == progress.technique_upgrades, "Restaura o treino da técnica")
	_check(not reloaded.resolve_encounter(4, false), "Final do torneio é repetível")
	_check(reloaded.resolve_encounter(4, true) and reloaded.level() == 5, "Vitória na final dá nível 5")
	_check(not reloaded.resolve_encounter(5, false), "Revanche é repetível")
	_check(not reloaded.equip(2, "corte_neon"), "Especial de Názuri fica reservado para a revanche")
	_check(reloaded.resolve_encounter(5, true) and reloaded.next_encounter() == -1, "Vitória na revanche conclui a campanha")
	_check(reloaded.equip(2, "corte_neon"), "Vitória sobre Názuri libera o Corte Neon")

func _test_policy() -> void:
	var policy := RivalPolicy.new()
	policy.layers = PackedInt32Array([13, 9])
	policy.weights.resize(13 * 9)
	policy.biases.resize(9)
	policy.biases[AIFighterController.Action.HEAVY] = 3.0
	policy.biases[AIFighterController.Action.ADVANCE] = 1.0
	var observation := PackedFloat32Array()
	observation.resize(13)
	_check(policy.is_compatible(1, 13, 9), "Aceita rede com contrato correto")
	_check(not policy.is_compatible(2, 13, 9), "Rejeita outra versão do contrato")
	_check(policy.choose(observation, PackedInt32Array([0, 1, 5])) == 5, "A rede escolhe a melhor ação legal")
	_check(policy.choose(observation, PackedInt32Array([0, 1])) == 1, "A rede respeita a máscara de ações")
	for filename in OS.get_cmdline_user_args():
		var exported := load(filename) as RivalPolicy
		_check(exported != null and exported.is_compatible(1, 13, 9), "Carrega pesos exportados pelo treinador")

func _test_policy_in_arena() -> void:
	var policy := RivalPolicy.new()
	policy.layers = PackedInt32Array([13, 9])
	policy.weights.resize(13 * 9)
	policy.biases.resize(9)
	policy.biases[AIFighterController.Action.RETREAT] = 1.0
	var encounter := DATA.encounters[1]
	var rival := encounter.rival.duplicate() as FighterCharacterData
	rival.ai_profile = encounter.rival.ai_profile.duplicate() as RivalAIProfile
	rival.ai_profile.policy = policy
	var fight := DATA.default_arena.instantiate() as CombatArena
	fight.configure_match(DATA.player, rival, DATA.starting_techniques)
	root.add_child(fight)
	var initial_x := fight.opponent.position.x
	for _tick in 12:
		await physics_frame
	_check(fight.opponent.position.x > initial_x, "Política conectada produz movimento pela arena")
	fight.queue_free()
	await process_frame

func _test_rival_styles() -> void:
	for index in [1, 2]:
		var encounter := DATA.encounters[index]
		var fight := DATA.default_arena.instantiate() as CombatArena
		fight.configure_match(DATA.player, encounter.rival, DATA.starting_techniques)
		var opponent := fight.get_node("Opponent") as FighterBase
		opponent.position.x = 510.0 if index == 1 else 440.0
		var initial_x := opponent.position.x
		root.add_child(fight)
		for _tick in 12:
			await physics_frame
		var delta_x := opponent.position.x - initial_x
		if index == 1:
			_check(delta_x < 0.0, "Varkai procura curta distância")
		else:
			_check(delta_x > 0.0, "Tazume recua quando Khairo fica perto")
		fight.queue_free()
		await process_frame

func _test_style_choices() -> void:
	for id in ["zairen", "tazume", "varkai", "odrak", "nazuri"]:
		var fighter_data := load("res://data/characters/%s.tres" % id) as FighterCharacterData
		var fight := DATA.default_arena.instantiate() as CombatArena
		fight.configure_match(DATA.player, fighter_data, [])
		root.add_child(fight)
		var ai := fight.opponent.controller as AIFighterController
		var intent := FighterIntent.new()
		fight.opponent.position.x = 550.0
		fight.fighter.position.x = 480.0
		ai._observed = ai._target_state(fight.fighter)
		var legal := ai._legal_actions(true)
		match id:
			"zairen", "tazume":
				ai._apply_action(AIFighterController.Action.ADVANCE, intent, false)
				_check(intent.movement_axis == 0.0, id + " interrompe avanço mesmo com uma ordem anterior")
				_check(ai._choose_by_style(legal) == AIFighterController.Action.RETREAT, id + " recompõe a distância quando pressionado")
				fight.fighter.position.x = 437.0
				ai._observed = ai._target_state(fight.fighter)
				var action := ai._style_strike(ai._legal_actions(true), 113.0, true)
				var move := ai._move_for_action(action)
				_check(move != null and move.get_impact_kind(false) == FighterMoveData.ImpactKind.KICK,
					id + " responde à aproximação com chute de contenção")
			"odrak":
				fight.fighter.position.x = 430.0
				ai._observed = ai._target_state(fight.fighter)
				ai._apply_action(AIFighterController.Action.GUARD, intent, false)
				_check(intent.guard_held and intent.guard_advance and intent.movement_axis < 0.0,
					"Odrak fecha a distância sob guarda")
			"nazuri":
				var elbow := ai._move_for_action(ai._style_strike(legal, 70.0))
				_check(elbow != null and String(elbow.visual_id()).begins_with("cotovel"), "Názuri prioriza cotovelo")
			"varkai":
				var low := ai._move_for_action(ai._style_strike(legal, 70.0))
				_check(low != null and low.move_id in [&"sequencia_de_pressao", &"cruzado_curto",
					&"pressao_da_feira", &"opponent_basic_attack"], "Varkai prioriza os golpes de mão originais")
		if id in ["tazume", "nazuri"]:
			fight.fighter.position.x = 335.0
			ai._observed = ai._target_state(fight.fighter)
			var opening := ai._choose_by_style(ai._legal_actions(true))
			_check(opening == AIFighterController.Action.ADVANCE, id + " busca a distância quando o adversário está longe")
			intent.clear()
			ai._apply_action(opening, intent, false)
			if id == "tazume":
				_check(intent.movement_axis < 0.0 and absf(intent.movement_axis) < 0.8, "Tazume recompõe a distância com avanço controlado")
				fight.fighter.position.x = 399.0
				fight.opponent.velocity.x = -145.0
				intent.clear()
				ai._apply_action(opening, intent, false)
				_check(intent.movement_axis == 0.0, "Tazume começa a frear na borda do alcance")
		fight.free()

func _test_odrak_pressure() -> void:
	var odrak := preload("res://data/characters/odrak.tres")
	var fight := DATA.default_arena.instantiate() as CombatArena
	fight.configure_match(DATA.player, odrak, [])
	fight.get_node("Fighter").position.x = 470.0
	fight.get_node("Opponent").position.x = 615.0
	fight.log_combat = false
	root.add_child(fight)
	var player := fight.fighter
	var rival := fight.opponent
	var ai := rival.controller as AIFighterController
	var outcomes: Array[StringName] = []
	fight.impact_resolver.hit_connected.connect(func(attacker: FighterBase, _defender: FighterBase, result: StringName) -> void:
		if attacker == player:
			outcomes.append(result)
	)
	var counter_ranges: Array[float] = []
	var entry := preload("res://data/moves/joelhada_de_entrada.tres")
	rival.combat.move_started.connect(func(move: FighterMoveData) -> void:
		if move == entry:
			counter_ranges.append(rival.position.distance_to(player.position))
	)

	var start := rival.position.x
	Input.action_press(&"move_left")
	for _tick in 8:
		await physics_frame
	Input.action_release(&"move_left")
	for _tick in 70:
		var gap := rival.position.x - player.position.x
		if rival.is_blocking() and gap <= 120.0:
			break
		await physics_frame
	_check(rival.is_blocking() and rival.position.x < start - 15.0,
		"Odrak avança de guarda contra Khairo que recua")

	var blocking_walk := rival.presentation.get_node("BlockingWalk") as Polygon2D
	var normal_walk := rival.presentation.get_node("WalkingBody") as Polygon2D
	_check(blocking_walk.visible and not normal_walk.visible and not rival.has_parry_window(),
		"Odrak mostra a pose de defesa na marcha e não abre janela de parry")
	var player_health := player.resources.current_health
	Input.action_press(&"attack")
	await physics_frame
	await physics_frame
	Input.action_release(&"attack")
	for _tick in 38:
		await physics_frame
	_check(outcomes == [&"blocked"], "Odrak absorve o jab durante a marcha")
	_check(counter_ranges.size() == 1 and counter_ranges[0] > odrak.ai_profile.preferred_distance.y
		and player.resources.current_health < player_health,
		"Odrak encaixa a joelhada de entrada após o jab fora do antigo limite")

	# Exercise the close-range choices without a random clinch attempt or another opponent action.
	for _tick in 40:
		if rival.fsm.current_state == FighterFSM.State.NEUTRAL:
			break
		await physics_frame
	player.position.x = rival.position.x - 70.0
	ai._observed = ai._target_state(player)
	_check(ai._choose_by_style(ai._legal_actions(true)) == AIFighterController.Action.LIGHT,
		"Odrak usa jab enquanto o intervalo entre joelhadas está ativo")

	rival.combat.reset_for_round()
	ai._observed = ai._target_state(player)
	var neutral_attack := ai._move_for_action(ai._style_strike(ai._legal_actions(true), 70.0))
	_check(neutral_attack != odrak.signature_move, "Odrak reserva o Joelho Dourado fora de uma abertura")
	_check(ai._move_for_action(ai._clinch_punish(70.0)) == odrak.signature_move
		and ai._move_for_action(ai._clinch_punish(113.0)) == entry,
		"Odrak pune de perto com Joelho Dourado e na média com Joelhada de Entrada")
	var normal_knee := preload("res://data/moves/joelhada_ao_tronco.tres")
	rival.technique_loadout.assign([normal_knee, odrak.signature_move])
	_check(ai._clinch_knee_slot() == 1, "Odrak prioriza o Joelho Dourado ao disputar o clinch")
	var jab := player.character_data.light_attack
	var health_before := rival.resources.current_health
	var result := fight.impact_resolver.resolve_impact(player, rival, jab)
	_check(result == &"hit" and is_equal_approx(health_before - rival.resources.current_health, jab.damage)
		and rival.fsm.current_state == FighterFSM.State.HIT_STUN,
		"Fora da guarda, Odrak recebe todo o dano e reage ao impacto")
	fight.queue_free()
	await process_frame

func _test_stage_presentations() -> void:
	var backdrops := {}
	var portraits := {}
	for encounter in DATA.encounters:
		var arena := DATA.default_arena.instantiate() as CombatArena
		arena.configure_match(DATA.player, encounter.rival, [])
		arena.set_backdrop(encounter.backdrop)
		root.add_child(arena)
		var stage := arena.get_node("StageBackdrop") as Sprite2D
		var art := stage.texture
		backdrops[art.resource_path if art != null else ""] = true
		_check(art == encounter.backdrop and not encounter.introduction.is_empty(), "Cenário e apresentação da fase " + encounter.title)
		var rig := arena.opponent.presentation
		var sprite := rig.get_node("Sprite") as Sprite2D
		portraits[sprite.texture.resource_path] = true
		var poses := {}
		# Rivals start facing left. Move along the floor before sampling each step.
		arena.opponent.position.x -= 2
		rig.present(0.02, FighterFSM.State.NEUTRAL, Vector2(-100, 0), 0.0, null)
		var skin := rig.get_node("WalkingBody") as Polygon2D
		var advancing := skin.polygon
		_check(skin.is_visible_in_tree() and rig.step_direction == 1, "Rival avança de frente")
		arena.opponent.position.x += 2
		rig.present(0.02, FighterFSM.State.NEUTRAL, Vector2(100, 0), 0.0, null)
		_check(rig.step_direction == -1 and advancing != skin.polygon, "A inversão troca o pé que conduz")
		rig.present(rig.walk_settle_duration * 0.5, FighterFSM.State.NEUTRAL, Vector2.ZERO, 0.0, null)
		_check(rig.planting and skin.visible, "Rival termina de apoiar o pé antes de voltar à guarda")
		rig.present(rig.walk_settle_duration, FighterFSM.State.NEUTRAL, Vector2.ZERO, 0.0, null)
		_check(sprite.visible and not skin.visible, "Rival apoia os pés ao parar")
		var signature := encounter.rival.heavy_attack
		if encounter.rival.character_id == &"zairen":
			signature = encounter.rival.rival_techniques.back()
		for pair: Array in [[FighterFSM.State.NEUTRAL, null], [FighterFSM.State.BLOCKING, null],
				[FighterFSM.State.ATTACK_ACTIVE, encounter.rival.light_attack], [FighterFSM.State.ATTACK_ACTIVE, signature],
				[FighterFSM.State.HIT_STUN, null], [FighterFSM.State.DEFEATED, null]]:
			rig.present(0, pair[0], Vector2.ZERO, 0.5, pair[1])
			poses[sprite.region_rect] = true
		_check(poses.size() == 6 and not arena.opponent.body_placeholder.visible, "Passos, guarda, golpes, impacto e queda de " + encounter.rival.display_name)
		arena.free()
	_check(backdrops.size() == 6 and portraits.size() == 5, "Seis locais e horários distintos para os cinco rivais")

func _test_campaign_scene() -> void:
	var campaign := SCENE.instantiate() as Campaign
	campaign.save_path = _save_path + ".scene"
	root.add_child(campaign)
	await process_frame
	_check(campaign.get_node("%Preparation").visible, "Tela inicial abre na preparação")
	_check(campaign.get_node("%HeroPlayerPortrait").texture != null and campaign.get_node("%HeroRivalPortrait").texture != null, "Menu principal exibe retratos do confronto")
	var music_picker := campaign.get_node("%MusicPicker") as OptionButton
	_check(music_picker != null and music_picker.item_count == 7, "Menu oferece troca entre as 6 trilhas e silenciar")
	music_picker.select(1)
	music_picker.item_selected.emit(1)
	_check(campaign._audio.selected_track == 1, "Seletor de música troca a faixa ativa")
	var f11 := InputEventKey.new()
	f11.pressed = true
	f11.keycode = KEY_F11
	campaign._input(f11)
	_check(campaign.get_node("%CommandsOverlay").visible, "F11 abre guia de comandos no menu")
	campaign._input(f11)
	_check(not campaign.get_node("%CommandsOverlay").visible, "F11 fecha guia de comandos no menu")
	(campaign.get_node("%Start") as Button).pressed.emit()
	await physics_frame
	var encounter := campaign.arena
	_check(encounter != null and encounter.opponent.character_data.character_id == &"nazuri", "Inicia prólogo contra Názuri")
	_check(campaign._audio.active_ambience_id == &"prologo" and campaign._audio.active_track_path.ends_with("theme_brothers_twilight.wav"), "Prólogo toca sua música própria independente do menu")
	var tutorial := encounter.opponent.character_data.ai_profile
	_check(tutorial.style == RivalAIProfile.Style.AMBUSH and tutorial.decision_interval == DATA.encounters[0].ai_override.decision_interval, "Prólogo usa o perfil Muay Sok de treino")
	_check(encounter.fighter.character_data.light_attack.move_id == &"jab_basico", "O jab básico fica fora do repertório equipável")
	_check(encounter.fighter.get_technique(0).move_id == &"direto_de_ruptura", "Aplica a primeira técnica equipada")
	_check(encounter.fighter.get_technique(1).move_id == &"teep_de_contencao", "Aplica a segunda técnica equipada")

	Input.action_press(&"technique_2")
	await physics_frame
	await physics_frame
	Input.action_release(&"technique_2")
	_check(encounter.fighter.combat.current_move == encounter.fighter.get_technique(1), "A tecla da técnica usa a ação de combate")
	encounter.fighter.combat.cancel()
	var stamina := encounter.fighter.resources.current_stamina
	_check(not encounter.fighter.combat.try_start(encounter.fighter.get_technique(1), encounter.fighter.resources), "Recarga persiste ao interromper a técnica")
	_check(is_equal_approx(stamina, encounter.fighter.resources.current_stamina), "Bloquear técnica em recarga não gasta estamina")
	encounter.fighter.resources.take_raw_damage(1000.0)
	_check(not campaign.get_node("%Result").visible and campaign.progress.next_encounter() == 0,
		"Primeiro nocaute na História não encerra a luta nem avança a campanha")
	await _wait_for_round(encounter, 2)
	encounter.fighter.resources.take_raw_damage(1000.0)
	_check(campaign.get_node("%Result").visible, "A derrota por 0 × 2 mostra resultado")
	(campaign.get_node("%Continue") as Button).pressed.emit()
	_check(campaign.progress.next_encounter() == 1 and campaign.arena == null, "Resultado volta à preparação da próxima fase")
	_check(campaign._audio.active_ambience_id == &"" and campaign._audio.active_track_path.ends_with("theme_muay_thai_clash.wav"), "Voltar ao menu restaura a música escolhida pelo jogador")
	(campaign.get_node("%Start") as Button).pressed.emit()
	_check(campaign.arena.opponent.character_data.character_id == &"varkai", "A arena carrega Varkai pela ficha")
	var signature := campaign.arena.opponent.character_data.signature_move
	_check(campaign.arena.opponent.get_technique(0) == signature, "Varkai tem seu especial no primeiro atalho")
	_check(not campaign.progress.equip(0, String(signature.move_id)), "Khairo não pode equipar antes da vitória")
	await _win_two_rounds(campaign.arena.opponent)
	_check((campaign.get_node("%Reward") as Label).text.contains(signature.display_name), "Vitória informa o especial liberado")
	(campaign.get_node("%Continue") as Button).pressed.emit()
	_check(campaign.progress.level() == 2 and campaign.progress.available_points() == 1, "Vitória no fluxo real concede recompensa")
	var slot := campaign.get_node("%Loadout").get_child(0) as OptionButton
	for option in slot.item_count:
		if slot.get_item_metadata(option) == String(signature.move_id):
			slot.select(option)
			slot.item_selected.emit(option)
			break
	_check(campaign.progress.equipped[0] == String(signature.move_id), "Especial fica disponível no seletor de slots")
	(campaign.get_node("%TrainStamina") as Button).pressed.emit()
	_check(campaign.progress.stamina_upgrades == 1, "Academia aplica ponto de treino pela interface")
	(campaign.get_node("%Start") as Button).pressed.emit()
	_check(campaign.arena.opponent.character_data.character_id == &"tazume", "Vitória libera Tazume")
	_check(campaign.arena.fighter.get_technique(0).move_id == signature.move_id, "Luta seguinte carrega o especial equipado")
	_check(campaign.arena.fighter.resources.max_stamina == 105.0, "Nova fase usa os atributos do treino")
	for index in range(2, DATA.encounters.size()):
		var rival_id := DATA.encounters[index].rival.character_id
		_check(campaign.arena.opponent.character_data.character_id == rival_id, "Próxima fase instancia %s" % rival_id)
		await _win_two_rounds(campaign.arena.opponent)
		(campaign.get_node("%Continue") as Button).pressed.emit()
		if index < DATA.encounters.size() - 1:
			(campaign.get_node("%Start") as Button).pressed.emit()
	_check(campaign.progress.next_encounter() == -1, "O fluxo real chega ao encerramento")
	for index in range(1, DATA.encounters.size()):
		var special := DATA.encounters[index].rival.signature_move
		_check(special in campaign.progress.known_techniques(), "Campanha libera " + special.display_name)
	var coach_move: FighterMoveData = DATA.trainer.signature_move
	_check(coach_move not in campaign.progress.known_techniques(), "Especial do Treinador exige vitória no sparring")
	campaign._start_training(false, null)
	await _win_two_rounds(campaign.arena.opponent)
	_check(campaign.progress.equip(2, String(coach_move.move_id)), "Vitória no sparring libera técnica equipável")
	_check(campaign.progress.save(campaign_save_path()) == OK, "Salva os especiais equipados")
	var loaded := CampaignProgress.new(DATA)
	_check(loaded.load_save(campaign_save_path()) == OK and loaded.equipped == campaign.progress.equipped, "Especiais sobrevivem ao carregamento")
	campaign.queue_free()
	await process_frame
	if FileAccess.file_exists(campaign_save_path()):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(campaign_save_path()))

const CampaignCutscenesScript := preload("res://scripts/campaign/CampaignCutscenes.gd")

func _test_pause_exit() -> void:
	var campaign := SCENE.instantiate() as Campaign
	campaign.save_path = _save_path + ".pause_exit"
	root.add_child(campaign)
	for mode in ["História", "Luta Livre", "Academia"]:
		if mode == "Luta Livre":
			(campaign.get_node("%FreeMatch") as Button).pressed.emit()
			(campaign.get_node("%StartFreeMatch") as Button).pressed.emit()
		else:
			(campaign.get_node("%Start") as Button).pressed.emit()
			if mode == "Academia":
				campaign._visit_academy()
				(campaign.get_node("%Sparring") as Button).pressed.emit()
		_check(campaign.arena != null, "%s inicia antes de testar a saída" % mode)
		var pause_event := InputEventKey.new()
		pause_event.keycode = KEY_ESCAPE
		pause_event.pressed = true
		campaign._input(pause_event)
		await process_frame
		await process_frame
		var exit_button := campaign.get_node("%PauseExit") as Button
		_check(paused and exit_button.is_visible_in_tree() and not exit_button.disabled
			and root.get_visible_rect().encloses(exit_button.get_global_rect()),
			"%s tem Voltar para o menu visível e acessível na pausa" % mode)
		exit_button.pressed.emit()
		_check(not paused and campaign.arena == null and campaign._suspended_bout == null
			and campaign.get_node("%Preparation").visible and not campaign.get_node("%PauseMenu").visible
			and campaign.progress.next_encounter() == 0, "%s volta ao menu sem avançar a História" % mode)
		await process_frame
	campaign.queue_free()
	await process_frame

func _win_two_rounds(loser: FighterBase) -> void:
	var fight := loser.get_parent() as CombatArena
	loser.resources.take_raw_damage(1000.0)
	await _wait_for_round(fight, 2)
	loser.resources.take_raw_damage(1000.0)

func _wait_for_round(fight: CombatArena, number: int) -> void:
	for _tick in 180:
		if fight.round_number == number and fight.fighter.input_enabled and fight.opponent.input_enabled:
			break
		await physics_frame
	_check(fight.round_number == number and fight.fighter.input_enabled and fight.opponent.input_enabled,
		"Round %d libera os dois controles" % number)

func _test_deciding_round() -> void:
	var campaign := SCENE.instantiate() as Campaign
	campaign.save_path = _save_path + ".rounds"
	root.add_child(campaign)
	(campaign.get_node("%FreeMatch") as Button).pressed.emit()
	(campaign.get_node("%StartFreeMatch") as Button).pressed.emit()
	var fight := campaign.arena
	var player := fight.fighter
	var rival := fight.opponent
	var player_spawn := player.position
	var rival_spawn := rival.position
	var ai := rival.controller as AIFighterController
	ai.set_external_action(AIFighterController.Action.WAIT)
	var result := campaign.get_node("%Result") as Control
	var score := fight.hud.get_node("RoundScore") as Label
	var winners: Array[FighterBase] = []
	fight.bout_finished.connect(func(winner: FighterBase) -> void: winners.append(winner))
	_check(score.visible and score.text.contains("0 × 0"), "Luta Livre abre no round 1 com placar zerado")
	var move := player.get_technique(0)
	_check(player.combat.try_start(move, player.resources), "Especial inicia uma recarga antes do nocaute")
	player.position.x += 30.0
	rival.position.x -= 20.0
	rival.resources.take_raw_damage(1000.0)
	_check(fight.player_rounds == 1 and fight.opponent_rounds == 0 and not result.visible
		and winners.is_empty() and not player.input_enabled and not rival.input_enabled,
		"1 × 0 inicia o intervalo e bloqueia comandos")
	campaign._open_pause_menu()
	await create_timer(CombatArena.ROUND_BREAK + 0.1).timeout
	_check(fight.round_number == 1 and rival.is_defeated(), "Pausa conserva o intervalo")
	campaign._close_pause_menu()
	await _wait_for_round(fight, 2)
	_check(player.position.is_equal_approx(player_spawn) and rival.position.is_equal_approx(rival_spawn),
		"Novo round restaura as posições iniciais")
	for combatant in [player, rival]:
		_check(combatant.fsm.current_state == FighterFSM.State.NEUTRAL and not combatant.hitbox.active
			and combatant.resources.current_health == combatant.resources.max_health
			and combatant.resources.current_stamina == combatant.resources.max_stamina,
			"Novo round restaura vida, mana e estado de combate de %s" % combatant.character_data.display_name)
	_check(player.combat.cooldown_remaining(move.move_id) == 0.0 and fight.clinch.can_attempt(),
		"Novo round limpa recarga do especial e libera o clinch")
	player.resources.take_raw_damage(1000.0)
	_check(score.text.contains("1 × 1") and not result.visible and winners.is_empty(), "Empate força o terceiro round")
	await _wait_for_round(fight, 3)
	rival.resources.take_raw_damage(1000.0)
	_check(result.visible and winners == [player]
		and (campaign.get_node("%Winner") as Label).text.contains("2 × 1"),
		"Round decisivo encerra uma única vez e mostra 2 × 1")
	(campaign.get_node("%Retry") as Button).pressed.emit()
	_check(campaign.arena.round_number == 1 and campaign.arena.player_rounds == 0 and campaign.arena.opponent_rounds == 0,
		"Revanche recomeça no round 1, com placar zerado")
	campaign.queue_free()
	await process_frame

func _test_free_match_resource_parity() -> void:
	var campaign := SCENE.instantiate() as Campaign
	campaign.save_path = _save_path + ".free_match"
	root.add_child(campaign)
	(campaign.get_node("%FreeMatch") as Button).pressed.emit()
	var player_picker := campaign.get_node("%PlayerPicker") as OptionButton
	var opponent_picker := campaign.get_node("%OpponentPicker") as OptionButton
	var progress := campaign.progress
	progress.resolve_encounter(0, false)
	progress.resolve_encounter(1, true)
	_check(progress.train(&"technique", "direto_de_ruptura"), "Luta Livre usa um Khairo com técnica treinada")

	for index in player_picker.item_count:
		player_picker.select(index)
		opponent_picker.select(index)
		(campaign.get_node("%StartFreeMatch") as Button).pressed.emit()
		var fight := campaign.arena
		var player := fight.fighter
		var rival := fight.opponent
		var name := player.character_data.display_name
		_check(player.resources.max_stamina == rival.resources.max_stamina, "%s: mesma mana inicial" % name)
		_check(player.technique_loadout.size() == rival.technique_loadout.size(), "%s: mesmo número de slots" % name)
		for slot in 3:
			var p_move := player.get_technique(slot)
			var r_move := rival.get_technique(slot)
			if p_move == null or r_move == null:
				_check(p_move == r_move, "%s: mesmo slot vazio (%d)" % [name, slot + 1])
			else:
				_check(p_move.move_id == r_move.move_id and p_move.stamina_cost == r_move.stamina_cost
					and p_move.cooldown_duration > 0.0 and p_move.cooldown_duration == r_move.cooldown_duration,
					"%s: mesma técnica, custo e recarga no slot %d" % [name, slot + 1])
		var signature := player.character_data.signature_move
		if signature != null:
			_check(signature in player.technique_loadout and player.technique_loadout.size() <= 3,
				"%s: especial original acessível pelos dois controles" % name)
		if player.character_data.character_id == &"khairo":
			_check(player.get_technique(0).stamina_cost == DATA.starting_techniques[0].stamina_cost - 1.0,
				"Khairo na Luta Livre preserva o desconto de mana da técnica treinada")
		if player.character_data.character_id in [&"khairo", &"zairen"]:
			await _exercise_free_match_cooldown(fight)
		campaign._return_to_preparation()
		(campaign.get_node("%FreeMatch") as Button).pressed.emit()
		await process_frame
	campaign.queue_free()
	await process_frame

func _exercise_free_match_cooldown(fight: CombatArena) -> void:
	var player := fight.fighter
	var rival := fight.opponent
	var ai := rival.controller as AIFighterController
	var move := player.get_technique(0)
	var name := player.character_data.display_name
	ai.set_external_action(AIFighterController.Action.WAIT)
	# Isolate mana and cooldown from hits or defense costs.
	player.hurtbox.collision_layer = 0
	rival.hurtbox.collision_layer = 0
	player.hitbox.direct_target = null
	rival.hitbox.direct_target = null
	rival.position.x = player.position.x + 72.0
	var player_uses: Array[Vector2] = []
	var rival_uses: Array[Vector2] = []
	player.combat.move_started.connect(func(started: FighterMoveData) -> void:
		player_uses.append(Vector2(player.resources.current_stamina, player.combat.cooldown_remaining(started.move_id)))
	)
	rival.combat.move_started.connect(func(started: FighterMoveData) -> void:
		rival_uses.append(Vector2(rival.resources.current_stamina, rival.combat.cooldown_remaining(started.move_id)))
	)
	for _tick in 3:
		await physics_frame
	await _request_technique(ai)
	var expected := Vector2(player.resources.max_stamina - move.stamina_cost, move.cooldown_duration)
	_check(player_uses == [expected] and rival_uses == [expected],
		"%s: controle humano e IA gastam a mesma mana e iniciam a mesma recarga" % name)
	for _tick in 100:
		if not player.combat.is_attacking() and not rival.combat.is_attacking():
			break
		await physics_frame
	_check(not player.combat.is_attacking() and not rival.combat.is_attacking()
		and player.combat.cooldown_remaining(move.move_id) > 0.0
		and rival.combat.cooldown_remaining(move.move_id) > 0.0, "%s: recarga persiste após o especial" % name)
	var mana_before_retry := player.resources.current_stamina
	await _request_technique(ai)
	_check(player_uses.size() == 1 and rival_uses.size() == 1
		and player.resources.current_stamina >= mana_before_retry
		and is_equal_approx(player.resources.current_stamina, rival.resources.current_stamina),
		"%s: nenhum controle repete o especial em recarga ou paga por uma tentativa bloqueada" % name)
	var cooldown_ticks := ceili(move.cooldown_duration * Engine.physics_ticks_per_second) + 2
	var timers_match := true
	for _tick in cooldown_ticks:
		var remaining := player.combat.cooldown_remaining(move.move_id)
		timers_match = timers_match and is_equal_approx(remaining, rival.combat.cooldown_remaining(move.move_id))
		timers_match = timers_match and is_equal_approx(player.resources.current_stamina, rival.resources.current_stamina)
		if remaining <= 0.0:
			break
		await physics_frame
	_check(timers_match, "%s: regeneração de mana e relógio de recarga avançam juntos" % name)
	_check(player.combat.cooldown_remaining(move.move_id) == 0.0
		and rival.combat.cooldown_remaining(move.move_id) == 0.0
		and player.resources.current_stamina > expected.x, "%s: ambos recuperam mana e zeram a recarga" % name)
	player.resources.drain_stamina(player.resources.current_stamina)
	rival.resources.drain_stamina(rival.resources.current_stamina)
	await _request_technique(ai)
	_check(player_uses.size() == 1 and rival_uses.size() == 1, "%s: nenhum controle usa o especial sem mana" % name)
	player.resources.recover_for_practice()
	rival.resources.recover_for_practice()
	rival.position.x = player.position.x + 72.0
	ai.set_target(player)
	await _request_technique(ai)
	_check(player_uses == [expected, expected] and rival_uses == [expected, expected],
		"%s: os dois controles podem usar o especial de novo depois da recarga" % name)

	# Let the move finish so the cooldown is the only reason a second move is refused.
	for _tick in 100:
		if not player.combat.is_attacking() and not rival.combat.is_attacking():
			break
		await physics_frame
	var other := rival.get_technique(1)
	var rival_mana := rival.resources.current_stamina
	await _request_technique(ai, 1)
	_check(player.combat.current_move == player.get_technique(1) and rival_uses.size() == 2
		and rival.resources.current_stamina >= rival_mana and rival.combat.cooldown_remaining(other.move_id) == 0.0,
		"%s: IA não emenda outro especial, mas jogador ainda pode trocar de slot" % name)
	rival.position.x = player.position.x + 72.0
	ai.set_target(player)
	ai.set_external_action(AIFighterController.Action.LIGHT)
	await physics_frame
	await physics_frame
	ai.set_external_action(AIFighterController.Action.WAIT)
	_check(rival.combat.current_move == rival.character_data.light_attack,
		"%s: IA pode usar o jab enquanto os especiais recarregam" % name)
	var shared_ticks := ceili(AIFighterController.SPECIAL_INTERVAL * Engine.physics_ticks_per_second)
	var cutoff := move.cooldown_duration - AIFighterController.SPECIAL_INTERVAL
	for _tick in shared_ticks:
		if rival.combat.cooldown_remaining(move.move_id) <= cutoff - 0.02:
			break
		await physics_frame
	_check(rival.combat.cooldown_remaining(move.move_id) > 0.0 and not rival.combat.can_start(move, rival.resources),
		"%s: a recarga individual continua após o intervalo compartilhado" % name)
	rival.position.x = player.position.x + 72.0
	ai.set_target(player)
	await _request_technique(ai, 1)
	_check(rival.combat.current_move == other and rival.combat.cooldown_remaining(other.move_id) > 0.0,
		"%s: IA pode usar outro especial após o intervalo" % name)

func _request_technique(ai: AIFighterController, slot: int = 0) -> void:
	var action := StringName("technique_%d" % (slot + 1))
	Input.action_press(action)
	await physics_frame
	ai.set_external_action(AIFighterController.Action.TECHNIQUE_1 + slot)
	await physics_frame
	Input.action_release(action)
	ai.set_external_action(AIFighterController.Action.WAIT)

func _test_cutscenes() -> void:
	for encounter in DATA.encounters:
		var lines: Array[Dictionary] = CampaignCutscenesScript.pre_fight_lines(encounter, DATA.player)
		_check(not lines.is_empty(), "Cutscene pré-luta existe para %s" % encounter.encounter_id)
		if encounter.encounter_id != &"prologo":
			var has_anime_scene := false
			for entry in lines:
				if entry.get("scene_image") != null:
					has_anime_scene = true
					break
			_check(has_anime_scene, "Cena anime pré-luta configurada para %s" % encounter.encounter_id)
	var epilogue: Array[Dictionary] = CampaignCutscenesScript.post_fight_lines(DATA.encounters[5], true, DATA.player)
	_check(not epilogue.is_empty() and epilogue[0].get("scene_image") == CampaignCutscenesScript.EPILOGO_IRMAOS, "Epílogo anime configurado para a revanche")
	var cutscene_save := _save_path + ".cutscene"
	var campaign := SCENE.instantiate() as Campaign
	campaign.save_path = cutscene_save
	root.add_child(campaign)
	await process_frame
	campaign.cutscenes_enabled = true
	(campaign.get_node("%Start") as Button).pressed.emit()
	await process_frame
	await process_frame
	var overlay: Control = campaign._cutscene
	var vp_size := campaign.get_viewport().get_visible_rect().size
	_check(overlay != null and overlay.visible and campaign.arena == null, "Cutscene pré-luta abre antes do combate")
	_check(overlay.size.is_equal_approx(vp_size), "Cutscene ocupa a tela inteira")
	_check(overlay._bottom_panel.size.x >= overlay.size.x and overlay._bottom_panel.size.y >= 180.0, "Barra branca ocupa toda a largura inferior")
	_check(overlay.current_speaker_name() == "Názuri" and overlay.current_portrait() != null, "Názuri aparece falando com retrato")
	overlay.advance()
	overlay.advance()
	_check(overlay.current_speaker_name() == "Khairo" and overlay.current_portrait() != null, "Troca de fala alterna retrato para Khairo")
	overlay.skip()
	await physics_frame
	_check(not overlay.visible and campaign.arena != null, "Pular cutscene inicia a luta")
	await _win_two_rounds(campaign.arena.opponent)
	(campaign.get_node("%Continue") as Button).pressed.emit()
	await process_frame
	_check(overlay.visible and overlay.current_speaker_name() == "Khairo", "Pós-luta do prólogo inicia cutscene da virada")
	overlay.advance()
	overlay.advance()
	_check(overlay.current_speaker_name() == "Názuri" and overlay.current_text().contains("Baixou a guarda"), "Cutscene mostra a virada de Názuri após derrota dele no jogo")
	_check(overlay._backdrop.texture == CampaignCutscenesScript.VIRADA_1, "Quadro 1 estilo anime da virada aparece na tela")
	overlay.advance()
	overlay.advance()
	_check(overlay._backdrop.texture == CampaignCutscenesScript.VIRADA_2, "Quadro 2 estilo anime da virada (queda de Khairo) aparece na tela")
	overlay.skip()
	await process_frame
	_check(not overlay.visible and campaign.get_node("%Preparation").visible, "Fim da cutscene pós-luta retorna à preparação")
	campaign.queue_free()
	await process_frame
	if FileAccess.file_exists(cutscene_save):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(cutscene_save))

func campaign_save_path() -> String:
	return _save_path + ".scene"

func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error("[CAMPAIGN] " + description)
