class_name CombatHUD
extends CanvasLayer

signal kick_pressed()
signal punch_pressed(action: StringName)

@onready var fighter_health: ProgressBar = $FighterHealthBar
@onready var fighter_stamina: ProgressBar = $FighterStaminaBar
@onready var opponent_health: ProgressBar = $OpponentHealthBar
@onready var opponent_stamina: ProgressBar = $OpponentStaminaBar
@onready var fighter_health_text: Label = $FighterHealthBar/FighterHealthText
@onready var fighter_stamina_text: Label = $FighterStaminaBar/FighterStaminaText
@onready var opponent_health_text: Label = $OpponentHealthBar/OpponentHealthText
@onready var opponent_stamina_text: Label = $OpponentStaminaBar/OpponentStaminaText
@onready var result_label: Label = $ResultLabel
@onready var kick_button: Button = $KickButton
@onready var commands_button: Button = $CommandsButton
@onready var commands_panel: PanelContainer = $CommandsPanel
@onready var close_commands_button: Button = $CommandsPanel/Margin/Layout/CloseCommandsButton
@onready var skill_slots_box: HBoxContainer = $SkillSlots
@onready var clinch_panel: PanelContainer = $ClinchPanel
@onready var _clinch_prompt: Label = %ClinchPrompt
@onready var _clinch_player_score: Label = %ClinchPlayerScore
@onready var _clinch_rival_score: Label = %ClinchRivalScore
@onready var _clinch_player_bar: ProgressBar = %ClinchPlayerBar
@onready var _clinch_rival_bar: ProgressBar = %ClinchRivalBar

var _fighter_resources: FighterResources
var _opponent_resources: FighterResources
var _clinch_fighter: FighterBase
var _commands_open: bool = false
var _two_player_mode: bool = false

const _COMBAT_ACTIONS := [
	&"move_left", &"move_right", &"jump", &"crouch", &"block",
	&"attack", &"straight", &"hook", &"kick", &"clinch",
	&"technique_1", &"technique_2", &"technique_3",
	&"p2_move_left", &"p2_move_right", &"p2_jump", &"p2_crouch", &"p2_block",
	&"p2_attack", &"p2_straight", &"p2_hook", &"p2_kick", &"p2_clinch",
	&"p2_technique_1", &"p2_technique_2", &"p2_technique_3",
]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	kick_button.pressed.connect(func() -> void: kick_pressed.emit())
	$JabButton.pressed.connect(func() -> void: punch_pressed.emit(&"attack"))
	$StraightButton.pressed.connect(func() -> void: punch_pressed.emit(&"straight"))
	$HookButton.pressed.connect(func() -> void: punch_pressed.emit(&"hook"))
	commands_button.pressed.connect(_toggle_commands)
	close_commands_button.pressed.connect(_close_commands)
	_apply_hud_styles()
	_refresh_skill_slots(null)

func _exit_tree() -> void:
	if _commands_open and get_tree() != null:
		get_tree().paused = false
		_commands_open = false

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if key.keycode == KEY_F11 or key.keycode == KEY_F1:
			_toggle_commands()
			get_viewport().set_input_as_handled()
		elif key.keycode == KEY_ESCAPE and _commands_open:
			_close_commands()
			get_viewport().set_input_as_handled()

func _toggle_commands() -> void:
	if _commands_open:
		_close_commands()
	else:
		_open_commands()

func _open_commands() -> void:
	if _commands_open:
		return
	_commands_open = true
	commands_panel.visible = true
	if get_tree() != null:
		get_tree().paused = true

func _close_commands() -> void:
	if not _commands_open:
		return
	_commands_open = false
	commands_panel.visible = false
	if get_tree() != null:
		get_tree().paused = false
	_release_combat_inputs()

func _release_combat_inputs() -> void:
	for action in _COMBAT_ACTIONS:
		if InputMap.has_action(action):
			Input.action_release(action)

