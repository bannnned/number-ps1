extends Label
## Текущая цель игрока: маленькая подсказка ВВЕРХУ СЛЕВА (низ занят диалогами).

func _ready() -> void:
	position = Vector2(4, 4)
	add_theme_font_size_override("font_size", 8)
	add_theme_color_override("font_color", Color(0.62, 0.66, 0.6))
	Dialog.objective_changed.connect(_on_objective)
	text = Dialog.objective

func _on_objective(t: String) -> void:
	text = "Цель: " + t if t != "" else ""
