extends Resource
class_name ExperienceTable

const _DELTA4 = 20

static var _xp_levels: Array[int] = [0, 0, 10, 40, 110, 260]
static var _delta1_last: int = 150
static var _delta2_last: int = 80
static var _delta3_last: int = 40

static func get_total_xp_for_level(level: int) -> int:
	if level <= 0:
		return 0
	_ensure_level(level)
	return _xp_levels[level]

static func get_xp_to_next(level: int) -> int:
	if level < 1:
		level = 1
	var next_level: int = level + 1
	_ensure_level(next_level)
	return _xp_levels[next_level] - _xp_levels[level]

static func _ensure_level(level: int) -> void:
	while _xp_levels.size() <= level:
		_delta3_last += _DELTA4
		_delta2_last += _delta3_last
		_delta1_last += _delta2_last
		var next_xp: int = _xp_levels[_xp_levels.size() - 1] + _delta1_last
		_xp_levels.append(next_xp)
