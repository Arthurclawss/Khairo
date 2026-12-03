class_name FighterHurtbox
extends Area2D

var fighter: CharacterBody2D
var team_id: int = 0
@onready var collider: CollisionShape2D = $HurtboxCollider

func configure(owner_fighter: CharacterBody2D, owner_team_id: int) -> void:
	fighter = owner_fighter
	team_id = owner_team_id
