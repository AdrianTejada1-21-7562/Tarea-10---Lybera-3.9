extends Control

func _ready() -> void:
	MenuManager.register_menu("main", self) #esto es para registrar el nombre del menu
	visible = false

#esto es para mostrarnos el menu que regsitramos
func _on_help_button_pressed() -> void:
	MenuManager.show("help_menu")

func _on_information_character_button_pressed() -> void:
	MenuManager.show("InformationCharacterMenu")

func _on_options_button_pressed() -> void:
	MenuManager.show("settings")


func _on_close_button_pressed() -> void:
	# Ocultamos cualquier menú antes de irnos (opcional)
	MenuManager.hide_all()

	# Cambiamos de escena COMPLETAMENTE hacia el menú principal del juego
	get_tree().change_scene_to_file("res://scenes/Menu/main_menu.tscn")


func _on_exit_menu_button_pressed() -> void:
	visible = false
