extends Node
@warning_ignore("unused_signal") signal player_health_changed(hp, max_hp)
@warning_ignore("unused_signal") signal player_mana_changed(mp, max_mp)
@warning_ignore("unused_signal") signal xp_changed(current, to_next)
@warning_ignore("unused_signal") signal level_changed(level)
@warning_ignore("unused_signal") signal target_changed(target)
@warning_ignore("unused_signal") signal target_health_changed(hp, max_hp)
@warning_ignore("unused_signal") signal show_popup(text: String, at: Node2D)
@warning_ignore("unused_signal") signal show_damage(amount: int, world_pos: Vector2, is_crit: bool, from_player: bool, to_player: bool)
