extends Node
class_name HealthComponent

@export var max_hp: int = 100
@export var regen_amount: int = 1
@export var regen_interval_seconds: float = 1.0
@export var regen_active: bool = true

var hp: int
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

const PLAYER_HIT_SOUNDS := [
	"suffer_damage_player_male_01",
	"suffer_damage_player_male_02",
	"suffer_damage_player_male_03",
]
const PLAYER_DEATH_SOUND := "death_own"
const ENEMY_DEATH_SOUND := "death_enemy"

signal damaged(amount: int, from: Node)
signal died(from: Node)

var _regen_timer: Timer

func _ready() -> void:
	hp = max_hp
	_rng.randomize()
	if is_player():
		Bus.player_health_changed.emit(hp, max_hp)
	else:
		Bus.target_health_changed.emit(hp, max_hp)
	if not is_connected("died", Callable(self, "_on_died")):
		connect("died", Callable(self, "_on_died"))
	if Engine.is_editor_hint():
		return
	_ensure_regen_timer()
	_update_regen_timer()

func take_damage(amount: int, from: Node = null) -> void:
	hp = max(0, hp - amount)
	if is_player():
		Bus.player_health_changed.emit(hp, max_hp)
		_emit_target_from_enemy(from)
		_play_player_hit_sound()
	else:
		if from and from.is_in_group("player") and owner:
			_emit_target_for_owner()
		Bus.target_health_changed.emit(hp, max_hp)
	damaged.emit(amount, from)
	_emit_damage_number(amount, from)
	if hp == 0:
		_play_death_sound()
		if owner and owner.has_signal("died"):
			owner.emit_signal("died", from)
		elif owner:
			owner.queue_free()
		died.emit(from)

func heal(amount: int) -> void:
	hp = min(max_hp, hp + amount)
	if is_player():
		Bus.player_health_changed.emit(hp, max_hp)
	else:
		Bus.target_health_changed.emit(hp, max_hp)

func set_regen_active(value: bool) -> void:
	if regen_active == value:
		return
	regen_active = value
	if Engine.is_editor_hint():
		return
	_ensure_regen_timer()
	_update_regen_timer()

func set_regen_amount(value: int) -> void:
	regen_amount = max(0, value)
	if Engine.is_editor_hint():
		return
	_ensure_regen_timer()
	_update_regen_timer()

func set_regen_interval(seconds: float) -> void:
	regen_interval_seconds = max(seconds, 0.1)
	if Engine.is_editor_hint():
		return
	_ensure_regen_timer()
	_update_regen_timer()

func is_player() -> bool:
	return owner and owner.is_in_group("player")

# Only verify the "enemies" group
func _emit_target_from_enemy(enemy: Node) -> void:
	if enemy == null or not enemy.is_in_group("enemies"):
		return
	Bus.target_changed.emit(enemy)
	var target_health: HealthComponent = enemy.get_node_or_null("Components/HealthComponent")
	if target_health:
		Bus.target_health_changed.emit(target_health.hp, target_health.max_hp)

func _emit_target_for_owner() -> void:
	if owner == null:
		return
	Bus.target_changed.emit(owner)

func _on_died(_from: Node) -> void:
	if not is_player():
		Bus.target_changed.emit(null)

func _ensure_regen_timer() -> void:
	if _regen_timer:
		return
	_regen_timer = Timer.new()
	_regen_timer.one_shot = false
	_regen_timer.wait_time = max(regen_interval_seconds, 0.1)
	add_child(_regen_timer)
	_regen_timer.timeout.connect(_on_regen_timeout)

func _update_regen_timer() -> void:
	if _regen_timer == null:
		return
	_regen_timer.wait_time = max(regen_interval_seconds, 0.1)
	if regen_active and regen_amount > 0:
		_regen_timer.start()
	else:
		_regen_timer.stop()

func _on_regen_timeout() -> void:
	if not regen_active or regen_amount <= 0:
		return
	if hp <= 0 or hp >= max_hp:
		return
	heal(regen_amount)

func _emit_damage_number(amount: int, _from: Node) -> void:
	if amount <= 0:
		return
	var host: Node2D = _get_host_node2d()
	if host == null:
		return
	if is_player():
		Bus.show_damage.emit(amount, host.global_position, false, false, true)
		return
	var from_player: bool = _from != null and _from.is_in_group("player")
	if from_player:
		Bus.show_damage.emit(amount, host.global_position, false, true, false)

func _play_player_hit_sound() -> void:
	if PLAYER_HIT_SOUNDS.is_empty():
		return
	var idx: int = _rng.randi_range(0, PLAYER_HIT_SOUNDS.size() - 1)
	AudioManager.play_sfx(PLAYER_HIT_SOUNDS[idx])

func _play_death_sound() -> void:
	if is_player():
		AudioManager.play_sfx(PLAYER_DEATH_SOUND)
	else:
		AudioManager.play_sfx(ENEMY_DEATH_SOUND)

func _get_host_node2d() -> Node2D:
	if owner and owner is Node2D:
		return owner
	var parent: Node = get_parent()
	while parent:
		if parent is Node2D:
			return parent
		parent = parent.get_parent()
	return null
