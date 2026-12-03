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
	await _test_stage_presentations()
	await _test_policy_in_arena()
	await _test_campaign_scene()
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
				_check(low != null and low.move_id in [&"chute_baixo", &"sequencia_de_pressao", &"cruzado_curto",
					&"pressao_da_feira", &"opponent_basic_attack"], "Varkai fica entre low kicks e golpes de mão do repertório")
		fight.free()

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
	_check(campaign.get_node("%Result").visible, "A derrota mostra resultado")
	(campaign.get_node("%Continue") as Button).pressed.emit()
	_check(campaign.progress.next_encounter() == 1 and campaign.arena == null, "Resultado volta à preparação da próxima fase")
	_check(campaign._audio.active_ambience_id == &"" and campaign._audio.active_track_path.ends_with("theme_muay_thai_clash.wav"), "Voltar ao menu restaura a música escolhida pelo jogador")
	(campaign.get_node("%Start") as Button).pressed.emit()
	_check(campaign.arena.opponent.character_data.character_id == &"varkai", "A arena carrega Varkai pela ficha")
	var signature := campaign.arena.opponent.character_data.signature_move
	_check(campaign.arena.opponent.get_technique(0) == signature, "Varkai tem seu especial no primeiro atalho")
	_check(not campaign.progress.equip(0, String(signature.move_id)), "Khairo não pode equipar antes da vitória")
	campaign.arena.opponent.resources.take_raw_damage(1000.0)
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
		campaign.arena.opponent.resources.take_raw_damage(1000.0)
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
	campaign.arena.opponent.resources.take_raw_damage(1000.0)
	_check(campaign.progress.equip(2, String(coach_move.move_id)), "Vitória no sparring libera técnica equipável")
	_check(campaign.progress.save(campaign_save_path()) == OK, "Salva os especiais equipados")
	var loaded := CampaignProgress.new(DATA)
	_check(loaded.load_save(campaign_save_path()) == OK and loaded.equipped == campaign.progress.equipped, "Especiais sobrevivem ao carregamento")
	campaign.queue_free()
	await process_frame
	if FileAccess.file_exists(campaign_save_path()):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(campaign_save_path()))

const CampaignCutscenesScript := preload("res://scripts/campaign/CampaignCutscenes.gd")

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
	campaign.arena.opponent.resources.take_raw_damage(1000.0)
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
