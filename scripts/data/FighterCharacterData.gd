class_name FighterCharacterData
extends Resource

## Configuração de um lutador. Novos personagens devem trocar este recurso,
## não duplicar o código de movimento e combate.

@export_group("Identity")
@export var character_id: StringName = &"fighter"
@export var display_name: String = "Fighter"
@export var base_color: Color = Color(0.2, 0.4, 0.9, 1.0)

@export_group("Body")
@export var body_size: Vector2 = Vector2(36.0, 80.0)

@export_group("Presentation")
@export var presentation_scene: PackedScene

@export_group("Movement")
@export_range(0.0, 1000.0, 1.0) var movement_speed: float = 200.0
@export_range(0.0, 5000.0, 1.0) var acceleration: float = 1400.0
@export_range(0.0, 5000.0, 1.0) var deceleration: float = 1800.0

@export_group("Resources")
@export_range(1.0, 1000.0, 1.0) var max_health: float = 100.0
@export_range(1.0, 1000.0, 1.0) var max_stamina: float = 100.0
@export_range(0.0, 1000.0, 0.5) var stamina_recovery_rate: float = 18.0
@export_range(0.0, 10.0, 0.05) var stamina_recovery_delay: float = 0.80
@export_range(0.0, 1000.0, 0.5) var block_stamina_cost: float = 8.0
@export_range(0.0, 1.0, 0.05) var chip_damage_modifier: float = 0.25

@export_group("Reactions")
@export_range(0.0, 5.0, 0.01) var default_hit_stun_duration: float = 0.40

@export_group("Move slots")
@export var light_attack: FighterMoveData
@export var heavy_attack: FighterMoveData
@export var technique: FighterMoveData
