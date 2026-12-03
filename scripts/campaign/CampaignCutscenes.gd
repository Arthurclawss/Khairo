class_name CampaignCutscenes
extends RefCounted

static func pre_fight_lines(encounter: CampaignEncounter, player: FighterCharacterData) -> Array[Dictionary]:
	if encounter == null:
		return []
	var rival := encounter.rival
	var player_name := player.display_name if player != null else "Khairo"
	var rival_name := rival.display_name if rival != null else "Oponente"
	match encounter.encounter_id:
		&"prologo":
			return [
				_line(rival_name, rival, "Segura firme essas bandagens, %s. Hoje é o último treino antes do torneio começar." % player_name),
				_line(player_name, player, "Eu treinei todo dia para isso, %s. Quero mostrar que já consigo acompanhar seu ritmo." % rival_name),
				_line(rival_name, rival, "Ritmo não é só bater forte. Mostra sua guarda, lê meus passos e não deixa abertura."),
			]
		&"primeiro_duelo":
			return [
				_line(rival_name, rival, "Essa postura alta... já vi isso antes. Você é o irmão mais novo do Názuri, né?"),
				_line(player_name, player, "Sou Khairo. Aprendi com ele, mas vim construir o meu próprio nome no ringue."),
				_line(rival_name, rival, "Ótimo! Então vamos ver se você aguenta pressão de verdade quando o gongo tocar."),
			]
		&"segundo_duelo":
			return [
				_line(rival_name, rival, "Anotei cada luta sua até aqui. Você gosta de encurtar rápido para buscar o corpo a corpo."),
				_line(player_name, player, "Se você já estudou meu jogo, então sabe que eu não recuo fácil."),
				_line(rival_name, rival, "É exatamente por isso que não vou te deixar chegar perto. Vamos testar sua paciência à distância."),
			]
		&"semifinal":
			return [
				_line(rival_name, rival, "Arena lotada, luzes em cima de nós... Todo mundo quer ver até onde vai o garoto da academia dos irmãos."),
				_line(player_name, player, "Cheguei na semifinal por mérito próprio. Não vou deixar ninguém atravessar meu caminho agora."),
				_line(rival_name, rival, "Gosto dessa confiança. Só toma cuidado: aqui em cima, um erro custa a final inteira."),
			]
		&"final":
			return [
				_line(rival_name, rival, "Muitos técnicos passaram por mim tentando vencer na velocidade. Todos caíram quando o peso dos meus golpes entrou."),
				_line(player_name, player, "Eu não vim só para sobreviver aos rounds. Cada treino com o meu irmão e com o Treinador foi para este momento."),
				_line(rival_name, rival, "Então pisa no centro do ringue e prova que merece a revanche contra o Názuri."),
			]
		&"revanche":
			return [
				_line(rival_name, rival, "As luzes do estádio já apagaram, %s. Sem câmeras, sem torcida — só nós dois na nossa academia." % player_name),
				_line(player_name, player, "Da última vez você virou a luta quando eu achei que tinha vencido. Hoje eu não vou deixar brecha."),
				_line(rival_name, rival, "É isso que eu queria ouvir, irmão. Pega as luvas e vem com tudo!"),
			]
		_:
			if encounter.introduction.is_empty():
				return []
			return [_line(rival_name, rival, encounter.introduction)]

static func post_fight_lines(encounter: CampaignEncounter, won: bool, player: FighterCharacterData) -> Array[Dictionary]:
	if encounter == null:
		return []
	var rival := encounter.rival
	var player_name := player.display_name if player != null else "Khairo"
	var rival_name := rival.display_name if rival != null else "Oponente"
	if encounter.encounter_id == &"prologo":
		return [
			_line(player_name, player, "Consegui! Acertei a sequência final... acho que fechei a luta!"),
			_line(rival_name, rival, "Baixou a guarda cedo demais, irmãozinho.", &"turnaround"),
			_line(rival_name, rival, "Em um piscar de olhos eu giro o quadril, aplico uma rasteira limpa e coloco você na lona. No torneio, ninguém perdoa quem comemora antes do gongo!", &"turnaround"),
			_line(player_name, player, "Droga... você virou a luta no último instante. Eu ainda não estou pronto para te vencer de verdade."),
			_line(rival_name, rival, "Na história, essa derrota fica marcada. Vai para o torneio, evolui suas técnicas e conquista a sua revanche."),
		]
	if encounter.encounter_id == &"revanche" and won:
		return [
			_line(rival_name, rival, "Dessa vez não teve brecha nenhuma. Você realmente me superou dentro do ringue, %s." % player_name),
			_line(player_name, player, "Só cheguei até aqui porque você não facilitou lá no primeiro dia, irmão."),
			_line(rival_name, rival, "O ringue agora é seu, campeão. Mas amanhã o treino continua!"),
		]
	return []

static func _line(speaker_name: String, character: FighterCharacterData, text: String, cue: StringName = &"") -> Dictionary:
	return {
		"name": speaker_name,
		"character": character,
		"text": text,
		"cue": cue,
	}
