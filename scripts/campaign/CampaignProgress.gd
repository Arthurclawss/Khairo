class_name CampaignProgress
extends RefCounted

const SAVE_PATH := "user://campaign.json"
const SAVE_VERSION := 2
const XP_PER_LEVEL := 100
const STAT_PER_POINT := 5.0

const BASE_KHAIRO_SPECIAL := preload("res://data/moves/joelhada_de_pressao.tres")
const SIDE_KICK_MOVE := preload("res://data/moves/side_kick.tres")

var campaign: CampaignData
var equipped := PackedStringArray(["", "", ""])
var selected_special: String = ""
var health_upgrades: int = 0
var stamina_upgrades: int = 0
var technique_upgrades: Dictionary[String, int] = {}
var _cleared := PackedStringArray()
var trainer_defeated := false
var first_training_completed := false
var _learned := PackedStringArray()

func _init(data: CampaignData) -> void:
	campaign = data
	for slot in mini(campaign.starting_techniques.size(), slot_count()):
		equipped[slot] = String(campaign.starting_techniques[slot].move_id)

func next_encounter() -> int:
	for index in campaign.encounters.size():
		if String(campaign.encounters[index].encounter_id) not in _cleared:
			return index
	return -1

func is_cleared(index: int) -> bool:
	if index < 0 or index >= campaign.encounters.size():
		return false
	return String(campaign.encounters[index].encounter_id) in _cleared

func reset(path: String = SAVE_PATH) -> void:
	_cleared.clear()
	trainer_defeated = false
	first_training_completed = false
	_learned.clear()
	health_upgrades = 0
	stamina_upgrades = 0
	technique_upgrades.clear()
	selected_special = String(BASE_KHAIRO_SPECIAL.move_id)
	equipped = PackedStringArray(["", "", ""])
	for slot in mini(campaign.starting_techniques.size(), slot_count()):
		equipped[slot] = String(campaign.starting_techniques[slot].move_id)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func available_specials() -> Array[FighterMoveData]:
	var specials: Array[FighterMoveData] = [BASE_KHAIRO_SPECIAL]
	if campaign != null:
		for encounter in campaign.encounters:
			if String(encounter.encounter_id) in _cleared and encounter.rival != null and encounter.rival.signature_move != null:
				if not specials.has(encounter.rival.signature_move):
					specials.append(encounter.rival.signature_move)
	return specials

func active_special() -> FighterMoveData:
	var list := available_specials()
	for move in list:
		if String(move.move_id) == selected_special:
			return move
	return list[0] if not list.is_empty() else BASE_KHAIRO_SPECIAL

func set_special(move_id: String) -> bool:
	for move in available_specials():
		if String(move.move_id) == move_id:
			selected_special = move_id
			return true
	return false

func resolve_encounter(index: int, player_won: bool) -> bool:
	if index < 0 or index != next_encounter():
		return false
	var encounter := campaign.encounters[index]
	if not player_won and not encounter.allow_defeat:
		return false
	_cleared.append(String(encounter.encounter_id))
	return true

func level() -> int:
	var result := 1
	for encounter in campaign.encounters:
		if encounter.grants_level and String(encounter.encounter_id) in _cleared:
			result += 1
	return result

func slot_count() -> int:
	return 3 if level() >= 4 else 2

func available_points() -> int:
	var spent := health_upgrades + stamina_upgrades
	for points: int in technique_upgrades.values():
		spent += points
	return level() - 1 - spent

func known_techniques() -> Array[FighterMoveData]:
	var moves := campaign.starting_techniques.duplicate()
	for encounter in campaign.encounters:
		var signature := encounter.rival.signature_move
		if not encounter.allow_defeat:
			if String(encounter.encounter_id) in _cleared and signature != null and not moves.has(signature):
				moves.append(signature)
	if trainer_defeated and campaign.trainer.signature_move != null:
		moves.append(campaign.trainer.signature_move)
	if first_training_completed and not moves.has(SIDE_KICK_MOVE):
		moves.append(SIDE_KICK_MOVE)
	for move in reward_techniques():
		if String(move.move_id) in _learned:
			moves.append(move)
	return moves

func complete_first_training() -> bool:
	if first_training_completed:
		return false
	first_training_completed = true
	var id := String(SIDE_KICK_MOVE.move_id)
	if id not in equipped:
		var empty := equipped.find("")
		if empty >= 0:
			equipped[empty] = id
	return true

func reward_techniques() -> Array[FighterMoveData]:
	var moves: Array[FighterMoveData] = []
	for encounter in campaign.encounters:
		if String(encounter.encounter_id) not in _cleared:
			continue
		if encounter.reward != null:
			moves.append(encounter.reward)
		moves.append_array(encounter.extra_lessons)
	return moves

func learn_technique(move_id: String) -> bool:
	if _get_known_move(move_id) != null:
		return false
	for move in reward_techniques():
		if String(move.move_id) == move_id:
			_learned.append(move_id)
			return true
	return false

func equip(slot: int, move_id: String) -> bool:
	if slot < 0 or slot >= slot_count():
		return false
	if not move_id.is_empty() and _get_known_move(move_id) == null:
		return false
	if equipped[slot] == move_id:
		return false
	if not move_id.is_empty():
		var previous_slot := equipped.find(move_id)
		if previous_slot >= 0:
			equipped[previous_slot] = ""
	equipped[slot] = move_id
	return true

