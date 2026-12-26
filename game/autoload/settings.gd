extends Node
## Настройки игрока. M0: громкость + плейсхолдеры флагов (CRT/наводка подключаются на M1).

const SETTINGS_PATH := "user://settings.cfg"

var master_volume := 1.0
var crt_enabled := true
var hints_enabled := true
var mouse_sensitivity := 1.0
var subtitles := true

func _ready() -> void:
	_load()
	apply()

func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	master_volume = cfg.get_value("audio", "master_volume", master_volume)
	crt_enabled = cfg.get_value("video", "crt_enabled", crt_enabled)
	hints_enabled = cfg.get_value("game", "hints_enabled", hints_enabled)
	mouse_sensitivity = cfg.get_value("input", "mouse_sensitivity", mouse_sensitivity)
	subtitles = cfg.get_value("game", "subtitles", subtitles)

func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("video", "crt_enabled", crt_enabled)
	cfg.set_value("game", "hints_enabled", hints_enabled)
	cfg.set_value("input", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("game", "subtitles", subtitles)
	cfg.save(SETTINGS_PATH)

func apply() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(master_volume, 0.0001)))
