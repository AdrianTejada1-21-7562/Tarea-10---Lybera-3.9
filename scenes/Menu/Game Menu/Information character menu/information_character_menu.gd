extends Control

func _ready() -> void:
	MenuManager.register_menu("InformationCharacterMenu", self)
	
func _on_close_button_pressed() -> void:
	visible = false


func _on_back_button_pressed() -> void:
	MenuManager.show("main")
