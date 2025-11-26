extends CharacterBody2D

const DEFAULT_SPEED = 200.0
const XP_TABLE = preload("res://core/data/ExperienceTable.gd")
const ENEMY_LAYER_BIT = 2
const TILE_SIZE := 83.0

# 1 tile completo delante del jugador
const ATTACK_OFFSETS := {
	"down":  Vector2(0.0,  TILE_SIZE),
	"up":    Vector2(0.0, -TILE_SIZE),
	"left":  Vector2(-TILE_SIZE, 0.0),
	"right": Vector2( TILE_SIZE, 0.0),
}

@onready var body: AnimatedSprite2D = $Body
@onready var health: Node = $Components/HealthComponent
@onready var caster: Node  = $Components/SkillCaster
@onready var speed_component: SpeedComponent = $Components.get_node_or_null("SpeedComponent")
@onready var mana: Node = $Components/ManaComponent
@onready var attack_area: Area2D = get_node_or_null("AttackArea")
@onready var hud: CanvasLayer = $Components/Hud


@export var attack_anim_lock: float = 0.35
# ⬇️ Nuevo: daño mínimo y máximo como en Hellhound
@export var damage_min: int = 20
@export var damage_max: int = 35
# ⬇️ Cooldown ya lo tenías; lo dejamos igual
@export_range(0.05, 5.0, 0.05) var attack_cooldown: float = 0.6

var current_exp: int = 0
var exp_to_next: int = 0
var level: int = 1

var facing: String = "down"
var in_safe_zone: bool = false
var is_attack_locked: bool = false
var _attack_lock_id: int = 0
var current_target: Node2D = null
var _current_target_health: HealthComponent = null
var attack_cooldown_left: float = 0.0

# Conjunto de cuerpos dentro del AttackArea
var _enemies_in_area: Array = []

# ⬇️ RNG para el daño aleatorio (igual que Hellhound)
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

signal attack_started
signal attack_finished

func _ready() -> void:
	_rng.randomize()

	# Grupo/capas del jugador
	if not is_in_group("player"):
		add_to_group("player")
	for i in range(1, 33):
		set_collision_layer_value(i, i == 3) # Player en layer 3; colisiona con mundo(1) y enemigos(2)
		set_collision_mask_value(i, i == 1 or i == 2)

	# HUD inicial
	if health and "hp" in health and "max_hp" in health:
		Bus.player_health_changed.emit(health.hp, health.max_hp)
	else:
		push_warning("[Player] HealthComponent no encontrado o incompleto.")
	if mana and "mp" in mana and "max_mp" in mana:
		Bus.player_mana_changed.emit(mana.mp, mana.max_mp)
	else:
		push_warning("[Player] ManaComponent no encontrado o incompleto.")
	if speed_component == null:
		push_warning("[Player] SpeedComponent no encontrado, usando velocidad por defecto.")

	exp_to_next = XP_TABLE.get_xp_to_next(level)
	Bus.level_changed.emit(level)
	Bus.xp_changed.emit(current_exp, exp_to_next)
	Teleportation.register_player(self)

	# Escuchar pasos (para idle/walk)
	if speed_component:
		var step_started_cb = Callable(self, "_on_step_started")
		if not speed_component.step_started.is_connected(step_started_cb):
			speed_component.step_started.connect(step_started_cb)
		var step_completed_cb = Callable(self, "_on_step_completed")
		if not speed_component.step_completed.is_connected(step_completed_cb):
			speed_component.step_completed.connect(step_completed_cb)

	# Configurar AttackArea para detectar únicamente enemigos
	if attack_area:
		attack_area.monitorable = true
		attack_area.monitoring = true
		for i in range(1, 33):
			attack_area.set_collision_layer_value(i, false)
			attack_area.set_collision_mask_value(i, i == ENEMY_LAYER_BIT)
		_update_attack_area_offset()
		var entered_cb = Callable(self, "_on_attack_area_body_entered")
		if not attack_area.body_entered.is_connected(entered_cb):
			attack_area.body_entered.connect(entered_cb)
		var exited_cb = Callable(self, "_on_attack_area_body_exited")
		if not attack_area.body_exited.is_connected(exited_cb):
			attack_area.body_exited.connect(exited_cb)
	else:
		push_warning("[Player] AttackArea no encontrado. El auto-ataque no funcionará.")

	_play_anim("idle_down")

	var target_changed_cb = Callable(self, "_on_bus_target_changed")
	if not Bus.target_changed.is_connected(target_changed_cb):
		Bus.target_changed.connect(target_changed_cb)
	
	if hud != null: #activacion del hud
		hud.visible = true #activacion del hud

