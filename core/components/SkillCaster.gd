extends Node
signal cast_started(skill_name: String)
signal cast_finished(skill_name: String)
signal cast_missed(skill_name: String)

func cast_melee(skill_name: String, target: Node) -> void:
        cast_started.emit(skill_name)
        if target and target.has_method("take_damage"):
                target.take_damage(10, owner)
                cast_finished.emit(skill_name)
        else:
                cast_missed.emit(skill_name)
