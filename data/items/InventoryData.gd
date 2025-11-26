extends Node

signal changed

const SLOT_COUNT = 9
const ITEM_DATABASE: InventoryDatabase = preload("res://addons/inventory-system/items/database_items.tres")

# ⚠️ Ajusta la ruta si tu WorldItem.tscn está en otro sitio
const WORLD_ITEM_SCENE: PackedScene = preload("res://data/world drop/WorldItem.tscn")

var slots: Array = []


func _ready() -> void:
	slots.resize(SLOT_COUNT)
	for i in range(SLOT_COUNT):
		slots[i] = {"item_id": "", "amount": 0}


# ---------- SLOTS BÁSICOS ----------

func set_item(slot: int, item_id: String, amount: int = 1) -> void:
	if slot < 0 or slot >= slots.size():
		return
	slots[slot]["item_id"] = item_id
	slots[slot]["amount"] = amount
	changed.emit()


func clear_slot(slot: int) -> void:
	if slot < 0 or slot >= slots.size():
		return
	slots[slot]["item_id"] = ""
	slots[slot]["amount"] = 0
	changed.emit()


func swap_slots(a: int, b: int) -> void:
	if a < 0 or a >= slots.size():
		return
	if b < 0 or b >= slots.size():
		return
	var tmp = slots[a]
	slots[a] = slots[b]
	slots[b] = tmp
	changed.emit()


# ---------- BUSCAR SLOT LIBRE / AÑADIR ----------

func find_free_slot() -> int:
	for i in range(slots.size()):
		if slots[i]["item_id"] == "":
			return i
	return -1


func try_add_item(item_id: String, amount: int) -> bool:
	var slot = find_free_slot()
	if slot == -1:
		print("Inventario lleno, no se pudo recoger el item.")
		return false

	set_item(slot, item_id, amount)
	return true


# ---------- DROPEAR AL MUNDO ----------

func drop_slot(slot_index: int) -> void:
	if slot_index < 0 or slot_index >= slots.size():
		return

	var stack = slots[slot_index]
	var item_id: String = stack["item_id"]
	if item_id == "":
		return

	var world_item = WORLD_ITEM_SCENE.instantiate() as WorldItem
	if world_item == null:
		push_warning("WorldItem.tscn no tiene el script WorldItem.gd en el nodo raíz.")
		return

	world_item.item_id = item_id

	# Buscamos al jugador
	var player = get_tree().get_first_node_in_group("player")
	if player:
		var parent = player.get_parent()
		parent.add_child(world_item)

		# Posición base = posición ACTUAL del jugador
		var drop_pos: Vector2 = player.global_position

		# Intentar alinear a la celda del TileMap si existe
		var ground = parent.get_node_or_null("Tilemap_Ground")
		if ground is TileMap:
			var local: Vector2 = ground.to_local(player.global_position)
			var cell: Vector2i = ground.local_to_map(local)
			var snapped_local: Vector2 = ground.map_to_local(cell)
			drop_pos = ground.to_global(snapped_local)

		world_item.global_position = drop_pos

		# Orden de dibujo
		if world_item is CanvasItem and player is CanvasItem:
			world_item.z_as_relative = false
			player.z_as_relative = false
			world_item.z_index = player.z_index - 1

	else:
		# Fallback si no hay player
		get_tree().current_scene.add_child(world_item)
		world_item.global_position = Vector2.ZERO


	# 🔊 ------ SONIDO DE DROPEAR ITEM ------
	var audio_manager := get_node_or_null("/root/AudioManager")
	if audio_manager:
		audio_manager.play_sfx("drop_item")
	# --------------------------------------


	# Vaciar slot
	clear_slot(slot_index)