func _apply_hud_styles() -> void:
	_style_bar(fighter_health, Color(0.18, 0.78, 0.42), Color(0.12, 0.14, 0.18, 0.92))
	_style_bar(opponent_health, Color(0.86, 0.25, 0.25), Color(0.12, 0.14, 0.18, 0.92))
	_style_bar(fighter_stamina, Color(0.22, 0.66, 0.96), Color(0.10, 0.14, 0.20, 0.92))
	_style_bar(opponent_stamina, Color(0.92, 0.62, 0.20), Color(0.10, 0.14, 0.20, 0.92))
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.08, 0.10, 0.14, 0.95)
	panel_style.border_color = Color(0.75, 0.62, 0.30, 0.9)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(8)
	commands_panel.add_theme_stylebox_override("panel", panel_style)
	clinch_panel.add_theme_stylebox_override("panel", panel_style)
	_style_bar(_clinch_player_bar, Color(0.18, 0.78, 0.42), Color(0.12, 0.14, 0.18, 0.92))
	_style_bar(_clinch_rival_bar, Color(0.86, 0.25, 0.25), Color(0.12, 0.14, 0.18, 0.92))

func _style_bar(bar: ProgressBar, fill_color: Color, bg_color: Color) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = bg_color
	bg.border_color = Color(0.32, 0.36, 0.44, 0.9)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(4)
	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)

func setup(fighter_data: FighterResources, opponent_data: FighterResources) -> void:
	_fighter_resources = fighter_data
	_opponent_resources = opponent_data
	fighter_health.max_value = fighter_data.max_health
	fighter_stamina.max_value = fighter_data.max_stamina
	opponent_health.max_value = opponent_data.max_health
	opponent_stamina.max_value = opponent_data.max_stamina
	_update_bars()

func _process(_delta: float) -> void:
	_update_bars()
	if _clinch_fighter != null:
		_update_techniques()

func show_result(message: String) -> void:
	result_label.text = message
	result_label.visible = true

func set_round_score(number: int, player_wins: int, opponent_wins: int) -> void:
	$RoundScore.text = "ROUND %d  ·  %d × %d" % [number, player_wins, opponent_wins]
	$RoundScore.show()

func set_fighters(player_name: String, rival_name: String) -> void:
	$FighterLabel.text = player_name.to_upper()
	$OpponentLabel.text = rival_name.to_upper()

func set_clinch_fighter(fighter: FighterBase) -> void:
	_clinch_fighter = fighter
	if fighter.character_data.full_muay_thai:
		kick_button.text = "Chute Aéreo [C]"

func set_two_player_mode(enabled: bool) -> void:
	_two_player_mode = enabled
	var body := get_node_or_null("CommandsPanel/Margin/Layout/Body") as Label
	if body != null and enabled:
		body.text = (
			"Player 1:  A / D (andar)  ·  W (pular)  ·  S (agachar)  ·  O (defesa)  ·  I (clinch)\n"
			+ "  Golpes P1: J (Jab) · K (Direto) · L (Cruzado) · U (Chute) · 7/8/9 (Técnicas)\n\n"
			+ "Player 2:  ← / → (andar)  ·  ↑ (pular)  ·  ↓ (agachar)  ·  Espaço/Num 6 (defesa)  ·  P/Num 5 (clinch)\n"
			+ "  Golpes P2: N/Num 1 (Jab) · M/Num 2 (Direto) · ,/Num 3 (Cruzado) · ./Num 4 (Chute) · C/V/B ou Num 7-9 (Técnicas)"
		)

func show_encounter(title: String, fighter: FighterBase) -> void:
	_clinch_fighter = fighter
	$ObjectiveLabel.text = title
	_update_techniques()

func show_lesson(prompt: String) -> void:
	$ObjectiveLabel.text = prompt

func _update_techniques() -> void:
	_refresh_skill_slots(_clinch_fighter)
	_update_clinch(_clinch_fighter)

