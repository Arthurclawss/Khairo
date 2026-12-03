extends SceneTree

const CAMPAIGN = preload("res://data/campaign/khairo_campaign.tres")
const FAMILIES := ["jab_basico", "direto_basico", "cruzado_basico", "teep_de_contencao",
	"circular_ao_corpo", "chute_baixo", "cotovelada_horizontal", "cotovelada_ascendente",
	"joelhada_de_entrada", "joelhada_ao_tronco"]
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for id in ["varkai", "tazume", "nazuri", "odrak", "zairen", "treinador"]:
		var data := load("res://data/characters/%s.tres" % id) as FighterCharacterData
		var arena := CAMPAIGN.default_arena.instantiate() as CombatArena
		arena.configure_match(data, data, [])
		root.add_child(arena)
		var rig := arena.fighter.presentation
		var sprite := rig.get_node("Sprite") as Sprite2D
		var poses := {}
		for family in FAMILIES:
			var move := load("res://data/moves/%s.tres" % family) as FighterMoveData
			rig.present(0.0, FighterFSM.State.ATTACK_ACTIVE, Vector2.ZERO, 0.5, move)
			poses[[sprite.texture, sprite.region_rect]] = true
			_check(sprite.texture.get_size().x >= sprite.region_rect.end.x, id + " / " + family)
		_check(poses.size() == FAMILIES.size(), id + " tem dez silhuetas de contato")
		var skin := rig.get_node("WalkingBody") as Polygon2D
		rig.present(0.0, FighterFSM.State.AIRBORNE, Vector2(0.0, 0.0), 0.0, null)
		var apex := skin.polygon
		rig.present(0.0, FighterFSM.State.AIRBORNE, Vector2(0.0, 720.0), 0.0, null)
		_check(skin.visible and apex != skin.polygon, id + " estende as pernas antes do pouso")
		for row in 3:
			var move: FighterMoveData = [data.crouch_light_attack, data.air_heavy_attack, data.air_light_attack][row]
			for column in 3:
				var state: FighterFSM.State = [FighterFSM.State.ATTACK_STARTUP, FighterFSM.State.ATTACK_ACTIVE, FighterFSM.State.ATTACK_RECOVERY][column]
				rig.present(0.0, state, Vector2.ZERO, 0.5, move)
				var frame := Rect2(rig.posture_attacks.regions[row * 3 + column])
				_check(sprite.visible and not skin.visible and sprite.region_rect == frame,
					"%s / %s quadro %d" % [id, move.display_name, column])

		for move in CombatArena.MUAY_THAI_MOVES:
			_check(arena.fighter.technique_loadout.has(move) and arena.opponent.technique_loadout.has(move), id + " / " + move.display_name)
		var ai := arena.opponent.controller as AIFighterController
		ai._observed = ai._target_state(arena.fighter)
		ai._observed[0] = 5.0
		_check(ai._legal_actions(true).has(AIFighterController.Action.TECHNIQUE_1 + arena.opponent.technique_loadout.size() - 1), id + " IA acessa a última página")
		_check(ai._legal_actions().size() <= AIFighterController.Action.size(), id + " contrato da política")
		await physics_frame
		Input.action_press("technique_page")
		Input.action_press("technique_2")
		await physics_frame
		await physics_frame
		_check(arena.fighter.technique_page == 1 and arena.fighter.combat.current_move == arena.fighter.get_technique(4), id + " Q + 2 executa a quinta técnica")
		Input.action_release("technique_page")
		Input.action_release("technique_2")
		arena.free()
		await physics_frame
	print("[RIVAIS] Seis lutadores verificados, %d falhas" % failures)
	quit(1 if failures else 0)

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
