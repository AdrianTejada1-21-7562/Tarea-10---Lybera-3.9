extends Node
class_name ManaComponent

@export var max_mp: int = 100
@export var regen_amount: int = 1
@export var regen_interval_seconds: float = 1.0
@export var regen_active: bool = true

var mp: int

signal spent(amount: int)
signal restored(amount: int)

var _regen_timer: Timer

func _ready() -> void:
    mp = max_mp
    _notify()
    if Engine.is_editor_hint():
        return
    _ensure_regen_timer()
    _update_regen_timer()

func spend(amount: int) -> bool:
    if amount <= 0:
        return true
    if amount > mp:
        return false
    mp -= amount
    spent.emit(amount)
    _notify()
    return true

func restore(amount: int) -> void:
    if amount <= 0:
        return
    var previous: int = mp
    mp = min(max_mp, mp + amount)
    var restored_amount: int = mp - previous
    if restored_amount > 0:
        restored.emit(restored_amount)
        _notify()

func set_max_mp(value: int, refill: bool = false) -> void:
    max_mp = max(0, value)
    if refill:
        mp = max_mp
    else:
        mp = min(mp, max_mp)
    _notify()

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

func _notify() -> void:
    if owner and owner.is_in_group("player"):
        Bus.player_mana_changed.emit(mp, max_mp)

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
    if mp >= max_mp:
        return
    restore(regen_amount)
