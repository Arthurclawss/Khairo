class_name FighterResources
extends Node

signal health_changed(current: float, maximum: float)
signal stamina_changed(current: float, maximum: float)
signal health_depleted
signal guard_broken

var max_health: float = 100.0
var max_stamina: float = 100.0
var current_health: float = 100.0
var current_stamina: float = 100.0
var practice_mode: bool = false

var _stamina_recovery_rate: float = 18.0
var _stamina_recovery_delay: float = 0.8
var _block_stamina_cost: float = 8.0
var _chip_damage_modifier: float = 0.25
var _idle_timer: float = 0.0
var _can_recover_stamina: bool = false
var _depletion_emitted: bool = false

func configure(data: FighterCharacterData) -> void:
	max_health = data.max_health
	max_stamina = data.max_stamina
	_stamina_recovery_rate = data.stamina_recovery_rate
	_stamina_recovery_delay = data.stamina_recovery_delay
	_block_stamina_cost = data.block_stamina_cost
	_chip_damage_modifier = data.chip_damage_modifier
	current_health = max_health
	current_stamina = max_stamina
	_idle_timer = 0.0
	_can_recover_stamina = false
	_depletion_emitted = false
	health_changed.emit(current_health, max_health)
	stamina_changed.emit(current_stamina, max_stamina)

func _process(delta: float) -> void:
	if current_health <= 0.0:
		return
	if not _can_recover_stamina:
		_idle_timer += delta
		if _idle_timer >= _stamina_recovery_delay:
			_can_recover_stamina = true
		return

	if current_stamina < max_stamina:
		current_stamina = minf(current_stamina + _stamina_recovery_rate * delta, max_stamina)
		stamina_changed.emit(current_stamina, max_stamina)

func reset_recovery_delay() -> void:
	_idle_timer = 0.0
	_can_recover_stamina = false

func consume_stamina(amount: float) -> bool:
	if amount < 0.0 or current_stamina < amount:
		return false
	current_stamina = maxf(current_stamina - amount, 0.0)
	reset_recovery_delay()
	stamina_changed.emit(current_stamina, max_stamina)
	return true

func drain_stamina(amount: float) -> void:
	consume_stamina(minf(amount, current_stamina))

func take_block_damage(damage: float, extra_cost: float = 0.0) -> bool:
	reset_recovery_delay()
	var cost := _block_stamina_cost + extra_cost
	if current_stamina >= cost:
		current_stamina -= cost
		stamina_changed.emit(current_stamina, max_stamina)
		take_raw_damage(damage * _chip_damage_modifier)
		return false

	current_stamina = 0.0
	stamina_changed.emit(current_stamina, max_stamina)
	guard_broken.emit()
	take_raw_damage(damage)
	return true

func take_raw_damage(damage: float) -> void:
	if current_health <= 0.0:
		return
	reset_recovery_delay()
	var minimum := 1.0 if practice_mode else 0.0
	current_health = clampf(current_health - maxf(damage, 0.0), minimum, max_health)
	health_changed.emit(current_health, max_health)
	if current_health <= 0.0 and not _depletion_emitted:
		_depletion_emitted = true
		health_depleted.emit()

func recover_for_practice() -> void:
	current_health = max_health
	current_stamina = max_stamina
	health_changed.emit(current_health, max_health)
	stamina_changed.emit(current_stamina, max_stamina)
