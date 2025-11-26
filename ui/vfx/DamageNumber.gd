extends Node2D

@export var rise_pixels: float = 28.0
@export var lifetime: float = 0.75
@export var start_scale: float = 1.0
@export var end_scale: float = 1.0

func setup(amount: int, is_crit: bool, color: Color) -> void:
		var label: Label = get_node_or_null("Label")
		if label == null:
				return
		label.text = str(amount)
		label.modulate = color
		scale = Vector2(start_scale, start_scale)
		var fade_color: Color = Color(color.r, color.g, color.b, 0.0)
		var target_position: Vector2 = global_position + Vector2(0.0, -rise_pixels)
		var tween: Tween = create_tween()
		if tween == null:
				queue_free()
				return
		tween.set_trans(Tween.TRANS_SINE)
		tween.set_ease(Tween.EASE_OUT)
		tween.tween_property(self, "global_position", target_position, lifetime)
		var fade_tween: Tween = tween.parallel()
		fade_tween.tween_property(label, "modulate", fade_color, lifetime)
		if start_scale != end_scale:
				var scale_tween: Tween = tween.parallel()
				var target_scale: Vector2 = Vector2(end_scale, end_scale)
				scale_tween.tween_property(self, "scale", target_scale, lifetime)
		tween.finished.connect(Callable(self, "_on_tween_finished"))

func _on_tween_finished() -> void:
		queue_free()
