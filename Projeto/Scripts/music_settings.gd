extends Node

signal volume_changed(percent: int)

const BUS_NAME := &"Music"
const MENU_BUS_NAME := &"MenuMusic"
const CONFIG_PATH := "user://daydream_runner_audio.cfg"
const DEFAULT_VOLUME := 100
const SAVE_DELAY := 0.35

var _volume_percent := DEFAULT_VOLUME
var _last_audible_percent := DEFAULT_VOLUME
var _menu_muted := false
var _bus_index := -1
var _save_pending := false
var _save_timer: Timer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bus_index = AudioServer.get_bus_index(BUS_NAME)
	_load_preferences()
	_apply_volume()
	_apply_menu_mute()

	_save_timer = Timer.new()
	_save_timer.one_shot = true
	_save_timer.wait_time = SAVE_DELAY
	_save_timer.timeout.connect(_save_preferences)
	add_child(_save_timer)


func get_volume_percent() -> int:
	return _volume_percent


func set_volume_percent(percent: int) -> void:
	var new_percent := clampi(percent, 0, 100)
	if new_percent == _volume_percent:
		return

	_volume_percent = new_percent
	if _volume_percent > 0:
		_last_audible_percent = _volume_percent
	_apply_volume()
	_queue_save()
	volume_changed.emit(_volume_percent)


func toggle_mute() -> void:
	if _menu_muted:
		toggle_menu_mute()
		if _volume_percent > 0:
			return
	set_volume_percent(_last_audible_percent if _volume_percent == 0 else 0)


func is_music_muted() -> bool:
	return _menu_muted or _volume_percent == 0


func is_menu_muted() -> bool:
	return _menu_muted


func toggle_menu_mute() -> void:
	_menu_muted = not _menu_muted
	_apply_menu_mute()
	_apply_volume()
	_queue_save()
	volume_changed.emit(_volume_percent)


func _apply_menu_mute() -> void:
	var menu_bus_index := AudioServer.get_bus_index(MENU_BUS_NAME)
	if menu_bus_index < 0:
		push_error("O barramento MenuMusic não foi encontrado.")
		return
	AudioServer.set_bus_mute(menu_bus_index, _menu_muted)


func _apply_volume() -> void:
	if _bus_index < 0:
		push_error("O barramento Music não foi encontrado.")
		return

	if _volume_percent > 0:
		AudioServer.set_bus_volume_db(_bus_index, linear_to_db(_volume_percent / 100.0))
	AudioServer.set_bus_mute(_bus_index, is_music_muted())


func _load_preferences() -> void:
	var config := ConfigFile.new()
	if config.load(CONFIG_PATH) != OK:
		return

	var menu_muted: Variant = config.get_value("menu_music", "muted", false)
	if menu_muted is bool:
		_menu_muted = menu_muted

	var percent: Variant = config.get_value("music", "volume_percent", DEFAULT_VOLUME)
	var muted: Variant = config.get_value("music", "muted", false)
	if not percent is int or percent < 0 or percent > 100 or not muted is bool:
		return

	_volume_percent = 0 if muted else int(percent)
	var last_percent: Variant = config.get_value("music", "last_audible_percent", DEFAULT_VOLUME)
	if _volume_percent > 0:
		_last_audible_percent = _volume_percent
	elif last_percent is int and last_percent > 0 and last_percent <= 100:
		_last_audible_percent = last_percent


func _queue_save() -> void:
	_save_pending = true
	_save_timer.start()


func _save_preferences() -> void:
	var config := ConfigFile.new()
	config.set_value("music", "volume_percent", _volume_percent)
	config.set_value("music", "muted", _volume_percent == 0)
	config.set_value("music", "last_audible_percent", _last_audible_percent)
	config.set_value("menu_music", "muted", _menu_muted)
	var error := config.save(CONFIG_PATH)
	_save_pending = error != OK
	if _save_pending:
		push_warning("Não foi possível salvar o volume da música (%s)." % error_string(error))


func _exit_tree() -> void:
	if _save_pending:
		_save_preferences()
