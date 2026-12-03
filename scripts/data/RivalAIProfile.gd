class_name RivalAIProfile
extends Resource

enum Style { PRESSURE, RANGE, AMBUSH, CLINCH, COUNTER }

@export var style_name: String
@export var style: Style
@export var preferred_distance: Vector2 = Vector2(65.0, 95.0)
@export_range(0.0, 1.0, 0.01) var reaction_delay: float = 0.35
@export_range(0.05, 1.0, 0.01) var decision_interval: float = 0.25
@export_range(0.0, 1.0, 0.01) var heavy_preference: float = 0.40
@export_range(0.0, 1.0, 0.01) var signature_preference: float = 0.30
@export_range(1, 5, 1) var sequence_limit: int = 2
@export_range(0.0, 2.0, 0.05) var sequence_pause: float = 0.30
@export_range(0.0, 1.0, 0.01) var dodge_chance: float = 0.0
@export_range(0.03, 0.30, 0.01) var dodge_reaction_time: float = 0.08
@export_range(0.30, 3.0, 0.05) var dodge_interval: float = 1.15
@export_range(1, 6, 1) var difficulty_tier: int = 1
@export var policy: RivalPolicy
