class_name FighterMoveData
extends Resource

## Dados imutáveis de um golpe. A lógica de combate lê este recurso;
## animações e efeitos apenas representam os mesmos tempos.

@export_group("Identity")
@export var move_id: StringName = &"basic_attack"
@export var display_name: String = "Basic Attack"
@export var animation_name: StringName = &"attack_light"

@export_group("Cost and damage")
@export_range(0.0, 1000.0, 0.5) var damage: float = 10.0
@export_range(0.0, 1000.0, 0.5) var stamina_cost: float = 10.0

@export_group("Timing")
@export_range(0.01, 5.0, 0.01) var startup_duration: float = 0.15
@export_range(0.01, 5.0, 0.01) var active_duration: float = 0.10
@export_range(0.01, 5.0, 0.01) var recovery_duration: float = 0.30

@export_group("Collision")
@export var hitbox_size: Vector2 = Vector2(30.0, 20.0)
@export var hitbox_offset: Vector2 = Vector2(30.0, -40.0)

@export_group("Impact")
@export_range(0.0, 2000.0, 1.0) var knockback: float = 80.0
@export_range(0.0, 5.0, 0.01) var hit_stun_duration: float = 0.40
