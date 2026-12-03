class_name CombatArena
extends Node2D

## A arena organiza os participantes e as regras globais.
## Ela não acessa caminhos internos dos lutadores.

@onready var fighter: FighterBase = $Fighter
@onready var opponent: FighterBase = $Opponent
@onready var impact_resolver: ImpactResolver = $ImpactResolver
@onready var hud: CombatHUD = $UI

signal bout_finished(winner: FighterBase)

const ARENA_SIZE := Vector2(1152.0, 648.0)
const ARENA_BOUNDS := Vector2(80.0, 1072.0)
const CAMERA_ZOOM_CLOSE := 1.24
const CAMERA_ZOOM_WIDE := 1.12

var log_combat: bool = true

const CombatSFXScript := preload("res://scripts/audio/CombatSFX.gd")
var _fight_over: bool = false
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
	player_scale: float = 2.35
) -> void:
	var player := $Fighter as FighterBase
	var rival := $Opponent as FighterBase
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
	if rival_data.technique != null:
		rival.technique_loadout.append(rival_data.technique)
	rival.technique_loadout.append_array(rival_data.rival_techniques)
	_complete_repertoire(player)
	_complete_repertoire(rival)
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
	if _fight_over:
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
	if _fight_over:
		return
	_fight_over = true
	if _sfx != null:
		_sfx.play_ko(loser)
	var winner := opponent if loser == fighter else fighter
	hud.show_result("%s VENCEU" % winner.character_data.display_name.to_upper())
	if log_combat:
		print("[COMBAT] ===== %s WINS =====" % winner.character_data.display_name.to_upper())
	bout_finished.emit(winner)
