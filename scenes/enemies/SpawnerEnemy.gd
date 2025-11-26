extends Marker2D
class_name SpawnerEnemy

const DEFAULT_TELEGRAPH_SCENE: PackedScene = preload("res://vfx/respawn_indicator.tscn")

@export var enemy_scene: PackedScene = preload("res://scenes/enemies/Hellhound/enemies_hellhound.tscn")
@export var respawn_time: float = 30.0
@export var telegraph_node: NodePath = NodePath("")
@export var telegraph_duration: float = 30.0
@export var spawn_effect_enabled: bool = false
@export var spawn_effect_scene: PackedScene = DEFAULT_TELEGRAPH_SCENE
@export var spawn_effect_duration: float = 0.65

var _current_enemy: Node2D = null
var _respawn_time_left: float = 0.0
var _telegraph_started: bool = false
var _telegraph_cached: Node = null

func _ready() -> void:
	_ensure_telegraph()
	_stop_telegraph()
	_spawn_enemy()

func ensure_enemy_active() -> void:
	if _current_enemy != null and is_instance_valid(_current_enemy):
		return
	_telegraph_started = false
	_respawn_time_left = 0.0
	_stop_telegraph()
	_spawn_enemy()

func _process(delta: float) -> void:
	if _respawn_time_left <= 0.0:
		set_process(false)
		return
	_respawn_time_left = maxf(0.0, _respawn_time_left - delta)
	if not _telegraph_started and telegraph_duration > 0.0:
		if _respawn_time_left <= minf(respawn_time, telegraph_duration):
			_telegraph_started = true
			_start_telegraph(maxf(_respawn_time_left, 0.0))
	if _respawn_time_left <= 0.0:
		_stop_telegraph()
		_spawn_enemy()

func _spawn_enemy() -> void:
	if enemy_scene == null:
		push_error("[SpawnerEnemy] 'enemy_scene' no está asignado.")
		return
	var enemy: Node = enemy_scene.instantiate()
	if enemy == null:
		push_error("[SpawnerEnemy] No se pudo instanciar el enemigo.")
		return
	var parent: Node = get_parent()
	if parent == null:
		push_error("[SpawnerEnemy] El spawner necesita un padre válido para colocar al enemigo.")
		return
	if parent.is_inside_tree():
		parent.call_deferred("add_child", enemy)
	else:
		parent.add_child(enemy)
	if enemy is Node2D:
		var enemy_2d: Node2D = enemy
		enemy_2d.global_position = global_position
		_current_enemy = enemy_2d
	else:
		_current_enemy = null
	_attach_enemy_to_spawner(enemy)
	var died_cb: Callable = Callable(self, "_on_enemy_died")
	if enemy.has_signal("died") and not enemy.died.is_connected(died_cb):
		enemy.died.connect(died_cb)
	enemy.tree_exited.connect(Callable(self, "_on_enemy_tree_exited").bind(enemy), CONNECT_ONE_SHOT)
	_respawn_time_left = 0.0
	_telegraph_started = false
	set_process(false)
	_play_spawn_effect()

func _attach_enemy_to_spawner(enemy: Node) -> void:
	if enemy == null:
		return
	if enemy.has_method("set_spawner"):
		enemy.call("set_spawner", self)
		return
	if "spawner" in enemy:
		enemy.spawner = self

func _on_enemy_died(_from: Node) -> void:
	_current_enemy = null
	_begin_respawn()

func _on_enemy_tree_exited(enemy: Node) -> void:
	if enemy == _current_enemy:
		_current_enemy = null
		_begin_respawn()

func _begin_respawn() -> void:
	if respawn_time <= 0.0:
		_stop_telegraph()
		_spawn_enemy()
		return
	_respawn_time_left = respawn_time
	_telegraph_started = true
	_start_telegraph(_respawn_time_left)
	set_process(true)

func _ensure_telegraph() -> void:
	if telegraph_node != NodePath(""):
		var existing: Node = get_node_or_null(telegraph_node)
		if existing != null:
			_telegraph_cached = existing
			return
	if DEFAULT_TELEGRAPH_SCENE == null:
		return
	var telegraph: Node2D = DEFAULT_TELEGRAPH_SCENE.instantiate()
	telegraph.name = "RespawnIndicator"
	telegraph.position = Vector2.ZERO
	add_child(telegraph)
	telegraph_node = telegraph.get_path()
	_telegraph_cached = telegraph

func _start_telegraph(duration: float) -> void:
	var telegraph: Node = _get_telegraph()
	if telegraph == null:
		return
	if telegraph is CanvasItem:
		telegraph.visible = true
	if telegraph.has_method("start"):
		telegraph.call("start", maxf(duration, 0.01))
	elif telegraph.has_method("play"):
		telegraph.call("play")

func _stop_telegraph() -> void:
	var telegraph: Node = _get_telegraph()
	if telegraph == null:
		return
	if telegraph.has_method("stop_indicator"):
		telegraph.call("stop_indicator")
	elif telegraph.has_method("stop"):
		telegraph.call("stop")
	if telegraph is CanvasItem:
		telegraph.visible = false

func _get_telegraph() -> Node:
	if _telegraph_cached != null:
		return _telegraph_cached
	if telegraph_node == NodePath(""):
		return null
	_telegraph_cached = get_node_or_null(telegraph_node)
	return _telegraph_cached

func _play_spawn_effect() -> void:
	if not spawn_effect_enabled:
		return
	if spawn_effect_scene == null:
		return
	var effect: Node = spawn_effect_scene.instantiate()
	if effect == null:
		return
	effect.name = "SpawnEffect"
	if effect is Node2D:
		(effect as Node2D).global_position = global_position
	add_child(effect)
	if effect.has_method("start"):
		effect.call("start", maxf(spawn_effect_duration, 0.01))
	elif effect.has_method("play"):
		effect.call("play")
	if effect.has_signal("finished") and not effect.finished.is_connected(effect.queue_free):
		effect.finished.connect(effect.queue_free)
	elif effect.has_method("queue_free"):
		effect.call_deferred("queue_free")
