extends Node
@export var vfx_on_hit: PackedScene
@export var vfx_on_spawn: PackedScene
@export var vfx_on_heal: PackedScene
@export var vfx_on_miss: PackedScene

func _ready() -> void:
	if vfx_on_spawn: _spawn_vfx(vfx_on_spawn, owner.global_position)
	# Escuchar señales si el dueño tiene HealthComponent
	var hc: Node = get_node_or_null("../HealthComponent")
	if hc:
		owner.connect("died", Callable(self, "_on_died"), CONNECT_DEFERRED) if owner.has_signal("died") else null

func play_hit() -> void:
	if vfx_on_hit: _spawn_vfx(vfx_on_hit, owner.global_position)

func _on_died(_from: Node) -> void:
	# Puedes poner un vfx de "disolver" si quieres
	pass

func _spawn_vfx(scene: PackedScene, at: Vector2) -> void:
	var v: Node = scene.instantiate()
	get_tree().current_scene.add_child(v)
	if v is Node2D:
		(v as Node2D).global_position = at
