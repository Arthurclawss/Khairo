extends Node2D

## A arena organiza os participantes e as regras globais.
## Ela não acessa caminhos internos dos lutadores.

@onready var fighter: FighterBase = $Fighter
@onready var opponent: FighterBase = $Opponent
@onready var impact_resolver: ImpactResolver = $ImpactResolver
@onready var hud: CombatHUD = $UI

var _fight_over: bool = false

func _ready() -> void:
	fighter.set_opponent(opponent)
	opponent.set_opponent(fighter)
	fighter.attack_connected.connect(_on_attack_connected)
	opponent.attack_connected.connect(_on_attack_connected)
	fighter.defeated.connect(_on_fighter_defeated)
	opponent.defeated.connect(_on_fighter_defeated)
	hud.kick_pressed.connect(fighter.request_heavy_attack)
	hud.setup(fighter.resources, opponent.resources)

func _on_attack_connected(
	attacker: FighterBase,
	defender: FighterBase,
	move: FighterMoveData
) -> void:
	if _fight_over:
		return
	var result := impact_resolver.resolve_impact(attacker, defender, move)
	print(
		"[COMBAT] %s -> %s | %s | %.1f damage" % [
			attacker.character_data.display_name,
			defender.character_data.display_name,
			result,
			move.damage,
		]
	)

func _on_fighter_defeated(loser: FighterBase) -> void:
	if _fight_over:
		return
	_fight_over = true
	var winner := opponent if loser == fighter else fighter
	hud.show_result("%s VENCEU" % winner.character_data.display_name.to_upper())
	print("[COMBAT] ===== %s WINS =====" % winner.character_data.display_name.to_upper())
