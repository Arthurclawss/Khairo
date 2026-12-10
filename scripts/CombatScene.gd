class_name CombatArena
extends Node2D

## A arena organiza os participantes e as regras globais.
## Ela não acessa caminhos internos dos lutadores.

@onready var fighter: FighterBase = $Fighter
@onready var opponent: FighterBase = $Opponent
@onready var impact_resolver: ImpactResolver = $ImpactResolver
@onready var hud: CombatHUD = $UI

signal bout_finished(winner: FighterBase)

const ROUNDS_TO_WIN := 2
const ROUND_BREAK := 1.35
const ROUND_INTRO := 0.85

const ARENA_SIZE := Vector2(1152.0, 648.0)
const ARENA_BOUNDS := Vector2(80.0, 1072.0)
const CAMERA_ZOOM_CLOSE := 1.24
const CAMERA_ZOOM_WIDE := 1.12

var log_combat: bool = true
var best_of_three: bool = false
var round_number: int = 1
var player_rounds: int = 0
var opponent_rounds: int = 0

const CombatSFXScript := preload("res://scripts/audio/CombatSFX.gd")
const PLAYER_CONTROLLER_SCENE := preload("res://scenes/controllers/PlayerController.tscn")
var _fight_over: bool = false
var _two_player_mode: bool = false
var _round_break_remaining: float = 0.0
var _round_intro_remaining: float = 0.0
var _camera: Camera2D
var _sfx: Node
var clinch := FighterClinch.new()

func set_backdrop(texture: Texture2D) -> void:
	var backdrop := $StageBackdrop as Sprite2D
	backdrop.texture = texture
	backdrop.scale = Vector2(1152, 648) / texture.get_size()
	$StageProps.hide()

const MUAY_THAI_MOVES: Array[FighterMoveData] = [
	preload("res://data/moves/direto_basico.tres"),
	preload("res://data/moves/cruzado_basico.tres"),
	preload("res://data/moves/teep_de_contencao.tres"),
	preload("res://data/moves/circular_ao_corpo.tres"),
	preload("res://data/moves/chute_baixo.tres"),
	preload("res://data/moves/chute_de_interceptacao.tres"),
	preload("res://data/moves/cotovelada_horizontal.tres"),
	preload("res://data/moves/cotovelada_ascendente.tres"),
	preload("res://data/moves/joelhada_de_entrada.tres"),
	preload("res://data/moves/joelhada_ao_tronco.tres"),
	preload("res://data/moves/sequencia_de_pressao.tres"),
	preload("res://data/moves/direto_de_interceptacao.tres"),
	preload("res://data/moves/avanco_de_pressao.tres"),
	preload("res://data/moves/retirada_curta.tres"),
	preload("res://data/moves/direto_de_ruptura.tres"),
	preload("res://data/moves/cruzado_curto.tres"),
	preload("res://data/moves/cotovelo_de_entrada.tres"),
	preload("res://data/moves/joelhada_de_pressao.tres"),
	preload("res://data/moves/teep_traseiro.tres"),
	preload("res://data/moves/side_kick.tres"),
	preload("res://data/moves/contra_golpe.tres"),
]

func _complete_repertoire(fighter: FighterBase) -> void:
	# Cada lutador usa seu arsenal próprio (até 3 técnicas diretas nas teclas 1, 2 e 3).
	var sig := fighter.character_data.signature_move
	if sig == null or fighter.technique_loadout.has(sig):
		return
	if fighter == $Opponent:
		fighter.technique_loadout.push_front(sig)
	elif fighter.character_data.character_id != &"khairo":
		fighter.technique_loadout.append(sig)

func configure_match(
	player_data: FighterCharacterData,
	rival_data: FighterCharacterData,
	loadout: Array[FighterMoveData],
	rival_scale: float = 1.55,
	player_scale: float = 2.35,
	rival_loadout: Array[FighterMoveData] = [],
	player_two: bool = false
) -> void:
	_two_player_mode = player_two
	var player := $Fighter as FighterBase
	var rival := $Opponent as FighterBase
	if player_two:
		rival.controller_scene = PLAYER_CONTROLLER_SCENE
	player.character_data = player_data
	player.technique_loadout.clear()
	if not loadout.is_empty():
		player.technique_loadout.append_array(loadout)
	elif player_data.character_id != &"khairo":
		if player_data.technique != null:
			player.technique_loadout.append(player_data.technique)
		player.technique_loadout.append_array(player_data.rival_techniques)
	player.visual_scale = player_scale
	rival.character_data = rival_data
	rival.technique_loadout.clear()
	if not rival_loadout.is_empty():
		rival.technique_loadout.append_array(rival_loadout)
	else:
		if rival_data.technique != null:
			rival.technique_loadout.append(rival_data.technique)
		rival.technique_loadout.append_array(rival_data.rival_techniques)
		_complete_repertoire(rival)
	_complete_repertoire(player)
	rival.visual_scale = rival_scale
	player.combat_bounds = ARENA_BOUNDS
	rival.combat_bounds = ARENA_BOUNDS

