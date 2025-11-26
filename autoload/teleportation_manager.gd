extends Node

const TELEPORT_FADE_SCENE = preload("res://vfx/teleport_fade.tscn")

var _entrances: Dictionary = {}
var _pending_destination: Dictionary = {}
var _player: Node = null
var _fade_layer: Node = null
var _is_fading: bool = false
var _player_frozen: bool = false
var _player_prev_process_state: Dictionary = {
	"physics": true,
	"process": false,
	"input": false,
}

func register_entrance(entrance: Node) -> void:
	if entrance == null:
		return
	var entrance_id: StringName = entrance.get("entrance_id")
	if entrance_id == StringName():
		push_warning("Teleport entrance '%s' is missing an entrance_id." % entrance.name)
		return
	_entrances[entrance_id] = entrance
	_try_complete_pending_spawn()

func unregister_entrance(entrance: Node) -> void:
	if entrance == null:
		return
	var entrance_id: StringName = entrance.get("entrance_id")
	if _entrances.get(entrance_id) == entrance:
		_entrances.erase(entrance_id)

func register_player(player: Node) -> void:
	_player = player
	if _player != null:
		_player_prev_process_state.physics = _player.is_physics_processing()
		_player_prev_process_state.process = _player.is_processing()
		_player_prev_process_state.input = _player.is_processing_input()
	_try_complete_pending_spawn()

func unregister_player(player: Node) -> void:
	if _player == player:
		_player = null

func request_teleport(from_entrance: Node) -> void:
	if from_entrance == null:
		return
	if _is_fading:
		return
	var target_id: StringName = from_entrance.get("target_entrance_id")
	if target_id == StringName():
		push_warning("Teleport entrance '%s' has no target_entrance_id set." % from_entrance.name)
		return
	var scene_path: String = from_entrance.get("target_scene_path")
	_pending_destination.clear()
	_pending_destination["entrance_id"] = target_id
	_pending_destination["scene_path"] = scene_path
	if from_entrance.has_method("disable_temporarily"):
		from_entrance.disable_temporarily()
	_freeze_player()
	var focus_position: Vector2 = _get_node_global_position(from_entrance)
	if is_instance_valid(_player):
		focus_position = _get_node_global_position(_player)
	AudioManager.play_sfx("cast_spell_success_soul")
	_start_fade_in(focus_position)

func _start_fade_in(focus_position: Vector2) -> void:
	_is_fading = true
	var fade: Node = _ensure_fade_layer()
	if fade.has_method("set_focus_world_position"):
		fade.set_focus_world_position(focus_position)
	if not fade.is_connected("fade_in_finished", Callable(self, "_on_fade_in_finished")):
		fade.connect("fade_in_finished", Callable(self, "_on_fade_in_finished"))
	fade.play_fade_in()

func _on_fade_in_finished() -> void:
	var scene_path: String = _pending_destination.get("scene_path", "")
	if scene_path != "":
		_entrances.clear()
		get_tree().change_scene_to_file(scene_path)
	else:
		_try_complete_pending_spawn()

func _try_complete_pending_spawn() -> void:
	if _pending_destination.is_empty():
		return
	if _player == null:
		return
	var target_id: StringName = _pending_destination.get("entrance_id", StringName())
	if target_id == StringName():
		return
	var target: Node = _entrances.get(target_id)
	if target == null:
		return
	if target.has_method("get_spawn_position"):
		_player.global_position = target.get_spawn_position()
	else:
		_player.global_position = target.global_position
	if target.has_method("disable_temporarily"):
		target.disable_temporarily()
	_pending_destination.clear()
	_restore_player_processing()
	AudioManager.play_sfx("use_heal_skill")
	var fade: Node = _ensure_fade_layer()
	if not fade.is_connected("fade_out_finished", Callable(self, "_on_fade_out_finished")):
		fade.connect("fade_out_finished", Callable(self, "_on_fade_out_finished"))
	fade.play_fade_out()
	_is_fading = false

func _on_fade_out_finished() -> void:
	if is_instance_valid(_fade_layer):
		_fade_layer.queue_free()
	_fade_layer = null

func _get_node_global_position(node: Node) -> Vector2:
	if node is Node2D:
		return (node as Node2D).global_position
	return Vector2.ZERO

func _ensure_fade_layer() -> Node:
	if not is_instance_valid(_fade_layer):
		_fade_layer = TELEPORT_FADE_SCENE.instantiate()
		get_tree().root.add_child(_fade_layer)
	return _fade_layer

func _freeze_player() -> void:
	if not is_instance_valid(_player):
		return
	_player_prev_process_state.physics = _player.is_physics_processing()
	_player_prev_process_state.process = _player.is_processing()
	_player_prev_process_state.input = _player.is_processing_input()
	if "velocity" in _player:
		_player.velocity = Vector2.ZERO
	if _player.has_method("set_physics_process"):
		_player.set_physics_process(false)
	if _player.has_method("set_process"):
		_player.set_process(false)
	if _player.has_method("set_process_input"):
		_player.set_process_input(false)
	_player_frozen = true

func _restore_player_processing() -> void:
	if not _player_frozen:
		return
	if not is_instance_valid(_player):
		_player_frozen = false
		return
	if "velocity" in _player:
		_player.velocity = Vector2.ZERO
	if _player.has_method("set_physics_process"):
		_player.set_physics_process(_player_prev_process_state.physics)
	if _player.has_method("set_process"):
		_player.set_process(_player_prev_process_state.process)
	if _player.has_method("set_process_input"):
		_player.set_process_input(_player_prev_process_state.input)
	_player_frozen = false