func _update_clinch(fighter: FighterBase) -> void:
	if not is_instance_valid(fighter) or not fighter.fsm.in_clinch() or fighter.clinch == null:
		clinch_panel.hide()
		return
	var pair := fighter.clinch
	var player_presses := pair.presses_for(fighter)
	var rival_presses := pair.presses_for(fighter.opponent)
	# Keep the same scale on both sides, and leave room for unusually fast tapping.
	var maximum := maxi(24, ceili(maxi(player_presses, rival_presses) / 8.0) * 8)
	_clinch_player_bar.max_value = maximum
	_clinch_rival_bar.max_value = maximum
	_clinch_player_bar.value = player_presses
	_clinch_rival_bar.value = rival_presses
	_clinch_player_score.text = ("%s · %s · %d" % ["J1" if _two_player_mode else "Você", fighter.character_data.display_name, player_presses])
	_clinch_rival_score.text = ("%s · %s · %d" % ["J2" if _two_player_mode else "IA", fighter.opponent.character_data.display_name, rival_presses])
	if pair.knee_attacker == null:
		if _two_player_mode:
			_clinch_prompt.text = "CLINCH · J1: I  |  J2: P / Num 5 · %.1f s" % pair.time_remaining()
		else:
			_clinch_prompt.text = "CLINCH · Aperte I repetidamente · %.1f s" % pair.time_remaining()
	else:
		_clinch_prompt.text = "CLINCH · %s venceu a disputa!" % pair.knee_attacker.character_data.display_name
	clinch_panel.show()

func _refresh_skill_slots(fighter: FighterBase) -> void:
	if skill_slots_box == null:
		return
	var loadout_size := fighter.technique_loadout.size() if fighter != null else 0
	for i in 3:
		var slot_panel := skill_slots_box.get_child(i) as PanelContainer
		if slot_panel == null:
			continue
		var label := slot_panel.get_node_or_null("Label") as Label
		if label == null:
			continue
		var move: FighterMoveData = fighter.get_technique(i) if fighter != null else null
		var border := Color(0.28, 0.32, 0.40, 0.85)
		var bg := Color(0.08, 0.10, 0.14, 0.82)
		if move == null:
			if fighter != null and i == 2 and loadout_size < 3:
				label.text = "[9] Bloqueado\n(Desbloqueia Nv.4)"
			else:
				label.text = "[%d] Vazio" % [i + 7]
			label.modulate = Color(0.62, 0.66, 0.72)
		else:
			var cooldown := fighter.combat.cooldown_remaining(move.move_id)
			var current_mana := fighter.resources.current_stamina if fighter.resources != null else 0.0
			var has_mana := current_mana >= move.stamina_cost
			var status := "PRONTO"
			if cooldown > 0.0:
				status = "CD %.1fs" % cooldown
				border = Color(0.85, 0.62, 0.22, 0.95)
				label.modulate = Color(0.98, 0.84, 0.48)
			elif not has_mana:
				status = "SEM MANA"
				border = Color(0.82, 0.28, 0.28, 0.95)
				label.modulate = Color(0.95, 0.58, 0.58)
			else:
				border = Color(0.26, 0.78, 0.48, 0.95)
				label.modulate = Color(0.94, 0.98, 0.95)
			label.text = "[%d] %s\nMana %d  ·  %s" % [i + 7, move.display_name, int(roundf(move.stamina_cost)), status]
		var box := StyleBoxFlat.new()
		box.bg_color = bg
		box.border_color = border
		box.set_border_width_all(2)
		box.set_corner_radius_all(6)
		slot_panel.add_theme_stylebox_override("panel", box)

func _update_bars() -> void:
	if _fighter_resources == null or _opponent_resources == null:
		return
	fighter_health.value = _fighter_resources.current_health
	fighter_stamina.value = _fighter_resources.current_stamina
	opponent_health.value = _opponent_resources.current_health
	opponent_stamina.value = _opponent_resources.current_stamina
	fighter_health_text.text = "%d / %d" % [ceili(_fighter_resources.current_health), int(_fighter_resources.max_health)]
	opponent_health_text.text = "%d / %d" % [ceili(_opponent_resources.current_health), int(_opponent_resources.max_health)]
	var f_regen: float = _fighter_resources._stamina_recovery_rate
	fighter_stamina_text.text = "Mana %d / %d  (+%d/s)" % [
		int(_fighter_resources.current_stamina),
		int(_fighter_resources.max_stamina),
		int(roundf(f_regen)),
	]
	opponent_stamina_text.text = "Mana %d / %d" % [
		int(_opponent_resources.current_stamina),
		int(_opponent_resources.max_stamina),
	]
