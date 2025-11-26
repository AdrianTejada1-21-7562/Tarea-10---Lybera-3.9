############################
#                          #
#        CONFIGURACIÓN     #
#                          #
############################

extends Control

const CONFIG_PATH = "user://settings.cfg"
const CONFIG_SECTION_AUDIO = "audio"

var config = ConfigFile.new()
var master_volume: float = 100.0
var music_volume: float = 100.0
var sfx_volume: float = 100.0
var ui_volume: float = 100.0
var music_muted: bool = false
var mute_all_audio: bool = false

var _previous_master_before_mute: float = 100.0
var _previous_music_before_mute: float = 100.0

# Valores originales cargados (para restaurar si el jugador sale sin guardar)
var _loaded_master: float = 100.0
var _loaded_music: float = 100.0
var _loaded_sfx: float = 100.0
var _loaded_ui: float = 100.0
var _loaded_music_muted: bool = false
var _loaded_mute_all: bool = false

@onready var audio_manager: AudioManagerSingleton = get_node("/root/AudioManager")
@onready var music_mute_button: CheckButton = $Panel/MarginContainer/VBoxContainer/Music_volumen_button/MusicMute
@onready var music_volume_slider: HSlider = $Panel/MarginContainer/VBoxContainer/Music_Volume_button/MusicSlider
@onready var sfx_volume_slider: HSlider = $Panel/MarginContainer/VBoxContainer/Sound_volumen_button/SoundSlider
@onready var master_volume_slider: HSlider = $Panel/MarginContainer/VBoxContainer/Master_Volume_button/MasterSlider
@onready var mute_all_button: CheckButton = $Panel/MarginContainer/VBoxContainer/Mute_all_button/MuteAllToggle
@onready var ui_volume_slider: HSlider = $Panel/MarginContainer/VBoxContainer/UI_Volume_button/UISlider


func _ready() -> void:
	audio_manager.play_music("cs_06_happy_theme")
	MenuManager.register_menu("options_menu", self)
	await get_tree().process_frame
	_connect_button_sounds()
	_connect_audio_controls()
	_load_settings()
	apply_settings_from_config()
	visible = false


func _connect_button_sounds() -> void:
	for node in find_children("", "BaseButton", true, false):
		var button: BaseButton = node
		if button == null:
			continue

		if not button.mouse_entered.is_connected(_on_button_hovered):
			button.mouse_entered.connect(_on_button_hovered)

		if not button.pressed.is_connected(_on_button_pressed_sound):
			button.pressed.connect(_on_button_pressed_sound)


func _connect_audio_controls() -> void:
	music_mute_button.toggled.connect(_on_music_mute_toggled)
	music_volume_slider.value_changed.connect(_on_music_volume_changed)
	sfx_volume_slider.value_changed.connect(_on_sfx_volume_changed)
	master_volume_slider.value_changed.connect(_on_master_volume_changed)
	mute_all_button.toggled.connect(_on_mute_all_toggled)
	ui_volume_slider.value_changed.connect(_on_ui_volume_changed)


func _on_button_hovered() -> void:
	audio_manager.play_sfx("button_toggle")


func _on_button_pressed_sound() -> void:
	audio_manager.play_sfx("button_standard")


func _on_character_info_left_button_pressed() -> void:
	# SALIR SIN GUARDAR: restaurar valores originales cargados de config
	master_volume = _loaded_master
	music_volume = _loaded_music
	sfx_volume = _loaded_sfx
	ui_volume = _loaded_ui
	music_muted = _loaded_music_muted
	mute_all_audio = _loaded_mute_all

	apply_settings_from_config()  # Actualiza sliders, toggles y audio_manager

	MenuManager.hide_all()
	MenuManager.show("main_menu")


# Cambia entre modo ventana y pantalla completa
func _on_button_pressed() -> void:
	audio_manager.play_sfx("button_standard")
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func _on_music_mute_toggled(pressed: bool) -> void:
	music_muted = pressed
	if pressed:
		_previous_music_before_mute = music_volume_slider.value
		audio_manager.mute_music(true, _previous_music_before_mute)
	else:
		audio_manager.mute_music(false, music_volume_slider.value)
	# NO guardamos aquí; solo aplicamos en runtime


func _on_mute_all_toggled(pressed: bool) -> void:
	mute_all_audio = pressed
	if pressed:
		_previous_master_before_mute = master_volume_slider.value
		audio_manager.mute_all(true, _previous_master_before_mute)
	else:
		master_volume = _previous_master_before_mute
		audio_manager.mute_all(false, _previous_master_before_mute)
		_set_slider_value(master_volume_slider, _previous_master_before_mute)
	# NO guardamos aquí


