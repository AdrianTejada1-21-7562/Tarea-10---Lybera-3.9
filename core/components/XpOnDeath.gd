extends Node
@export var xp_amount: int = 5

func _ready() -> void:
	if owner and not owner.has_signal("died"):
		owner.add_user_signal("died")
	owner.connect("died", Callable(self, "_on_owner_died"))

func _on_owner_died(killer: Node) -> void:
	if killer and killer.has_method("add_xp"):
		killer.add_xp(xp_amount)
