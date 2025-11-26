extends Node2D

@export var radius: float = 48.0:
	set(value):
		radius = value
		_frames_dirty = true
@export var base_color: Color = Color(0.1, 0.4, 0.1, 0.35):
	set(value):
		base_color = value
		_frames_dirty = true
@export var progress_color: Color = Color(0.2, 0.9, 0.3, 0.9):
	set(value):
		progress_color = value
		_frames_dirty = true
@export var outline_width: float = 6.0:
	set(value):
		outline_width = value
		_frames_dirty = true
@export_range(4, 64) var frame_count: int = 24:
	set(value):
		frame_count = clamp(value, 4, 64)
		_frames_dirty = true
@export var texture_padding: int = 8:
	set(value):
		texture_padding = max(0, value)
		_frames_dirty = true

signal finished

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D

var _frames_dirty: bool = true
var _duration: float = 1.0

func _ready() -> void:
	if _sprite == null:
		push_error("[RespawnIndicator] Missing AnimatedSprite2D child.")
		return
	_sprite.visible = false
	_sprite.stop()
	_sprite.animation = "respawn"
	if not _sprite.animation_finished.is_connected(_on_animation_finished):
		_sprite.animation_finished.connect(_on_animation_finished)
	_ensure_frames()

func start(duration: float) -> void:
	if _sprite == null:
		return
	_duration = maxf(duration, 0.01)
	_ensure_frames()
	_sprite.speed_scale = float(_get_frame_total()) / _duration
	_sprite.animation = "respawn"
	_sprite.frame = 0
	_sprite.frame_progress = 0.0
	_sprite.visible = true
	_sprite.play("respawn")

func stop_indicator() -> void:
	if _sprite == null:
		return
	_sprite.stop()
	_sprite.visible = false
	_sprite.frame = 0
	_sprite.frame_progress = 0.0

func _on_animation_finished() -> void:
	finished.emit()
	stop_indicator()

func _ensure_frames() -> void:
	if _sprite == null:
		return
	if not _frames_dirty and _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation("respawn"):
		return
	_frames_dirty = false
	_sprite.sprite_frames = _build_frames()

func _build_frames() -> SpriteFrames:
	var sprite_frames := SpriteFrames.new()
	sprite_frames.add_animation("respawn")
	sprite_frames.set_animation_loop("respawn", false)
	var total := _get_frame_total()
	for i in total:
		var ratio := 0.0
		if total > 1:
			ratio = float(i) / float(total - 1)
		sprite_frames.add_frame("respawn", _make_frame_texture(ratio))
	return sprite_frames

func _get_frame_total() -> int:
	return max(frame_count, 1)

func _make_frame_texture(ratio: float) -> Texture2D:
	var size := int(ceil(radius * 2.0 + outline_width * 2.0 + float(texture_padding) * 2.0))
	if size <= 0:
		size = 16
	var center := Vector2(size * 0.5, size * 0.5)
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var r: float = maxf(radius, 1.0)
	var inner: float = maxf(r - outline_width, 0.0)
	for y in size:
		for x in size:
			var pos := Vector2(float(x) + 0.5, float(y) + 0.5)
			var dist := pos.distance_to(center)
			if dist <= r:
				image.set_pixel(x, y, base_color)
			if dist < inner or dist > r:
				continue
			var angle := fposmod((pos - center).angle() + PI * 0.5, TAU)
			if angle <= TAU * ratio:
				image.set_pixel(x, y, progress_color)
	return ImageTexture.create_from_image(image)
