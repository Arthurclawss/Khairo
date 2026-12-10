extends SceneTree

const SCENE: PackedScene = preload("res://scenes/Campaign.tscn")

var _failures: int = 0
var _checks: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var p2_actions := [
		&"p2_move_left", &"p2_move_right", &"p2_jump", &"p2_crouch",
		&"p2_attack", &"p2_straight", &"p2_hook", &"p2_kick",
		&"p2_clinch", &"p2_block", &"p2_technique_1", &"p2_technique_2", &"p2_technique_3",
	]
	for action in p2_actions:
		_check(InputMap.has_action(action), "InputMap possui %s" % String(action))

	var campaign := SCENE.instantiate() as Campaign
	campaign.save_path = "user://campaign-p2-test-%d.json" % OS.get_process_id()
	campaign.cutscenes_enabled = false
	root.add_child(campaign)
	await process_frame

	campaign._show_free_match()
	var mode_picker := campaign.get_node("%FreeModePicker") as OptionButton
	_check(mode_picker != null and mode_picker.item_count == 2, "Seletor de modo tem 1P e 2P")
	_check(not campaign._is_free_match_player_two(), "Modo padrão é 1 Jogador (vs IA)")

	mode_picker.select(1)
	campaign._refresh_free_match_mode()
	_check(campaign._is_free_match_player_two(), "Selecionar item 1 ativa Player 2")
	var hint := campaign.get_node("%FreeModeHint") as Label
	_check(hint != null and hint.visible, "Dica de controles do Player 2 fica visível")

	campaign._start_free_match()
	await process_frame
	_check(campaign.arena != null, "Arena foi criada na luta livre 2P")
	_check(campaign.arena.fighter.controller is PlayerFighterController, "Lutador 1 usa PlayerFighterController")
	_check(campaign.arena.opponent.controller is PlayerFighterController, "Lutador 2 usa PlayerFighterController no modo Player 2")

	var p2_ctrl := campaign.arena.opponent.controller as PlayerFighterController
	if p2_ctrl != null:
		_check(p2_ctrl.move_left_action == &"p2_move_left", "P2 usa p2_move_left")
		_check(p2_ctrl.move_right_action == &"p2_move_right", "P2 usa p2_move_right")
		_check(p2_ctrl.light_attack_action == &"p2_attack", "P2 usa p2_attack")
		_check(p2_ctrl.clinch_action == &"p2_clinch", "P2 usa p2_clinch")
		_check(p2_ctrl.block_action == &"p2_block", "P2 usa p2_block")

	var p1_ctrl := campaign.arena.fighter.controller as PlayerFighterController
	if p1_ctrl != null:
		_check(p1_ctrl.move_left_action == &"move_left", "P1 mantém move_left")
		_check(p1_ctrl.clinch_action == &"clinch", "P1 mantém clinch")

	var save_path := campaign.save_path
	campaign.queue_free()
	await process_frame
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

	if _failures > 0:
		push_error("[FREE_P2] FAIL: %d of %d checks" % [_failures, _checks])
	else:
		print("[FREE_P2] PASS: %d checks" % _checks)
	quit(1 if _failures > 0 else 0)

func _check(cond: bool, label: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		push_error("[FREE_P2] FAIL: " + label)
