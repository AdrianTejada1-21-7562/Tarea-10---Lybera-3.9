extends Node
# Gestor central de menús para Lybera

# Diccionario: "id_del_menu" -> referencia al nodo del menú
var menus = {}

# Registrar un menú en el sistema.
# Se llama desde cada menú en su _ready().
func register_menu(id: String, menu_node: CanvasItem) -> void:
	if menu_node == null:
		push_warning("Intentando registrar un menú nulo con id: " + id)
		return

	menus[id] = menu_node
	_set_menu_visibility(menu_node, false)


# Mostrar un solo menú por id y ocultar todos los demás
func show(id: String) -> void:
	hide_all()

	if menus.has(id):
		var menu_to_show = menus[id]
		if menu_to_show != null:
			_set_menu_visibility(menu_to_show, true)


# Ocultar todos los menús
func hide_all() -> void:
	for menu in menus.values():
		if menu != null:
			_set_menu_visibility(menu, false)


func _set_menu_visibility(menu_node: Node, is_visible: bool) -> void:
	if "visible" in menu_node:
		menu_node.visible = is_visible
	_set_canvas_layers_visibility(menu_node, is_visible)


func _set_canvas_layers_visibility(node: Node, is_visible: bool) -> void:
	for child in node.get_children():
		if child is CanvasLayer and "visible" in child:
			child.visible = is_visible
		_set_canvas_layers_visibility(child, is_visible)


# ===============================
#      ATAJO: TECLA ESCAPE
# ===============================

# Este método escucha todos los inputs del juego
func _input(event: InputEvent) -> void:
	# "ui_cancel" está asignado a ESC en tu proyecto
	if event.is_action_pressed("ui_cancel"):
		_toggle_main_menu()


# Alterna el menú principal:
# si está visible → lo oculta
# si está oculto → lo muestra
func _toggle_main_menu() -> void:
	var main_id = "main_menu"

	if not menus.has(main_id):
		push_warning("MenuManager: No existe un menú registrado como 'main_menu'")
		return

	var main_menu = menus[main_id]

	if main_menu.visible:
		hide_all()
	else:
		show(main_id)
