class_name AudioManagerSingleton
extends Node

const AUDIO_PATH = "res://assets/packs/pack5"
const MASTER_BUS_NAME = "Master"
const SFX_BUS_NAME = "SFX"
const MUSIC_BUS_NAME = "Music"
const UI_BUS_NAME = "UI"

var _sounds: Dictionary = {}
var _music_player: AudioStreamPlayer
var _master_volume_percent: float = 100.0
var _music_volume_percent: float = 100.0
var _sfx_volume_percent: float = 100.0
var _ui_volume_percent: float = 100.0

func _ready() -> void:
	_ensure_buses()
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = MUSIC_BUS_NAME
	add_child(_music_player)
	_load_sounds()

func play_sfx(name: String, position: Vector2 = Vector2.INF) -> void:
	_play_sfx_internal(name, position)

func play_music(name: String, loop: bool = true) -> void:
	_play_music_internal(name, loop)

func stop_music() -> void:
	_stop_music_internal()

func set_master_volume(percent: float) -> void:
	_set_master_volume_internal(percent)

func set_music_volume(percent: float) -> void:
	_set_music_volume_internal(percent)

func set_sfx_volume(percent: float) -> void:
	_set_sfx_volume_internal(percent)

func set_ui_volume(percent: float) -> void:
	_set_ui_volume_internal(percent)

func mute_music(muted: bool, restore_percent: float) -> void:
	_mute_music_internal(muted, restore_percent)

func mute_all(muted: bool, restore_percent: float) -> void:
	_mute_all_internal(muted, restore_percent)

func _load_sounds() -> void:
	_sounds.clear()
	var dir: DirAccess = DirAccess.open(AUDIO_PATH)
	if dir == null:
		push_warning("[AudioManager] Cannot open audio folder: %s" % AUDIO_PATH)
		return
	dir.list_dir_begin()
	var file_name: String = dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and _is_audio_file(file_name):
			var key: String = file_name.get_basename()
			var path: String = "%s/%s" % [AUDIO_PATH, file_name]
			var stream: AudioStream = load(path) as AudioStream
			if stream:
				_sounds[key] = stream
		file_name = dir.get_next()
	dir.list_dir_end()

func _play_sfx_internal(name: String, position: Vector2) -> void:
	var stream: AudioStream = _sounds.get(name, null)
	if stream == null:
		push_warning("[AudioManager] Unknown SFX: %s" % name)
		return
	var is_2d: bool = position != Vector2.INF
	var player: Node = AudioStreamPlayer2D.new() if is_2d else AudioStreamPlayer.new()
	add_child(player)
	if player is AudioStreamPlayer:
		var p: AudioStreamPlayer = player as AudioStreamPlayer
		p.bus = SFX_BUS_NAME
		p.stream = stream
		p.finished.connect(p.queue_free)
		p.play()
	elif player is AudioStreamPlayer2D:
		var p2d: AudioStreamPlayer2D = player as AudioStreamPlayer2D
		p2d.bus = SFX_BUS_NAME
		p2d.stream = stream
		p2d.global_position = position
		p2d.finished.connect(p2d.queue_free)
		p2d.play()

func _play_music_internal(name: String, loop: bool) -> void:
	var stream: AudioStream = _sounds.get(name, null)
	if stream == null:
		push_warning("[AudioManager] Unknown music: %s" % name)
		return
	var music_stream: AudioStream = stream.duplicate(true) if stream is Resource else stream
	if "loop" in music_stream:
		music_stream.loop = loop
	_music_player.stream = music_stream
	_music_player.play()
	_set_music_volume_internal(_music_volume_percent)

func _stop_music_internal() -> void:
	if _music_player != null and _music_player.playing:
		_music_player.stop()

func _is_audio_file(file_name: String) -> bool:
	if file_name.ends_with(".import"):
		return false
	return file_name.ends_with(".ogg") or file_name.ends_with(".wav")

func _ensure_buses() -> void:
	_ensure_bus(SFX_BUS_NAME)
	_ensure_bus(MUSIC_BUS_NAME)
	_ensure_bus(UI_BUS_NAME)

func _ensure_bus(name: String) -> void:
	var idx: int = AudioServer.get_bus_index(name)
	if idx == -1:
		AudioServer.add_bus(AudioServer.get_bus_count())
		idx = AudioServer.get_bus_count() - 1
		AudioServer.set_bus_name(idx, name)

func _set_master_volume_internal(percent: float) -> void:
	_master_volume_percent = percent
	_set_bus_volume(MASTER_BUS_NAME, percent)

func _set_music_volume_internal(percent: float) -> void:
	_music_volume_percent = percent
	_set_bus_volume(MUSIC_BUS_NAME, percent)

func _set_sfx_volume_internal(percent: float) -> void:
	_sfx_volume_percent = percent
	_set_bus_volume(SFX_BUS_NAME, percent)

func _set_ui_volume_internal(percent: float) -> void:
	_ui_volume_percent = percent
	_set_bus_volume(UI_BUS_NAME, percent)

func _mute_music_internal(muted: bool, restore_percent: float) -> void:
	if muted:
		_set_bus_volume(MUSIC_BUS_NAME, 0.0)
	else:
		_set_music_volume_internal(restore_percent)

func _mute_all_internal(muted: bool, restore_percent: float) -> void:
	if muted:
		_set_bus_volume(MASTER_BUS_NAME, 0.0)
	else:
		_set_master_volume_internal(restore_percent)

func _set_bus_volume(bus_name: String, percent: float) -> void:
	var bus_idx: int = AudioServer.get_bus_index(bus_name)
	if bus_idx == -1:
		return
	var db: float = _percent_to_db(percent)
	AudioServer.set_bus_volume_db(bus_idx, db)

func _percent_to_db(percent: float) -> float:
	if percent <= 0.0:
		return -80.0
	return linear_to_db(percent / 100.0)
