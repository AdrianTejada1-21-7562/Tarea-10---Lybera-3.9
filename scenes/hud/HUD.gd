extends CanvasLayer

@onready var health_bar: TextureProgressBar = $"UIRoot/MarginContainer/Status player organization/Status_player/HealthContainer/HealthBar"
@onready var health_label: Label = $"UIRoot/MarginContainer/Status player organization/Status_player/HealthContainer/HealthBar/Health_Label"
@onready var mana_bar: TextureProgressBar = $"UIRoot/MarginContainer/Status player organization/Status_player/ManaContainer/ManaBar"
@onready var mana_label: Label = $"UIRoot/MarginContainer/Status player organization/Status_player/ManaContainer/ManaBar/Mana_Label"
@onready var exp_bar: TextureProgressBar = $"UIRoot/MarginContainer/Status player organization/Status_player/ExpContainer/ExpBar"
@onready var exp_label: Label = $"UIRoot/MarginContainer/Status player organization/Status_player/ExpContainer/ExpBar/Exp_Label"
@onready var level_label: Label = $"UIRoot/MarginContainer/Status player organization/Status_player/LevelContainer/Level_Label"
@onready var target_panel: Control = $UIRoot/TargetPanel
@onready var monster_bar: TextureProgressBar = $UIRoot/TargetPanel/Monster_Barra
@onready var monster_label: Label = $UIRoot/TargetPanel/Monster_Label
@onready var menu: Control = $menus/Menu

# 🔊 AudioManager (ajusta la ruta si tu autoload se llama distinto)
@onready var audio_manager: AudioManagerSingleton = get_node_or_null("/root/AudioManager")

@export var world_item_scene: PackedScene
@export var default_item_id: String = ""

var current_target: Node = null
var _target_tree_exit_cb: Callable = Callable()  # guardamos el callback para conectar/desconectar


func _ready() -> void:
	# Suscribe HUD a los eventos del jugador
	Bus.player_health_changed.connect(_on_player_health_changed)
	Bus.player_mana_changed.connect(_on_player_mana_changed)
	Bus.xp_changed.connect(_on_xp_changed)
	Bus.level_changed.connect(_on_level_changed)
	Bus.target_changed.connect(_on_target_changed)
	Bus.target_health_changed.connect(_on_target_health_changed)

	_update_target_visibility()
	visible = false

	if default_item_id != "":
		InventoryData.set_item(0, default_item_id, 1)


func _process(_delta: float) -> void:
	# Actualiza la visibilidad según el estado del enemigo (solo en CHASE/ATTACK)
	_update_target_visibility()


func _on_player_health_changed(current: int, maximum: int) -> void:
	health_bar.max_value = maximum
	health_bar.value = current
	health_label.text = "%d/%d" % [current, maximum]

	if maximum <= 0:
		return

	var health_percent := float(current) / float(maximum)

	# 🔊 VIDA BAJA (< 30%)
	if health_percent <= 0.30:
		if audio_manager:
			audio_manager.play_sfx("player_low_health")
		else:
			push_warning("HUD: AudioManager no encontrado en /root/AudioManager")


func _on_player_mana_changed(current: int, maximum: int) -> void:
	mana_bar.max_value = maximum
	mana_bar.value = current
	mana_label.text = "%d/%d" % [current, maximum]


func _on_xp_changed(current: int, to_next: int) -> void:
	var max_value: int = max(to_next, 1)
	exp_bar.max_value = max_value
	exp_bar.value = clamp(current, 0, max_value)
	var remaining: int = max(to_next - current, 0)
	exp_label.text = str(remaining)


func _on_level_changed(level: int) -> void:
	level_label.text = str(level)


func _on_target_changed(target: Node) -> void:
	# Desconecta señal previa (si la había) para evitar duplicados
	if current_target != null and is_instance_valid(current_target) and _target_tree_exit_cb.is_valid():
		if current_target.tree_exited.is_connected(_target_tree_exit_cb):
			current_target.tree_exited.disconnect(_target_tree_exit_cb)

	current_target = target

	if is_instance_valid(current_target):
		monster_label.text = _format_target_name(current_target)

		# Conecta a tree_exited con ONE_SHOT correcto en Godot 4
		_target_tree_exit_cb = Callable(self, "_on_current_target_tree_exited")
		current_target.tree_exited.connect(_target_tree_exit_cb, Object.CONNECT_ONE_SHOT)
	else:
		monster_label.text = ""
		_target_tree_exit_cb = Callable()  # resetea el callable

	_update_target_visibility()


func _on_target_health_changed(current: int, maximum: int) -> void:
	monster_bar.max_value = maximum
	monster_bar.value = current
	_update_target_visibility()


func _on_current_target_tree_exited() -> void:
	# Si el objetivo salió del árbol, lo limpiamos y ocultamos el panel
	current_target = null
	_update_target_visibility()


func _update_target_visibility() -> void:
	var visible_in_combat: bool = _is_enemy_in_combat(current_target)
	monster_bar.visible = visible_in_combat
	monster_label.visible = visible_in_combat
	if target_panel:
		target_panel.visible = visible_in_combat


func _is_enemy_in_combat(target: Node) -> bool:
	if target == null or not is_instance_valid(target):
		return false
	# Requiere que el enemigo tenga 'state' y 'State' (enum) como en tus scripts
	if "state" in target and "State" in target:
		var s = target.state
		return s == target.State.ATTACK or s == target.State.CHASE
	# Si no tiene esos campos, no mostramos
	return false


func _format_target_name(target: Node) -> String:
	if target == null:
		return ""
	if target.has_method("get_display_name"):
		return str(target.get_display_name())
	if "display_name" in target:
		return str(target.display_name)
	return target.name


func _on_menu_button_pressed() -> void:
	menu.visible = true


func _on_marketplace_button_pressed() -> void:
	MenuManager.show("marketplace")


func _on_texture_button_pressed() -> void:
	MenuManager.show("InformationCharacterMenu")


func _unhandled_input(event: InputEvent) -> void:
	# Se llama solo cuando el input NO fue manejado por la UI
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		var drag_data = get_viewport().gui_get_drag_data()
		if typeof(drag_data) == TYPE_DICTIONARY and drag_data.get("type") == "inventory_item":
			_drop_item_on_world(drag_data)


func _drop_item_on_world(drag_data: Dictionary) -> void:
	if world_item_scene == null:
		push_warning("HUD: world_item_scene no asignado, no se puede dropear al mundo.")
		return

	var item_id: String = drag_data.get("item_id", "")
	var from_slot = int(drag_data.get("from_slot", -1))
	if item_id == "" or from_slot < 0:
		return

	# 1) Instanciar ítem en el mundo
	var world_item = world_item_scene.instantiate()
	world_item.item_id = item_id

	# 2) Colocar en la posición del jugador
	var player = get_tree().get_first_node_in_group("player")
	if player:
		world_item.global_position = player.global_position
	else:
		world_item.global_position = Vector2.ZERO

	get_tree().current_scene.add_child(world_item)

	# 3) Borrar del inventario
	InventoryData.clear_slot(from_slot)
