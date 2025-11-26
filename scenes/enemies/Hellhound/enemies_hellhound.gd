#Enemies_hellhound.gd
extends CharacterBody2D

signal died(from: Node)
signal attack_started
signal attack_finished

@onready var body: AnimatedSprite2D = $Body
@onready var health_component: HealthComponent = get_node_or_null("Components/HealthComponent")
@onready var speed_component: SpeedComponent = get_node_or_null("Components/SpeedComponent")
@onready var attack_area: Area2D = get_node_or_null("AttackArea")
@onready var detection_area: Area2D = get_node_or_null("DetectionArea")
@onready var detection_shape: CollisionShape2D = detection_area.get_node_or_null("CollisionShape2D") if detection_area != null else null

var facing: String = "down"

const TILE_SIZE = 83.0
const PLAYER_LAYER_BIT = 3
const PATH_REFRESH_MS = 350

# Offsets (igual que Player) para mover el AttackArea al frente
const ATTACK_OFFSETS: Dictionary = {
	"down": Vector2(0.0, 83.0),
	"up": Vector2(0.0, -83.0),
	"left": Vector2(-83.0, 0.0),
	"right": Vector2(83.0, 0.0),
}

# Umbral de “frente” (dot product). 0.4 ≈ 66° de apertura; sube para cono más estrecho.
const ATTACK_FRONT_DOT = 0.4

enum State { PATROL, CHASE, ATTACK, RETURN }

@export var patrol_size_tiles: Vector2i = Vector2i(3, 3)
@export var patrol_pause_ms: int = 160
@export var detection_tiles: int = 5
@export var chase_exit_tiles: int = 6
@export var leash_tiles: int = 10
@export var attack_range_tiles: int = 1           # informativo; decide AttackArea
@export_range(0.1, 10.0, 0.05) var attack_cooldown: float = 1.0
@export var attack_anim_lock: float = 0.35
@export var damage_min: int = 25
@export var damage_max: int = 45
@export var require_los: bool = false #ni idea pero falla y me causo muchos problemas
@export var world_collision_mask: int = 1
@export var group_alert_tiles: int = 6
@export var min_step_interval_ms: int = 120
@export var spawn_align_to_grid: bool = true
@export var damage_type: StringName = &"fire"
@export var resistances: Dictionary = { "fire": 0.5, "ice": -0.5 }

var state: State = State.PATROL
var spawn_position: Vector2 = Vector2.ZERO
var patrol_target: Vector2 = Vector2.ZERO
var player_target: Node2D = null
var pause_until_ms: int = 0
var last_step_ms: int = 0
var attack_timer: float = 0.0
var is_attack_locked: bool = false
var _attack_lock_id: int = 0
var spawner: Node = null

var _player: Node2D = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

# Pathfinding
var _path: Array = []
var _path_index: int = 0
var _last_player_cell: Vector2i = Vector2i.ZERO
var _has_last_player_cell: bool = false
var _last_path_refresh_ms: int = 0

# Registro vivo de cuerpos dentro del AttackArea
var _bodies_in_attack_area: Array = []   # guarda Node2D (player)

