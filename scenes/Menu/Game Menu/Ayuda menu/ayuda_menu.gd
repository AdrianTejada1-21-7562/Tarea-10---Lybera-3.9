extends Control

func _ready() -> void:
	MenuManager.register_menu("help_menu", self)
	visible = false

func _on_back_button_pressed() -> void:
	MenuManager.show("main")
