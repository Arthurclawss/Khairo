extends SceneTree

const PREFIX := "BRISKET "
const ENCOUNTER_INDEX := {"V": 1, "T": 2, "N": 3, "O": 4, "Z": 5}
const CAMPAIGN: CampaignData = preload("res://data/campaign/khairo_campaign.tres")
const AI_CONTROLLER: PackedScene = preload("res://scenes/controllers/AIController.tscn")
const MAX_SECONDS := 42.0

var _arena: CombatArena
var _learner: AIFighterController
var _winner: FighterBase
var _frames: int
var _step_frames: int
var _episode: int

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	print(PREFIX + JSON.stringify({"ready": true, "version": AIFighterController.POLICY_VERSION}))
	while true:
		var command := OS.read_buffer_from_stdin(1).get_string_from_ascii()
		if command.is_empty() or command == "q":
			break
		if command in ["\r", "\n"]:
			continue
		if command.to_upper() in ENCOUNTER_INDEX:
			await _reset(command)
			_emit_state(0.0, 0.0)
		elif command.is_valid_int() and _arena != null:
			await _step(command.to_int())
		else:
			print(PREFIX + JSON.stringify({"error": "Comando inválido ou arena não inicializada."}))
	quit()

func _reset(command: String) -> void:
	if _arena != null:
		root.remove_child(_arena)
		_arena.queue_free()
		await process_frame
	_episode += 1
	_frames = 0
	_winner = null
	var encounter_index := ENCOUNTER_INDEX[command.to_upper()] as int
	var encounter := CAMPAIGN.encounters[encounter_index]
	var use_shared_moves := command == command.to_lower()
	var preparation := CampaignProgress.new(CAMPAIGN)
	if not use_shared_moves:
		_prepare_sparring(preparation, encounter_index)
	var player := preparation.player_for_bout()
	var rival := encounter.rival.duplicate() as FighterCharacterData
	var learner_profile := rival.ai_profile.duplicate() as RivalAIProfile
	learner_profile.policy = null
	rival.ai_profile = learner_profile
	if use_shared_moves:
		var shared := CAMPAIGN.encounters[1].rival
		rival.body_size = shared.body_size
		rival.light_attack = shared.light_attack
		rival.heavy_attack = shared.heavy_attack
		rival.technique = null
		rival.movement_speed = shared.movement_speed
		learner_profile.reaction_delay = 0.30
		learner_profile.decision_interval = 0.20
	var sparring := CAMPAIGN.encounters[1 + (_episode % 5)].rival.ai_profile
	player.ai_profile = sparring.duplicate() as RivalAIProfile
	player.ai_profile.policy = null
	_arena = CAMPAIGN.default_arena.instantiate() as CombatArena
	_arena.log_combat = false
	_arena.configure_match(player, rival, preparation.loadout_for_bout())
	var player_node := _arena.get_node("Fighter") as FighterBase
	var rival_node := _arena.get_node("Opponent") as FighterBase
	player_node.controller_scene = AI_CONTROLLER
	var separation := 100.0 + float(_episode % 5) * 48.0
	player_node.position.x = 576.0 - separation
	rival_node.position.x = 576.0 + separation
	_arena.bout_finished.connect(func(winner: FighterBase) -> void: _winner = winner)
	root.add_child(_arena)
	_learner = _arena.opponent.controller as AIFighterController
	_learner.set_external_action(AIFighterController.Action.WAIT)
	_step_frames = maxi(1, roundi(learner_profile.decision_interval * Engine.physics_ticks_per_second))
	await physics_frame

func _prepare_sparring(preparation: CampaignProgress, encounter_index: int) -> void:
	for previous in encounter_index:
		preparation.resolve_encounter(previous, true)
	for move in preparation.reward_techniques():
		preparation.learn_technique(String(move.move_id))
	var known := preparation.known_techniques()
	for slot in preparation.slot_count():
		var move := known[(_episode + slot) % known.size()]
		preparation.equip(slot, String(move.move_id))
	for point in preparation.available_points():
		var style := (_episode + point) % 3
		if style == 2:
			preparation.train(&"technique", preparation.equipped[0])
		else:
			preparation.train(&"health" if style == 0 else &"stamina")

func _step(action: int) -> void:
	if _is_finished():
		_emit_state(0.0, 0.0)
		return
	var player_before := _arena.fighter.resources.current_health
	var rival_before := _arena.opponent.resources.current_health
	_learner.set_external_action(action)
	for _frame in _step_frames:
		await physics_frame
		_frames += 1
		if _is_finished():
			break
	_emit_state(
		(player_before - _arena.fighter.resources.current_health) / _arena.fighter.resources.max_health,
		(rival_before - _arena.opponent.resources.current_health) / _arena.opponent.resources.max_health
	)

func _is_finished() -> bool:
	return _winner != null or _frames >= MAX_SECONDS * Engine.physics_ticks_per_second

func _emit_state(damage_dealt: float, damage_taken: float) -> void:
	var data := _learner.get_policy_state()
	# O protocolo JSON usa arrays comuns para manter compatibilidade com Python.
	data["observation"] = Array(data["observation"])
	data["legal_actions"] = Array(data["legal_actions"])
	data["damage_dealt"] = damage_dealt
	data["damage_taken"] = damage_taken
	data["done"] = _is_finished()
	data["outcome"] = 0 if _winner == null else (1 if _winner == _arena.opponent else -1)
	print(PREFIX + JSON.stringify(data))
