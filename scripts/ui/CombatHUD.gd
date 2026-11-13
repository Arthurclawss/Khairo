class_name CombatHUD
extends CanvasLayer

signal kick_pressed()

@onready var fighter_health: ProgressBar = $FighterHealthBar
@onready var fighter_stamina: ProgressBar = $FighterStaminaBar
@onready var opponent_health: ProgressBar = $OpponentHealthBar
@onready var opponent_stamina: ProgressBar = $OpponentStaminaBar
@onready var result_label: Label = $ResultLabel
@onready var kick_button: Button = $KickButton

var _fighter_resources: FighterResources
var _opponent_resources: FighterResources

func _ready() -> void:
	kick_button.pressed.connect(func() -> void: kick_pressed.emit())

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

func show_result(message: String) -> void:
	result_label.text = message
	result_label.visible = true

func _update_bars() -> void:
	if _fighter_resources == null or _opponent_resources == null:
		return
	fighter_health.value = _fighter_resources.current_health
	fighter_stamina.value = _fighter_resources.current_stamina
	opponent_health.value = _opponent_resources.current_health
	opponent_stamina.value = _opponent_resources.current_stamina
