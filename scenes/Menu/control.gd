extends Control

func _ready() -> void:
	await get_tree().process_frame
	_show_main_menu()


func _show_main_menu() -> void:
	while not MenuManager.menus.has("main_menu"):
		await get_tree().process_frame
	MenuManager.hide_all()
	MenuManager.show("main_menu")
