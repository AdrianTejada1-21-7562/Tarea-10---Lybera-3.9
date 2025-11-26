@tool
extends Area2D

## Unique identifier for this entrance so it can be targeted by other teleporters.
@export var entrance_id: StringName
## Scene file path that should be loaded when the player uses this entrance.
@export_file("*.tscn") var target_scene_path: String
## Identifier of the entrance that should receive the player inside the destination scene.
@export var target_entrance_id: StringName
## Offset applied to the entrance position when the player appears at this entrance.
@export var arrival_offset: Vector2 = Vector2(0, -48)
## Internal storage for the exported spawn position while the marker is unavailable.
var _spawn_position_cache: Vector2 = Vector2(0, -48)
## Local position where the player will appear when arriving at this entrance.
@export var spawn_position: Vector2 = _spawn_position_cache:
	set(value):
		if _spawn_position_cache == value:
			return
		_spawn_position_cache = value
		_apply_spawn_position()
	get:
		var marker: Marker2D = _ensure_spawn_marker()
		if marker != null:
			return marker.position
		return _spawn_position_cache
## Internal storage for the exported rectangular trigger size.
var _area_size: Vector2 = Vector2(64, 64)
## Size of the rectangular trigger area.
@export var area_size: Vector2 = _area_size:
	set(value):
		if _area_size == value:
			return
		_area_size = value
		_update_shapes()
	get:
		return _area_size

@onready var _collision_shape: CollisionShape2D = $CollisionShape2D
@onready var _polygon: Polygon2D = $Polygon2D
@onready var _spawn_marker: Marker2D = $SpawnMarker

var _disabled_until: int = -1

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_update_shapes()
	_apply_spawn_position()
	set_physics_process(not Engine.is_editor_hint())
	if Engine.is_editor_hint():
		return
	Teleportation.register_entrance(self)

func _exit_tree() -> void:
	if Engine.is_editor_hint():
		return
	Teleportation.unregister_entrance(self)

func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _disabled_until > 0 and Engine.get_physics_frames() >= _disabled_until:
		_disabled_until = -1

func get_spawn_position() -> Vector2:
	var marker: Marker2D = _ensure_spawn_marker()
	if marker != null:
		return marker.global_position
	return global_position + arrival_offset

func disable_temporarily() -> void:
	# Prevents instant re-triggering after an arrival.
	_disabled_until = Engine.get_physics_frames() + 2

func _on_body_entered(body: Node) -> void:
	if Engine.is_editor_hint():
		return
	if _disabled_until > 0:
		return
	if not body.is_in_group("player"):
		return
	Teleportation.request_teleport(self)

func _update_shapes() -> void:
	if not is_instance_valid(_collision_shape):
		return
	var rect_shape: RectangleShape2D = _collision_shape.shape as RectangleShape2D
	var size: Vector2 = area_size
	if rect_shape:
		rect_shape.size = size
	else:
		rect_shape = RectangleShape2D.new()
		rect_shape.size = size
		_collision_shape.shape = rect_shape
	if is_instance_valid(_polygon):
		var half: Vector2 = size * 0.5
		_polygon.polygon = PackedVector2Array([
			Vector2(-half.x, -half.y),
			Vector2(half.x, -half.y),
			Vector2(half.x, half.y),
			Vector2(-half.x, half.y),
		])
		_polygon.color = Color(1.0, 0.9, 0.0, 0.35)

func _apply_spawn_position() -> void:
	var marker: Marker2D = _ensure_spawn_marker()
	if marker != null:
		marker.position = _spawn_position_cache

func _ensure_spawn_marker() -> Marker2D:
	if is_instance_valid(_spawn_marker):
		return _spawn_marker
	var marker: Node = get_node_or_null("SpawnMarker")
	if marker is Marker2D:
		_spawn_marker = marker
		if _spawn_position_cache == Vector2(0, -48) and marker.position != _spawn_position_cache:
			_spawn_position_cache = marker.position
		return marker
	return null
