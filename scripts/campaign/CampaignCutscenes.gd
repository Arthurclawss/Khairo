class_name CampaignCutscenes
extends RefCounted

const VIRADA_1: Texture2D = preload("res://art/cutscenes/prologo_virada_1.jpg")
const VIRADA_2: Texture2D = preload("res://art/cutscenes/prologo_virada_2.jpg")
const FASE2_VARKAI: Texture2D = preload("res://art/cutscenes/fase2_varkai.jpg")
const FASE3_TAZUME: Texture2D = preload("res://art/cutscenes/fase3_tazume.jpg")
const FASE4_ZAIREN: Texture2D = preload("res://art/cutscenes/fase4_zairen.jpg")
const FASE5_ODRAK: Texture2D = preload("res://art/cutscenes/fase5_odrak.jpg")
const FASE6_REVANCHE: Texture2D = preload("res://art/cutscenes/fase6_revanche.jpg")
const EPILOGO_IRMAOS: Texture2D = preload("res://art/cutscenes/epilogo_irmaos.jpg")

static func pre_fight_lines(encounter: CampaignEncounter, player: FighterCharacterData) -> Array[Dictionary]:
	if encounter == null:
		return []
	var rival := encounter.rival
	var player_name := player.display_name if player != null else "Khairo"
	var rival_name := rival.display_name if rival != null else "Oponente"
	match encounter.encounter_id:
		&"prologo":
			return [
				_line(rival_name, rival, "Aperta bem essas bandagens, %s. Antes de pisar no torneio, você precisa passar por quem conhece cada falha sua." % player_name),
				_line(player_name, player, "Eu treinei até o limite, %s. Não quero só carregar o nome da nossa academia — quero merecer ele." % rival_name),
				_line(rival_name, rival, "Força bruta quebra saco de pancada, mas o ringue cobra leitura. Mostra seu ritmo e não deixa brecha na guarda."),
			]
		&"primeiro_duelo":
			return [
				_line(rival_name, rival, "Essa guarda alta, esse jeito de girar o ombro... Você é o irmão mais novo do Názuri, não é?"),
				_line(player_name, player, "Sou Khairo. Aprendi tudo com ele, mas hoje quem sobe nessa lona sou eu."),
				_line(rival_name, rival, "Lutadores de academia sempre acham que técnica bonita vence briga de verdade. Na rua, a pressão engole quem hesita!", &"turnaround", FASE2_VARKAI),
				_line(player_name, player, "Então vem testar se a sua pressão atravessa a minha guarda!"),
			]
		&"segundo_duelo":
			return [
				_line(rival_name, rival, "Estudei cada passo seu desde a feira. Você acelera demais o quadril quando decide encurtar a distância."),
				_line(player_name, player, "Se você já decorou meu ritmo, vai ter que reagir quando eu mudar o tempo no meio do caminho."),
				_line(rival_name, rival, "Coragem não vence matemática de alcance, Khairo. A cada passo que você der, já vai haver um chute esperando na sua linha.", &"turnaround", FASE3_TAZUME),
				_line(player_name, player, "Nenhuma leitura é perfeita quando o combate esquenta. Vamos ver quem quebra primeiro!"),
			]
		&"semifinal":
			return [
				_line(rival_name, rival, "Escuta essa arquibancada rugindo... Os promotores só falam de uma coisa: o irmão caçula tentando chegar até o Názuri."),
				_line(player_name, player, "Não me importo com o roteiro que eles estão vendendo. Cada cicatriz até aqui foi real."),
				_line(rival_name, rival, "Falar é fácil sob os holofotes da Arena Neon. Quero ver se o seu espírito aguenta quando o mundo inteiro estiver olhando!", &"turnaround", FASE4_ZAIREN),
				_line(player_name, player, "Pode acender todas as luzes. Eu não luto para a plateia — eu luto para superar a mim mesmo."),
			]
		&"final":
			return [
				_line(rival_name, rival, "Vi dezenas de garotos velozes subirem aqui cheios de promessas. Todos caíram quando sentiram o peso real de uma final."),
				_line(player_name, player, "Eu senti o gosto da lona logo no primeiro dia, Odrak. Desde então, aprendi a transformar cada golpe defendido em contra-ataque."),
				_line(rival_name, rival, "Palavras bonitas não seguram uma muralha! Se quer enfrentar o seu irmão como igual, prove que consegue me derrubar primeiro!", &"turnaround", FASE5_ODRAK),
				_line(player_name, player, "Não importa o tamanho da muralha — eu vou atravessar até o centro desse ringue!"),
			]
		&"revanche":
			return [
				_line(rival_name, rival, "Sem câmeras, sem locutor, sem torcida. Só nós dois, o cheiro de lona velha e o mesmo ringue onde tudo começou."),
				_line(player_name, player, "Da última vez eu comemorei antes do gongo e você me mostrou o quanto eu ainda era ingênuo."),
				_line(rival_name, rival, "E hoje você voltou como o campeão do torneio. Não espera facilidade, %s — hoje eu vou lutar como um irmão que respeita um igual." % player_name, &"turnaround", FASE6_REVANCHE),
				_line(player_name, player, "É tudo o que eu sempre quis, Názuri. Sem segurar nada — vamos lutar de verdade!"),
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
			_line(rival_name, rival, "Baixou a guarda cedo demais, irmãozinho.", &"turnaround", VIRADA_1),
			_line(rival_name, rival, "No torneio, ninguém perdoa quem comemora antes do gongo!", &"turnaround", VIRADA_2),
			_line(player_name, player, "Droga... você virou a luta no último instante. Eu ainda não estou pronto para te vencer de verdade."),
			_line(rival_name, rival, "Na história, essa derrota fica marcada. Vai para o torneio, evolui suas técnicas e conquista a sua revanche."),
		]
	if encounter.encounter_id == &"revanche" and won:
		return [
			_line(rival_name, rival, "Dessa vez não teve brecha nenhuma. Cada passo, cada bloqueio... você realmente me superou dentro do ringue, %s." % player_name, &"", EPILOGO_IRMAOS),
			_line(player_name, player, "Só cheguei até aqui porque você não facilitou lá no primeiro dia, irmão. Aquela queda me ensinou a nunca parar de evoluir.", &"", EPILOGO_IRMAOS),
			_line(rival_name, rival, "O ringue agora é seu, campeão. Descansa hoje... porque amanhã às seis da manhã o treino começa de novo!", &"", EPILOGO_IRMAOS),
		]
	return []

static func _line(speaker_name: String, character: FighterCharacterData, text: String, cue: StringName = &"", scene_image: Texture2D = null) -> Dictionary:
	return {
		"name": speaker_name,
		"character": character,
		"text": text,
		"cue": cue,
		"scene_image": scene_image,
	}
