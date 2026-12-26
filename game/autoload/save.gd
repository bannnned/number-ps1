extends Node
## Сохранения (автосейв по чекпоинтам сцен). M0: заглушка key-value.

const SAVE_PATH := "user://save.cfg"

func save_game(data: Dictionary) -> void:
	var cfg := ConfigFile.new()
	for key in data:
		cfg.set_value("game", key, data[key])
	cfg.save(SAVE_PATH)
	TestHarness.log_event("save", {"keys": data.keys()})

func load_game() -> Dictionary:
	var cfg := ConfigFile.new()
	var out := {}
	if cfg.load(SAVE_PATH) != OK:
		return out
	if cfg.has_section("game"):
		for key in cfg.get_section_keys("game"):
			out[key] = cfg.get_value("game", key)
	return out
