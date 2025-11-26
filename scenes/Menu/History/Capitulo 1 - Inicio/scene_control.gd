# res://scenes/Menu/History/Capitulo 1 - Inicio/scene_control.gd
extends Control

func _ready() -> void:
	# La música del capítulo suena aquí, no en cada escena
	AudioManager.play_music("cs_09_long_way")
	await get_tree().process_frame
	_show_scene_1()

func _show_scene_1() -> void:
	# Espera a que Scene 1 se registre en el MenuManager
	while not MenuManager.menus.has("chapter1_scene1"):
		await get_tree().process_frame

	MenuManager.hide_all()
	MenuManager.show("chapter1_scene1")
