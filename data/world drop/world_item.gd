extends Area2D
class_name WorldItem

@export var item_id: String = ""

@onready var sprite: Sprite2D = $Sprite2D

const PICKUP_RADIUS: float = 24.0  # distancia máxima para poder recoger


func _ready() -> void:
	_update_visual()
	input_pickable = true


func _input_event(viewport: Viewport, event: InputEvent, shape_idx: int) -> void:
	if event is InputEventMouseButton 	and event.button_index == MOUSE_BUTTON_LEFT 	and event.pressed:
		_pick_up()


func _update_visual() -> void:
	var def: ItemDefinition = null
	if item_id != "":
		def = InventoryData.ITEM_DATABASE.get_item(item_id)

	if def != null and def.icon != null:
		sprite.texture = def.icon
		visible = true

		var scale_value: float = 0.85
		if def.properties.has("world_scale"):
			scale_value = float(def.properties["world_scale"])
		sprite.scale = Vector2(scale_value, scale_value)
	else:
		sprite.texture = null
		visible = false
		sprite.scale = Vector2.ONE

	# CENTRAR el sprite dentro del tile (sin offsets)
	sprite.position = Vector2.ZERO


func _pick_up() -> void:
	if item_id == "":
		return

	var player = get_tree().get_first_node_in_group("player")
	if player == null:
		print("WorldItem: no se encontró jugador en el grupo 'player'")
		return

	# Comprobar distancia entre el player y el item
	var dist: float = global_position.distance_to(player.global_position)

	if dist > PICKUP_RADIUS:
		print("WorldItem: demasiado lejos para recoger (dist =", dist, ")")
		return

	var def: ItemDefinition = InventoryData.ITEM_DATABASE.get_item(item_id)
	var item_name: String = item_id
	if def != null:
		item_name = def.name

	print("WorldItem: recogiendo item ", item_name, " dist =", dist)

	if InventoryData.try_add_item(item_id, 1):
		queue_free()
