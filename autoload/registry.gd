extends Node

var skills: Dictionary = {}   # nombre -> Resource (tres)
var monsters: Dictionary = {} # id -> Dictionary (stats)

func get_skill(skill_name: String) -> Resource:
	return skills.get(skill_name)

func get_monster(monster_id: String) -> Dictionary:
	return monsters.get(monster_id, {})
