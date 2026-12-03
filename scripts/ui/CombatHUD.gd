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

var _fighter_resources: FighterResources
var _opponent_resources: FighterResources
var _campaign_fighter: FighterBase
var _clinch_fighter: FighterBase
var _showing_clinch: bool = false
var _encounter_title: String
var _commands_open: bool = false

const _COMBAT_ACTIONS := [
	&"move_left", &"move_right", &"jump", &"crouch", &"block",
	&"attack", &"straight", &"hook", &"kick", &"clinch",
	&"technique_1", &"technique_2", &"technique_3", &"technique_next",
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
		if key.keycode == KEY_F1:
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
	if _campaign_fighter != null or _clinch_fighter != null:
		_update_techniques()

func show_result(message: String) -> void:
	result_label.text = message
	result_label.visible = true

func set_fighters(player_name: String, rival_name: String) -> void:
	$FighterLabel.text = player_name.to_upper()
	$OpponentLabel.text = rival_name.to_upper()

func set_clinch_fighter(fighter: FighterBase) -> void:
	_clinch_fighter = fighter
	if fighter.character_data.full_muay_thai:
		kick_button.text = fighter.character_data.heavy_attack.display_name + " [C]"

func show_encounter(title: String, fighter: FighterBase) -> void:
	_encounter_title = title
	_campaign_fighter = fighter
	_clinch_fighter = fighter
	_update_techniques()

func show_lesson(prompt: String) -> void:
	_campaign_fighter = null
	_clinch_fighter = null
	$ObjectiveLabel.text = prompt

func _update_techniques() -> void:
	var active_fighter := _campaign_fighter if _campaign_fighter != null else _clinch_fighter
	_refresh_skill_slots(active_fighter)
	if active_fighter != null and active_fighter.fsm.in_clinch() and active_fighter.clinch != null:
		_showing_clinch = true
		var my_score := active_fighter.clinch.clinch_score(active_fighter)
		var opp := active_fighter.opponent
		var opp_score := active_fighter.clinch.clinch_score(opp) if opp != null else 0.0
		var adv := "Equilibrado"
		if my_score > opp_score + 0.4:
			adv = "Vantagem sua"
		elif opp_score > my_score + 0.4:
			adv = "Rival dominando"
		$ObjectiveLabel.text = "CLINCH! Aperte H rápido!  ·  Pressão: %.1f x %.1f (%s)  ·  %.1fs" % [
			my_score,
			opp_score,
			adv,
			active_fighter.clinch.time_remaining(),
		]
		return
	if _campaign_fighter == null:
		if _showing_clinch:
			_showing_clinch = false
			$ObjectiveLabel.text = ""
		return
	_showing_clinch = false
	var count := _campaign_fighter.technique_loadout.size()
	if count > 3:
		$ObjectiveLabel.text = "%s  ·  Q · Técnicas %d/%d" % [
			_encounter_title,
			_campaign_fighter.technique_page + 1,
			ceili(count / 3.0),
		]
	else:
		$ObjectiveLabel.text = _encounter_title

func _refresh_skill_slots(fighter: FighterBase) -> void:
	if skill_slots_box == null:
		return
	var first := fighter.technique_page * 3 if fighter != null else 0
	var loadout_size := fighter.technique_loadout.size() if fighter != null else 0
	for i in 3:
		var slot_panel := skill_slots_box.get_child(i) as PanelContainer
		if slot_panel == null:
			continue
		var label := slot_panel.get_node_or_null("Label") as Label
		if label == null:
			continue
		var move: FighterMoveData = fighter.get_technique(first + i) if fighter != null else null
		var border := Color(0.28, 0.32, 0.40, 0.85)
		var bg := Color(0.08, 0.10, 0.14, 0.82)
		if move == null:
			if fighter != null and i == 2 and loadout_size < 3:
				label.text = "[3] Bloqueado\n(Desbloqueia Nv.4)"
			else:
				label.text = "[%d] Vazio" % [i + 1]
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
			label.text = "[%d] %s\nMana %d  ·  %s" % [i + 1, move.display_name, int(roundf(move.stamina_cost)), status]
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
