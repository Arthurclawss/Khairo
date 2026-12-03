class_name CampaignData
extends Resource

@export var player: FighterCharacterData
@export var trainer: FighterCharacterData
@export var basic_jab: FighterMoveData
@export var default_arena: PackedScene
@export_range(0.0, 15.0, 0.05) var default_technique_cooldown: float = 2.2
@export var starting_techniques: Array[FighterMoveData] = []
@export var encounters: Array[CampaignEncounter] = []
