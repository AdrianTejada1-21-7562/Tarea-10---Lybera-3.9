# res://scenes/Menu/History/Capitulo 1 - Inicio/scene_1.gd
extends Control

func _ready() -> void:
	MenuManager.register_menu("chapter1_scene1", self)
	await get_tree().process_frame
	_connect_button_sounds()
	visible = false


func _connect_button_sounds() -> void:
	# Captura TODOS los botones: Button, TextureButton, etc.
	for node in find_children("", "BaseButton", true, false):
		var button: BaseButton = node
		if button == null:
			continue

		# Hover sound
		if not button.mouse_entered.is_connected(_on_button_hovered):
			button.mouse_entered.connect(_on_button_hovered)

		# Press sound
		if not button.pressed.is_connected(_on_button_pressed_sound):
			button.pressed.connect(_on_button_pressed_sound)


func _on_button_hovered() -> void:
	AudioManager.play_sfx("button_toggle")


func _on_button_pressed_sound() -> void:
	AudioManager.play_sfx("button_standard")


func _on_character_info_right_buton_pressed() -> void:
	AudioManager.play_sfx("dialog_slide_in")
	MenuManager.show("chapter1_scene2")
