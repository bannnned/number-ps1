extends Node
## Глобальное состояние: тревога (tension), текущая локация, фазы сцен.

signal tension_changed(value: float)

var tension := 0.0
var current_location := "m0_greybox"
var session_start_ms := 0

func _ready() -> void:
	session_start_ms = Time.get_ticks_msec()
	TestHarness.log_event("game_ready", {"location": current_location})

func set_tension(value: float) -> void:
	tension = clampf(value, 0.0, 100.0)
	tension_changed.emit(tension)
