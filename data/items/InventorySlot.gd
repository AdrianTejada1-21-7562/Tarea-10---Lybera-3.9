extends Control

@export var slot_index: int = 0  # índice en InventoryData.slots

@onready var icon: TextureRect = $icon


func _ready() -> void:
	InventoryData.changed.connect(refresh)
	refresh()


func refresh() -> void:
	if slot_index < 0 or slot_index >= InventoryData.slots.size():
		icon.texture = null
		icon.visible = false
		return

	var stack = InventoryData.slots[slot_index]
	var item_id: String = stack["item_id"]

	if item_id != "":
		var def: ItemDefinition = InventoryData.ITEM_DATABASE.get_item(item_id)
		if def != null and def.icon != null:
			icon.texture = def.icon
			icon.visible = true
			return

	icon.texture = null
	icon.visible = false


# =========================
#   DRAG & DROP ENTRE SLOTS
# =========================

func _get_drag_data(at_position: Vector2) -> Variant:
	if slot_index < 0 or slot_index >= InventoryData.slots.size():
		return null

	var stack = InventoryData.slots[slot_index]
	var item_id: String = stack["item_id"]
	if item_id == "":
		return null

	var def: ItemDefinition = InventoryData.ITEM_DATABASE.get_item(item_id)
	if def == null:
		return null

	var data = {
		"type": "inventory_item",
		"from_slot": slot_index,
		"item_id": item_id,
	}

	var preview = TextureRect.new()
	preview.texture = def.icon
	preview.custom_minimum_size = icon.size
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	set_drag_preview(preview)

	return data


func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	if typeof(data) != TYPE_DICTIONARY:
		return false
	if data.get("type") != "inventory_item":
		return false
	return data.has("from_slot") and data.has("item_id")


func _drop_data(at_position: Vector2, data: Variant) -> void:
	if not _can_drop_data(at_position, data):
		return

	var from_slot = int(data["from_slot"])
	if from_slot == slot_index:
		return

	InventoryData.swap_slots(from_slot, slot_index)


# =========================
#   CLICS EN EL SLOT
# =========================

func _gui_input(event: InputEvent) -> void:
	# Clic derecho: dropear al mundo
	if event is InputEventMouseButton 	and event.button_index == MOUSE_BUTTON_RIGHT 	and event.pressed:

		if slot_index < 0 or slot_index >= InventoryData.slots.size():
			return

		var stack = InventoryData.slots[slot_index]
		if stack["item_id"] == "":
			return

		InventoryData.drop_slot(slot_index)

	# (Opcional) Clic izquierdo: aquí podrías poner "usar" el item
	# if event is InputEventMouseButton 	# and event.button_index == MOUSE_BUTTON_LEFT 	# and event.pressed:
	#     _on_left_click()
