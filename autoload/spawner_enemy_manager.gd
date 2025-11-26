extends Node

const SPAWNER_SCRIPT: Script = preload("res://scenes/enemies/SpawnerEnemy.gd")

@export var default_enemy_scene: PackedScene = preload("res://scenes/enemies/Hellhound/enemies_hellhound.tscn")
@export var default_respawn_time: float = 30.0
@export var default_telegraph_node: NodePath = NodePath("RespawnIndicator")
@export var default_telegraph_duration: float = 30.0
@export var search_root: NodePath = NodePath("")

var _handled_markers: Dictionary = {}

func _ready() -> void:
	if not get_tree().is_connected("node_added", Callable(self, "_on_node_added")):
		get_tree().connect("node_added", Callable(self, "_on_node_added"))
	if not get_tree().is_connected("scene_changed", Callable(self, "_on_scene_changed")):
		get_tree().connect("scene_changed", Callable(self, "_on_scene_changed"))
	_scan_scene()

func _on_scene_changed(_new_scene: Node) -> void:
	_scan_scene()

func _scan_scene() -> void:
	_handled_markers.clear()
	var root: Node = _get_search_root()
	if root == null:
		return
	var markers: Array = []
	markers.append_array(_find_markers(root))
	for node in get_tree().get_nodes_in_group("SpawnerEnemy"):
		if node is Marker2D and _is_under_root(root, node):
			markers.append(node)
	var seen: Dictionary = {}
	for marker in markers:
		if seen.has(marker):
			continue
		seen[marker] = true
		_ensure_marker(marker)

func _on_node_added(node: Node) -> void:
	if not _matches_marker(node):
		return
	var root: Node = _get_search_root()
	if root != null and not _is_under_root(root, node):
		return
	_ensure_marker(node)

func _find_markers(root: Node) -> Array:
	var result: Array = []
	for node in root.get_children():
		if _matches_marker(node):
			result.append(node)
		if node.get_child_count() > 0:
			result.append_array(_find_markers(node))
	return result

func _matches_marker(node: Node) -> bool:
	if not (node is Marker2D):
		return false
	if node.name == "SpawnerEnemy" or node.name.begins_with("SpawnerEnemy"):
		return true
	return node.is_in_group("SpawnerEnemy")

func _ensure_marker(marker: Marker2D) -> SpawnerEnemy:
	if marker == null:
		return null
	if marker is SpawnerEnemy and _handled_markers.has(marker.get_instance_id()):
		return _handled_markers[marker.get_instance_id()]
	var spawner: SpawnerEnemy = marker as SpawnerEnemy
	if spawner == null:
		spawner = _convert_marker(marker)
	_apply_defaults(spawner)
	if spawner.has_method("ensure_enemy_active"):
		spawner.call_deferred("ensure_enemy_active")
	_handled_markers[spawner.get_instance_id()] = spawner
	return spawner

func _convert_marker(marker: Marker2D) -> SpawnerEnemy:
	var spawner: SpawnerEnemy = SPAWNER_SCRIPT.new()
	spawner.global_position = marker.global_position
	spawner.global_rotation = marker.global_rotation
	spawner.global_scale = marker.global_scale
	spawner.name = marker.name
	spawner.owner = marker.owner
	var parent: Node = marker.get_parent()
	var child_index: int = marker.get_index()
	if parent != null:
		parent.remove_child(marker)
		parent.add_child(spawner)
		parent.move_child(spawner, child_index)
	else:
		add_child(spawner)
	marker.queue_free()
	return spawner

func _apply_defaults(spawner: SpawnerEnemy) -> void:
	if spawner == null:
		return
	if spawner.enemy_scene == null:
		spawner.enemy_scene = default_enemy_scene
	if spawner.respawn_time <= 0.0:
		spawner.respawn_time = default_respawn_time
	if spawner.telegraph_node == NodePath(""):
		spawner.telegraph_node = default_telegraph_node
	if spawner.telegraph_duration < 0.0:
		spawner.telegraph_duration = default_telegraph_duration

func _get_search_root() -> Node:
	if search_root == NodePath(""):
		return get_tree().current_scene
	return get_node_or_null(search_root)

func _is_under_root(root: Node, node: Node) -> bool:
	return node == root or (root != null and root.is_ancestor_of(node))