func _exit_tree() -> void:
	Teleportation.unregister_player(self)
	in_safe_zone = false
	_disconnect_current_target_health()
	_force_end_attack_anim_lock()
	_enemies_in_area.clear()
	current_target = null

func _physics_process(delta: float) -> void:
	# Movimiento por tiles
	if speed_component:
		speed_component.process_input()

	# Enfriamiento de ataque
	if attack_cooldown_left > 0.0:
		attack_cooldown_left = maxf(0.0, attack_cooldown_left - delta)

	_update_anim_from_tile_movement()
	_auto_attack_tick()

# =================== AUTO-ATAQUE ===================

func _auto_attack_tick() -> void:
	if in_safe_zone or is_attack_locked or attack_cooldown_left > 0.0 or attack_area == null:
		return

	_cleanup_enemy_list()
	_choose_best_target()
	if current_target == null:
		return

	_update_facing_to_target()
	_update_attack_area_offset()

	var hit: bool = _deal_attack_to_target(current_target)
	attack_cooldown_left = maxf(attack_cooldown, 0.0)
	_start_attack_anim_lock()
	if not hit:
		_cleanup_enemy_list()

func _cleanup_enemy_list() -> void:
	var cleaned: Array = []
	for e in _enemies_in_area:
		if e != null and is_instance_valid(e) and e.is_inside_tree():
			cleaned.append(e)
	_enemies_in_area = cleaned

func _choose_best_target() -> void:
	if current_target != null and is_instance_valid(current_target):
		if _enemies_in_area.has(current_target):
			return
	var best: Node2D = null
	var best_d2: float = 0.0
	for e in _enemies_in_area:
		var n2d: Node2D = e as Node2D
		if n2d == null or not n2d.is_in_group("enemies"):
			continue
		var d2: float = (n2d.global_position - global_position).length_squared()
		if best == null or d2 < best_d2:
			best = n2d
			best_d2 = d2
	_set_current_target(best)

# === Aquí está el cambio de daño fijo -> min/máx ===
func _deal_attack_to_target(target: Node2D) -> bool:
		if target == null or not is_instance_valid(target):
				return false
		if not target.is_in_group("enemies"):
				return false
		if target.has_method("take_damage"):
				var low: int = min(damage_min, damage_max)
				var high: int = max(damage_min, damage_max)
				var dmg: int = _rng.randi_range(low, high)
				target.take_damage(dmg, self)
				AudioManager.play_sfx("attack_success_hit_02")
				return true
		return false

func _on_attack_area_body_entered(body: Node) -> void:
	if body == null or not is_instance_valid(body):
		return
	if not body.is_in_group("enemies"):
		return
	if not _enemies_in_area.has(body):
		_enemies_in_area.append(body)

func _on_attack_area_body_exited(body: Node) -> void:
	if _enemies_in_area.has(body):
		_enemies_in_area.erase(body)
	if body == current_target:
		_set_current_target(null)

# =================== ANIMACIÓN ===================

func _update_anim_from_tile_movement(force: bool = false) -> void:
	var anim_name: String = "idle_" + facing
	if speed_component and speed_component.moving:
		var d: Vector2 = speed_component.direction
		facing = _facing_from_dir(d)
		anim_name = "walk_" + facing
	else:
		var in_dir: Vector2 = Vector2(
			Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left"),
			Input.get_action_strength("ui_down") - Input.get_action_strength("ui_up")
		)
		if in_dir != Vector2.ZERO:
			facing = _facing_from_dir(in_dir)

	if is_attack_locked and not force:
		_update_attack_area_offset()
		return

	_play_anim(anim_name)
	_update_attack_area_offset()

