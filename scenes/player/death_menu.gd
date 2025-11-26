# DeathMenu.gd
extends Control

const WORLD_BOAT_SCENE_PATH := "res://scenes/worlds/world_boat_1.tscn"
const CONTROL_SCENE_PATH    := "res://scenes/Menu/control.tscn"

@onready var audio_manager: AudioManagerSingleton = get_node_or_null("/root/AudioManager")

func _ready() -> void:
	# Registramos este menú en el sistema de menús
	# Puedes cambiar "death_menu" por el nombre que uses en tu MenuManager
	if Engine.is_editor_hint():
		return # evitar registrar en el editor si no hace falta

	if MenuManager:
		MenuManager.register_menu("death_menu", self)

	visible = false


func _on_accept_button_pressed() -> void:
	# Sonido de botón (opcional)
	if audio_manager:
		audio_manager.play_sfx("button_standard")

	# Cambiar a la escena de mundo (world_boat_1)
	var err := get_tree().change_scene_to_file(WORLD_BOAT_SCENE_PATH)
	if err != OK:
		push_error("No se pudo cargar la escena: " + WORLD_BOAT_SCENE_PATH)


func _on_back_button_pressed() -> void:
	# Sonido de botón (opcional)
	if audio_manager:
		audio_manager.play_sfx("button_standard")

	# Volver a la escena de control (por ejemplo, menú principal)
	var err := get_tree().change_scene_to_file(CONTROL_SCENE_PATH)
	if err != OK:
		push_error("No se pudo cargar la escena: " + CONTROL_SCENE_PATH)
