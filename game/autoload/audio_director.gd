extends Node
## Директор звука: слои городского гула, управляются tension.
## M0 — заглушка (уровни хранятся, реальный микс — на M1).

var layers := {"vent": 0.0, "fridge": 0.0, "street": 0.0, "pc": 0.0, "sub": 0.0}

func set_layer(layer_name: String, value: float) -> void:
	if layers.has(layer_name):
		layers[layer_name] = clampf(value, 0.0, 1.0)