func _update_attack_area_offset() -> void:
	if attack_area == null:
		return
	attack_area.position = ATTACK_OFFSETS.get(facing, Vector2.ZERO)

func _facing_from_dir(dir: Vector2) -> String:
	if dir == Vector2.ZERO:
		return facing
	var n: Vector2 = dir
	if n.length() > 0.0:
		n = n.normalized()
	if absf(n.x) > absf(n.y):
		return "right" if n.x > 0.0 else "left"
	return "down" if n.y > 0.0 else "up"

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
	_update_facing_to_target()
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
	_update_anim_from_tile_movement(true)

func _force_end_attack_anim_lock() -> void:
	if not is_attack_locked:
		return
	_attack_lock_id += 1
	is_attack_locked = false
	attack_finished.emit()
	_update_anim_from_tile_movement(true)

func _on_step_completed(_pos: Vector2) -> void:
	_update_anim_from_tile_movement()

func _on_step_started(dir: Vector2) -> void:
	facing = _facing_from_dir(dir)
	_update_anim_from_tile_movement()

# =================== TARGET & BUS ===================

func _set_current_target(target: Node2D) -> void:
	_disconnect_current_target_health()
	current_target = target
	if current_target == null or not is_instance_valid(current_target):
		return
	var health_comp: HealthComponent = current_target.get_node_or_null("Components/HealthComponent") as HealthComponent
	if health_comp:
		_current_target_health = health_comp
		var damaged_cb = Callable(self, "_on_current_target_damaged")
		if not health_comp.damaged.is_connected(damaged_cb):
			health_comp.damaged.connect(damaged_cb)
	_update_facing_to_target()

func _disconnect_current_target_health() -> void:
	if _current_target_health:
		var damaged_cb = Callable(self, "_on_current_target_damaged")
		if _current_target_health.damaged.is_connected(damaged_cb):
			_current_target_health.damaged.disconnect(damaged_cb)
	_current_target_health = null

func _on_bus_target_changed(target: Node) -> void:
	_set_current_target(target as Node2D)

func _update_facing_to_target() -> void:
	if current_target == null or not is_instance_valid(current_target):
		return
	var delta: Vector2 = current_target.global_position - global_position
	if delta == Vector2.ZERO:
		return
	facing = _facing_from_dir(delta)
	if not is_attack_locked:
		_update_anim_from_tile_movement(true)

func _on_current_target_damaged(_amount: int, from: Node) -> void:
	if from != self:
		return
	_start_attack_anim_lock()

# =================== UTILIDADES / OTROS ===================

func apply_velocity(v: Vector2) -> void:
	velocity = v

func take_damage(amount: int, from: Node = null) -> void:
		if health and health.has_method("take_damage"):
				health.take_damage(amount, from)

func set_safe_zone(active: bool) -> void:
	in_safe_zone = active

func is_in_safe_zone_active() -> bool:
	return in_safe_zone

func add_xp(amount: int) -> void:
		if amount <= 0:
				return
		current_exp += amount
		Bus.show_popup.emit("+%d XP" % amount, self)
		AudioManager.play_sfx("jingle_updated_questlog")
		while current_exp >= exp_to_next and exp_to_next > 0:
				current_exp -= exp_to_next
				level += 1
				exp_to_next = XP_TABLE.get_xp_to_next(level)
				Bus.level_changed.emit(level)
				AudioManager.play_sfx("jingle_levelup")
		Bus.xp_changed.emit(current_exp, exp_to_next)

func _play_anim(name: String) -> void:
	if body and body.sprite_frames and body.sprite_frames.has_animation(name):
		if body.animation != name:
			body.play(name)
	else:
		push_warning("[Player] Falta animación: " + name)
