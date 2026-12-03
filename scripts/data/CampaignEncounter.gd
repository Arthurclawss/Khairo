class_name CampaignEncounter
extends Resource

@export var encounter_id: StringName
@export var title: String
@export_multiline var introduction: String
@export var backdrop: Texture2D
@export var rival: FighterCharacterData
@export var arena: PackedScene
@export var ai_override: RivalAIProfile
@export var visual_scale: float = 1.55
@export var allow_defeat: bool = false
@export var grants_level: bool = false
@export var reward: FighterMoveData
@export var extra_lessons: Array[FighterMoveData] = []
