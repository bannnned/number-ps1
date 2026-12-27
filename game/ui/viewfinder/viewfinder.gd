extends CanvasLayer
## Видоискатель: призрак фото поверх мира, рамка, matching каждый кадр.
## Наводка-подсказка: после HINT_DELAY сек рамка теплеет при верном направлении.

signal finished(matched: bool)

const HINT_DELAY := 30.0

var _photo_id := ""
var _open_time := 0.0
var _matched := false

var _dim: ColorRect
var _ghost: TextureRect
var _frame: Panel
var _frame_style: StyleBoxFlat
var _hint: Label
var _flash: Label

func _ready() -> void:
	layer = 30
	visible = false
	_dim = ColorRect.new()
	_dim.color = Color(0, 0, 0, 0.45)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)

	_ghost = TextureRect.new()
	_ghost.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ghost.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_ghost.modulate = Color(1, 1, 1, 0.5)
	_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ghost)

	_frame = Panel.new()
	_frame_style = StyleBoxFlat.new()
	_frame_style.draw_center = false
	_frame_style.border_color = Color(0.8, 0.85, 0.9, 0.9)
	_frame_style.set_border_width_all(2)
	_frame.add_theme_stylebox_override("panel", _frame_style)
	_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_frame.offset_left = 24
	_frame.offset_top = 10
	_frame.offset_right = -24
	_frame.offset_bottom = -10
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frame)

	_hint = Label.new()
	_hint.text = "Tab — выйти. Найди точку, откуда сделано фото."
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.position = Vector2(40, 224)
	_hint.add_theme_font_size_override("font_size", 8)
	add_child(_hint)

	_flash = Label.new()
	_flash.text = "ОПОЗНАНО"
	_flash.set_anchors_preset(Control.PRESET_CENTER)
	_flash.position = Vector2(120, 110)
	_flash.add_theme_font_size_override("font_size", 14)
	_flash.add_theme_color_override("font_color", Color(0.6, 1.0, 0.7))
	_flash.visible = false
	add_child(_flash)

func open(photo_id: String) -> void:
	_photo_id = photo_id
	_open_time = 0.0
	_matched = false
	_flash.visible = false
	visible = true
	_fill_ghost()

func _fill_ghost() -> void:
	var tex = await PhotoRegistry.get_photo_texture(_photo_id)
	if tex != null:
		_ghost.texture = tex

func close() -> void:
	visible = false
	PhotoRegistry.cancel_search()

func _process(delta: float) -> void:
	if not visible or _matched:
		return
	_open_time += delta
	# Призрак фото мягко «дышит» — заметнее на тёмных кадрах.
	_ghost.modulate.a = 0.5 + 0.12 * sin(_open_time * 2.0)
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var res: Dictionary = PhotoRegistry.evaluate(cam.global_transform)
	# Наводка: рамка теплеет в верную сторону (после задержки, если включена).
	var warmth: float = res.get("warmth", 0.0) if (Settings.hints_enabled and _open_time > HINT_DELAY) else 0.0
	# Дистанция имеет значение: «правильное направление» издалека не греет.
	warmth *= clampf(1.0 - (res.get("dist", 10.0) - 1.5) / 8.0, 0.0, 1.0)
	var cold := Color(0.8, 0.85, 0.9, 0.9)
	var warm := Color(1.0, 0.55, 0.25, 0.9)
	_frame_style.border_color = cold.lerp(warm, warmth)
	if res.get("dist", 10.0) < 4.0 and warmth > 0.1:
		_hint.text = "Теплее. Совсем рядом."
	elif Settings.hints_enabled and _open_time > HINT_DELAY:
		_hint.text = "Тепло. Ищи точку, откуда сделано фото."
	if res.get("matched", false):
		_matched = true
		_flash.visible = true
		_frame_style.border_color = Color(0.5, 1.0, 0.6, 1.0)
		TestHarness.log_event("match_flash", {"photo": _photo_id})
		# Сначала уведомляем телефон (он восстановит свой UI), потом закрываемся.
		finished.emit(true)
		close()
