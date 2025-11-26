############################
#                          #
#       MENÚ PRINCIPAL     #
#                          #
############################

extends Control

func _ready() -> void:
	AudioManager.play_music("cs_06_happy_theme")
	MenuManager.register_menu("main_menu", self)
	# Espera un frame para asegurarte de que todos los botones están en el árbol
	await get_tree().process_frame
	_connect_button_sounds()
	visible = false


func _connect_button_sounds() -> void:
	# Captura TODOS los botones que hereden de BaseButton (Button, TextureButton, etc.)
	for node in find_children("", "BaseButton", true, false):
		var button: BaseButton = node
		if button == null:
			continue

		# Sonido al pasar el mouse por encima
		if not button.mouse_entered.is_connected(_on_button_hovered):
			button.mouse_entered.connect(_on_button_hovered)

		# Sonido genérico al presionar
		if not button.pressed.is_connected(_on_button_pressed_sound):
			button.pressed.connect(_on_button_pressed_sound)


func _on_button_hovered() -> void:
	AudioManager.play_sfx("button_toggle")


func _on_button_pressed_sound() -> void:
	AudioManager.play_sfx("button_standard")


func _on_configuration_button_pressed() -> void:
	AudioManager.play_sfx("dialog_slide_in")
	MenuManager.hide_all()
	MenuManager.show("options_menu")


func _on_information_button_pressed() -> void:
	AudioManager.play_sfx("dialog_slide_in")
	MenuManager.hide_all()
	MenuManager.show("information_menu")


func _on_play_button_pressed() -> void:
	AudioManager.play_sfx("dialog_slide_in")
	MenuManager.hide_all()
	MenuManager.show("new_character_menu")


func _on_privacy_policy_button_pressed() -> void:
	AudioManager.play_sfx("dialog_slide_in")
	MenuManager.hide_all()
	MenuManager.show("privacy_menu")


func _on_exit_button_pressed() -> void:
	AudioManager.play_sfx("attack_failed_01")
	get_tree().quit()