func _ready() -> void:
	if not is_in_group("enemies"):
		add_to_group("enemies")
	if not is_in_group("hellhound"):
		add_to_group("hellhound")

	if health_component == null:
		push_warning("[Hellhound] HealthComponent no encontrado.")
	else:
		var damaged_cb = Callable(self, "_on_health_component_damaged")
		if not health_component.damaged.is_connected(damaged_cb):
			health_component.damaged.connect(damaged_cb)
	if speed_component == null:
		push_warning("[Hellhound] SpeedComponent no encontrado (recomendado).")
	else:
		speed_component.use_input = false
		var step_started_cb = Callable(self, "_on_step_started")
		if not speed_component.step_started.is_connected(step_started_cb):
			speed_component.step_started.connect(step_started_cb)
		var step_completed_cb = Callable(self, "_on_step_completed")
		if not speed_component.step_completed.is_connected(step_completed_cb):
			speed_component.step_completed.connect(step_completed_cb)

	# Capa 2 (enemigos); máscara 1 (jugador/mundo)
	for i in range(1, 33):
		set_collision_layer_value(i, i == 2) # Enemigo en layer 2; colisiona con mundo(1), player(3) y otros enemigos(2)
		set_collision_mask_value(i, i == 1 or i == 3 or i == 2)

	if not is_connected("died", Callable(self, "_on_died")):
		connect("died", Callable(self, "_on_died"))

	_rng.randomize()
	_update_movement_animation(true)

	# ---- Detección para iniciar persecución ----
	if detection_area:
		detection_area.monitorable = true
		detection_area.monitoring = true
		for i in range(1, 33):
			detection_area.set_collision_mask_value(i, i == PLAYER_LAYER_BIT)
		var entered_cb = Callable(self, "_on_detection_area_body_entered")
		if not detection_area.body_entered.is_connected(entered_cb):
			detection_area.body_entered.connect(entered_cb)
		var exited_cb = Callable(self, "_on_detection_area_body_exited")
		if not detection_area.body_exited.is_connected(exited_cb):
			detection_area.body_exited.connect(exited_cb)
		if detection_shape and detection_shape.shape is CircleShape2D:
			var circle: CircleShape2D = detection_shape.shape as CircleShape2D
			circle.radius = float(max(1, detection_tiles)) * TILE_SIZE
		elif detection_shape and detection_shape.shape is RectangleShape2D:
			var rect: RectangleShape2D = detection_shape.shape as RectangleShape2D
			var side: float = float(max(1, detection_tiles)) * TILE_SIZE * 2.0
			rect.size = Vector2(side, side)

	# ---- AttackArea igual que Player (solo ve al player) ----
	if attack_area:
		attack_area.monitorable = true
		attack_area.monitoring = true
		for i in range(1, 33):
			attack_area.set_collision_layer_value(i, false)
			attack_area.set_collision_mask_value(i, i == PLAYER_LAYER_BIT)
		var a_entered_cb = Callable(self, "_on_attack_area_body_entered")
		if not attack_area.body_entered.is_connected(a_entered_cb):
			attack_area.body_entered.connect(a_entered_cb)
		var a_exited_cb = Callable(self, "_on_attack_area_body_exited")
		if not attack_area.body_exited.is_connected(a_exited_cb):
			attack_area.body_exited.connect(a_exited_cb)
		_update_attack_area_offset()
	else:
		push_warning("[Hellhound] AttackArea no encontrado. No podrá atacar.")

	# Spawn alineado
	if spawn_align_to_grid:
		spawn_position = _snap_to_grid(global_position)
		global_position = spawn_position
	else:
		spawn_position = global_position

	patrol_target = spawn_position
	_pick_new_patrol_target()

func _physics_process(delta: float) -> void:
	attack_timer = maxf(0.0, attack_timer - delta)
	_update_player_reference()

	match state:
		State.PATROL:
			if _try_start_chase():
				return
			_update_patrol()
		State.CHASE:
			_update_chase()
		State.ATTACK:
			_update_attack()
		State.RETURN:
			_update_return()

	_update_animation()

# ================== ESTADOS ==================

func _update_player_reference() -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D

func _try_start_chase() -> bool:
	if _player == null:
		return false
	if _is_target_in_safe_zone(_player):
		return false
	var tiles_dist: int = _chebyshev_tiles(global_position, _player.global_position)
	if tiles_dist <= detection_tiles:
		return _start_chase(_player)
	return false

func _update_patrol() -> void:
	if speed_component == null:
		return
	if speed_component.is_moving():
		return
	if Time.get_ticks_msec() < pause_until_ms:
		return
	if global_position.distance_to(patrol_target) <= 0.5:
		_pick_new_patrol_target()
		_pause_for_patrol()
		return
	_step_towards(patrol_target)

