extends Area2D

## Área que marca al jugador como seguro al entrar en ella.
## Optimizado para Godot 4.x utilizando señales.

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	monitoring = true
	monitorable = true

func _on_body_entered(body: Node) -> void:
	if not body or not body.is_in_group("player"):
		return
	if body.has_method("set_safe_zone"):
		body.set_safe_zone(true)

func _on_body_exited(body: Node) -> void:
	if not body or not body.is_in_group("player"):
		return
	if body.has_method("set_safe_zone"):
		body.set_safe_zone(false)