func _ready() -> void:
	add_child(clinch)
	if not fighter.has_combat_bounds():
		fighter.combat_bounds = ARENA_BOUNDS
	if not opponent.has_combat_bounds():
		opponent.combat_bounds = ARENA_BOUNDS
	_setup_camera()
	fighter.clinch = clinch
	opponent.clinch = clinch
	fighter.set_opponent(opponent)
	opponent.set_opponent(fighter)
	fighter.attack_connected.connect(_on_attack_connected)
	opponent.attack_connected.connect(_on_attack_connected)
	fighter.defeated.connect(_on_fighter_defeated)
	opponent.defeated.connect(_on_fighter_defeated)
	_sfx = CombatSFXScript.new()
	add_child(_sfx)
	_sfx.bind_fighter(fighter)
	_sfx.bind_fighter(opponent)
	hud.kick_pressed.connect(fighter.request_heavy_attack)
	hud.punch_pressed.connect(fighter.request_button_attack)
	hud.setup(fighter.resources, opponent.resources)
	hud.set_fighters(fighter.character_data.display_name, opponent.character_data.display_name)
	hud.set_clinch_fighter(fighter)
	if _two_player_mode:
		if opponent.controller is PlayerFighterController:
			(opponent.controller as PlayerFighterController).configure_player_two()
		hud.set_two_player_mode(true)
	if best_of_three:
		hud.set_round_score(round_number, player_rounds, opponent_rounds)

func _physics_process(delta: float) -> void:
	if _round_break_remaining > 0.0:
		_round_break_remaining -= delta
		if _round_break_remaining <= 0.0:
			_start_next_round()
	elif _round_intro_remaining > 0.0:
		_round_intro_remaining -= delta
		if _round_intro_remaining <= 0.0:
			hud.result_label.hide()
			fighter.input_enabled = true
			opponent.input_enabled = true

func _start_next_round() -> void:
	_round_intro_remaining = ROUND_INTRO
	round_number += 1
	clinch.reset_for_round()
	fighter.reset_for_round()
	opponent.reset_for_round()
	_update_camera(1.0)
	_camera.reset_smoothing()
	hud.set_round_score(round_number, player_rounds, opponent_rounds)
	hud.show_result("ROUND %d" % round_number)

func _round_locked() -> bool:
	return _fight_over or _round_break_remaining > 0.0 or _round_intro_remaining > 0.0

func _setup_camera() -> void:
	_camera = Camera2D.new()
	_camera.name = "ArenaCamera"
	_camera.enabled = true
	add_child(_camera)
	_update_camera(1.0)

func _process(delta: float) -> void:
	_update_camera(delta)

func _update_camera(delta: float) -> void:
	if _camera == null or not is_instance_valid(fighter):
		return
	var has_opp := is_instance_valid(opponent) and opponent.visible
	var mid_x := (fighter.global_position.x + opponent.global_position.x) * 0.5 if has_opp else fighter.global_position.x
	var dist := absf(fighter.global_position.x - opponent.global_position.x) if has_opp else 240.0
	var target_zoom := lerpf(CAMERA_ZOOM_CLOSE, CAMERA_ZOOM_WIDE, clampf((dist - 220.0) / 480.0, 0.0, 1.0))
	var z := target_zoom if delta >= 1.0 else lerpf(_camera.zoom.x, target_zoom, 1.0 - exp(-delta * 6.0))
	_camera.zoom = Vector2(z, z)
	var half_w := (ARENA_SIZE.x * 0.5) / z
	var half_h := (ARENA_SIZE.y * 0.5) / z
	var target_x := clampf(mid_x, half_w, ARENA_SIZE.x - half_w)
	var target_y := ARENA_SIZE.y - half_h
	if delta >= 1.0:
		_camera.position = Vector2(target_x, target_y)
	else:
		var w := 1.0 - exp(-delta * 7.0)
		_camera.position = _camera.position.lerp(Vector2(target_x, target_y), w)

func _on_attack_connected(
	attacker: FighterBase,
	defender: FighterBase,
	move: FighterMoveData
) -> void:
	if _round_locked():
		return
	var result := impact_resolver.resolve_impact(attacker, defender, move)
	if _sfx != null:
		_sfx.play_impact(attacker, result, move)
	if not log_combat:
		return
	print(
		"[COMBAT] %s -> %s | %s | %.1f damage" % [
			attacker.character_data.display_name,
			defender.character_data.display_name,
			result,
			0.0 if result == &"evaded" else move.damage,
		]
	)

func _on_fighter_defeated(loser: FighterBase) -> void:
	if _round_locked():
		return
	if _sfx != null:
		_sfx.play_ko(loser)
	var winner := opponent if loser == fighter else fighter
	if best_of_three:
		fighter.input_enabled = false
		opponent.input_enabled = false
		if winner == fighter:
			player_rounds += 1
		else:
			opponent_rounds += 1
		hud.set_round_score(round_number, player_rounds, opponent_rounds)
		if maxi(player_rounds, opponent_rounds) < ROUNDS_TO_WIN:
			_round_break_remaining = ROUND_BREAK
			hud.show_result("%s VENCEU O ROUND %d" % [winner.character_data.display_name.to_upper(), round_number])
			return
	_fight_over = true
	hud.show_result("%s VENCEU" % winner.character_data.display_name.to_upper())
	if log_combat:
		print("[COMBAT] ===== %s WINS =====" % winner.character_data.display_name.to_upper())
	bout_finished.emit(winner)
