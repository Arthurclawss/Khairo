class_name FighterMoveData
extends Resource

## Dados imutáveis de um golpe. A lógica de combate lê este recurso;
## animações e efeitos apenas representam os mesmos tempos.

enum HitHeight {
	HIGH,
	MID,
	LOW,
	OVERHEAD,
}

enum ImpactKind { AUTO, PUNCH, KICK, LOW, AERIAL }
enum ActionKind { STRIKE, FOOTWORK, GRAB }

@export_group("Identity")
@export var move_id: StringName = &"basic_attack"
@export var display_name: String = "Basic Attack"
@export var animation_name: StringName = &"attack_light"
@export var pose_id: StringName
@export var action_kind: ActionKind = ActionKind.STRIKE

@export_group("Cost and damage")
@export_range(0.0, 1000.0, 0.5) var damage: float = 10.0
@export_range(0.0, 1000.0, 0.5) var stamina_cost: float = 10.0

@export_group("Timing")
@export_range(0.01, 5.0, 0.01) var startup_duration: float = 0.15
@export_range(0.01, 5.0, 0.01) var active_duration: float = 0.10
@export_range(0.01, 5.0, 0.01) var recovery_duration: float = 0.30
@export_range(0.0, 15.0, 0.05) var cooldown_duration: float = 0.0
@export var cancel_on_land: bool = false
## A positive delay opens a second, independently defended strike.
@export_range(0.0, 1.0, 0.01) var followup_delay: float = 0.0
## Signed travel in pixels during the first startup.
@export var step_distance: float = 0.0
@export var followup_strike: FighterMoveData
@export var clinch_compatible: bool = false

@export_group("Collision")
@export var hitbox_size: Vector2 = Vector2(30.0, 20.0)
@export var hitbox_offset: Vector2 = Vector2(30.0, -40.0)
@export var hit_height: HitHeight = HitHeight.MID

@export_group("Impact")
@export var impact_kind: ImpactKind = ImpactKind.AUTO
@export_range(0.0, 2000.0, 1.0) var knockback: float = 0.0
@export var guard_stamina_extra: float = 0.0
@export var clean_stamina_damage: float = 0.0
@export_range(0.0, 5.0, 0.01) var hit_stun_duration: float = 0.40

func get_impact_kind(airborne: bool) -> ImpactKind:
	if impact_kind != ImpactKind.AUTO:
		return impact_kind
	var animation := String(animation_name)
	if airborne or animation.begins_with("attack_air_"):
		return ImpactKind.AERIAL
	if hit_height == HitHeight.LOW or animation.begins_with("attack_crouch_"):
		return ImpactKind.LOW
	if animation.begins_with("attack_kick"):
		return ImpactKind.KICK
	return ImpactKind.PUNCH

func visual_id() -> StringName:
	return move_id if pose_id.is_empty() else pose_id
