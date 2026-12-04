class_name TrainerLesson
extends Node

signal completed(technique: FighterMoveData)

const DEFENSE := "defense"
const ATTACK_DELAY := 1.15

var _arena: CombatArena
var _coach: AIFighterController
var _technique: FighterMoveData
var _steps: Array[Dictionary] = []
var _step: int = 0
var _hits: int = 0
var _attack_timer: float
var _step_origin: float
var _step_facing: int

func start(arena: CombatArena, technique: FighterMoveData) -> void:
	_arena = arena
	_technique = technique
	_coach = arena.opponent.controller as AIFighterController
	_coach.set_external_action(AIFighterController.Action.WAIT)
	arena.fighter.resources.practice_mode = true
	arena.opponent.resources.practice_mode = true
	arena.impact_resolver.hit_connected.connect(_check_impact)
	if technique == FighterBase.CLINCH_ENTRY:
		_steps.append({"id": "start_clinch", "prompt": "Entrada e Domínio · Aproxime-se (D), agarre com I e aperte I mais rápido que o treinador", "hits": 1})
		_steps.append({"id": "reverse_clinch", "prompt": "Reversão · Espere o treinador agarrar você e vença no I para contra-atacar", "hits": 1})
		_steps.append({"id": "master_clinch", "prompt": "Maestria · Encaixe e vença 2 clinches seguidos com I", "hits": 2})
		arena.clinch.ended.connect(_check_clinch)
	elif technique != null and technique.action_kind == FighterMoveData.ActionKind.FOOTWORK:
		var verb := "Recue" if technique.step_distance < 0.0 else "Avance"
		_steps.append({"id": "step", "prompt": "%s com 7 em espaço livre" % verb, "hits": 2})
		arena.fighter.combat.move_started.connect(_track_step)
		arena.fighter.combat.move_completed.connect(_check_step)
	elif technique != null:
		_steps.append({"id": String(technique.move_id), "prompt": "%s  ·  Aproxime-se (D) e acerte com 7" % technique.display_name, "hits": 2})
	else:
		var player := arena.fighter.character_data
		_add_move(player.light_attack, "Jab  ·  Aproxime-se (D) e pressione J para usar a mão da frente")
		_add_move(player.straight_attack, "Direto  ·  Pressione K para usar a mão de trás")
		_add_move(player.hook_attack, "Cruzado  ·  Encoste no treinador e pressione L")
		_add_move(player.crouch_light_attack, "Soco agachado  ·  Segure S e pressione J")
		_add_move(player.air_light_attack, "Soco aéreo  ·  Pressione W e, no ar, pressione J")
		_add_move(player.air_heavy_attack, "Chute aéreo  ·  Pressione W e, no ar, pressione U")
		_steps.append({"id": DEFENSE, "prompt": "Defesa  ·  Segure O enquanto o treinador ataca", "hits": 1})
	_show_prompt()

func _add_move(move: FighterMoveData, prompt: String) -> void:
	if move != null:
		_steps.append({"id": String(move.move_id), "prompt": prompt, "hits": 1})

func _physics_process(delta: float) -> void:
	if _steps.is_empty() or _step >= _steps.size():
		return
	if _steps[_step]["id"] == "reverse_clinch":
		var pair := _arena.clinch
		var coach := _arena.opponent
		if pair.holder == coach and pair.elapsed >= 1.0 and pair.holder_presses == 0:
			pair.register_press(coach)
		elif pair.can_attempt() and coach.fsm.current_state == FighterFSM.State.NEUTRAL:
			if pair.can_grab(coach, _arena.fighter):
				_coach.set_external_action(AIFighterController.Action.WAIT)
				coach.combat.try_start(FighterBase.CLINCH_ENTRY, coach.resources)
			else:
				_coach.set_external_action(AIFighterController.Action.ADVANCE)
		return
	if _steps[_step]["id"] != DEFENSE:
		return
	var player := _arena.fighter
	var coach := _arena.opponent
	if absf(player.position.x - coach.position.x) > coach.get_move_reach(coach.character_data.light_attack) - 2.0:
		_coach.set_external_action(AIFighterController.Action.ADVANCE)
		_attack_timer = ATTACK_DELAY
		return
	if coach.combat.is_attacking():
		return
	_attack_timer -= delta
	if _attack_timer <= 0.0:
		_coach.set_external_action(AIFighterController.Action.LIGHT)
		_attack_timer = ATTACK_DELAY
	else:
		_coach.set_external_action(AIFighterController.Action.WAIT)

func _check_impact(attacker: FighterBase, defender: FighterBase, result: StringName) -> void:
	if _step >= _steps.size():
		return
	var current := _steps[_step]
	if current["id"] == DEFENSE:
		if attacker != _arena.opponent or defender != _arena.fighter or result not in [&"blocked", &"parry"]:
			return
	else:
		var move := attacker.combat.current_move
		if attacker != _arena.fighter or defender != _arena.opponent or result != &"hit":
			return
		if move == null or String(move.move_id) != current["id"]:
			return
	_record_success()

func _check_clinch(reason: StringName, starter: FighterBase, winner: FighterBase) -> void:
	if _step >= _steps.size() or reason != &"knee" or winner != _arena.fighter:
		return
	var current_id: String = _steps[_step]["id"]
	if current_id == "master_clinch":
		_record_success()
		return
	var exercise := "start_clinch" if starter == _arena.fighter else "reverse_clinch"
	if current_id == exercise:
		_record_success()

func _track_step(move: FighterMoveData) -> void:
	if move.move_id == _technique.move_id:
		_step_origin = _arena.fighter.position.x
		_step_facing = _arena.fighter.facing

func _check_step(move: FighterMoveData) -> void:
	var travel := (_arena.fighter.position.x - _step_origin) * _step_facing * signf(_technique.step_distance)
	if _step < _steps.size() and move.move_id == _technique.move_id and travel >= absf(_technique.step_distance) * 0.8:
		_record_success()

func _record_success() -> void:
	var current := _steps[_step]
	_hits += 1
	if _hits >= int(current["hits"]):
		_step += 1
		_hits = 0
		_arena.fighter.resources.recover_for_practice()
		_arena.opponent.resources.recover_for_practice()
		_attack_timer = ATTACK_DELAY
		if _step == _steps.size():
			set_physics_process(false)
			completed.emit(_technique)
			return
	_show_prompt()

func _show_prompt() -> void:
	var drill := _steps[_step]
	if _technique == null:
		_arena.hud.show_lesson("%d/%d  ·  %s" % [_step + 1, _steps.size(), drill["prompt"]])
	elif _technique == FighterBase.CLINCH_ENTRY:
		var suffix := " (%d/%d)" % [_hits, drill["hits"]] if int(drill["hits"]) > 1 else ""
		_arena.hud.show_lesson("%d/%d  ·  %s%s" % [_step + 1, _steps.size(), drill["prompt"], suffix])
	else:
		_arena.hud.show_lesson("%s (%d/%d)" % [drill["prompt"], _hits, drill["hits"]])
