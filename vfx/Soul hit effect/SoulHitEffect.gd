extends Node2D

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D

func _ready() -> void:
	# Este nodo y su sprite se dibujan por encima de los demás
	z_as_relative = false
	z_index = 1000

	if anim != null:
		anim.z_as_relative = false
		anim.z_index = 1000
		anim.play("default")
		if not anim.animation_finished.is_connected(_on_anim_finished):
			anim.animation_finished.connect(_on_anim_finished)


func _on_anim_finished() -> void:
	queue_free()
