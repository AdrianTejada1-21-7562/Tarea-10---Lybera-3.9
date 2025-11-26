extends Control

func _ready() -> void:
	AudioManager.play_music("cs_05_dramatic_theme")
	MenuManager.register_menu("customize_character_menu", self)
	await get_tree().process_frame
	_connect_button_sounds()
	visible = false


func _connect_button_sounds() -> void:
	# Detecta TODOS los botones (Button, TextureButton, BaseButton…)
	for node in find_children("", "BaseButton", true, false):
		var button: BaseButton = node
		if button == null:
			continue

		# Hover
		if not button.mouse_entered.is_connected(_on_button_hovered):
			button.mouse_entered.connect(_on_button_hovered)

		# Click
		if not button.pressed.is_connected(_on_button_pressed_sound):
			button.pressed.connect(_on_button_pressed_sound)


func _on_button_hovered() -> void:
	AudioManager.play_sfx("button_toggle")


func _on_button_pressed_sound() -> void:
	AudioManager.play_sfx("button_standard")


# BOTÓN ATRÁS → vuelve al menú de información
func _on_back_buton_pressed() -> void:
	AudioManager.play_sfx("dialog_slide_out")
	MenuManager.hide_all()
	MenuManager.show("new_character_info_menu")


# BOTÓN FINAL → ahora sí manda al Capítulo 1
func _on_button_pressed() -> void:
	AudioManager.play_sfx("jingle_gain_achievement")
	MenuManager.hide_all()
	get_tree().change_scene_to_file("res://scenes/Menu/History/Capitulo 1 - Inicio/Scene Control.tscn")
