extends Node

@export var music_name: String = ""
@export var loop: bool = true

func _ready() -> void:
        if music_name.is_empty():
                return
        AudioManager.play_music(music_name, loop)