func _update_chase() -> void:
	if player_target == null or not is_instance_valid(player_target):
		_begin_return()
		return
	if _is_target_in_safe_zone(player_target):
		_begin_return()
		return

	var dist_tiles: int = _chebyshev_tiles(global_position, player_target.global_position)
	if dist_tiles > leash_tiles or dist_tiles > chase_exit_tiles:
		_begin_return()
		return

	# Mirar siempre al player y mover el área frontal
	_face_to_node(player_target)
	_update_attack_area_offset()

	# Ataca si está en área frontal y en LOS (si aplica)
	if _is_target_in_melee(player_target) and (not require_los or _has_line_of_sight(player_target.global_position)) and not _is_moving():
		_start_attack()
		return

	_ensure_path_to(player_target.global_position)
	var waypoint: Vector2 = _current_waypoint(player_target.global_position)
	_step_towards(waypoint)
	if not _is_moving() and _path.is_empty():
		_rebuild_path(player_target.global_position)

func _update_attack() -> void:
	if player_target == null or not is_instance_valid(player_target):
		_begin_return()
		return
	if _is_target_in_safe_zone(player_target):
		_begin_return()
		return

	_face_to_node(player_target)
	_update_attack_area_offset()

	var in_area: bool = _is_target_in_melee(player_target)  # usa señales + filtro frontal
	var has_los: bool = not require_los or _has_line_of_sight(player_target.global_position)
	if not in_area or not has_los:
		state = State.CHASE
		return

	if attack_timer <= 0.0:
		_start_attack()

func _update_return() -> void:
	if speed_component == null:
		return
	if speed_component.is_moving():
		return
	if global_position.distance_to(spawn_position) <= 0.5:
		_finish_return()
		return
	_step_towards(spawn_position)

func _start_chase(target: Node2D) -> bool:
	if _is_target_in_safe_zone(target):
		return false
	player_target = target
	state = State.CHASE
	pause_until_ms = 0
	_clear_path()
	_last_player_cell = _cell_from_world(target.global_position)
	_has_last_player_cell = true
	_rebuild_path(target.global_position)
	if get_tree():
		get_tree().call_group_flags(SceneTree.GROUP_CALL_DEFAULT, "hellhound", "receive_pack_alert", global_position, target, self)
	return true

func _start_attack() -> void:
	if player_target == null or not is_instance_valid(player_target):
		state = State.CHASE
		return
	if _is_target_in_safe_zone(player_target):
		_begin_return()
		return
	if not _is_target_in_melee(player_target):
		state = State.CHASE
		return

	state = State.ATTACK
	attack_timer = attack_cooldown

	AudioManager.play_sfx("attack_success_fire_01")

	_face_to_node(player_target)
	_update_attack_area_offset()

	_start_attack_anim_lock()      # reproduce attack_* según facing
	_deal_damage(player_target)    # aplica daño 1 vez por ciclo

# ================== ANIMACIÓN ==================

func _update_animation(force_idle: bool = false) -> void:
	if is_attack_locked:
		return
	_update_movement_animation(force_idle)

func _update_movement_animation(force_idle: bool = false) -> void:
	var moving: bool = false
	var dir: Vector2 = Vector2.ZERO

	if speed_component and speed_component.moving and not force_idle:
		moving = true
		dir = speed_component.direction
	elif velocity.length() > 0.1 and not force_idle:
		moving = true
		dir = velocity

	if moving:
		if absf(dir.x) > absf(dir.y):
			facing = "right" if dir.x > 0.0 else "left"
		else:
			facing = "down" if dir.y > 0.0 else "up"

	var anim_prefix: String = "walk_" if moving else "idle_"
	var anim_name: String = anim_prefix + facing

	_update_attack_area_offset()  # el área se pega al frente

	if body and body.sprite_frames and body.sprite_frames.has_animation(anim_name):
		if body.animation != anim_name or not body.is_playing():
			body.play(anim_name)
	else:
		if body and body.sprite_frames and body.sprite_frames.has_animation("idle_down"):
			if body.animation != "idle_down" or not body.is_playing():
				body.play("idle_down")

func _update_attack_area_offset() -> void:
	if attack_area == null:
		return
	var offset: Vector2 = ATTACK_OFFSETS.get(facing, Vector2.ZERO) as Vector2
	attack_area.position = offset

