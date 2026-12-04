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
@export_range(0.7, 1.4, 0.02) var height_factor: float = 1.0
@export_range(0.7, 1.5, 0.02) var weight_factor: float = 1.0
@export_range(0.7, 1.4, 0.02) var power_multiplier: float = 1.0
@export_range(0.7, 1.5, 0.02) var clinch_power: float = 1.0

@export_group("Presentation")
@export var presentation_scene: PackedScene

@export_group("AI")
@export var ai_profile: RivalAIProfile
## Cadência da IA durante a disputa de clinch, ajustada à altura e à habilidade do lutador.
@export_range(1.0, 12.0, 0.5) var ai_clinch_presses_per_second: float = 5.0

@export_group("Movement")
@export_range(0.0, 1000.0, 1.0) var movement_speed: float = 200.0
@export_range(0.0, 5000.0, 1.0) var acceleration: float = 1400.0
@export_range(0.0, 5000.0, 1.0) var deceleration: float = 1800.0
@export_range(0.0, 2000.0, 10.0) var jump_velocity: float = 840.0
@export_range(0.0, 5000.0, 10.0) var gravity: float = 2300.0
@export_range(0.0, 1.0, 0.05) var air_control: float = 0.25
@export_range(0.0, 1000.0, 1.0) var air_max_horizontal_speed: float = 240.0
@export_range(0.0, 0.3, 0.005) var jump_squat_duration: float = 0.032
@export_range(0.0, 0.4, 0.005) var landing_recovery_duration: float = 0.075
@export_range(0.3, 0.9, 0.02) var crouch_height_ratio: float = 0.56

@export_group("Resources")
@export_range(1.0, 1000.0, 1.0) var max_health: float = 100.0
@export_range(1.0, 1000.0, 1.0) var max_stamina: float = 100.0
@export_range(0.0, 1000.0, 0.5) var stamina_recovery_rate: float = 18.0
@export_range(0.0, 10.0, 0.05) var stamina_recovery_delay: float = 0.45
@export_range(0.0, 1000.0, 0.5) var block_stamina_cost: float = 8.0
@export_range(0.0, 1.0, 0.05) var chip_damage_modifier: float = 0.25

@export_group("Reactions")
@export_range(0.0, 5.0, 0.01) var default_hit_stun_duration: float = 0.40

@export_group("Move slots")
@export var light_attack: FighterMoveData
@export var straight_attack: FighterMoveData
@export var hook_attack: FighterMoveData
@export var heavy_attack: FighterMoveData
@export var crouch_light_attack: FighterMoveData
@export var air_light_attack: FighterMoveData
@export var air_heavy_attack: FighterMoveData
@export var technique: FighterMoveData
@export var rival_techniques: Array[FighterMoveData] = []

@export var signature_move: FighterMoveData
@export var full_muay_thai := false
