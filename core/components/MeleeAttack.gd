extends Node
@export var damage: int = 10
@export var cooldown: float = 0.8
var _cd: float = 0.0

@onready var area: Area2D = owner.get_node("AttackArea") if owner.has_node("AttackArea") else null

func _process(delta: float) -> void:
	_cd = maxf(0.0, _cd - delta)
	if area and _cd == 0.0:
		for body in area.get_overlapping_bodies():
			if body.is_in_group("player") and body.has_method("take_damage"):
				body.take_damage(damage, owner)
				_cd = cooldown