func _play_attack_by_facing() -> void:
	if body == null or body.sprite_frames == null:
		return
	var attack_anim: String = "attack_" + facing
	if body.sprite_frames.has_animation(attack_anim):
		body.play(attack_anim)

func _start_attack_anim_lock() -> void:
	_attack_lock_id += 1
	var lock_id: int = _attack_lock_id
	is_attack_locked = true
	attack_started.emit()
	_play_attack_by_facing()
	var duration: float = maxf(attack_anim_lock, 0.0)
	if duration <= 0.0 or get_tree() == null:
		_finish_attack_anim_lock(lock_id)
		return
	await get_tree().create_timer(duration).timeout
	_finish_attack_anim_lock(lock_id)

func _finish_attack_anim_lock(lock_id: int) -> void:
	if lock_id != _attack_lock_id:
		return
	is_attack_locked = false
	attack_finished.emit()
	_update_movement_animation()

func _force_end_attack_anim_lock() -> void:
	if not is_attack_locked:
		return
	_attack_lock_id += 1
	is_attack_locked = false
	attack_finished.emit()
	_update_movement_animation()

func _on_step_started(dir: Vector2) -> void:
	if absf(dir.x) > absf(dir.y):
		facing = "right" if dir.x > 0.0 else "left"
	else:
		facing = "down" if dir.y > 0.0 else "up"
	_update_movement_animation()

# ================== COMBATE ==================

func _deal_damage(target: Node2D) -> void:
	if target == null or not is_instance_valid(target):
		return
	if _is_target_in_safe_zone(target):
		return
	if not _is_target_in_melee(target):
		return
	var low: int = min(damage_min, damage_max)
	var high: int = max(damage_min, damage_max)
	var dmg: int = _rng.randi_range(low, high)
	if target.has_method("take_damage"):
		target.take_damage(dmg, self)

func _is_target_in_melee(target: Node2D) -> bool:
	# Debe estar dentro del AttackArea y además al frente
	if target == null or not is_instance_valid(target):
		return false
	return _bodies_in_attack_area.has(target) and _is_target_in_front(target)

# --- Señales del AttackArea ---
func _on_attack_area_body_entered(body: Node) -> void:
	if body == null or not is_instance_valid(body):
		return
	if not _is_player(body):
		return
	var p: Node2D = body as Node2D
	if p == null:
		return
	if not _bodies_in_attack_area.has(p):
		_bodies_in_attack_area.append(p)
	if _is_target_in_safe_zone(p):
		return
	player_target = p
	_face_to_node(player_target)
	_update_attack_area_offset()
	state = State.ATTACK
	attack_timer = 0.0

func _on_attack_area_body_exited(body: Node) -> void:
	if body == null or not is_instance_valid(body):
		return
	if _bodies_in_attack_area.has(body):
		_bodies_in_attack_area.erase(body)
	if body == player_target and state == State.ATTACK:
		state = State.CHASE

# ================== MOVIMIENTO ==================

func _pause_for_patrol() -> void:
	pause_until_ms = Time.get_ticks_msec() + patrol_pause_ms

func _step_towards(target_pos: Vector2) -> void:
	if speed_component == null:
		return
	if speed_component.is_moving():
		return
	if min_step_interval_ms > 0 and Time.get_ticks_msec() - last_step_ms < min_step_interval_ms:
		return
	var dir: Vector2 = _cardinal_direction_to(target_pos)
	if dir == Vector2.ZERO:
		return
	if apply_step(dir):
		last_step_ms = Time.get_ticks_msec()
		return
	var alt: Vector2 = _alternate_direction(dir, target_pos)
	if alt != Vector2.ZERO and apply_step(alt):
		last_step_ms = Time.get_ticks_msec()

func apply_step(dir: Vector2) -> bool:
	if speed_component:
		return speed_component.request_step(dir)
	return false