func _on_music_volume_changed(value: float) -> void:
	music_volume = value
	if music_muted:
		return
	audio_manager.set_music_volume(value)
	# NO guardamos aquí


func _on_sfx_volume_changed(value: float) -> void:
	sfx_volume = value
	audio_manager.set_sfx_volume(value)
	# NO guardamos aquí


func _on_master_volume_changed(value: float) -> void:
	master_volume = value
	if mute_all_audio:
		_previous_master_before_mute = value
		return
	audio_manager.set_master_volume(value)
	# NO guardamos aquí


func _on_ui_volume_changed(value: float) -> void:
	ui_volume = value
	audio_manager.set_ui_volume(value)
	# NO guardamos aquí


func _load_settings() -> void:
	var err = config.load(CONFIG_PATH)
	if err != OK:
		# Si no existe el archivo, dejamos los valores por defecto
		return

	master_volume = config.get_value(CONFIG_SECTION_AUDIO, "master_volume", master_volume)
	music_volume = config.get_value(CONFIG_SECTION_AUDIO, "music_volume", music_volume)
	sfx_volume = config.get_value(CONFIG_SECTION_AUDIO, "sfx_volume", sfx_volume)
	ui_volume = config.get_value(CONFIG_SECTION_AUDIO, "ui_volume", ui_volume)
	music_muted = config.get_value(CONFIG_SECTION_AUDIO, "music_muted", music_muted)
	mute_all_audio = config.get_value(CONFIG_SECTION_AUDIO, "mute_all", mute_all_audio)

	_previous_master_before_mute = master_volume
	_previous_music_before_mute = music_volume

	# Guardamos copia de lo que se cargó para poder restaurar si se sale sin guardar
	_loaded_master = master_volume
	_loaded_music = music_volume
	_loaded_sfx = sfx_volume
	_loaded_ui = ui_volume
	_loaded_music_muted = music_muted
	_loaded_mute_all = mute_all_audio


func apply_settings_from_config() -> void:
	_set_slider_value(master_volume_slider, master_volume)
	_set_slider_value(music_volume_slider, music_volume)
	_set_slider_value(sfx_volume_slider, sfx_volume)
	_set_slider_value(ui_volume_slider, ui_volume)
	_set_toggle_value(music_mute_button, music_muted)
	_set_toggle_value(mute_all_button, mute_all_audio)
	_apply_audio_state()


func save_settings() -> void:
	config.set_value(CONFIG_SECTION_AUDIO, "master_volume", master_volume)
	config.set_value(CONFIG_SECTION_AUDIO, "music_volume", music_volume)
	config.set_value(CONFIG_SECTION_AUDIO, "sfx_volume", sfx_volume)
	config.set_value(CONFIG_SECTION_AUDIO, "ui_volume", ui_volume)
	config.set_value(CONFIG_SECTION_AUDIO, "music_muted", music_muted)
	config.set_value(CONFIG_SECTION_AUDIO, "mute_all", mute_all_audio)
	config.save(CONFIG_PATH)

	# Actualizamos también los valores "cargados", porque ahora esto es lo nuevo
	_loaded_master = master_volume
	_loaded_music = music_volume
	_loaded_sfx = sfx_volume
	_loaded_ui = ui_volume
	_loaded_music_muted = music_muted
	_loaded_mute_all = mute_all_audio


func _apply_audio_state() -> void:
	audio_manager.set_master_volume(master_volume)
	audio_manager.set_music_volume(music_volume)
	audio_manager.set_sfx_volume(sfx_volume)
	audio_manager.set_ui_volume(ui_volume)

	if music_muted:
		audio_manager.mute_music(true, music_volume)
	else:
		audio_manager.mute_music(false, music_volume)

	if mute_all_audio:
		audio_manager.mute_all(true, master_volume)
	else:
		audio_manager.mute_all(false, master_volume)


func _set_slider_value(slider: Slider, value: float) -> void:
	slider.set_block_signals(true)
	slider.value = value
	slider.set_block_signals(false)


func _set_toggle_value(button: BaseButton, pressed: bool) -> void:
	button.set_block_signals(true)
	button.button_pressed = pressed
	button.set_block_signals(false)


func _on_save_button_pressed() -> void:
	# AQUÍ es el único lugar donde se guarda el archivo
	save_settings()
	MenuManager.hide_all()
	MenuManager.show("main_menu")
