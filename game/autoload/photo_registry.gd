extends Node
## Реестр фотографий. Функциональные фото: pos + look_at (точка съёмки в мире).
## Рендер — PhotoRenderer (SubViewport), кэш PNG в user://photo_cache.
## Matching: игрок должен встать в точку съёмки (дистанция + угол взгляда).

signal photo_identified(id: String)

const CACHE_DIR := "user://photo_cache"
const MATCH_DIST := 1.5
const MATCH_ANGLE_DEG := 12.0

var photos := {}
var identified := {}
var active_photo := ""

var _textures := {}

## Сброс перед новым прохождением.
func reset_run() -> void:
	identified.clear()
	active_photo = ""

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(CACHE_DIR)
	_register_defaults()

func _register_defaults() -> void:
	# Атмосферные (файлы) и функциональные (мир) фото. Локации M1: m1_street.
	register("p03", {"source": "file", "path": "res://assets/photos/ai/p03.png",
		"note": "Промзона. Кирпич, забор, небо. Что это значит?"})
	register("p02", {"source": "world", "functional": false,
		"pos": Vector3(-4.15, 1.45, -5.7), "look_at": Vector3(-3.51, 1.45, -5.7),
		"note": "Вспышка. Нацарапанная надпись. Номер кто-то начал писать и бросил."})
	register("p01", {"source": "file", "path": "res://assets/photos/ai/p01.png",
		"note": "Что это?.. Пол. Чего-то мокрое. Непонятно."})
	register("p09", {"source": "file", "path": "res://assets/photos/ai/p09.png",
		"note": "Лес ночью. Вспышка. Ничего не видно."})
	register("p10", {"source": "file", "path": "res://assets/photos/ai/p10.png",
		"note": "Тот же лес. Ближе. На земле что-то лежит."})
	register("p04", {"source": "world", "functional": true, "scene": "m1_street",
		"pos": Vector3(-13.0, 1.6, 0.5), "look_at": Vector3(-6.0, 1.2, 0.0),
		"note": "Дорожка между домами. Это где-то здесь."})
	register("p05", {"source": "world", "functional": true, "scene": "m1_street",
		"pos": Vector3(3.2, 1.6, 12.5), "look_at": Vector3(4.2, 1.8, 15.2),
		"note": "Остановка. Наша."})
	register("p11", {"source": "world", "functional": true, "scene": "m1_street",
		"pos": Vector3(2.0, 1.7, -20.0), "look_at": Vector3(0.0, 1.2, 3.0),
		"note": "Широкая улица. На тротуаре кто-то стоит."})

func register(id: String, data: Dictionary) -> void:
	photos[id] = data

func get_photo(id: String) -> Dictionary:
	return photos.get(id, {})

func is_identified(id: String) -> bool:
	return identified.get(id, false)

# --- Текстуры -----------------------------------------------------------

func get_photo_texture(id: String) -> Texture2D:
	if _textures.has(id):
		return _textures[id]
	var data: Dictionary = photos.get(id, {})
	# Файловые фото грузим через load() — в экспорте res:// запакован в PCK.
	if data.get("source", "") == "file":
		var res_tex: Texture2D = load(data["path"])
		_textures[id] = res_tex
		return res_tex
	var img: Image = null
	if data.get("source", "") == "world":
		var path := CACHE_DIR + "/" + id + ".png"
		if FileAccess.file_exists(path):
			img = Image.load_from_file(ProjectSettings.globalize_path(path))
		else:
			img = await PhotoRenderer.render(data["pos"], data["look_at"])
			if img != null:
				img.save_png(ProjectSettings.globalize_path(path))
				TestHarness.log_event("photo_rendered", {"id": id})
	if img == null:
		TestHarness.log_event("photo_texture_failed", {"id": id})
		return null
	var tex := ImageTexture.create_from_image(img)
	_textures[id] = tex
	return tex

# --- Поиск точки съёмки ---------------------------------------------------

func start_search(id: String) -> void:
	active_photo = id
	TestHarness.log_event("search_start", {"photo": id})

func cancel_search() -> void:
	active_photo = ""

## cam: Transform3D камеры игрока. Возвращает {matched, dist, angle, warmth}.
func evaluate(cam: Transform3D, id: String = "") -> Dictionary:
	var pid := id if id != "" else active_photo
	if pid == "" or not photos.has(pid):
		return {"matched": false}
	var data: Dictionary = photos[pid]
	if data.get("functional", data.has("pos")) != true or not data.has("pos"):
		return {"matched": false}
	var dist: float = cam.origin.distance_to(data["pos"])
	var dir: Vector3 = (data["look_at"] - data["pos"]).normalized()
	var fwd: Vector3 = -cam.basis.z
	var angle := rad_to_deg(dir.angle_to(fwd))
	var matched: bool = dist < MATCH_DIST and angle < MATCH_ANGLE_DEG
	if matched and not is_identified(pid):
		identified[pid] = true
		photo_identified.emit(pid)
		TestHarness.log_event("photo_identified", {"id": pid, "dist": dist, "angle": angle})
	return {"matched": matched, "dist": dist, "angle": angle,
		"warmth": clampf(1.0 - angle / 60.0, 0.0, 1.0)}