func _cardinal_direction_to(target_pos: Vector2) -> Vector2:
	var delta: Vector2 = target_pos - global_position
	if absf(delta.x) > absf(delta.y):
		return Vector2(signf(delta.x), 0.0)
	elif absf(delta.y) > 0.0:
		return Vector2(0.0, signf(delta.y))
	return Vector2.ZERO

func _alternate_direction(primary: Vector2, target_pos: Vector2) -> Vector2:
	var delta: Vector2 = target_pos - global_position
	if primary.x != 0.0:
		return Vector2(0.0, signf(delta.y))
	return Vector2(signf(delta.x), 0.0)

func _is_moving() -> bool:
	return speed_component != null and speed_component.is_moving()

# ================== PATHFINDING ==================

func _ensure_path_to(target_pos: Vector2) -> void:
	var target_cell: Vector2i = _cell_from_world(target_pos)
	if not _has_last_player_cell or target_cell != _last_player_cell:
		_last_player_cell = target_cell
		_has_last_player_cell = true
		_rebuild_path(target_pos)
	elif Time.get_ticks_msec() - _last_path_refresh_ms >= PATH_REFRESH_MS:
		_rebuild_path(target_pos)

func _current_waypoint(target_pos: Vector2) -> Vector2:
	if _path.is_empty():
		return target_pos
	while _path_index < _path.size() and global_position.distance_to(_path[_path_index]) <= 0.5:
		_path_index += 1
	if _path_index >= _path.size():
		_clear_path()
		return target_pos
	return _path[_path_index]

func _rebuild_path(target_pos: Vector2) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_path_refresh_ms < PATH_REFRESH_MS && not _path.is_empty():
		return
	_last_path_refresh_ms = now
	var new_path: Array = _compute_path(global_position, target_pos)
	if new_path.size() > 0 and new_path[0].distance_to(global_position) <= 0.5:
		new_path.remove_at(0)
	_path = new_path
	_path_index = 0

func _compute_path(start_pos: Vector2, target_pos: Vector2) -> Array:
	var start_cell: Vector2i = _cell_from_world(start_pos)
	var goal_cell: Vector2i = _cell_from_world(target_pos)
	if start_cell == goal_cell:
		return []
	var queue: Array = []
	var came_from: Dictionary = {}
	queue.append(start_cell)
	came_from[start_cell] = start_cell
	var dirs: Array = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var limit: int = max(leash_tiles, detection_tiles) + 4
	while queue.size() > 0:
		var current: Vector2i = queue.pop_front()
		if current == goal_cell:
			break
		for dir in dirs:
			var next: Vector2i = current + dir
			if came_from.has(next):
				continue
			var next_world: Vector2 = _cell_to_world(next)
			if _chebyshev_tiles(spawn_position, next_world) > limit:
				continue
			if not _can_traverse(current, dir):
				continue
			came_from[next] = current
			queue.append(next)
	if not came_from.has(goal_cell):
		return []
	var cells: Array = []
	var cursor: Vector2i = goal_cell
	while cursor != start_cell:
		cells.append(cursor)
		cursor = came_from[cursor]
	cells.reverse()
	var result: Array = []
	for cell in cells:
		result.append(_cell_to_world(cell))
	return result

func _can_traverse(from_cell: Vector2i, dir: Vector2i) -> bool:
	var from_world: Vector2 = _cell_to_world(from_cell)
	var motion: Vector2 = Vector2(float(dir.x), float(dir.y)) * TILE_SIZE
	var transform: Transform2D = Transform2D(0.0, from_world)
	return not test_move(transform, motion)

func _clear_path() -> void:
	_path.clear()
	_path_index = 0
	_last_path_refresh_ms = 0
	_has_last_player_cell = false

# ================== UTILIDAD / ESTADO ==================

func _face_to_node(n: Node2D) -> void:
	if n == null or not is_instance_valid(n):
		return
	var delta: Vector2 = n.global_position - global_position
	if delta == Vector2.ZERO:
		return
	if absf(delta.x) > absf(delta.y):
		facing = "right" if delta.x > 0.0 else "left"
	else:
		facing = "down" if delta.y > 0.0 else "up"

