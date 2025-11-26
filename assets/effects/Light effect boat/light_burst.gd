extends Node2D

# ========= TIEMPOS DEL EFECTO ==========
@export var suspense_time: float = 5.0      # segundos sin nada (suspenso)
@export var flash_total_time: float = 10.0  # segundos mientras las luces se apagan al azar

# ========= AUDIO ==========
@export var play_sound: bool = true
const LIGHT_BOOM_SFX_NAME: String = "create_item"

# ========= LISTA DE LUCES (light_* + fire_center) ==========
var lights: Array[Node2D] = []


func _ready() -> void:
	# 1) Añadir todos los hijos cuyo nombre empiece por "light_"
	for child in get_children():
		var n2d: Node2D = child as Node2D
		if n2d != null and String(child.name).begins_with("light_"):
			lights.append(n2d)

	# 2) Incluir también el fire_center si existe
	var extra_fire: Node2D = get_node_or_null("fire_center") as Node2D
	if extra_fire != null and not lights.has(extra_fire):
		lights.append(extra_fire)

	if lights.size() == 0:
		push_warning("[LightBurst] No encontré luces (nodos 'light_' ni 'fire_center').")

	randomize()
	_start_cycle()


# ========================== CICLO ===========================

func _start_cycle() -> void:
	while true:
		# 1. Suspenso: todo apagado
		_set_all_visible(false)
		await _wait_seconds(suspense_time)

		# 2. BOOM: todas las luces encendidas + sonido
		_set_all_visible(true)
		_play_light_boom_sfx()

		# 3. Durante flash_total_time se apagan una por una al azar
		await _fade_all_lights_over_time(flash_total_time)
		# Al acabar, todas quedan apagadas y el while repite


func _fade_all_lights_over_time(total_time: float) -> void:
	var active: Array = lights.duplicate()
	var count: int = active.size()
	if count == 0:
		await _wait_seconds(total_time)
		return

	var step_time: float = total_time / float(count)

	while active.size() > 0:
		var index: int = randi() % active.size()
		var light_node: Node2D = active[index] as Node2D
		if light_node != null and is_instance_valid(light_node):
			light_node.visible = false
		active.remove_at(index)

		await _wait_seconds(step_time)


# ======================== UTILIDADES ========================

func _set_all_visible(v: bool) -> void:
	for l in lights:
		if l != null and is_instance_valid(l):
			l.visible = v


func _play_light_boom_sfx() -> void:
	if play_sound:
		AudioManager.play_sfx(LIGHT_BOOM_SFX_NAME, global_position)


func _wait_seconds(s: float) -> void:
	if s > 0.0:
		await get_tree().create_timer(s).timeout
