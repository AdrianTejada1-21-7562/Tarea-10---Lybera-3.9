extends Node
class_name SpeedComponent

# Tamaño del tile en píxeles
@export var tile_size: int = 83
# Duración (en segundos) para recorrer un tile
@export var move_duration: float = 0.75
# Permitir diagonales (false = solo arriba/abajo/izq/der)
@export var can_diagonal: bool = false
# Si está activado, este componente leerá el input del jugador
@export var use_input: bool = false
# Ruta opcional al CharacterBody2D controlado; si se deja vacío buscará en ancestros
@export var body_path: NodePath

signal step_completed(new_position: Vector2)
signal step_started(dir: Vector2)

var owner_body: CharacterBody2D
var moving: bool = false
var direction: Vector2 = Vector2.ZERO
var start_pos: Vector2 = Vector2.ZERO
var target_pos: Vector2 = Vector2.ZERO
var tile_speed: float = 0.0

func _ready() -> void:
	owner_body = _resolve_body()
	if owner_body == null:
		push_warning("SpeedComponent no encontró CharacterBody2D (asigna body_path o colócalo en ancestros).")
	tile_speed = float(tile_size) / max(move_duration, 0.001)
	set_physics_process(true)

func _physics_process(_delta: float) -> void:
	if owner_body == null:
		return

	if use_input:
		_process_input()

	if moving:
		owner_body.velocity = direction * tile_speed
		owner_body.move_and_slide()

		var traveled: float = (owner_body.global_position - start_pos).dot(direction)
		if traveled >= tile_size - 0.1:
			owner_body.global_position = target_pos
			owner_body.velocity = Vector2.ZERO
			moving = false
			emit_signal("step_completed", target_pos)
	else:
		owner_body.velocity = Vector2.ZERO

# ---------- API ----------
func request_step(dir: Vector2) -> bool:
	if owner_body == null or moving:
		return false
	dir = _cardinalize(dir)
	if dir == Vector2.ZERO:
		return false

	start_pos = _snap_to_grid(owner_body.global_position)
	target_pos = start_pos + dir * tile_size

	# Evita el paso si hay colisión hacia el destino
	if owner_body.test_move(owner_body.transform, dir * tile_size):
		return false

	direction = dir
	moving = true
	owner_body.global_position = start_pos
	emit_signal("step_started", direction)
	return true

func is_moving() -> bool:
	return moving

func get_speed() -> float:
	return tile_speed

func set_speed(pixels_per_sec: float) -> void:
	tile_speed = max(pixels_per_sec, 0.0)
	move_duration = tile_size / max(tile_speed, 0.001)

# ---------- Entrada (si use_input = true) ----------
func process_input() -> void:
	_process_input()

func _process_input() -> void:
	if moving or owner_body == null:
		return
	var dir: Vector2 = Vector2(
		Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left"),
		Input.get_action_strength("ui_down")  - Input.get_action_strength("ui_up")
	)
	if dir == Vector2.ZERO:
		return
	request_step(dir)

# ---------- Utilidades ----------
func _snap_to_grid(p: Vector2) -> Vector2:
	return Vector2(round(p.x / tile_size) * tile_size, round(p.y / tile_size) * tile_size)

func _cardinalize(v: Vector2) -> Vector2:
	if v == Vector2.ZERO:
		return v
	if not can_diagonal:
		return Vector2(signf(v.x), 0) if absf(v.x) > absf(v.y) else Vector2(0, signf(v.y))
	return v.normalized()

func _resolve_body() -> CharacterBody2D:
	# 1) Usar body_path si está asignado
	if body_path != NodePath():
		var n: Node = get_node_or_null(body_path)
		return n as CharacterBody2D

	# 2) Buscar un CharacterBody2D en los ancestros
	var cursor: Node = self
	while cursor.get_parent() != null:
		cursor = cursor.get_parent()
		if cursor is CharacterBody2D:
			return cursor as CharacterBody2D
	return null