func _facing_vector() -> Vector2:
	match facing:
		"down":
			return Vector2(0, 1)
		"up":
			return Vector2(0, -1)
		"left":
			return Vector2(-1, 0)
		"right":
			return Vector2(1, 0)
	return Vector2(0, 1)

func _is_target_in_front(target: Node2D) -> bool:
	var delta = target.global_position - global_position
	if delta == Vector2.ZERO:
		return false
	return delta.normalized().dot(_facing_vector()) > ATTACK_FRONT_DOT

func _update_facing(target_pos: Vector2) -> void:
	var delta: Vector2 = target_pos - global_position
	if absf(delta.x) > absf(delta.y):
		facing = "right" if delta.x > 0.0 else "left"
	else:
		facing = "down" if delta.y > 0.0 else "up"

func _pick_new_patrol_target() -> void:
	var half_w: int = int(max(patrol_size_tiles.x, 1) / 2)
	var half_h: int = int(max(patrol_size_tiles.y, 1) / 2)
	for _i in range(6):
		var dx: int = _rng.randi_range(-half_w, half_w)
		var dy: int = _rng.randi_range(-half_h, half_h)
		var candidate: Vector2 = spawn_position + Vector2(float(dx) * TILE_SIZE, float(dy) * TILE_SIZE)
		var snapped: Vector2 = _snap_to_grid(candidate)
		if snapped.distance_to(global_position) > 0.1:
			patrol_target = snapped
			return
	patrol_target = _snap_to_grid(spawn_position)

func _begin_return() -> void:
	player_target = null
	state = State.RETURN
	pause_until_ms = 0
	_force_end_attack_anim_lock()
	_clear_path()

func _finish_return() -> void:
	state = State.PATROL
	attack_timer = 0.0
	_force_end_attack_anim_lock()
	player_target = null
	if health_component and health_component.has_method("heal"):
		health_component.heal(health_component.max_hp)
	_pause_for_patrol()
	_pick_new_patrol_target()

func _on_health_component_damaged(amount: int, from: Node) -> void:
	if amount <= 0:
		return
	if from == null or not from.is_in_group("player"):
		return
	Bus.show_damage.emit(amount, global_position, false, true, false)

func take_damage(amount: int, from: Node = null) -> void:
	if health_component and health_component.has_method("take_damage"):
		health_component.take_damage(amount, from)

func _on_died(_from: Node) -> void:
		queue_free()

func set_spawner(value: Node) -> void:
		spawner = value

# ================== HELPERS ==================

func _chebyshev_tiles(a_px: Vector2, b_px: Vector2) -> int:
	var dx: float = absf(b_px.x - a_px.x) / TILE_SIZE
	var dy: float = absf(b_px.y - a_px.y) / TILE_SIZE
	return int(ceil(max(dx, dy)))

func _has_line_of_sight(target_pos: Vector2) -> bool:
	if not require_los:
		return true
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var query: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(global_position, target_pos)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	query.collision_mask = int(world_collision_mask)
	var result: Dictionary = space.intersect_ray(query)
	return result.is_empty()

func _snap_to_grid(p: Vector2) -> Vector2:
	return Vector2(round(p.x / TILE_SIZE) * TILE_SIZE, round(p.y / TILE_SIZE) * TILE_SIZE)

func _cell_from_world(pos: Vector2) -> Vector2i:
	return Vector2i(int(round(pos.x / TILE_SIZE)), int(round(pos.y / TILE_SIZE)))

func _cell_to_world(cell: Vector2i) -> Vector2:
	return Vector2(float(cell.x) * TILE_SIZE, float(cell.y) * TILE_SIZE)

func _is_player(body: Node) -> bool:
	return body != null and body.is_in_group("player")

func _is_target_in_safe_zone(target: Node2D) -> bool:
	if target == null or not is_instance_valid(target):
		return false
	if target.has_method("is_in_safe_zone_active"):
		return target.is_in_safe_zone_active()
	if target.has_method("is_in_safe_zone"):
		return target.is_in_safe_zone()
	return false