func train(kind: StringName, move_id: String = "") -> bool:
	if available_points() <= 0:
		return false
	match kind:
		&"health":
			health_upgrades += 1
		&"stamina":
			stamina_upgrades += 1
		&"technique":
			var move := _get_known_move(move_id)
			var trained := technique_upgrades.get(move_id, 0) as int
			if move == null or move_id not in equipped or move.stamina_cost - trained <= 1.0:
				return false
			technique_upgrades[move_id] = trained + 1
		_:
			return false
	return true

func player_for_bout() -> FighterCharacterData:
	var player := campaign.player.duplicate() as FighterCharacterData
	var lvl_bonus := maxi(0, level() - 1)
	player.max_health += STAT_PER_POINT * health_upgrades
	player.max_stamina += STAT_PER_POINT * stamina_upgrades
	player.power_multiplier += 0.03 * float(lvl_bonus)
	player.movement_speed += 2.5 * float(lvl_bonus)
	player.stamina_recovery_rate += 0.5 * float(lvl_bonus)
	player.clinch_power += 0.02 * float(lvl_bonus)
	if campaign.basic_jab != null:
		player.light_attack = campaign.basic_jab
	player.signature_move = active_special()
	return player

func loadout_for_bout() -> Array[FighterMoveData]:
	var moves: Array[FighterMoveData] = []
	for slot in slot_count():
		var id := equipped[slot]
		var move := _get_known_move(id)
		if move != null and (move.cooldown_duration <= 0.0 or technique_upgrades.has(id)):
			move = move.duplicate() as FighterMoveData
			if move.cooldown_duration <= 0.0:
				move.cooldown_duration = campaign.default_technique_cooldown
			if technique_upgrades.has(id):
				move.stamina_cost = maxf(1.0, move.stamina_cost - technique_upgrades[id])
		moves.append(move)
	return moves

func save(path: String = SAVE_PATH) -> Error:
	var pending_path := path + ".tmp"
	var file := FileAccess.open(pending_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify({
		"version": SAVE_VERSION,
		"cleared": Array(_cleared),
		"equipped": Array(equipped),
		"learned": Array(_learned),
		"trainer_defeated": trainer_defeated,
		"first_training_completed": first_training_completed,
		"selected_special": selected_special,
		"health_upgrades": health_upgrades,
		"stamina_upgrades": stamina_upgrades,
		"technique_upgrades": technique_upgrades,
	}))
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK:
		return write_error
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(pending_path), ProjectSettings.globalize_path(path))

func load_save(path: String = SAVE_PATH) -> Error:
	if not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return FileAccess.get_open_error()
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		return ERR_FILE_CORRUPT
	var version: Variant = parsed.get("version")
	if version != 1 and version != SAVE_VERSION:
		return ERR_FILE_CORRUPT
	var cleared: Variant = parsed.get("cleared")
	var saved_loadout: Variant = parsed.get("equipped")
	var saved_upgrades: Variant = parsed.get("technique_upgrades")
	var saved_learned: Variant = parsed.get("learned", [])
	if not cleared is Array or not saved_loadout is Array or not saved_upgrades is Dictionary or not saved_learned is Array:
		return ERR_FILE_CORRUPT

	_cleared.clear()
	for encounter in campaign.encounters:
		var id := String(encounter.encounter_id)
		if id not in cleared:
			break
		_cleared.append(id)
	trainer_defeated = parsed.get("trainer_defeated", false) == true
	first_training_completed = parsed.get("first_training_completed", false) == true
	_learned.clear()
	for move in reward_techniques():
		var id := String(move.move_id)
		# A versão anterior ensinava as recompensas no momento da vitória.
		var legacy_reward := campaign.encounters.any(func(e: CampaignEncounter) -> bool: return e.reward == move)
		if (version == 1 and legacy_reward) or id in saved_learned:
			_learned.append(id)
	health_upgrades = _saved_points(parsed.get("health_upgrades"), level() - 1)
	stamina_upgrades = _saved_points(parsed.get("stamina_upgrades"), level() - 1 - health_upgrades)
	technique_upgrades.clear()
	for move in known_techniques():
		var id := String(move.move_id)
		var max_reduction := maxi(0, ceili(move.stamina_cost - 1.0))
		var points := _saved_points(saved_upgrades.get(id), mini(available_points(), max_reduction))
		if points > 0:
			technique_upgrades[id] = points
	equipped.fill("")
	for slot in mini(slot_count(), saved_loadout.size()):
		if saved_loadout[slot] is String and saved_loadout[slot] not in equipped:
			equip(slot, saved_loadout[slot])
	var saved_special: Variant = parsed.get("selected_special", "")
	if saved_special is String and not (saved_special as String).is_empty():
		set_special(saved_special)
	return OK

func _saved_points(value: Variant, maximum: int) -> int:
	if not value is int and not value is float:
		return 0
	return int(clampf(float(value), 0.0, maximum)) if is_finite(float(value)) else 0

func _get_known_move(move_id: String) -> FighterMoveData:
	for move in known_techniques():
		if String(move.move_id) == move_id:
			return move
	return null
