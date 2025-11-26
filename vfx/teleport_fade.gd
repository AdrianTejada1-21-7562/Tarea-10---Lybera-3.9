extends CanvasLayer

signal fade_in_finished
signal fade_out_finished

const FADE_IN_DURATION = 0.4
const FADE_OUT_DURATION = 0.35

@onready var _overlay: ColorRect = $Overlay

var _current_tween: Tween = null

func _ready() -> void:
	layer = max(layer, 100)
	if _overlay:
		_overlay.visible = false
		_set_overlay_alpha(0.0)

func play_fade_in() -> void:
	if not is_inside_tree():
		await ready
	if _overlay == null:
		fade_in_finished.emit()
		return
	_start_tween()
	_overlay.visible = true
	_set_overlay_alpha(0.0)
	_current_tween.tween_property(_overlay, "modulate:a", 1.0, FADE_IN_DURATION)
	await _current_tween.finished
	fade_in_finished.emit()

func play_fade_out() -> void:
	if not is_inside_tree():
		await ready
	if _overlay == null:
		fade_out_finished.emit()
		return
	_start_tween()
	_overlay.visible = true
	_set_overlay_alpha(1.0)
	_current_tween.tween_property(_overlay, "modulate:a", 0.0, FADE_OUT_DURATION)
	await _current_tween.finished
	_overlay.visible = false
	fade_out_finished.emit()

func set_focus_world_position(world_position: Vector2) -> void:
	pass

func reset_focus() -> void:
	pass

func _apply_focus(center: Vector2) -> void:
	pass

func _start_tween() -> void:
	if _current_tween:
		_current_tween.kill()
	_current_tween = create_tween()
	_current_tween.set_trans(Tween.TRANS_SINE)
	_current_tween.set_ease(Tween.EASE_IN_OUT)

func _set_overlay_alpha(value: float) -> void:
	if _overlay == null:
		return
	var color: Color = _overlay.modulate
	color.a = clamp(value, 0.0, 1.0)
	_overlay.modulate = color
