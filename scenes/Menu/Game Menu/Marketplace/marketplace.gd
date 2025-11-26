extends Control


func _ready() -> void:
	MenuManager.register_menu("marketplace", self) #esto es para registrar el nombre del menu
	visible = false


func _on_exit_menu_button_pressed() -> void:
	visible = false
