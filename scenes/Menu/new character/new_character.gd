##########################################
#                                        #
#   CONFIGURACIÓN DE NUEVO PERSONAJE     #
#                                        #
##########################################

extends Control

func _ready() -> void:
	AudioManager.play_music("cs_06_happy_theme")
	MenuManager.register_menu("new_character_menu", self)
	await get_tree().process_frame
	_connect_button_sounds()
	visible = false


func _connect_button_sounds() -> void:
	# Captura TODOS los botones (Button, TextureButton, etc.)
	for node in find_children("", "BaseButton", true, false):
		var button: BaseButton = node
		if button == null:
			continue

		# Sonido de hover
		if not button.mouse_entered.is_connected(_on_button_hovered):
			button.mouse_entered.connect(_on_button_hovered)

		# Sonido al presionar
		if not button.pressed.is_connected(_on_button_pressed_sound):
			button.pressed.connect(_on_button_pressed_sound)


func _on_button_hovered() -> void:
	AudioManager.play_sfx("button_toggle")


func _on_button_pressed_sound() -> void:
	AudioManager.play_sfx("button_standard")


# BOTÓN ATRÁS → vuelve al menú principal
func _on_back_buton_pressed() -> void:
	AudioManager.play_sfx("dialog_slide_out")
	MenuManager.hide_all()
	MenuManager.show("main_menu")


# BOTÓN SIGUIENTE → avanza al menú de información
func _on_button_pressed() -> void:
	AudioManager.play_sfx("dialog_slide_in")
	MenuManager.hide_all()
	MenuManager.show("new_character_info_menu")
