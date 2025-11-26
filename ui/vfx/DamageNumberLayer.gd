extends Node2D

@export var color_from_player: Color = Color(1, 1, 0.6, 1)
@export var color_to_player: Color = Color(1, 0.25, 0.25, 1)
@export var color_from_player_crit: Color = Color(1, 0.4, 0.4, 1)
@export var color_to_player_crit: Color = Color(1, 0.1, 0.1, 1)
@export var damage_number_scene: PackedScene = preload("res://ui/vfx/DamageNumber.tscn")
@export var show_from_player: bool = true
@export var show_to_player: bool = true

func _ready() -> void:
	var callback = Callable(self, "_on_show_damage")
	if not Bus.show_damage.is_connected(callback):
		Bus.show_damage.connect(callback)

func _on_show_damage(amount: int, world_pos: Vector2, is_crit: bool, from_player: bool, to_player: bool) -> void:
	if from_player and not show_from_player:
		return
	if to_player and not show_to_player:
		return
	var scene: PackedScene = damage_number_scene
	if scene == null:
		return
	var number_instance: Node2D = scene.instantiate() as Node2D
	if number_instance == null:
		return
	add_child(number_instance)
	number_instance.global_position = world_pos
	var color: Color = _resolve_color(is_crit, from_player, to_player)
	if number_instance.has_method("setup"):
		number_instance.call("setup", amount, is_crit, color)

func _resolve_color(is_crit: bool, from_player: bool, to_player: bool) -> Color:
	if to_player:
		if is_crit:
			return color_to_player_crit
		return color_to_player
	if from_player:
		if is_crit:
			return color_from_player_crit
		return color_from_player
	if is_crit:
		return color_from_player_crit
	return color_from_player

