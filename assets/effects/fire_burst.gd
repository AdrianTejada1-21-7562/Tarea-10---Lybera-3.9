extends Node2D

# ========= CONFIGURACIÓN DEL CICLO DE FUEGOS ==========
@export var time_nothing: float = 5.0        # 5 s sin nada
@export var boom_duration: float = 3.0       # duración del BOOM
@export var random_step_time: float = 1.0    # cada cuántos segundos se apaga un fuego
@export var after_all_off: float = 5.0       # 5 s cuando ya no queda ningún fuego

# ========= CONFIGURACIÓN DEL DAÑO ==========
@export var damage_per_tick: int = 10        # daño que recibe el jugador
@export var damage_interval: float = 1.0     # cada cuántos segundos se aplica el daño

# ========= EFECTO VISUAL DE FUEGO SOBRE EL PLAYER ==========
@export var fire_hit_effect_scene: PackedScene

# ========= AUDIO ==========
const BOOM_SFX_NAME: String = "create_item"

# ========= NODOS ==========
var fire_center: Node2D
var fire_down: Node2D
var fire_left: Node2D
var fire_right: Node2D
var boom_label: Label

# ========= VARIABLES DE DAÑO ==========
var _player: Node2D = null
var _damage_timer: float = 0.0


func _ready() -> void:
	fire_center = $fire_center
	fire_down = $fire_down
	fire_left = $fire_left
	fire_right = $fire_right
	boom_label = $BoomLabel
	boom_label.visible = false

	randomize()

	# Hitbox en fire_center/Hitbox
	var hitbox: Area2D = $fire_center/Hitbox
	if hitbox != null:
		var i: int = 1
		while i <= 32:
			hitbox.set_collision_layer_value(i, false)
			hitbox.set_collision_mask_value(i, false)
			i += 1

		hitbox.set_collision_layer_value(2, true)
		hitbox.set_collision_mask_value(3, true)

		if not hitbox.body_entered.is_connected(_on_Hitbox_body_entered):
			hitbox.body_entered.connect(_on_Hitbox_body_entered)
		if not hitbox.body_exited.is_connected(_on_Hitbox_body_exited):
			hitbox.body_exited.connect(_on_Hitbox_body_exited)
	else:
		push_warning("[FireBurst] No encontré fire_center/Hitbox. Sin eso no hay daño.")

	_start_cycle()


func _physics_process(delta: float) -> void:
	if _player != null and fire_center.visible:
		_damage_timer -= delta
		if _damage_timer <= 0.0:
			_apply_damage()
			_damage_timer = damage_interval
	else:
		_damage_timer = 0.0


# ==================== DAÑO ====================

func _on_Hitbox_body_entered(body: Node2D) -> void:
	if body != null and is_instance_valid(body) and body.is_in_group("player"):
		_player = body
		_damage_timer = 0.0


func _on_Hitbox_body_exited(body: Node2D) -> void:
	if body == _player:
		_player = null


func _apply_damage() -> void:
	if _player != null and is_instance_valid(_player) and _player.has_method("take_damage"):
		_player.take_damage(damage_per_tick, self)
		_spawn_fire_hit_effect()


func _spawn_fire_hit_effect() -> void:
	if fire_hit_effect_scene == null:
		return
	if _player == null or not is_instance_valid(_player):
		return

	var fx_node: Node = fire_hit_effect_scene.instantiate()
	var fx: Node2D = fx_node as Node2D
	if fx == null:
		return

	# Escogemos un padre razonable para el efecto
	var fx_parent: Node = get_tree().current_scene
	if fx_parent == null:
		fx_parent = get_parent()
	if fx_parent == null:
		return

	fx_parent.add_child(fx)
	# Colocamos el efecto encima del jugador con un pequeño offset hacia arriba
	fx.global_position = _player.global_position + Vector2(0.0, -20.0)



# ============ CICLO VISUAL + AUDIO ============

func _start_cycle() -> void:
	while true:
		_show_none()
		await _wait_seconds(time_nothing)

		_show_boom()
		_play_boom_sfx()
		_animate_boom_label()
		await _wait_seconds(boom_duration)

		await _random_fade_phase()

		_show_none()
		await _wait_seconds(after_all_off)


func _random_fade_phase() -> void:
	_show_boom()

	while true:
		var visibles: Array = []

		if fire_center.visible:
			visibles.append(fire_center)
		if fire_down.visible:
			visibles.append(fire_down)
		if fire_left.visible:
			visibles.append(fire_left)
		if fire_right.visible:
			visibles.append(fire_right)

		if visibles.size() == 0:
			break

		var fire_to_off: Node2D = visibles[randi() % visibles.size()]
		fire_to_off.visible = false

		await _wait_seconds(random_step_time)



# ============ UTILIDADES: VISIBILIDAD, AUDIO, LABEL ============

func _show_none() -> void:
	fire_center.visible = false
	fire_down.visible = false
	fire_left.visible = false
	fire_right.visible = false


func _show_boom() -> void:
	fire_center.visible = true
	fire_down.visible = true
	fire_left.visible = true
	fire_right.visible = true


func _play_boom_sfx() -> void:
	AudioManager.play_sfx(BOOM_SFX_NAME, global_position)


func _animate_boom_label() -> void:
	boom_label.visible = true
	boom_label.modulate.a = 1.0

	var start_pos: Vector2 = boom_label.position
	var end_pos: Vector2 = start_pos + Vector2(0, -20)

	var tween: Tween = create_tween()
	tween.tween_property(boom_label, "position", end_pos, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(boom_label, "modulate:a", 0.0, 1.4)
	tween.tween_callback(func():
		boom_label.visible = false
		boom_label.position = start_pos
		boom_label.modulate.a = 1.0
	)


func _wait_seconds(s: float) -> void:
	if s > 0.0:
		await get_tree().create_timer(s).timeout
